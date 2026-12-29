# Command coverage

Measured against `redis-cli command list` of redis-server 8.12.2, module commands excluded: 468 commands and subcommands.

- Implemented: 281
- Missing or refused: 187

## Implemented

Top-level names, the ones `COMMAND LIST` returns; `check/check.sh` fails if this list and the server disagree.

```text
acl append asking auth bitcount bitfield bitfield_ro bitop bitpos blmove blmpop blpop brpop
brpoplpush bzmpop bzpopmax bzpopmin client cluster command config copy dbsize debug decr decrby
del delex discard dump echo eval eval_ro evalsha evalsha_ro exec exists expire expireat
expiretime failover fcall fcall_ro flushall flushdb function geoadd geodist geohash geopos
georadius georadius_ro georadiusbymember georadiusbymember_ro geosearch geosearchstore get
getbit getdel getex getrange getset hdel hello hexists hexpire hexpireat hexpiretime hget
hgetall hgetdel hgetex hincrby hincrbyfloat hkeys hlen hmget hmset hpersist hpexpire hpexpireat
hpexpiretime hpttl hrandfield hscan hset hsetex hsetnx hstrlen httl hvals incr incrby
incrbyfloat info keys lcs lindex linsert llen lmove lmpop lpop lpos lpush lpushx lrange lrem
lset ltrim mget move mset msetex msetnx multi object persist pexpire pexpireat pexpiretime pfadd
pfcount pfmerge ping psetex psubscribe pttl publish pubsub punsubscribe quit randomkey readonly
readwrite rename renamenx replicaof reset restore role rpop rpoplpush rpush rpushx sadd scan
scard script sdiff sdiffcard sdiffstore select set setbit setex setnx setrange shutdown sinter
sintercard sinterstore sismember slaveof smembers smismember smove sort sort_ro spop spublish
srandmember srem sscan ssubscribe strlen subscribe substr sunion sunioncard sunionstore
sunsubscribe swapdb time touch ttl type unlink unsubscribe unwatch wait watch xack xackdel xadd
xautoclaim xclaim xdel xdelex xgroup xinfo xlen xpending xrange xread xreadgroup xrevrange
xsetid xtrim zadd zcard zcount zdiff zdiffstore zincrby zinter zintercard zinterstore zlexcount
zmpop zmscore zpopmax zpopmin zrandmember zrange zrangebylex zrangebyscore zrangestore zrank
zrem zremrangebylex zremrangebyrank zremrangebyscore zrevrange zrevrangebylex zrevrangebyscore
zrevrank zscan zscore zunion zunionstore
```

### Answered with limits

- `ASKING`: error: cluster support disabled
- `CONFIG SET`: `requirepass` only
- `DEBUG`: always an error
- `FAILOVER`: always an error (no replicas)
- `OBJECT FREQ`: the error Redis gives without an LFU policy
- `READONLY`: error: cluster support disabled
- `READWRITE`: error: cluster support disabled
- `REPLICAOF`: `NO ONE` only
- `SLAVEOF`: `NO ONE` only
- `DUMP`/`RESTORE`: an own format, not interchangeable with Redis
- `DELEX`: `IFDEQ`/`IFDNE` are refused (no XXH3 digest)

## Missing

Every one of these replies with an error; none of them reports success.

### Persistence: there is no disk, the data set dies with the process (6)

`BGREWRITEAOF`, `BGSAVE`, `CONFIG REWRITE`, `LASTSAVE`, `SAVE`, `WAITAOF`

### Replication: single node, there is nothing to stream to (3)

`PSYNC`, `REPLCONF`, `SYNC`

### Cluster: single node, cluster support is off (35)

`CLUSTER`, `CLUSTER ADDSLOTS`, `CLUSTER ADDSLOTSRANGE`, `CLUSTER BUMPEPOCH`, `CLUSTER COUNT-FAILURE-REPORTS`, `CLUSTER COUNTKEYSINSLOT`, `CLUSTER DELSLOTS`, `CLUSTER DELSLOTSRANGE`, `CLUSTER FAILOVER`, `CLUSTER FLUSHSLOTS`, `CLUSTER FORGET`, `CLUSTER GETKEYSINSLOT`, `CLUSTER HELP`, `CLUSTER INFO`, `CLUSTER KEYSLOT`, `CLUSTER LINKS`, `CLUSTER MEET`, `CLUSTER MIGRATION`, `CLUSTER MYID`, `CLUSTER MYSHARDID`, `CLUSTER NODES`, `CLUSTER REPLICAS`, `CLUSTER REPLICATE`, `CLUSTER RESET`, `CLUSTER SAVECONFIG`, `CLUSTER SET-CONFIG-EPOCH`, `CLUSTER SETSLOT`, `CLUSTER SHARDS`, `CLUSTER SLAVES`, `CLUSTER SLOT-STATS`, `CLUSTER SLOTS`, `CLUSTER SYNCSLOTS`, `MIGRATE`, `RESTORE-ASKING`, `TRIMSLOTS`

