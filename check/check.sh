#!/bin/sh
# Replays check/*.txt against a real redis-server and against rdboxdb and diffs every reply.
# `#dump` lines compare the whole keyspace. usage: check/check.sh [path/to/rdboxdb]
set -eu
here=$(cd "$(dirname "$0")" && pwd)
bin=${1:-$here/../bin/rdboxdb}
tmp=$(mktemp -d)
real=$((21000 + $$ % 4000))
ours=$((26000 + $$ % 4000))
redis-server --port $real --bind 127.0.0.1 --save '' --appendonly no >/dev/null &
real_pid=$!
"$bin" serve --port $ours &
ours_pid=$!
redis-server --port $((real + 1)) --bind 127.0.0.1 --save '' --appendonly no --requirepass pw >/dev/null &
auth_real_pid=$!
"$bin" serve --port $((ours + 1)) --requirepass pw &
auth_ours_pid=$!
trap '{ kill $auth_real_pid $auth_ours_pid $real_pid $ours_pid; wait; rm -rf "$tmp"; } 2>/dev/null' EXIT
for p in $real $ours; do
    i=0
    until redis-cli -p $p ping >/dev/null 2>&1; do
        i=$((i + 1))
        [ $i -lt 100 ] || { echo "no server on $p" >&2; exit 1; }
        sleep 0.05
    done
done
# A marker before each command says which reply differs. Redis parses these three with long double, which
# holds 1e400 on Linux and not on macOS; rdboxdb refuses it everywhere, so Linux skips them.
# On x86_64 Redis also converts out-of-range Lua numbers to integers differently; rdboxdb does it the ARM way.
awk -v os="$(uname)" -v cpu="$(uname -m)" -v dump="$(cat "$here/dump.script")" '
    $0 == "" || /^# / { next }
    { name = tolower($1); gsub(/"/, "", name) }
    $1 == "#dump" { name = "dump"; $0 = "eval \"" dump "\" 0" }
    os == "Linux" && name ~ /^(incrbyfloat|hincrbyfloat|brpop)$/ && / 1e400/ { next }
    cpu == "x86_64" && (/\047%x\047, -1\)/ || /sub\(\047abc\047, -1e19/) { next }
    { n++; print "echo \"@@" n " " name "\""; print }
' "$here/commands.txt" "$here"/cases/*.txt >"$tmp/in"
normalize() {
    # Stream ids carry the clock. Real Redis has no order for KEYS, SMEMBERS, big hashes
    # (HGETALL) or the JSON a Lua script re-encodes, so those are compared sorted.
    # Unknown commands: rdboxdb upper-cases the name and says it is not implemented.
    LC_ALL=C sed -E -e 's/[0-9]{13}-[0-9]+/ID/g' -e 's/ \(not implemented by rdboxdb\)$//' -e 's/ script: [0-9a-f]{40}, on @user_script:[0-9]+\.$//' \
        -e "/^ERR unknown command/y/ABCDEFGHIJKLMNOPQRSTUVWXYZ/abcdefghijklmnopqrstuvwxyz/" | LC_ALL=C awk '
        function canon(line,    n, p, i, j, v, out) {
            if (line !~ /^\{/) return line
            gsub(/^\{|\}$/, "", line)
            n = split(line, p, ",")
            for (i = 2; i <= n; i++) {
                v = p[i]
                for (j = i - 1; j >= 1 && p[j] > v; j--) p[j + 1] = p[j]
                p[j + 1] = v
            }
            for (i = 1; i <= n; i++) out = out "," p[i]
            return out
        }
        # A script that returns a job hash (BullMQ moveToActive) carries HGETALL order too.
        function done(    i) {
            if (field != "") print field | "sort"
            for (i = 1; i <= held; i++) if (job) print buf[i] | "sort"; else print buf[i]
            if (mode == "keys" || mode == "smembers" || mode == "spop" || mode == "sinter" || mode == "sunion" || mode == "sdiff" || mode == "function" || mode == "hgetall" || job) close("sort")
            field = ""; held = 0; job = 0
        }
        /^@@/ { done(); print; fflush(); mode = ($2 ~ /^(keys|smembers|spop|sinter|sunion|sdiff|hgetall|eval|evalsha|function)"?$/) ? $2 : ""; gsub(/"/, "", mode); next }
        mode == "eval" || mode == "evalsha" { buf[++held] = canon($0); if ($0 == "processedOn") job = 1; next }
        mode == "hgetall" { if (field == "") field = $0; else { print field "\t" canon($0) | "sort"; field = "" }; next }
        mode != "" { print | "sort"; next }
        { print canon($0) }
        END { done() }'
}
for p in $real $ours; do
    redis-cli -p $p <"$tmp/in" 2>&1 | normalize >"$tmp/out.$p"
done
for p in $real $ours; do
    "$here/protocol.sh" $p >"$tmp/protocol.$p" 2>&1
done
if ! diff "$tmp/protocol.$real" "$tmp/protocol.$ours" >"$tmp/diff"; then
    cp "$tmp/protocol.$real" /tmp/rdboxdb-check.protocol.redis
    cp "$tmp/protocol.$ours" /tmp/rdboxdb-check.protocol.rdboxdb
    head -60 "$tmp/diff" | cut -c1-300
    echo "FAIL: protocol replies differ (see /tmp/rdboxdb-check.protocol.*)"
    exit 1
fi
echo "OK: protocol transcript, $(wc -l <"$tmp/protocol.$real" | tr -d ' ') identical lines"
sleep 0.3
"$here/auth.sh" $((real + 1)) >"$tmp/auth.$real" 2>&1
"$here/auth.sh" $((ours + 1)) >"$tmp/auth.$ours" 2>&1
if ! diff "$tmp/auth.$real" "$tmp/auth.$ours" >"$tmp/diff"; then
    head -40 "$tmp/diff" | cut -c1-300
    echo "FAIL: password replies differ"
    exit 1
fi
echo "OK: password transcript, $(wc -l <"$tmp/auth.$real" | tr -d ' ') identical lines"
# COMMANDS.md must list exactly what the server answers.
awk '/^```text$/ { on = 1; next } /^```$/ { on = 0 } on' "$here/../COMMANDS.md" | tr ' ' '\n' | sort >"$tmp/listed"
redis-cli -p $ours command list | sort >"$tmp/served"
diff "$tmp/listed" "$tmp/served" || { echo "FAIL: COMMANDS.md and COMMAND LIST differ" >&2; exit 1; }
echo "OK: COMMANDS.md lists the $(wc -l <"$tmp/served" | tr -d ' ') commands served"
total=$(grep -c '^echo ' "$tmp/in")
if ! diff -a "$tmp/out.$real" "$tmp/out.$ours" >"$tmp/diff"; then
    cp "$tmp/in" /tmp/rdboxdb-check.in
    cp "$tmp/out.$real" /tmp/rdboxdb-check.redis
    cp "$tmp/out.$ours" /tmp/rdboxdb-check.rdboxdb
    head -60 "$tmp/diff" | cut -c1-300
    echo "FAIL: $(grep -c '^[0-9]' "$tmp/diff") differing hunks over $total commands (see /tmp/rdboxdb-check.*)"
    exit 1
fi
echo "OK: $total commands, identical replies"
