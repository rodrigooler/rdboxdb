# rdboxdb

A disposable, Redis-compatible server for local tests, written entirely in [Blood](https://github.com/anomalyco/blood), including the Lua interpreter behind `EVAL`. The Redis counterpart of `pgboxdb`.

In memory, single node, single thread, listens on `127.0.0.1` only. No persistence.

## Benchmark

Apple M4, macOS, pipeline 16 for throughput.

| | rdboxdb | redis-server | redis:7-alpine |
|---|---|---|---|
| Ready to answer | 7 ms | 8 ms | 29 ms |
| Memory, idle | 2.5 MB | 7.0 MB | 3.5 MB* |
| Memory, 10k keys | 3.1 MB | 7.8 MB | 4.5 MB* |
| 10 servers ready (one after another) | 45 ms | 73 ms | 717 ms |
| 10 servers, memory | 25 MB | 69 MB | 34 MB* |
| SET, pipeline 16 (ops/s) | 2.3 M | 1.5 M | 0.23 M |
| GET, pipeline 16 | 2.2 M | 1.8 M | 0.23 M |
| INCR, pipeline 16 | 2.3 M | 1.8 M | 0.26 M |
| LPUSH, pipeline 16 | 2.4 M | 1.7 M | 0.22 M |

\* container only, not the virtual machine. Without pipelining there is no clear winner. All numbers and caveats: [bench/RESULTS.md](bench/RESULTS.md).

## Use

Download a binary (`linux-x86_64`, `linux-arm64` with glibc 2.38+, or `macos-arm64`):

```sh
curl -fsSL -o rdboxdb https://github.com/rodrigooler/rdboxdb/releases/latest/download/rdboxdb-linux-x86_64
chmod +x rdboxdb && ./rdboxdb serve --port 6399
```

Or build it from source:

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
- Lua numbers too large for an integer are converted as Redis does on ARM; Redis on x86_64 answers differently.
- `INFO` reports `redis_version:7.4.0` so client libraries accept the server.

## Check

```sh
blood test
check/check.sh
```

Needs `redis-server`, `redis-cli` and `nc`. `check/protocol.sh` compares `HELLO`, RESP3 types and pub/sub byte by byte. It replays `check/commands.txt` and `check/cases/*.txt` against a real Redis and against `bin/rdboxdb`, then diffs every reply and the keyspace. Order that Redis does not define is compared sorted, and stream IDs are masked. `check/auth.sh` compares a password-protected pair, and the list in `COMMANDS.md` must equal `COMMAND LIST`.

## License

MIT, see [LICENSE](LICENSE).
