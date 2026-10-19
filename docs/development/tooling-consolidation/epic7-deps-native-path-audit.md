# EPIC 7 — Dependency / Native / Path-Sensitivity Audit of `_build`

Date: 2026-08-20 · Read-only · Repo: `/Users/korczis/dev/prismatic-platform` (Elixir 1.19.0-otp-28, OTP 28, aarch64-apple-darwin)

Inputs inspected:

| Label | Path | Layout | Size | Regular files | Symlinks |
|---|---|---|---|---|---|
| BUILD_A | `/Users/korczis/dev/prismatic-platform/tmp/worktrees/claude-epic7-turnaround-20260820-172247/_build` | `MIX_BUILD_PATH` style: `lib/`, `phoenix-colocated/` directly (no `dev/`) | 527M | 13 815 | 76 |
| BUILD_B | `/Users/korczis/dev/prismatic-worktrees/claude-epic7-turnaround-20260820-172247/_build` | default: `dev/lib/`, `dev/.mix/` | 527M | 13 744 | 76 |
| ROOT | `/Users/korczis/dev/prismatic-platform/_build` | `dev/ test/ prod/ + esbuild/tailwind binaries` | 1.4G (`dev/lib` 531M) | — | — |

Both builds: 294 `lib/*/ebin` dirs (98 umbrella apps + 196 deps), 294 `.app` files, ~12 730 `.beam`. `WT` below = `/Users/korczis/dev/prismatic-worktrees/claude-epic7-turnaround-20260820-172247`.

---

## PART 1 — Dependency classification (§8/§9)

Source: `mix.lock` (217 entries, evaluated with `Code.eval_file`) + `deps/` (218 dirs; `deps/earmark` is present on disk but absent from `mix.lock` — stale leftover of the earmark→mdex migration). Full table: `epic7-deps-classification.tsv` (columns: name, version, class, env_sensitive, build_tool, evidence, deps_path, build_time_env_vars, native_artifact_in_BUILD_A). Script: `classify.exs` (in scratchpad).

Evidence rules applied: lock build-tool list (`[:mix]`, `[:rebar3]`, `[:make, :mix]`), presence of `c_src/`, `Makefile`, `rebar.config`, `native/`+`Cargo.toml`, `checksum*.exs`, `elixir_make`/`rustler`/`rustler_precompiled` in the lock entry, and `System.get_env` in `mix.exs`/`config/*.exs`. Makefile-only deps (`cowboy cowlib ranch mimerl ssl_verify_fun`) were re-classed as rebar3: their Makefile is erlang.mk (`PROJECT = cowboy`), no `c_src`. `mix_audit`/`cc_precompiler` Makefiles are dev tooling, re-classed pure-BEAM.

| Class | Count | Members |
|---|---|---|
| pure-BEAM | 181 | everything not listed below |
| rebar3 (Erlang-only) | 22 | aws_signature certifi cowboy cowboy_telemetry cowlib fuse hackney idna meck metrics mimerl mochiweb parse_trans poolboy proper ranch sleeplocks ssl_verify_fun telemetry telemetry_poller unicode_util_compat yamerl |
| NIF-C (compiled locally) | 5 | argon2_elixir (c_src/argon2_nif.c, elixir_make) · bcrypt_elixir (c_src/bcrypt_nif.c) · exla (c_src/exla, elixir_make; links against xla archive) · file_system (c_src/mac, `[:mix]`, CFLAGS/LDFLAGS) · fs (c_src/mac, rebar3) |
| precompiled-download (default path) | 9 | rustler_precompiled · explorer · kuzu_nif · mdex_native · tokenizers (Rustler + `checksum-Elixir.*.exs`) · duckdbex · lazy_html · vix (cc_precompiler + `checksum.exs`) · xla (downloads `xla_extension` archive unless `XLA_BUILD=1`, `deps/xla/mix.exs:69`) |
| Rustler (source build) | 0 | all 4 Rustler deps carry `native/`+`Cargo.toml` but ship via rustler_precompiled; source build only if `*_BUILD=1` |
| environment-sensitive at build | 10 | exla (`EXLA_FORCE_REBUILD`, `XLA_CACHE_DIR`) · xla (`XLA_BUILD`, `XLA_CACHE_DIR`, `XLA_TARGET`) · explorer (`EXPLORER_BUILD`) · mdex_native (`MDEX_NATIVE_BUILD`) · vix (`VIX_COMPILATION_MODE`) · file_system (`CFLAGS`,`LDFLAGS`) · jsx (`JSX_FORCE_MAPS` — changes generated code) · plug (`PLUG_CRYPTO_2_0` — dep selection) · tokenizers, kuzu_nif (rustler_precompiled force-build switch) |

