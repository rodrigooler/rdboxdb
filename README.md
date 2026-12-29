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

- Connection and server: `PING ECHO SELECT(0) INFO TIME CLIENT SETNAME|SETINFO CONFIG GET maxmemory-policy QUIT MULTI EXEC DISCARD`
- Keys: `DEL UNLINK EXISTS TYPE KEYS SCAN DBSIZE FLUSHALL FLUSHDB RENAME` and the expiry family
- Strings, hashes, lists, sets, sorted sets and streams, including the blocking `BLPOP BRPOP BLMOVE BRPOPLPUSH BZPOPMIN BZPOPMAX XREAD BLOCK`
- Scripting: `EVAL EVALSHA SCRIPT LOAD|EXISTS|FLUSH`, with `redis.*`, `cjson`, `cmsgpack` and the parts of `string`, `table` and `math` that BullMQ uses

Anything else returns an error naming it. It never answers with a fake success.

## Known limits

- No pub/sub, `WATCH`, consumer groups, ACLs, cluster or replication.
- Lua is a subset: no metatables, coroutines or `string.format`; patterns have no `%b`, `%f` or back-references; `^` takes integer exponents only.
- `INFO` reports `redis_version:7.4.0` so client libraries accept the server.

## Check

```sh
check/check.sh
```

Needs `redis-server` and `redis-cli`. It replays `check/commands.txt` (command and Lua behaviour) and `check/captured.txt` (traffic recorded from BullMQ and ioredis test runs, tokens redacted) against a real Redis and against `bin/rdboxdb`, then diffs every reply and the keyspace. Order that Redis does not define is compared sorted, and stream IDs are masked.
