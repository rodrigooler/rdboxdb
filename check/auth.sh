#!/bin/sh
# Replies with a password set. usage: auth.sh port (prints a transcript)
p=$1
for c in 'ping' 'get k' 'auth wrong' 'auth default wrong' 'auth nobody pw' 'hello 3' 'hello 2 auth default wrong'; do
    redis-cli -p "$p" $c 2>&1
done
printf '%s\r\n' 'get k' 'auth pw' 'set k 1' 'get k' 'reset' 'get k' 'hello 2 auth default pw' 'get k' 'quit' | nc 127.0.0.1 "$p" | sed -E -e '/^7\.|^:[0-9]|^\*14|version|^8\./,$d'
printf '%s\r\n' 'auth default pw' 'config get requirepass' 'quit' | nc 127.0.0.1 "$p"