The raw scan flagged 21 `System.get_env` readers; 11 are maintainer-only path overrides (`AXON_EXLA_PATH`, `ECTO_PATH`, `FINCH_PATH`, `LIVE_VIEW_PATH`, `LOCKFILE`, `PLT_DIR`, `WALLABY_DRIVER`…) and do not affect a normal build — kept in the TSV evidence column, not counted above.

### Native artifacts present in BUILD_A

```
$ find BUILD_A \( -name '*.so' -o -name '*.dylib' -o -name '*.a' \) -exec ls -laL {} +
   77 040  lib/argon2_elixir/priv/argon2_nif.so            (+ argon2_nif.so.dSYM, 84K)   NIF-C
   53 552  lib/bcrypt_elixir/priv/bcrypt_nif.so            (+ bcrypt_nif.so.dSYM, 40K)   NIF-C
33 727 696 lib/duckdbex/priv/duckdb_nif.so                                               precompiled
  577 928  lib/exla/priv/libexla.so  -> SYMLINK ../../../../../../../../prismatic-worktrees/<WT>/deps/exla/cache/libexla.so
           lib/exla/priv/xla_extension/lib -> SYMLINK ...<WT>/deps/exla/cache/xla_extension/lib  (665 MB lives in deps/, NOT in _build)
73 473 392 lib/explorer/priv/native/libexplorer-v0.11.1-nif-2.15-aarch64-apple-darwin.so  precompiled
15 391 600 lib/kuzu_nif/priv/native/libkuzu_ex-v0.10.1-nif-2.17-aarch64-apple-darwin.so  precompiled
 3 647 184 lib/mdex_native/priv/native/libmdex_native_nif-v0.2.8-nif-2.15-aarch64-apple-darwin.so
 5 871 112 lib/tokenizers/priv/native/libex_tokenizers-v0.5.1-nif-2.15-aarch64-apple-darwin.so
17 765 288 lib/vix/priv/precompiled_libvips/lib/libvips-cpp.8.18.3.dylib                  precompiled
  139 176  lib/vix/priv/vix.so                                                            precompiled
```
12 native files (BUILD_B: same 12). No `.a`. Total in-tree native ≈ 150 MB; exla's real payload (665 MB, `deps/exla/cache`) is outside `_build` and is the bulk of every `deps/` copy (`du -sk deps/exla` = 681 876K of 779 148K).

---

## PART 2 — Path sensitivity of `_build` (§12)

### 2a. Absolute paths embedded in compiled output

```
$ grep -rla --binary-files=text -F "$WT" BUILD_B            → 12 744 of 13 744 files
$ grep -rla --binary-files=text -F "$WT" BUILD_A            → 12 784 of 13 815 files
$ grep -rla ... -F /Users/korczis/dev/prismatic-platform BUILD_B → 7 files
$ grep -rla ... -F /Users/korczis/dev/prismatic-platform BUILD_A → 270 files  (= BUILD_A's own location; see below)
```

By file type (BUILD_B, WT string): `.beam` 12 727 · `.mix/compile.erlang` 10 · `.mix/cached_dot_formatter` 1 · native `.so`/dSYM 4 (argon2, bcrypt) · `priv` files 2 (dSYM `Relocations/*.yml`). `.app` files: 0 hits. `compile.lock`: 0 bytes, no content. `compile.elixir`: 0 raw hits — **false negative**: file starts with bytes `83 50` = `term_to_binary(..., [:compressed])` (`elixir.ex:957`), so grep cannot see the path that decoding reveals (2d).

