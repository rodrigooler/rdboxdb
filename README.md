# rdboxdb

A disposable, Redis-compatible server for local tests, written entirely in [Blood](https://github.com/anomalyco/blood), including the Lua interpreter behind `EVAL`. The Redis counterpart of `pgboxdb`.

In memory, single node, single thread, listens on `127.0.0.1` only. No persistence, no auth.

## Use

```sh
blood build rdbx.main -o bin/rdboxdb
bin/rdboxdb serve --port 6399        # default port: 6379
TEST_REDIS_URL=redis://127.0.0.1:6399 bun run test
```

## Supported

- Connection and server: `HELLO` (RESP2 and RESP3, `AUTH default <any>`, `SETNAME`) `PING ECHO SELECT(0) INFO TIME CLIENT SETNAME|SETINFO CONFIG GET maxmemory-policy QUIT MULTI EXEC DISCARD`
- Keys: `DEL UNLINK EXISTS TYPE KEYS SCAN DBSIZE FLUSHALL FLUSHDB RENAME` and the expiry family
- Strings, hashes, lists, sets, sorted sets and streams, including the blocking `BLPOP BRPOP BLMOVE BRPOPLPUSH BZPOPMIN BZPOPMAX XREAD BLOCK`
- Pub/sub: `SUBSCRIBE UNSUBSCRIBE PSUBSCRIBE PUNSUBSCRIBE PUBLISH` and `PUBSUB CHANNELS|NUMSUB|NUMPAT`; `PUBLISH` also from Lua
- Scripting: `EVAL EVALSHA SCRIPT LOAD|EXISTS|FLUSH`, with `redis.*`, `cjson`, `cmsgpack` and the parts of `string`, `table` and `math` that BullMQ uses

Anything else returns an error naming it. It never answers with a fake success.

Lists are deques, sorted sets are a ranked treap and streams are searched by ID, so push, pop, rank and range lookups do not slow down as keys grow. `LSET` and `LREM` rebuild the list; `HDEL` on a hash over 128 fields does not keep field order.

## Known limits

- No `WATCH`, consumer groups, `AUTH`, `RESET`, sharded pub/sub, ACLs, cluster or replication.
- A subscriber that stops reading is buffered without limit (Redis disconnects it).
- Inline (non-RESP) commands are split on spaces; quotes are not parsed.
- `redis.setresp` is missing: scripts always see RESP2 shapes.
- Lua is a subset: no metatables, coroutines or `string.format`; patterns have no `%b`, `%f` or back-references; `^` takes integer exponents only.
- `INFO` reports `redis_version:7.4.0` so client libraries accept the server.

## Check

```sh
check/check.sh
```

Needs `redis-server`, `redis-cli` and `nc`. `check/protocol.sh` compares `HELLO`, RESP3 types and pub/sub byte by byte. It replays `check/commands.txt` (command and Lua behaviour) and `check/captured.txt` (traffic recorded from BullMQ and ioredis test runs, tokens redacted) against a real Redis and against `bin/rdboxdb`, then diffs every reply and the keyspace. Order that Redis does not define is compared sorted, and stream IDs are masked.
