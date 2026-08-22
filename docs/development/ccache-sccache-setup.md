# C/C++ Compiler Caching (ccache + sccache)

**Scope**: machine-wide setup (`~/.zshrc`), verified against this repository's `exla` dependency.
**Status**: active on this machine since 2026-08-22.

## What this is

Every `cc`/`c++`/`clang`/`clang++`/`gcc`/`g++` invocation on this machine is transparently
routed through [ccache](https://ccache.dev/). A second compile of unchanged C/C++ source —
whether triggered by `make`, `cmake --build`, `mix compile exla`, or a plain manual
`clang++ -c foo.cc` — is served from the local object cache instead of recompiling, without
any project needing to change `CC`/`CXX` or opt in.

This mirrors how `exla` (this repo's XLA/NIF dependency, see `deps/exla`) already caches its
own compiled objects under `deps/exla/cache/<version>/objs/`, generalized to a system-wide
compiler-level cache instead of a project-specific one.

## How it works

1. **PATH masquerade** (`~/.zshrc`, right after the Homebrew `path=(...)` block): Homebrew's
   `ccache` formula ships a directory of symlinks —
   `$HOMEBREW_PREFIX/opt/ccache/libexec/{cc,c++,clang,clang++,gcc,g++,...}` — each pointing at
   the `ccache` binary. That directory is prepended to `PATH` ahead of `/usr/bin` and
   `$HOMEBREW_PREFIX/bin`, so any tool that looks up a compiler by name gets ccache first.
   ccache inspects `argv[0]`, figures out which real compiler was meant, and either serves a
   cache hit or shells out to it.
2. **CMake belt-and-suspenders**: some CMake projects resolve the compiler by an absolute path
   (from a toolchain file, `find_program`, or a cached `CMAKE_CXX_COMPILER`) rather than a bare
   name on `PATH`, which would skip the masquerade. `CMAKE_C_COMPILER_LAUNCHER`,
   `CMAKE_CXX_COMPILER_LAUNCHER`, and `CMAKE_CUDA_COMPILER_LAUNCHER` are exported as `ccache` so
   CMake wraps the compile step explicitly regardless of how the compiler itself was found.
3. **sccache** (already installed via Homebrew) is wired as `RUSTC_WRAPPER` for Rust builds. It
   is not on the C/C++ path — ccache is more mature for that toolchain on macOS/Clang — but it
   is available and configured for any project that shells out to it directly.

## Configuration

Set in `~/.zshrc`:

```sh
export CCACHE_DIR="$HOME/.cache/ccache"
export CCACHE_MAXSIZE="20G"
export CCACHE_COMPRESS=1
export CCACHE_SLOPPINESS="pch_defines,time_macros,include_file_mtime,include_file_ctime"
export CMAKE_C_COMPILER_LAUNCHER="ccache"
export CMAKE_CXX_COMPILER_LAUNCHER="ccache"
export CMAKE_CUDA_COMPILER_LAUNCHER="ccache"
export RUSTC_WRAPPER="sccache"
```

Also persisted directly in ccache's own config file at `~/.config/ccache/ccache.conf`
(`max_size = 20G`, `compression = true`), so the size/compression settings still apply for
processes that invoke `ccache`/the masquerade without inheriting the shell environment (GUI
IDEs launched from Finder/Dock, for example).

macOS/APFS already does copy-on-write file cloning (`clonefile(2)`) for local filesystem
copies; ccache uses this automatically when copying cached objects into place, so cache hits
avoid a real byte-for-byte copy on this filesystem.

## Verifying it's active

```sh
which cc c++ clang clang++
# → $HOMEBREW_PREFIX/opt/ccache/libexec/{cc,c++,clang,clang++}

ccache -s   # hit/miss stats
ccache -p   # effective config (cache_dir, max_size, ...)
```

If `which cc` still points at `/usr/bin/cc`, the masquerade directory isn't on `PATH` yet in
that shell — open a new terminal (or `source ~/.zshrc`) so the updated `path=(...)` block runs.

## Benchmark

`benchmarks/infrastructure/ccache_compile_benchmark.exs` measures the real speedup against this
repo's own `deps/exla/c_src/exla/exla.cc` (the EXLA NIF entry point) using Benchee — not a
synthetic toy file. Run with:

```sh
mix run --no-start benchmarks/infrastructure/ccache_compile_benchmark.exs
```

(`--no-start` skips booting the full umbrella application; the benchmark never touches it — it
only shells out to the compiler.) It's also wired into
`benchmarks/run_all_benchmarks.exs --category infrastructure`.

Measured on this machine (Apple M4 Pro, AppleClang 17, 2026-08-22):

| Scenario                                  | Time       | vs. no cache |
|--------------------------------------------|-----------:|-------------:|
| No cache (direct `clang++`)                | 10.75 s    | baseline     |
| ccache cold (cache cleared before the run)  | 11.62 s    | ~1.08x slower (wrapper overhead on a guaranteed miss) |
| ccache warm (steady-state hit)              | 0.033 s    | **~330x faster** |

The "cold" scenario is intentionally close to "no cache" — both do a real compile, so this is
the honest baseline. The number that matters day to day is "warm": every unchanged rebuild of
the same object, whether from `mix compile exla`, a CMake target, or a plain `make`, gets that
~330x speedup for free once the PATH masquerade is active.

### A pitfall the benchmark itself hit

Baseline scripts that need to bypass caching must reference the real compiler binary directly
(e.g. `/usr/bin/clang++` on macOS), not resolve it by name. Once the PATH masquerade is active,
`System.find_executable("clang++")` (or `which clang++`, or any bare `clang++` invocation)
returns the ccache wrapper, not the underlying compiler — a naive "uncached" baseline would
silently be cached too. This is by design (that's the whole point of the masquerade) but it
means any tooling that specifically needs the *real* compiler — benchmarks, ABI probes,
`configure`-style compiler detection — should resolve it by absolute path rather than by name
if it must bypass the cache.

## Non-goals

- No changes were made to `exla`'s own object cache (`deps/exla/cache/`) — that mechanism is
  unrelated and continues to work as-is (it caches compiled `.o`/`.so` build outputs across
  `mix deps.get`/version bumps, not compiler invocations).
- Nothing in this repository's `Makefile`s, `CMakeLists.txt`, or `mix.exs` files was changed.
  The caching is entirely a machine-level PATH/env concern; no project needs `CC`/`CXX`
  overrides to benefit from it.
