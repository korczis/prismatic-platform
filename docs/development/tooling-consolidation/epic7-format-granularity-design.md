# EPIC 7 — `format_check` bottleneck: verified facts, design, rejected alternatives

Read-only design note. No `mix` was run; no repository file was modified. Citations are against
`/Users/korczis/dev/prismatic-worktrees/claude-epic7-turnaround-20260820-172247` unless marked
otherwise — the root repo (`/Users/korczis/dev/prismatic-platform`, branch `main`) has no
`apps/prismatic_dev/` at all right now; the validation substrate exists only in this worktree.

---

## (a) Verified facts

**A1. Quokka coverage — confirmed, not just cited.** `find apps -maxdepth 2 -name
".formatter.exs" | wc -l` → 48. `grep -l Quokka apps/*/.formatter.exs` → exactly one file,
`apps/prismatic_web/.formatter.exs`. Root `.formatter.exs`: `plugins: [Quokka,
Phoenix.LiveView.HTMLFormatter, TailwindFormatter, JsonFormatter]`. The one app that does
declare Quokka isn't even a faithful copy — it adds `line_length: 120` and drops
`TailwindFormatter`/`JsonFormatter`. Sample read directly:

| App | Plugins | import_deps |
|---|---|---|
| `prismatic` | `[Phoenix.LiveView.HTMLFormatter]` (no Quokka) | `[:ecto, :ecto_sql]` |
| `prismatic_web` | `[Quokka, Phoenix.LiveView.HTMLFormatter]`, `line_length: 120` | `[:phoenix]` |
| `prismatic_api`, `prismatic_academy` | none | `prismatic_api`: `[:phoenix]` |
| `prismatic_dd`, `prismatic_core`, `prismatic_dev`, `prismatic_ir_pvm*`, `prismatic_hawkeye_web` | *(no `.formatter.exs` file at all)* | — |

