# Top-30 Functions by Accumulated Time (eprof) — `/api/v1/health` (10 dispatches, dev)

**Source**: `/tmp/eprof_request.txt` (captured by `tools/profile_request.exs`, MIX_ENV=dev, 2026-05-08)
**Total tracked time**: 133,564 µs across 2,082,671 calls over 10 cold dispatches
**Per-request average**: ~13.4 ms profiler-tracked (eprof tracks only Phoenix/Plug-reachable code; OS sleep/IO and pre-eprof work excluded — actual cold wall-clock 215 ms / warm 0.7 ms after fix)

This is a text-based "flamegraph" fallback (Option C from the brief) — same data the SVGs visualize spatially, but ranked by accumulated time so terminal/markdown viewers can read it without a browser.

## Visual Histogram

Each block is roughly proportional to % time. Watch for the `filename:`/`filelib:`/`file:` prefix concentration in the top 7 rows — that IS the Phoenix code-reloader file-system walk that the `PrismaticWeb.Plugs.DevReloaders` runtime wrapper sidesteps on warm requests.

| Rank | %    | Time (µs) | Calls   | Bar (1 char ≈ 1%) | Function |
|-----:|-----:|----------:|--------:|:------------------|:---------|
|    1 | 21.08 | 28,160 | 413,670 | `█████████████████████`  | `file:file_name_1/2` |
|    2 | 10.58 | 14,125 | 426,600 | `███████████`            | `filename:join1/4` |
|    3 |  6.93 |  9,252 | 149,880 | `███████`                | `filename:do_flatten/2` |
|    4 |  6.82 |  9,111 | 136,710 | `███████`                | `filelib:do_star/2` |
|    5 |  3.87 |  5,174 | 155,610 | `████`                   | `filelib:match_part/2` |
|    6 |  3.44 |  4,595 | 146,940 | `███`                    | `filename:rootname/4` |
|    7 |  2.70 |  3,601 |   3,172 | `███`                    | `gen:do_call/4` |
|    8 |  1.81 |  2,411 |  43,260 | `██`                     | `filename:'-basenameb/2-lc$^0/1-0-'/1` |
|    9 |  1.64 |  2,184 |   3,400 | `██`                     | `unicode:characters_to_binary/2` |
|   10 |  1.26 |  1,688 |   3,232 | `█`                      | `erlang:demonitor/2` |
|   11 |  1.25 |  1,667 |  46,350 | `█`                      | `'Elixir.Integer':count_digits_nosign/3` |
|   12 |  1.12 |  1,496 |     246 | `█`                      | `erts_internal:port_control/3` |
|   13 |  1.10 |  1,473 |  15,190 | `█`                      | `'Elixir.Enum':'-map/2-lists^map/1-1-'/2` |
|   14 |  0.91 |  1,222 |  40,170 | `▉`                      | `lists:last/2` |
|   15 |  0.89 |  1,194 |   3,260 | `▉`                      | `binary:split/3` |
|   16 |  0.80 |  1,063 |  16,310 | `▊`                      | `os:type/0` |
|   17 |  0.73 |    972 |   8,540 | `▊`                      | `lists:reverse/2` |
|   18 |  0.69 |    920 |      30 | `▋`                      | `erts_internal:open_port/2` |
|   19 |  0.62 |    829 |   5,190 | `▋`                      | `lists:split_1/5` |
|   20 |  0.61 |    809 |  17,090 | `▋`                      | `erlang:system_info/1` |
|   21 |  0.59 |    785 |      30 | `▋`                      | `erts_internal:port_command/3` |
|   22 |  0.58 |    778 |   2,310 | `▌`                      | `lists:rmerge3_1/6` |
|   23 |  0.50 |    664 |     310 | `▌`                      | `erlang:send/2` |
|   24 |  0.49 |    658 |   6,180 | `▌`                      | `filename:rootname/1` |
|   25 |  0.49 |    653 |   3,210 | `▌`                      | `filelib:do_double_star/6` |
|   26 |  0.47 |    634 |   1,950 | `▍`                      | `lists:rmerge3_2/6` |
|   27 |  0.46 |    617 |   3,590 | `▍`                      | `binary:match/2` |
|   28 |  0.45 |    606 |   8,740 | `▍`                      | `lists:reverse/1` |
|   29 |  0.45 |    605 |   3,150 | `▍`                      | `file:call/2` |
|   30 |  0.42 |    565 |   3,090 | `▍`                      | `'Elixir.Ecto.Migrator':extract_migration_info/1` |

## Hot-Path Concentration

Aggregated by category (using prefixes from the table above):

| Category                                  | Cumulative % | What it is                                          |
|:------------------------------------------|-------------:|:----------------------------------------------------|
| `filename:*` + `filelib:*` + `file:*`     | **53.91%**   | File-system walk inside `Phoenix.CodeReloader.reload!` (compile-cache traversal). This is the bottleneck the `PrismaticWeb.Plugs.DevReloaders` wrapper bypasses on warm requests. |
| `'Elixir.Ecto.Migrator':*`                |  ~0.42% + nested | Pending-migration check via `Phoenix.Ecto.CheckRepoStatus` — small per-call cost but called on every request when DEV reloader is active. |
| `gen:do_call/4` + `erts_internal:*`       |  ~5.10%      | GenServer round-trips (DBConnection, code_server, port commands) — unavoidable framework overhead. |
| `'Elixir.Enum'` + `'Elixir.Integer'` + `lists:*` + `binary:*` + `unicode:*` | ~10% | Generic data-shape work spread across all plugs. |

## Cross-References

- **SVG flamegraphs (visual)**: `api_v1_health_cold.svg`, `api_v1_health_warm.svg`, `reload_only.svg` (this directory)
- **Raw eprof output**: `/tmp/eprof_request.txt` (1366 lines, full table)
- **Profiler script**: [`tools/profile_request.exs`](../../../tools/profile_request.exs)
- **Analysis & fix design**: [`request_hotpath_analysis.md`](../request_hotpath_analysis.md)

---

*Generated 2026-05-08 from existing eprof capture. No new dependencies introduced.*