BUILD_A's 270 "root-path" hits are the *build-output path* (BUILD_A lives under the root repo): 256 Erlang-compiled `.beam` from rebar3 deps (mochiweb 34, hackney 31, cowboy 29, yamerl 28, proper 26, cowlib 25, ranch 14, fuse 13, telemetry 7 …) embed `{i, "<BUILD>/lib/cowboy/include"}` in `compile_info.options`, plus 10 `compile.erlang` manifests and 2 dSYM. The 7 BUILD_B root-path beams are source literals: `apps/prismatic/lib/prismatic/mycelium/pattern_propagator.ex:1048`, `apps/prismatic_lean/lib/prismatic_lean/runner.ex:44`, `apps/prismatic_api/lib/mix/tasks/api.deploy.ex:429`, `Mix.Tasks.Docs.{FixLinks,Archive,Index,Validate}` — hard-coded `/Users/korczis/dev/prismatic-platform` in source (defect, out of scope here).

### 2b. `:beam_lib.chunks` on sample beams (BUILD_B) — `beam_inspect.exs`

| beam | `compile_info.source` | `options` | `debug_info.file` / `relative_file` | raw WT hits |
|---|---|---|---|---|
| `prismatic_web/Elixir.PrismaticWeb.Endpoint` | `<WT>/apps/prismatic_web/lib/prismatic_web/endpoint.ex` (abs) | `[:no_spawn_compiler_process, :from_core, :no_core_prepare, :no_auto_import]` (no paths) | abs / `lib/prismatic_web/endpoint.ex` | 4 |
| `prismatic_web/Elixir.PrismaticWeb.ChangelogLive` (`@external_resource`) | abs | no paths | abs; `external_resource` attr = `<WT>/apps/prismatic_web/lib/prismatic_web/live/../../../../../../CHANGELOG.md` | 3 |
| `jason/Elixir.Jason` | `<WT>/deps/jason/lib/jason.ex` | no paths | abs / `lib/jason.ex` | 1 |
| `cowboy/cowboy` (Erlang) | `<WT>/deps/cowboy/src/cowboy.erl` | `{i, "<WT>/_build/dev/lib/cowboy/src"}`, `{i, ".../include"}`, `{i, ".../cowboy"}` — **build path embedded** | no elixir debug_info | 5 |
| `prismatic/Elixir.Prismatic.Mycelium.PatternPropagator` | abs | no paths | abs | 2 |

Elixir beams embed the absolute source path in `compile_info.source` and in `debug_info` (`file:`), and keep a `relative_file`. Erlang beams additionally embed the absolute *build* include dirs. Mix never reads these for staleness; they matter only for stack traces, `Code.fetch_docs`, ExDoc source links, Dialyzer PLT source refs, and `__ENV__.file` values.

Side finding: `ChangelogLive`'s `@external_resource` walks six `..` from `lib/prismatic_web/live/` and resolves to `/Users/korczis/dev/prismatic-worktrees/CHANGELOG.md`; the manifest records `{0, 0}` stat (file does not exist). One `..` too many — the attribute never tracks the real `CHANGELOG.md`.

### 2c. Symlinks

```
$ find BUILD_A -type l | wc -l  → 76   (all relative: 76 rel / 0 abs; BUILD_B identical: 76 rel / 0 abs)
BUILD_B: ../../../../apps/<app>/priv            (28 umbrella app priv)
         ../../../../deps/<dep>/{priv,src,include}  (48 dep priv/src/include, incl. exla cache links)
BUILD_A: ../../../../../../../prismatic-worktrees/claude-epic7-turnaround-20260820-172247/apps/<app>/priv   (7 levels up, crosses into the OTHER tree)
         phoenix-colocated/prismatic_web/node_modules -> ...<WT>/apps/prismatic_web/assets/node_modules
```
Targets are relative, but relative to the *build dir's* location, not to the source tree. With the default layout (`<WT>/_build/dev`) the link encodes "4 levels up = project root", so moving `_build` together with its worktree keeps links valid; restoring it into a different worktree path is also fine *only if* the build dir sits in the same relative position (`<new WT>/_build/dev`). With `MIX_BUILD_PATH` outside the tree (BUILD_A) the links hard-code the build↔source geometry (`../../../../../../../prismatic-worktrees/<id>/…`); relocating either side breaks all 76 (28 app `priv` dirs including `prismatic_web/priv/static`, and all `src`/`include` dirs rebar3 deps need to recompile). Mix recreates `priv` links on `mix compile` (`Mix.Project.build_structure`), so they are self-healing when the compiler runs — but broken links between restore and the first compile mean a restored build cannot serve `priv` assets until then.

### 2d. Mix manifests (`_build/dev/lib/*/.mix/`)