**A2. Elixir's formatter has no config-inheritance mechanism — confirmed from source**, not
assumed. Read `Mix.Tasks.Format` moduledoc for Elixir 1.19.0-otp-28 (the version pinned in this
repo's `.tool-versions`) at
`~/.asdf/installs/elixir/1.19.0-otp-28/lib/mix/lib/mix/tasks/format.ex`. Exactly two cross-file
mechanisms exist, neither of which is inheritance:
- `:subdirectories` — moduledoc states verbatim: *"Configuration between `.formatter.exs` are
  not shared nor inherited."*
- `:import_deps` — imports only a dependency's exported `:locals_without_parens` list, nothing
  about `:plugins`/`:line_length`/`:tailwind`/`:markdown`.

No relative-path "extend" directive exists. This directly answers the task's Option-1 question:
Elixir's formatter cannot make 47 app configs "inherit" the root's Quokka setup. The only way to
make behavior identical everywhere is to copy the full option set into all 47 files (48 sources
of truth to keep in lockstep by hand) or delete the app-level files and the root's
`subdirectories: ["apps/*"]` entry.

**A3. Some apps genuinely diverge.** `prismatic` (Phoenix-generated hub app) runs no Quokka
today and adds Ecto-specific `import_deps`. Quokka rewrites pipe chains, `if`/`unless` forms,
and alias ordering — flipping it on for 47 previously-Quokka-free apps is a large, reviewable
formatting diff, not a safe no-op. Harmonizing configs is a legitimate but separate
platform-consistency project; it should not be bundled into a speed fix.

**A4. `format_check` node — confirmed exactly.** `profiles.ex:57-70`:

```elixir
%Node{id: :format_check, profile: :fast,
  command: {:mix, ["format", "--check-formatted"]}, class: :blocking,
  fingerprint_inputs: [:tree, :toolchain], ...}
```

`Node`'s `{:mix, args}` variant is documented (`node.ex:48`) as "`mix` at the repository root";
`PortRunner.run/6` (the executor's subprocess layer) takes an explicit `cwd` per call with no
evidence of a per-node override to a subdirectory. Zero file args ⇒ falls back to root
`.formatter.exs`'s `inputs:` — the whole tree via `subdirectories: ["apps/*"]`. This is the
11+-minute cost. `fingerprint_inputs: [:tree, :toolchain]` means any file changing anywhere
invalidates a future whole-run cache for this node — hit rate ≈ 0 on an active repo, exactly the
risk the task named.

**A5. `Scope` already computes the needed file list.** `scope.ex`'s `Scope.resolve/2` (`:staged`
mode) runs `git diff --cached --name-only --diff-filter=ACMR -z` and returns `changed_files`,
already consumed by `:doctrines_changed`, `:promo_links`, `:dd_cases_validate` via
`applicability: {:changed_paths, regex}` / `fingerprint_inputs: [:changed_files]`. Nothing new
needs building to get the file list.

**A6. `mix format` already parallelizes internally; no tuning flag exists.**
`Mix.Tasks.Format.run/1` (`format.ex:236-269`) pipes matched files through
`Task.async_stream(&format_file/1, ordered: false, timeout: :infinity)` — default concurrency =
`System.schedulers_online()`. `@switches` (`format.ex:196-205`) lists `check_equivalent,
check_formatted, no_exit, dot_formatter, dry_run, stdin_filename, force, migrate` — no
concurrency flag. "Add more parallelism" is not an available lever; it's already parallel, and on
a loaded host more concurrent format workers compete with the rest of the load anyway. Separately,
`mix format` has a build-manifest mtime cache (`maybe_cache_timestamps/3`, `format.ex:272-298`,
bypassed by `--force`) keyed on file mtime under `Mix.Project.manifest_path()` — real, but
invisible across fresh checkouts / independent worktree `_build`s, so not a substrate-level lever.

**A7. `epic7-gate-granularity.md` reached the same conclusion — cross-checked.** §3.1 and §5.5#6
state `mix format --check-formatted <files>` is safe **only** at repo-root cwd, because that's
the only way root's `subdirectories:` dispatch engages per file. This matches A2/A4 directly:
nothing resolves a subdirectory's `.formatter.exs` unless the command's cwd actually is that
directory. Running from an app subdirectory would use only that app's own config — for 47 of 48
apps, no Quokka at all — silently diverging from the whole-tree verdict for the same file.

**A8. E58/E59 — unimplemented, matches task framing.**
`2026-08-20-epic7-turnaround-implementation-plan.md`: E58.0 (audit) is `[x]` done =
`epic7-gate-granularity.md`; E58.1 (encode `scope_class` in the graph) is `[ ]`. E59.1 ("Pass
affected files where the tool supports it; global where invariants demand; explain.") is `[ ]`.
This design is the concrete content for E59.1 as applied to `format_check`.

**A9. Future cache semantics already sketched for this exact node; cache modules don't exist
yet.** `epic7-fastpath-design.md`, "HIT definition" section, states verbatim that
`format_check`/`compile_affected` "read the working tree, not the index" and require a `git
status --porcelain` empty guard, else the HIT is refused as "unstaged changes present." A
repo-wide search (`find … -name node_fingerprint.ex -o -name reuse.ex` across every worktree
under `prismatic-worktrees/` and `.claude/worktrees/`) found **no such files anywhere** — they
are prospective (E62/E63), not landed. This design specifies correct future cache *inputs*, not a
call into an existing API.

---

## (b) Recommended fix

**Scope `format_check` to the changed-file set at FAST/STANDARD; keep whole-tree at MERGE/FULL.
Do not touch the 47 `.formatter.exs` files.** This is Option 2 plus the narrowing half of Option
1 (file-list invocation from repo root), explicitly without Option 1's config-harmonization half
— A7 shows file-list invocation from root already resolves each file's correct per-app config
today, with zero config changes needed.

**Before:** `command: {:mix, ["format", "--check-formatted"]}`, `fingerprint_inputs: [:tree,
:toolchain]` — whole tree, every FAST/STANDARD run.

**After:** split into two nodes, mirroring the `compile_affected`/`compile_forced` and
`credo_advisory`/`credo_strict` supersession pattern already used in this same file:

```elixir
%Node{id: :format_check, profile: :fast,
  # args resolved from Scope at plan time — see sketch (c.2)
  command: {:mix, ["format", "--check-formatted"]},  # + changed-file args appended
  class: :blocking,
  fingerprint_inputs: [:changed_files, :toolchain],
  scope_class: :changed_file_scoped,   # new field, per epic7-gate-granularity.md §5.1
  applicability: {:changed_paths, ~r/\.(ex|exs|heex)$|(^|\/)(mix\.exs|\.formatter\.exs)$/},
  absorbed_from: [..., "narrowed — E59.1"]},
%Node{id: :format_check_full, profile: :full, supersedes: [:format_check],
  command: {:mix, ["format", "--check-formatted"]},   # unchanged, zero args
  class: :blocking, fingerprint_inputs: [:tree, :toolchain],
  scope_class: :repository_global}
```

1. **FAST/STANDARD**: run `mix format --check-formatted <files>` at repo-root cwd, `<files>` =
   `Scope.changed_files` filtered to `.ex`/`.exs`/`.heex` plus any `mix.exs`/JSON entries the
   root config's `inputs:` cover. Root cwd is mandatory (A7/A2) — never invoke from a
   subdirectory, never add a per-node `cwd` override that isn't repo root.
2. **MERGE/FULL**: keep today's zero-args whole-tree invocation unchanged, unchanged
   `fingerprint_inputs`. This stays the correctness backstop — a file nobody's diff scope
   touched must still be caught before merge. The scoped node is a pre-filter that shifts *when*
   a file is checked, never *whether* it's checked before `main`.
3. **`fingerprint_inputs: [:changed_files, :toolchain]`** — but per A9, because the command reads
   the *working tree*, the fingerprint's content component must be each changed file's actual
   on-disk bytes (or refuse a HIT when a changed-set file has unstaged modifications), not the
   staged blob SHA alone. This corrects a naive "just hash `:changed_files`" reading.
4. **Escalation guard (correctness-critical)**: if the changed set includes any
   `.formatter.exs` (root or app-level) or root `mix.exs`, the formatting *rules themselves* may
   have changed — a narrow file list is unsafe. Fall through to the whole-tree command for that
   run (still inside FAST, just skip narrowing once). Encoded directly in the `applicability`
   regex above plus an executor-side check.

**What does not change:** root `.formatter.exs`; all 48 app-level `.formatter.exs`; the `Scope`
module (reused as-is); MERGE/FULL behavior (only relabeled `format_check_full` to fit the
existing `supersedes` pattern).

---

## (c) Implementation sketch

1. **Add `Node.scope_class`** (`:changed_file_scoped | :affected_app_scoped |
   :repository_global | :git_event_specific | :release_only`, default `:repository_global`) —
   already proposed independently in `epic7-gate-granularity.md` §5.1; shared E58.1
   infrastructure, `format_check` is one consumer.
2. **Resolve scoped args without widening `Node.command`'s type.** Prefer adding a node-level
   metadata key (e.g. `args_from_scope: {:changed_files, extensions: ~w(.ex .exs .heex)}`) that
   the executor consults immediately before calling `PortRunner.run/6`, appending resolved paths
   to the static `{:mix, args}` template. Keeps `{:mix, args}` a pure static contract for every
   other node; check at implementation time whether `Graph`/`Executor` already has a cleaner seam
   for scope-dependent commands (it already threads `Scope` through for `applicability:
   :affected_apps`) before adding new plumbing.
3. **Empty-changed-set handling**: filtered `changed_files == []` (e.g. a docs-only commit) must
   not fall through to a zero-arg (= whole-tree) invocation. Treat as trivially passed/skipped,
   the same way `:promo_links`/`:dd_cases_validate` already no-op when their `{:changed_paths,
   regex}` doesn't match (`profiles.ex:139-188` pattern) — reuse that mechanism via the
   `applicability` regex, not a new special case.
4. **`.formatter.exs`/`mix.exs`-changed escalation**: implement as described in (b).4 — detect
   via the same `applicability`/`Scope.changed_files` check, dispatch to `format_check_full`'s
   command for that single run only.
5. **Tests**: (i) 2-file fixture → command args include both paths, cwd = repo root; (ii) empty
   filtered scope → node skipped, no `mix format` call attempted; (iii) changed set contains
   `apps/prismatic_web/.formatter.exs` → escalates to whole-tree command; (iv)
   `format_check_full` unchanged (zero args, whole tree); (v) regression test pinning A2/A7: no
   code path may construct a `cwd` other than repo root for `:format_check`'s command.
6. **Docs**: add a **D4** entry to `profiles.ex`'s `@moduledoc` "Deliberate, documented semantic
   changes" list (already has D1–D3) describing this narrowing, the escalation guard, and a
   pointer to this doc and `epic7-gate-granularity.md`.

---

## (d) Rejected alternatives

**Option 1 as originally framed (make 47 `.formatter.exs` files "inherit" root's Quokka
config).** Not rejected for being unsafe in principle — rejected because Elixir's formatter has
no inheritance mechanism to do it with (A2). The only implementations are (i) copy the full
option set into 47 files by hand/generator, creating 48 sources of truth to keep in lockstep
forever, or (ii) delete the app-level configs and the `subdirectories:` entry. Either is a real,
reviewable behavior change (Quokka reformatting `prismatic` and 45 others, A3) that buys nothing
the recommended fix doesn't already get — A7 shows file-list invocation from root already
resolves each file against its real config today without harmonizing anything. A separate,
deliberately-reviewed platform-consistency migration if the platform wants uniform style; not a
prerequisite for this speed fix.

**Whole-run cache keyed on `:tree` alone (naive Option 2 reading).** Exactly the risk the task
named — `[:tree, :toolchain]` means any file changing anywhere invalidates the cache, so hit rate
≈ 0 on an active repo. Rejected as the *primary* fix; superseded by narrowing the invocation
itself. Complementary, not exclusive: once `fingerprint_inputs` is
`[:changed_files, :toolchain]` (working-tree bytes of changed files, A9), a future per-file cache
(`sha256(file bytes) + formatter-config identity → clean`) becomes viable across
commits/branches/worktrees — a natural E62/E63 follow-on, not required for the primary win and
not specified further here.

**Native `mix format` parallelism flag.** Doesn't exist (A6, exhaustively enumerated
`@switches`). `mix format` already runs `Task.async_stream` at
`System.schedulers_online()` concurrency; on a loaded host, adding more concurrent format workers
competes with the load that caused the slowdown in the first place. Nothing to configure —
narrowing the input set is the available lever, and composes with whatever scheduling Mix
already does.

**Per-app-scoped invocation (cwd = app subdirectory for that app's changed files).** The naive
"per-app scoped" reading of Option 1. Rejected outright per A7/A2: a subdirectory invocation uses
only that app's own `.formatter.exs`, meaning no Quokka for 47 of 48 apps — a silent divergence
from the whole-tree verdict for the identical file. This is exactly why the fix narrows the
**argument list**, never the **cwd**.

**Build a second/custom formatter or diff-based formatting checker.** Excluded by the task's own
constraint and unnecessary: `mix format --check-formatted <files>` already is "check exactly
these files," correctly, with the existing plugin/`.formatter.exs` resolution. A custom tool
would have to reimplement A2's resolution logic to stay correct — a slower, unmaintained
re-implementation of `Mix.Tasks.Format`.

**Scoping Credo alongside `format_check` in this same change.** Left untouched. Per
`epic7-gate-granularity.md`'s own table, Credo's `Consistency.*` checks
(`ExceptionNames`/`LineEndings`/`ParameterPatternMatching`/`SpaceAroundOperators`/
`SpaceInParentheses`/`TabsOrSpaces`) infer majority style **across the analyzed file set** — a
narrow run has no majority to compare against and can produce a *different verdict*, not just a
faster one. That's a materially different (unsound-under-narrowing) problem from
`format_check`'s (provably sound under narrowing, A2/A7). Bundling them would conflate a safe
change with an unsafe one; Credo's fast path is separate E59.1 work, not addressed here.
