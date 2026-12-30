#!/bin/sh
# Byte-exact and typed checks for HELLO, RESP3 and pub/sub. usage: protocol.sh port  (prints a transcript)
p=$1
# Raw bytes, inline commands. Everything up to the marker is dropped: HELLO names the server.
wire() { { printf 'hello %s\r\necho marker\r\n' "$1"; cat; sleep 0.3; printf 'quit\r\n'; } | nc 127.0.0.1 "$p" | sed -n '/^marker/,$p'; }
typed() { redis-cli -3 --no-raw -p "$p" "$@" 2>&1; }

redis-cli -p "$p" flushall
for v in 2 3; do
    echo "== replies, RESP$v"
    printf '%s\r\n' \
        'hset h a 1 b 2' 'hgetall h' 'hgetall nope' 'sadd s x' 'smembers s' 'spop s 2' 'spop s' \
        'zadd z 1.5 a 2 b 3 c' 'zadd z incr 1 a' 'zadd z xx incr 1 nope' 'zincrby z 0.25 a' 'zscore z a' 'zscore z nope' 'zmscore z a nope' \
        'zadd z inf top' 'zscore z top' 'zrange z 0 -1' 'zrange z 0 -1 withscores' 'zrevrange z 0 1 withscores' 'zrangebyscore z 0 5 withscores' \
        'zrank z b' 'zrank z b withscore' 'zrank z nope withscore' 'zpopmin z' 'zpopmax z 2' 'zpopmin nope' 'bzpopmin z 0.05' \
        'rpush l a b' 'lpop l 1' 'lpop nope' 'lpop nope 2' 'get nope' 'mget nope' 'config get maxmemory-policy' \
        'xadd st 1-1 f v' 'xread streams st 0' 'xread block 10 streams st 1' 'blpop nope 0.05' 'brpoplpush nope d 0.05' \
        'multi' 'hgetall h' 'zscore z c' 'exec' |
        wire $v
    redis-cli -p "$p" flushall >/dev/null
    echo "== pub/sub alone, RESP$v"
    printf '%s\r\n' 'unsubscribe' 'subscribe a b' 'ping' 'ping hey' 'psubscribe n.*' 'publish a self' 'publish n.1 self' \
        'unsubscribe a' 'punsubscribe' 'unsubscribe' 'ping' |
        { [ $v = 3 ] && cat || grep -v '^publish'; } | wire $v
    echo "== subscriber refuses data commands, RESP$v"
    printf '%s\r\n' 'subscribe a' 'get x' 'unsubscribe' 'get x' | wire $v
    echo "== transaction publishes, RESP$v"
    printf '%s\r\n' 'subscribe a' 'multi' 'publish a in-multi' 'exec' |
        { [ $v = 3 ] && wire $v || cat >/dev/null; }
    echo "== two clients, RESP$v"
    sub=$(mktemp)
    { printf 'subscribe news\r\npsubscribe ne?s\r\n'; sleep 0.6; } | wire $v >"$sub" &
    sleep 0.3
    redis-cli -p "$p" pubsub channels
    redis-cli -p "$p" pubsub numsub news other
    redis-cli -p "$p" pubsub numpat
    redis-cli -p "$p" publish news hello
    redis-cli -p "$p" eval "return redis.call('publish', 'news', 'lua')" 0
    wait
    cat "$sub"
    rm -f "$sub"
    sleep 0.1
    echo "gone: $(redis-cli -p "$p" publish news nobody) $(redis-cli -p "$p" pubsub numpat)"
done

echo "== types"
typed hello 3 auth default anything setname me | sed -E -e '/"version"|"id"|"modules"/,$d'
typed hello 2 | sed -E -e '/"version"|"id"|"modules"/,$d'
typed hset h a 1
typed hgetall h
typed info server | grep -c redis_version
typed zadd z 1 a
typed zscore z a
typed zrange z 0 -1 withscores
typed sadd s a
typed smembers s
typed get nope
# Inside a script replies keep their RESP2 shapes, whatever the client speaks.
typed eval "return {redis.call('hgetall', 'h'), redis.call('zscore', 'z', 'a'), redis.call('smembers', 's'), redis.call('get', 'nope'), true, false}" 0

echo "== watch across clients"
redis-cli -p "$p" flushall
printf '%s\r\n' 'watch k' 'multi' 'set k mine' 'exec' 'get k' >/dev/null
{ printf 'watch k\r\n'; sleep 0.4; printf 'multi\r\nset k mine\r\nexec\r\nget k\r\n'; } | wire 2 &
sleep 0.2
redis-cli -p "$p" set k theirs
wait
echo "== DUMP and COPY do not break a watch"
redis-cli -p "$p" flushall
redis-cli -p "$p" set k v
{ printf 'watch k\r\n'; sleep 0.4; printf 'multi\r\nset k mine\r\nexec\r\nget k\r\n'; } | wire 2 &
sleep 0.2
redis-cli -p "$p" dump k >/dev/null
redis-cli -p "$p" copy k k2
wait
echo "== sharded pub/sub"
{ printf 'ssubscribe sh\r\n'; sleep 0.5; printf 'sunsubscribe\r\n'; } | wire 2 &
sleep 0.2
redis-cli -p "$p" spublish sh hi
redis-cli -p "$p" pubsub shardchannels
redis-cli -p "$p" pubsub shardnumsub sh
wait
echo "== client kill and unblock"
redis-cli -p "$p" flushall
{ printf 'client setname victim\r\nblpop q 0\r\nping\r\n'; sleep 0.6; } | wire 2 &
sleep 0.2
id=$(redis-cli -p "$p" client list | sed -n 's/^id=\([0-9]*\) .*name=victim .*/\1/p')
redis-cli -p "$p" client unblock "$id"
sleep 0.1
redis-cli -p "$p" client kill id "$id"
redis-cli -p "$p" client kill id "$id"
wait
