defmodule Mix.Tasks.CiReferencedTasksTest do
  @moduledoc """
  Regression guard: every `mix <task>` invoked by a wired-in CI job, a GitHub
  workflow, or the `justfile` MUST resolve to a real, compiled Mix task.

  ## Why this exists

  The umbrella root `mix.exs` used to carry `elixirc_paths: ["lib"]` with the
  comment "Include umbrella-level lib/ for shared mix tasks". Mix **ignores**
  `:elixirc_paths` in an umbrella root (a project with `apps_path:` compiles no
  source of its own; `mix compile` recurses into `apps/*`). Consequently every
  `Mix.Tasks.*` module under the repo-root `lib/mix/tasks/` was never compiled
  and never dispatchable — `mix help supply_chain.sbom` reported
  "could not be found" — while `.gitlab-ci/supply-chain.yml` and
  `.gitlab-ci/security.yml` kept invoking those tasks at `allow_failure: false`.

  Mix exits 1 on `Mix.NoTaskError`, and the affected jobs captured that 1 into a
  `case` arm that treated it as a benign "low severity findings" result. The
  jobs therefore passed green on every MR and every default-branch pipeline
  without ever running a scanner. This test is the assertion that would have
  caught that, and is designed to keep catching the next instance.

  ## Design

  Task names are **enumerated out of** the CI YAML and the justfile rather than
  hardcoded, so the guard keeps working as those files change. Availability is
  determined from compiled `.beam` artifacts on disk under `_build/*/lib/*/ebin`
  (not from the current process' code path), so the check reflects what a `mix`
  invocation in a fresh shell would actually be able to dispatch.

  Only CI files that `.gitlab-ci.yml` actually `include:`s are scanned —
  orphaned YAML in `.gitlab-ci/` that nothing includes cannot cause a false
  green and so is not the subject of this guard.
  """

  use ExUnit.Case, async: true

  @repo_root Path.expand("../../../../..", __DIR__)

  # `mix <name>` where <name> is a literal task name (lowercase, dot-separated).
  # Shell-interpolated invocations (`mix $TASK`) cannot match and are ignored.
  @mix_invocation ~r/\bmix\s+([a-z][a-z0-9_]*(?:\.[a-z0-9_]+)*)/

  # Matches `- local: '.gitlab-ci/foo.yml'` in the root pipeline's include list.
  @ci_include ~r/^\s*-\s*local:\s*['"]([^'"]+)['"]/m

  # Known-broken references that predate this guard. Each is a REAL defect, not
  # an exemption: the referenced task exists nowhere in the repository, so the
  # invocation fails with Mix.NoTaskError at runtime. They are enumerated here
  # only so the guard can block NEW breakage while these are worked off.
  #
  # This is a ratchet: entries may only be removed, never added. The
  # "no stale entries" test below fails if an entry is fixed but left behind.
  #
  # None of these are fixed by this commit. Some have no implementation at
  # all; the rest (security.*, supply_chain.*, monitor.production_health,
  # nclb.*) have implementations stranded in the uncompiled repo-root
  # `lib/`, and relocating them into apps/prismatic is blocked until their
  # doctrine debt (SEAL INSECURE_RANDOM / CODE_INJECTION, ZERO bare rescue,
  # missing tests) is worked off — recorded as the #2075 follow-up.
  @known_gaps %{
    "deps.check" => "no such Mix task exists (justfile; likely meant deps.unlock --check-unused)",
    "monitor.production_health" =>
      "implementation stranded in the uncompiled repo-root lib/mix/tasks/ (never dispatchable); " <>
        "relocation blocked by doctrine debt (SEAL INSECURE_RANDOM x16) — see #2075 follow-up",
    "security.audit" =>
      "implementation stranded in the uncompiled repo-root lib/mix/tasks/ — see #2075 follow-up",
    "security.scan" =>
      "implementation stranded in the uncompiled repo-root lib/mix/tasks/ — see #2075 follow-up",
    "supply_chain.audit" =>
      "implementation stranded in the uncompiled repo-root lib/mix/tasks/ — see #2075 follow-up",
    "supply_chain.monitor" =>
      "implementation stranded in the uncompiled repo-root lib/mix/tasks/ (SEAL CODE_INJECTION) — see #2075 follow-up",
    "supply_chain.sbom" =>
      "implementation stranded in the uncompiled repo-root lib/mix/tasks/ (SEAL CODE_INJECTION, ZERO bare rescue) — see #2075 follow-up",
    "livebook.install" => "no implementation anywhere in the repo (justfile)",
    "livebook.new" => "no implementation anywhere in the repo (justfile)",
    "nclb.discover" => "no implementation anywhere in the repo (justfile)",
    "nclb.pipeline" => "no implementation anywhere in the repo (justfile)",
    "nclb.stats" => "no implementation anywhere in the repo (justfile)",
    "nclb.update" => "no implementation anywhere in the repo (justfile)",
    "nclb.validate" =>
      "implementation stranded in repo-root lib/mix/tasks/nclb.validate.ex; " <>
        "its Prismatic.NCLB.{ClaimRegistry,EvidenceCollector,ValidationPipeline} " <>
        "support modules are stranded in repo-root lib/ too, so relocating the " <>
        "task alone would not make it work",
    "quality.gates.check" => "no implementation anywhere (.gitlab-ci/evolution.yml)",
    "supply_chain.update" =>
      "implementation stranded in repo-root lib/mix/tasks/supply_chain.update.ex. " <>
        "Deliberately NOT relocated: it carries Python-style early returns " <>
        "(`return(context)` at :368, bare `return` at :478) that are hard compile " <>
        "errors in Elixir, plus an `is_charlist/1` guard at :595. Repairing them " <>
        "means restructuring two functions into if/else, which is a behavioural " <>
        "change needing review. justfile-only (justfile:3331), not CI-blocking.",
    "version.auto" => "no implementation anywhere (.gitlab-ci/version-management.yml)",
    "version.bump" => "no implementation anywhere (.gitlab-ci/version-management.yml)",
    "version.commit" => "no implementation anywhere (.gitlab-ci/version-management.yml)",
    "version.current" => "no implementation anywhere (.gitlab-ci/version-management.yml)"
  }

  describe "mix tasks referenced by CI and the justfile" do
    test "every referenced task resolves to a compiled Mix task" do
      available = available_task_names()

      # Sanity: the discovery mechanism itself must be working. Without this, a
      # broken _build scan would make the real assertion vacuously pass.
      assert MapSet.member?(available, "compile"),
             "beam discovery is broken - `mix compile` was not found among " <>
               "#{MapSet.size(available)} discovered tasks. Build the project first."

      referenced = referenced_tasks()

      assert referenced != [],
             "extraction is broken - found no `mix <task>` invocations in " <>
               "the CI YAML or justfile"

      missing =
        referenced
        |> Enum.reject(fn {task, _source} ->
          MapSet.member?(available, task) or Map.has_key?(@known_gaps, task)
        end)
        |> Enum.group_by(fn {task, _source} -> task end, fn {_task, source} -> source end)

      assert missing == %{}, format_failure(missing)
    end

    test "the known-gap ratchet has no stale entries" do
      available = available_task_names()

      fixed = Enum.filter(Map.keys(@known_gaps), &MapSet.member?(available, &1))

      assert fixed == [],
             """
             #{length(fixed)} entr(y|ies) in @known_gaps now resolve to a real task:

             #{Enum.map_join(Enum.sort(fixed), "\n", &"  #{&1}")}

             Remove them from @known_gaps so the ratchet stays tight.
             """
    end

    test "the known-gap ratchet has no unreferenced entries" do
      referenced = MapSet.new(referenced_tasks(), fn {task, _source} -> task end)

      orphaned = Enum.reject(Map.keys(@known_gaps), &MapSet.member?(referenced, &1))

      assert orphaned == [],
             """
             #{length(orphaned)} entr(y|ies) in @known_gaps are no longer referenced
             by any CI job or justfile recipe:

             #{Enum.map_join(Enum.sort(orphaned), "\n", &"  #{&1}")}

             The call site was removed - drop the entry from @known_gaps too.
             """
    end
  end

  # -- referenced ------------------------------------------------------------

  defp referenced_tasks do
    source_files()
    |> Enum.flat_map(&extract_invocations/1)
    |> Enum.uniq()
  end

  defp source_files do
    root_ci = Path.join(@repo_root, ".gitlab-ci.yml")

    included_ci =
      case File.read(root_ci) do
        {:ok, body} ->
          @ci_include
          |> Regex.scan(body)
          |> Enum.map(fn [_full, rel] -> Path.join(@repo_root, rel) end)

        {:error, _} ->
          []
      end

    workflows = Path.wildcard(Path.join(@repo_root, ".github/workflows/*.{yml,yaml}"))

    ([root_ci, Path.join(@repo_root, "justfile")] ++ included_ci ++ workflows)
    |> Enum.filter(&File.regular?/1)
    |> Enum.uniq()
  end

  defp extract_invocations(path) do
    path
    |> File.read!()
    |> String.split("\n")
    |> Enum.with_index(1)
    |> Enum.flat_map(fn {line, lineno} ->
      @mix_invocation
      |> Regex.scan(scannable_segment(line))
      |> Enum.map(fn [_full, task] ->
        {task, "#{Path.relative_to(path, @repo_root)}:#{lineno}"}
      end)
    end)
  end

  # Strips the parts of a line that cannot be a real invocation:
  #
  #   * everything from a `#` comment marker onward (YAML and justfile alike),
  #   * everything from the first `echo`/`printf` onward - help text such as
  #     `echo "  mix registry - List all tasks"` documents a command, it does
  #     not run one. A real invocation guarded by `|| echo ...` keeps its
  #     leading portion and is still detected.
  defp scannable_segment(line) do
    line
    |> String.split("#", parts: 2)
    |> hd()
    |> String.split(~r/\b(echo|printf)\b/, parts: 2)
    |> hd()
  end

  # -- available -------------------------------------------------------------

  # Every task with a compiled module on disk, across all build environments
  # (an `only: :dev` dep has no ebin under `<build root>/test`), plus
  # Mix's own built-ins, plus alias-defined pseudo-tasks from the umbrella root
  # and this app.
  defp available_task_names do
    build_path = Mix.Project.build_path()

    # Two layouts are handled: the per-env `<build root>/<env>/lib/*/ebin`
    # (the default `_build`, and every worktree since #2077 exports
    # MIX_BUILD_ROOT), and a flat `<MIX_BUILD_PATH>/lib/*/ebin` when a caller
    # still sets MIX_BUILD_PATH, which overrides build_path/0 wholesale. In
    # the per-env layout a task from an `only: :dev` dep is found only once a
    # dev build exists beside the test one, exactly as in the main checkout.
    # Every task CI references today resolves from the test build alone
    # (dialyxir is `only: [:dev, :test]`); format_failure/1 names the case.
    # Mix's own built-ins (compile, deps.get, ...) and archive-installed
    # tasks (hex.audit, hex.outdated) live outside the build directory.
    # An installed archive nests as `<archives>/hex-x.y.z/hex-x.y.z/ebin`.
    ebin_dirs =
      Path.wildcard(Path.join(build_path, "lib/*/ebin")) ++
        Path.wildcard(Path.join(Path.dirname(build_path), "*/lib/*/ebin")) ++
        Path.wildcard(Path.join(Mix.path_for(:archives), "*/ebin")) ++
        Path.wildcard(Path.join(Mix.path_for(:archives), "*/*/ebin")) ++
        [to_string(:code.lib_dir(:mix)) <> "/ebin"]

    beam_tasks =
      ebin_dirs
      |> Enum.flat_map(&Path.wildcard(Path.join(&1, "Elixir.Mix.Tasks.*.beam")))
      |> Enum.map(&beam_to_task_name/1)

    MapSet.new(beam_tasks ++ alias_names())
  end

  defp beam_to_task_name(beam_path) do
    beam_path
    |> Path.basename(".beam")
    |> String.replace_prefix("Elixir.Mix.Tasks.", "")
    |> String.split(".")
    |> Enum.map_join(".", &Macro.underscore/1)
  end

  # Aliases are read textually from every `mix.exs` in the umbrella (root and
  # apps) so the check does not depend on which project module happens to be
  # loaded in this app's test process. `ecto.setup` / `ecto.reset`, for
  # instance, are aliases declared per app, not tasks.
  # Only the body of the `aliases/0` function is scanned - matching keyword keys
  # across the whole file would sweep in unrelated config keys (`deps:`,
  # `docs:`, `dialyzer:`) and could mask a genuinely missing task of that name.
  @aliases_fun ~r/def(?:p)?\s+aliases\b.*?\n  end\b/s
  @alias_key ~r/^\s*"?([a-z][a-zA-Z0-9_.]*)"?:\s*(?:\[|&|\{|"|fn\b)/m

  defp alias_names do
    ([Path.join(@repo_root, "mix.exs")] ++
       Path.wildcard(Path.join(@repo_root, "apps/*/mix.exs")))
    |> Enum.flat_map(fn path ->
      case File.read(path) do
        {:ok, body} ->
          @aliases_fun
          |> Regex.scan(body)
          |> Enum.flat_map(fn [fun_body] ->
            @alias_key
            |> Regex.scan(fun_body)
            |> Enum.map(fn [_full, name | _] -> name end)
          end)

        {:error, _} ->
          []
      end
    end)
  end

  # -- reporting -------------------------------------------------------------

  defp format_failure(missing) do
    details =
      missing
      |> Enum.sort()
      |> Enum.map_join("\n", fn {task, sources} ->
        "  mix #{task}\n" <>
          Enum.map_join(Enum.sort(Enum.uniq(sources)), "\n", &"      referenced at #{&1}")
      end)

    """
    #{map_size(missing)} mix task(s) are invoked by CI or the justfile but do not exist.

    #{details}

    A task that does not exist makes `mix` exit 1 with Mix.NoTaskError. CI jobs
    that capture that exit code into a `case` can silently classify it as a
    benign result and pass green without ever doing their work.

    Fix by making the task real, not by removing this assertion. If the task
    module lives under the repo-root `lib/mix/tasks/`, it is NOT compiled: the
    umbrella root ignores `:elixirc_paths`. Move it into an app, e.g.
    `apps/prismatic/lib/mix/tasks/`.

    A task from an `only: :dev` dependency has beams only under
    `<build root>/dev` (#2077 gave dev and test separate trees). In a checkout
    that has only a test build, run `mix compile` once with MIX_ENV=dev before
    concluding that such a task is missing.
    """
  end
end