### ACL: only the default user exists (`--requirepass`); rules would be accepted and not enforced (11)

`ACL CAT`, `ACL DELUSER`, `ACL DRYRUN`, `ACL GENPASS`, `ACL GETUSER`, `ACL HELP`, `ACL LIST`, `ACL LOAD`, `ACL LOG`, `ACL SAVE`, `ACL SETUSER`

### Server diagnostics: nothing is measured, so any answer would be invented (28)

`HOTKEYS`, `HOTKEYS GET`, `HOTKEYS HELP`, `HOTKEYS RESET`, `HOTKEYS START`, `HOTKEYS STOP`, `LATENCY`, `LATENCY DOCTOR`, `LATENCY GRAPH`, `LATENCY HELP`, `LATENCY HISTOGRAM`, `LATENCY HISTORY`, `LATENCY LATEST`, `LATENCY RESET`, `LOLWUT`, `MEMORY`, `MEMORY DOCTOR`, `MEMORY HELP`, `MEMORY MALLOC-STATS`, `MEMORY PURGE`, `MEMORY STATS`, `MEMORY USAGE`, `MONITOR`, `SLOWLOG`, `SLOWLOG GET`, `SLOWLOG HELP`, `SLOWLOG LEN`, `SLOWLOG RESET`

### Modules and module types (vector sets): no module loader (19)

`MODULE`, `MODULE HELP`, `MODULE LIST`, `MODULE LOAD`, `MODULE LOADEX`, `MODULE UNLOAD`, `VADD`, `VCARD`, `VDIM`, `VEMB`, `VGETATTR`, `VINFO`, `VISMEMBER`, `VLINKS`, `VRANDMEMBER`, `VRANGE`, `VREM`, `VSETATTR`, `VSIM`

### Array type, new in Redis 8: no client library used here depends on it (18)

`ARCOUNT`, `ARDEL`, `ARDELRANGE`, `ARGET`, `ARGETRANGE`, `ARGREP`, `ARINFO`, `ARINSERT`, `ARLASTITEMS`, `ARLEN`, `ARMGET`, `ARMSET`, `ARNEXT`, `AROP`, `ARRING`, `ARSCAN`, `ARSEEK`, `ARSET`

### Set member TTLs, new in Redis 8: not written yet (10)

`SADDEX`, `SEXPIRE`, `SEXPIREAT`, `SEXPIRETIME`, `SPERSIST`, `SPEXPIRE`, `SPEXPIREAT`, `SPEXPIRETIME`, `SPTTL`, `STTL`

### Other commands new in Redis 8.x: not written yet (29)

`BACKUP`, `BACKUP ABORT`, `BACKUP CLEANUP`, `BACKUP HELP`, `BACKUP LIST`, `BACKUP SEAL`, `BACKUP START`, `BACKUP STATUS`, `BITRANGEINTARRAY`, `BLESS`, `BLESS CLEAR`, `BLESS GET`, `BLESS SCAN`, `BLESS SET`, `BLMOVEM`, `BZMOVE`, `DIGEST`, `HIMPORT`, `HIMPORT DISCARD`, `HIMPORT DISCARDALL`, `HIMPORT PREPARE`, `HIMPORT SET`, `INCREX`, `LMOVEM`, `XCFGSET`, `XIDMPRECORD`, `XNACK`, `ZMOVE`, `ZMOVEMEMBER`

### HyperLogLog internals used only by Redis's own tests (2)

`PFDEBUG`, `PFSELFTEST`

### Client connection features no test library here needs: not written (8)

`CLIENT CACHING`, `CLIENT GETREDIR`, `CLIENT HELP`, `CLIENT PAUSE`, `CLIENT REPLY`, `CLIENT TRACKING`, `CLIENT TRACKINGINFO`, `CLIENT UNPAUSE`

### Command introspection: needs the key specs of every command (5)

`COMMAND DOCS`, `COMMAND GETKEYS`, `COMMAND GETKEYSANDFLAGS`, `COMMAND HELP`, `COMMAND INFO`

### Function payloads and statistics: not written (6)

`FUNCTION DUMP`, `FUNCTION HELP`, `FUNCTION RESTORE`, `FUNCTION STATS`, `SCRIPT DEBUG`, `SCRIPT HELP`

### Help text (5)

`CONFIG HELP`, `OBJECT HELP`, `PUBSUB HELP`, `XGROUP HELP`, `XINFO HELP`

### Object statistics that are not tracked (an error, never a made-up number) (2)

`OBJECT IDLETIME`, `OBJECT REFCOUNT`