```
$ ls _build/dev/lib/*/.mix/ | sort | uniq -c
294 compile.elixir_scm   274 compile.elixir   98 compile.lock (0 bytes)   10 compile.erlang
root: _build/dev/.mix/{cached_dot_formatter, compile.lock}
```

`compile.elixir` (prismatic_web, 383 706 B, decoded with `:erlang.binary_to_term`), manifest vsn 28, 10-tuple:

```
[0] 28                      [1] modules map (1757)      [2] sources map (1373)  keys RELATIVE: "lib/prismatic_web/live/changelog_live.ex"
[3] local_exports (60)      [4] parents []
[5] cache_key = {[], ["lib"], "/Users/korczis/dev/prismatic-worktrees/claude-epic7-turnaround-20260820-172247/apps/prismatic_web", false}
[6] deps_config (4 keys)    [7] project_mtime 1787246571   [8] config_mtime 1787247552   [9] protocols_and_impls
source record: {:source, size=6352, mtime=1787246571, digest=<<36,103,67,...>>, compile_refs, export_refs, runtime_refs, compile_env,
                external=[{"/Users/korczis/dev/prismatic-worktrees/CHANGELOG.md", {0,0}, nil}], modules, ...}
absolute source keys: 0 of 1373      cwd in cache_key of ALL 274 manifests: 98 × <WT>/apps/*, 176 × <WT>/deps/*
```

How Mix decides staleness (`lib/mix/tasks/compile.elixir.ex:130`, `lib/mix/compilers/elixir.ex:39-125,415-446,474-481`):

