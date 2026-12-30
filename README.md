# rdboxdb

A disposable, Redis-compatible server for local tests, written entirely in [Blood](https://github.com/anomalyco/blood), including the Lua interpreter behind `EVAL`. The Redis counterpart of `pgboxdb`.

In memory, single node, single thread, listens on `127.0.0.1` only. No persistence.

## Use

```sh
blood build rdbx.main --lto thin -o bin/rdboxdb
bin/rdboxdb serve --port 6399        # default port: 6379
bin/rdboxdb serve --requirepass pw   # AUTH required
TEST_REDIS_URL=redis://127.0.0.1:6399 bun run test
```

## Supported

241 command names (281 of the 468 commands and subcommands of redis-server 8.12.2). [COMMANDS.md](COMMANDS.md) lists every one, and why each absent one is absent.

- Strings, bitmaps, HyperLogLog, hashes (with field TTLs), lists, sets, sorted sets, geo, streams with consumer groups, including the blocking forms
- Keys: expiry, `SCAN`, `SORT`, `COPY`, `MOVE`, `DUMP`/`RESTORE`, 16 databases with `SELECT` and `SWAPDB`
- Transactions with `WATCH`; `AUTH` and `--requirepass`; `HELLO` with RESP2 and RESP3
- Pub/sub, classic, pattern and sharded; `PUBLISH` also from Lua
- Scripting: `EVAL`, `EVALSHA`, their `_RO` forms, `SCRIPT`, `FUNCTION LOAD|LIST|DELETE|FLUSH`, `FCALL`, `FCALL_RO`, with `redis.*`, `cjson`, `cmsgpack`, `bit`, metatables, `string.format` and Lua patterns

Anything else returns an error naming it. It never answers with a fake success.

Strings, hashes, sets and sorted sets are packed into one byte arena each, and lists into 4 KB chunks. Up to 16 items and 1 KB, a collection is a plain arena without an index. Lists are deques of chunks, sorted sets are sorted leaves of up to 256 members and streams are searched by ID, so push, pop, rank and score range lookups do not slow down as keys grow. `LINDEX` and `LRANGE` deep inside a long list step over one chunk per thousand items or so. `LSET` and `LREM` rebuild the list; `HDEL` on a hash over 128 fields does not keep field order.

## Known limits

- Built for small memory: one collection of 100k items takes about what Redis takes or less, a list of a million items about 1.25 times as much. Thousands of tiny collections take 1.1 to 1.4 times as much as in Redis (about 105 bytes each). On macOS `serve` restarts itself once with `MallocSpaceEfficient=1`, about 1.4 ms, so that freed memory goes back to the system; set that variable yourself, to any value, to skip the restart. Activity Monitor's memory column shows the drop, `ps` RSS only part of it.
- One collection, and the string keys of one database, hold at most 4 GB.
- No persistence, replication, cluster or ACL users; no modules, vector sets or Redis 8 arrays.
- `DUMP` uses its own format: payloads move between rdboxdb instances, not to or from Redis.
- `WATCH` also fails the transaction after some writes that changed nothing (`SREM` or `ZREM` of an absent member).
- HyperLogLog values are always dense, so `STRLEN` and `GET` differ from Redis; `PFCOUNT` matches.
- `GEOSEARCH` without `ASC`, `DESC` or `COUNT` returns members in score order, not Redis's cell order.
- `OBJECT ENCODING` is computed from the current value, not from its history.
- `XINFO` leaves out the radix-tree and idempotency fields. `SCAN` and friends return everything in one page.
- A subscriber is disconnected past 32 MB of unread output, or 8 MB for 60 seconds, as in Redis.
- No keyspace notifications, `CONFIG SET` only takes `requirepass`.
- Inline (non-RESP) commands are split on spaces; quotes are not parsed.
- Lua has no coroutines (the interpreter walks the tree and cannot switch stacks), `redis.setresp`, `loadstring`, `struct`, `os` or `math.random`; scripts always see RESP2 shapes, and runtime errors carry no line number. Expressions, calls and metatable chains nest at most 1,500 deep, so one expression with thousands of chained operators fails with `stack overflow` where Redis accepts it.
- `INFO` reports `redis_version:7.4.0` so client libraries accept the server.

## Check

```sh
blood test
check/check.sh
```

Needs `redis-server`, `redis-cli` and `nc`. `check/protocol.sh` compares `HELLO`, RESP3 types and pub/sub byte by byte. It replays `check/commands.txt`, `check/cases/*.txt` and `check/captured.txt` (traffic recorded from BullMQ and ioredis test runs, tokens redacted) against a real Redis and against `bin/rdboxdb`, then diffs every reply and the keyspace. Order that Redis does not define is compared sorted, and stream IDs are masked. `check/auth.sh` compares a password-protected pair, and the list in `COMMANDS.md` must equal `COMMAND LIST`.
