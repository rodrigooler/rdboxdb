# rdboxdb benchmark

A Redis-compatible server for tests: one 1.4 MB binary, no container.

Apple M4 16 GB, macOS, redis-server 8.12.2 (native), `redis:7-alpine` on Kiri. Reproduce: `python3 bench/bench.py`.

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

\* `docker stats`: the container only, not the virtual machine that runs it.

Memory added by the data (resident MB, idle memory not counted), one server per row:

| | rdboxdb | redis-server |
|---|---|---|
| 100k short strings | 2.8 | 7.0 |
| Hash of 100k fields | 2.4 | 4.2 |
| Set of 100k members | 2.4 | 4.2 |
| Sorted set of 100k members | 2.8 | 2.8 |
| List of 1M items | 6.9 | 5.5 |
| 50k hashes of 2 fields | 5.0 | 4.5 |
| 50k sets of 3 members | 5.0 | 3.7 |
| 50k lists of 3 items | 5.0 | 3.7 |

## Read before quoting

- Without pipelining no winner is claimed: the same server swings from 40k to 190k ops/s with whatever else the machine runs. In this run redis-server was about 3 times ahead (GET 193k against 64k); in others rdboxdb was ahead. CPU instructions per command are about the same or lower than Redis.
- Tiny collections take up to about 1.35 times the memory Redis uses, and a very long list about 1.25 times.
- Built with `--lto thin`, as the README says.
- Measured on macOS only. The container is Redis 7, the native server is Redis 8.
- For tests, not production.