1. `cache_key = {base_opts, srcs, File.cwd!(), "--no-optional-deps" in args}` is recomputed each run; `old_cache_key != new_cache_key -> {force: true, ...}` (`elixir.ex:103`). **A relocated build therefore force-recompiles every Elixir app and every Elixir dep, even with identical sources, because `File.cwd!()` differs.** This is the dominant invalidation; nothing else needs to be checked once it fires.
2. If the cwd matches: per source, recompile when `size != last_size`, or `last_mtime > mtime and (beam missing or digest_changed?)`. Sources are keyed relative to the app dir, carry size+mtime+SHA digest — a fresh `git checkout` (newer mtimes, same bytes) is **not** stale. Mtimes of the restored `.beam` files are irrelevant (only the manifest's recorded mtimes vs. source mtimes matter).
3. `external` resources are keyed by **absolute** path with `{mtime,size}` and digest (`stale_external?`): after relocation the recorded path points at the old worktree; if it no longer exists the stat is `{0,0}` and the entry is stale whenever `digest != nil` → those modules recompile.
4. `project_mtime`/`config_mtime` (mix.exs, config/*.exs, mix.lock) newer than recorded → `Mix.Project` callers / dep-config traversal recompile. A `git checkout` bumps these mtimes → at least a partial recompile on first run after restore even with the cwd fixed (`elixir.ex:86-94`).
5. `compile.elixir_scm` = `{1, {"1.19.0", ~c"28"}, Mix.SCM.Path}` — Elixir version + manifest vsn guard; no paths.
6. `compile.erlang` (10 deps that ship `.erl`/`.xrl`/`.yrl` inside Mix projects: plug, mint, jose, floki, expo, earmark_parser, eflame, erlex, recon, ssl_verify_fun) = `{1, [{"<BUILD>/lib/plug/ebin/plug_multipart.beam", []}]}` — **absolute build-output paths**; entries not matching the new location are treated as removed/missing and the sources recompile (`erlang.ex:107-131`, source-vs-target mtime via `Mix.Utils.stale?`).
7. `.mix/cached_dot_formatter` (20 KB) caches absolute `apps/*` paths for `mix format`; wrong after relocation. **Correction (#2072):** it is *not* regenerated on the next format run. Mix 1.19 reuses it whenever it is not older than the formatter files it lists (`lib/mix/tasks/format.ex:495-499`) and never compares the cwd, while it stores the subdirectories as absolute paths (`format.ex:541-545`). A restored or shared cache therefore makes `mix format --check-formatted` check the producer checkout's files and skip this one's (reproduced 2026-10-19 with two checkouts sharing `MIX_BUILD_PATH`: a false block on the sibling's unformatted file, then a false pass on our own). It must be purged on materialize: `mix dev.cache restore` and `scripts/dev/format-cache-guard.sh` delete it. The guard runs before every format check: the pre-commit hook, `just format-check|check|precommit`, the `mix check.fast|check.common|check.strict` aliases, the `format_check` node of `mix dev.validate`, the local GitLab quality script, the merge-train jobs, and the merge-result gate (before quality-full and on cleanup, with `--purge-only`, because that worktree shares the pushing worktree's build directory).
8. rebar3 deps (22) have no Mix manifest: `Mix.Dep.Loader` deems them ok when `ebin/<app>.app` exists with a matching `vsn` (`loader.ex:403-426`) — **location-independent**, provided their `src`/`include` symlinks resolve.

### 2e. `consolidated/` protocol dirs

```
$ find BUILD_A BUILD_B ROOT/_build/dev -type d -name 'consolidated*'
BUILD_A/lib/prismatic_dev/consolidated   140K, 8 beams (Collectable Enumerable IEx.Info Inspect Jason.Encoder JSON.Encoder List.Chars String.Chars)
```
No umbrella-level `_build/dev/consolidated` anywhere: root `mix.exs:33` sets `consolidate_protocols: Mix.env() == :prod`. In dev/test there is nothing to relocate; the `prismatic_dev` dir in BUILD_A is an app-local consolidation absent from BUILD_B (the two builds are not byte-identical in set: 13 815 vs 13 744 files, 12 779 vs 12 727 beams).

### Classification table

| Component | Class | Evidence |
|---|---|---|
| `.beam` `compile_info.source`, `debug_info.file` (12 727 files) | path-sensitive-but-harmless | Mix never reads it for staleness; affects stack-trace paths, ExDoc, Dialyzer only (2b) |
| Erlang `.beam` `{i, <BUILD>/…}` options (256) | path-sensitive-but-harmless | same; rebar3 deps judged by `.app` vsn (2d §8) |
| `.app` files (294) | safe | 0 grep hits |
| `.mix/compile.elixir` cache_key cwd (274 manifests) | **path-sensitive-invalidating** | `old_cache_key != new_cache_key -> force` (`elixir.ex:103`, `compile.elixir.ex:130`); decoded tuple [5] holds `<WT>/apps/<app>` |
| `.mix/compile.elixir` source keys + digests | safe | relative keys, 0 absolute of 1373; digest-based |
| `.mix/compile.elixir` `external` entries | path-sensitive-invalidating (per module) | absolute path + `{mtime,size}`; `stale_external?` |
| `.mix/compile.elixir` project/config mtimes | path-independent but checkout-sensitive | `project_mtime > old_project_mtime` → `Mix.Project` stale; `config_mtime` → dep traversal |
| `.mix/compile.erlang` (10) | **must-rewrite-on-materialize** (or accept recompile of those 10 deps' .erl) | stores `<BUILD>/lib/<dep>/ebin/*.beam` absolute |
| `.mix/compile.elixir_scm`, `compile.lock` | safe | version tuple only / 0 bytes |
| `.mix/cached_dot_formatter` | **must-purge-on-materialize** (corrected, #2072) | reused on mtime alone, cwd never compared (`format.ex:495-499`); absolute subdirectory paths (`format.ex:541-545`) send `mix format` into the producer checkout |
| `priv`/`src`/`include` symlinks (76) | **must-rewrite-on-materialize** when build dir geometry differs (always for `MIX_BUILD_PATH` layouts) | relative to build dir, 4 or 7 `..` + tree name (2c) |
| `exla` `priv/libexla.so`, `priv/xla_extension/lib` | must-rewrite + out-of-tree payload | symlinks into `deps/exla/cache` (665 MB); a `_build` restore without a matching `deps/exla/cache` gives dangling links |
| NIF-C `.so` (argon2, bcrypt, file_system, fs) | path-sensitive-but-harmless | embed WT path only in dSYM/debug strings; loadable anywhere on same arch/OTP |
| precompiled `.so`/`.dylib` (duckdbex, explorer, kuzu_nif, mdex_native, tokenizers, vix) | safe | NIF version + arch in filename; no tree paths |
| `phoenix-colocated/prismatic_web/node_modules` | must-rewrite | symlink to `<WT>/apps/prismatic_web/assets/node_modules` |
| `consolidated/` | safe (dev/test) | not produced (`consolidate_protocols: Mix.env() == :prod`) |

**Conclusion.** `_build` is **not relocatable as-is**. For a restore into worktree path P' to be a no-op for `mix compile`, the materializer must: (1) rewrite element [5] (`cache_key`) of all 274 `compile.elixir` manifests to `P'/apps/<app>` or `P'/deps/<dep>` and re-encode with `term_to_binary(.., [:compressed])` — or the whole tree is force-recompiled; (2) rewrite absolute `external` entries inside each source record (or accept per-module recompiles); (3) rewrite the 10 `compile.erlang` manifests' absolute beam paths; (4) recreate the 76 symlinks for the new build↔source geometry (trivial if the build is restored at `P'/_build/dev`; mandatory for `MIX_BUILD_PATH` layouts); (5) ensure `deps/exla/cache` (665 MB) exists beside it or exla's priv links dangle; (6) preserve the `mix.exs`/`config/*.exs`/`mix.lock` mtimes recorded in [7]/[8] or expect `Mix.Project`-dependent recompiles after checkout. Beam-internal absolute paths can be left alone. Alternative that avoids all rewriting: key the cache on the *absolute worktree path* and only restore into the identical path (what BUILD_A/BUILD_B effectively are), or build at a fixed canonical path (e.g. a stable symlink/bind location) so `File.cwd!()` is constant across sessions.

---

## PART 3 — Dependency sharing today

```
$ grep -rn 'MIX_DEPS_PATH\|deps_path' justfile scripts .githooks .gitlab-ci.yml .gitlab mix.exs config/*.exs
scripts/ci/local-gitlab-ci.sh:61: export MIX_DEPS_PATH="${MIX_DEPS_PATH:-.local-ci/cache/deps}"   # local CI replica only
scripts/utils/mix_helpers.exs:522:  deps_path: "../../deps",                                       # umbrella child default
$ grep -rln MIX_BUILD_PATH justfile scripts .githooks .gitlab-ci.yml .gitlab
scripts/worktree-env.sh  scripts/ci/local-gitlab-ci.sh  scripts/test/wt/test_integration.sh  scripts/wt/operations.sh
scripts/worktree-env.sh:15: MIX_BUILD_PATH — tmp/worktrees/<id>/_build ;  :20: MIX_HOME/HEX_HOME shared "jinak deps re-download"
```
`MIX_DEPS_PATH` is never set by the worktree OS, justfile, hooks or GitLab CI; only the local-CI replica sets it. Every worktree that has compiled has its own full `deps/`:

```
/Users/korczis/dev/prismatic-worktrees/*: 27 worktrees; 8 have deps/, 7 have _build/
 778 492K deps (216 entries) claude-adr-canonicalization-20260819-115706     1 085 668K _build
 778 228K deps               claude-credo-canonicalization-20260819-131538     539 196K _build
 778 228K deps               claude-epic1-tool-availability-20260819-195142    539 336K _build
 778 244K deps               claude-epic1-validation-composition-20260819-191227  813 416K _build
 778 244K deps               claude-epic7-turnaround-20260820-172247           539 180K _build
 778 228K deps               claude-mcp-test-check-recursion-20260820-155938   (no _build)
 778 492K deps               claude-merge-result-gc-scope-20260819-105523    1 085 876K _build
 778 528K deps               osint-sanctions-20260815-150727                 1 087 984K _build
root: deps 779 148K, _build 1.4G; tmp/worktrees (MIX_BUILD_PATH targets, 12 dirs) 2 031 468K
```
Totals: 9 × ~779 MB `deps/` ≈ 7.0 GB, of which 9 × 682 MB ≈ 6.1 GB is `deps/exla` (`cache/xla_extension` + `libexla.so`); the remaining 215 deps are ≈ 97 MB per copy (≈ 0.9 GB total). `_build` copies: 7 worktree builds 5.7 GB + root 1.4 GB + `tmp/worktrees` 2.0 GB ≈ 9.1 GB. `MIX_HOME`/`HEX_HOME` are shared (hex package cache), so `deps/` duplication is unpack + exla cache, not download. Sharing `deps/` via `MIX_DEPS_PATH` is cheap for the 215 ordinary deps but exla's cache is the only thing worth deduplicating by size; `XLA_CACHE_DIR` already defaults to `~/Library/Caches/xla` (106 MB present), yet exla copies the extracted archive into `deps/exla/cache` per worktree (`deps/exla/mix.exs:226-229`).
