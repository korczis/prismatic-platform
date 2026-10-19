# prismatic_dev/lib/prismatic_dev/cache

> Content-addressed build cache and artifact store (EPIC 3 of the
> tooling-consolidation program). Replaces the 14 ad-hoc cache implementations
> that keyed on `mix.lock` alone.

Facade: `../cache.ex` (`Prismatic.Dev.Cache`). CLI: `mix dev.cache`.

| Module | Responsibility |
|---|---|
| `layout.ex` | Root resolution (`PRISMATIC_CACHE_ROOT` or `~/.cache/prismatic/dev`), subdirs, `SCHEMA` marker, kind/key validation |
| `trust.ex` | Trust-level ordering `LOCAL_UNVERIFIED < LOCAL_VALIDATED < CI_VALIDATED < MAIN_BASELINE < RELEASE_VALIDATED` |
| `checksum.ex` | Deterministic tree checksum: sorted relative paths, per-file SHA-256, size, mode bits; symlinks recorded as `link:<target>`, never followed |
| `manifest.ex` | Artifact manifest struct + JSON encode/decode + validation (no `..`, no absolute kind/key, strings ≤ 4 KiB, known schema/levels) |
| `lock.ex` | Key-scoped lock dirs (`File.mkdir` = atomic), `owner.json`, stale takeover only for dead pids on this host |
| `materialize.ex` | `:clone` (APFS `cp -c`), `:reflink` (Linux `cp --reflink=always`), `:copy` (`File.cp_r`) — detected by probing; never affects correctness |
| `store.ex` | `publish` (stage → checksum installed copy → manifest + fsync → atomic rename), `lookup`, `verify`, `restore` (path-traversal guarded), `delete` (GC only) |
| `result_cache.ex` | Validation-node results under `results/<node>/<fingerprint>.json`; only `:pass` records at sufficient trust satisfy a gate |
| `gc.ex` | `plan/1` (protect / referenced / locked never evicted; rank by trust, last use, size) and `run/2` (`dry_run: true` default) |
| `doctor.ex` | `quick`, `deep` (full verify), `repair` (dead-owner locks, dead-owner tmp dirs, quarantine of failed artifacts) |
| `format_cache.ex` | Removes `.mix/cached_dot_formatter` from a restored build: Mix reuses it on mtime alone with absolute paths into the producer checkout (#2072); `mix dev.cache restore` calls it |

## Invariants

- Artifacts are immutable. The only write inside an artifact dir after publish is
  the `access.json` last-use touch.
- `File.rename/2` of the staging dir is the single visibility point; readers see
  nothing or a complete artifact. A pre-existing destination yields
  `{:ok, :already_published}` — never an overwrite.
- A `SCHEMA` mismatch refuses reads and writes with `:schema_mismatch`; there is
  no silent reuse across layouts.
- Keys are opaque `^[a-f0-9]{64}$` strings supplied by the fingerprint layer.
  Nothing here calls the fingerprint module; `explain_miss/4` takes the component
  maps from the caller.
- No global lock. Age alone never justifies a lock takeover unless
  `force_stale_after_ms` is passed explicitly.

Parent: [`../README.md`](../README.md)
