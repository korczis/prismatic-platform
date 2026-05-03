defmodule Mix.Tasks.Promo.Validate do
  @shortdoc "Run all promo content/site validation gates with per-stage timing."

  @moduledoc """
  Single deterministic local entry point for promo content + site validation.

  Runs the same gates that CI runs (in the same order), but as one command
  with per-stage wall-clock timing reported on stdout. Designed for local
  pre-flight before pushing changes that touch `sites/promo/**` or
  `apps/prismatic_web/priv/content/**`.

  ## Stages

  In order, fail-fast by default:

    1. **link-normalize**     — `mix promo.fix_links --check`
    2. **anchor-check**       — `mix promo.check_anchors --check --quiet`
    3. **broken-refs**        — `scripts/validate-promo-broken-refs.sh check`
       (NLLB host-absolute ref ratchet; baseline at
       `.aiad/baselines/promo-broken-refs.count`)
    4. **broken-image-assets**— `scripts/validate-promo-broken-images.sh check`
       (NLLB image-asset ratchet; baseline at
       `.aiad/baselines/promo-broken-images.count`)
    5. **zola-build**         — `cd sites/promo && zola check --skip-external-links`
       (skipped if `sites/promo/` is absent or `zola` is not on PATH)

  ## Usage

      mix promo.validate                # all stages, fail-fast
      mix promo.validate --no-fail-fast # run all stages, then summarize
      mix promo.validate --quiet        # suppress per-stage chatter

  Exit code is 0 when every stage passes; otherwise 1.

  ## Why this exists

  The pieces above already run individually in `mix check.precommit`,
  `mix check.ci`, and `.githooks/pre-push-validation`. Those entry points
  interleave promo gates with unrelated Elixir gates (format, compile,
  doctrines), making promo regressions hard to triage in isolation.
  `promo.validate` exists so you can:

    * iterate on promo content without paying for the umbrella compile
    * see per-stage timing to spot which gate is slow on a given branch
    * run the same gate set CI runs, in CI's order, locally
  """

  use Mix.Task

  @impl Mix.Task
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        switches: [fail_fast: :boolean, quiet: :boolean],
        aliases: [q: :quiet]
      )

    fail_fast? = Keyword.get(opts, :fail_fast, true)
    quiet? = Keyword.get(opts, :quiet, false)

    repo_root = repo_root!()

    stages = stages(repo_root)

    {results, total_ms} =
      stages
      |> Enum.reduce_while({[], 0}, fn stage, {acc, total_ms} ->
        if !quiet?, do: log("→ #{stage.name} ...")
        {ok?, elapsed_ms} = run_stage(stage, repo_root)
        if !quiet?, do: log("  [#{verdict(ok?)}] #{stage.name}  (#{elapsed_ms} ms)")

        new_acc = [%{stage: stage.name, ok?: ok?, ms: elapsed_ms} | acc]
        new_total = total_ms + elapsed_ms

        cond do
          ok? -> {:cont, {new_acc, new_total}}
          fail_fast? -> {:halt, {new_acc, new_total}}
          true -> {:cont, {new_acc, new_total}}
        end
      end)

    summary(Enum.reverse(results), total_ms)

    if Enum.all?(results, & &1.ok?) do
      :ok
    else
      Mix.raise("promo.validate: one or more stages failed")
    end
  end

  defp stages(repo_root) do
    base = [
      %{
        name: "link-normalize",
        kind: :mix,
        task: "promo.fix_links",
        args: ["--check"]
      },
      %{
        name: "anchor-check",
        kind: :mix,
        task: "promo.check_anchors",
        args: ["--check", "--quiet"]
      },
      %{
        name: "broken-refs",
        kind: :bash,
        cmd: Path.join(repo_root, "scripts/validate-promo-broken-refs.sh"),
        args: ["check"]
      },
      %{
        name: "broken-image-assets",
        kind: :bash,
        cmd: Path.join(repo_root, "scripts/validate-promo-broken-images.sh"),
        args: ["check"]
      }
    ]

    if zola_buildable?(repo_root) do
      base ++
        [
          %{
            name: "zola-build",
            kind: :zola,
            cwd: Path.join(repo_root, "sites/promo")
          }
        ]
    else
      base
    end
  end

  defp run_stage(%{kind: :mix, task: task, args: args}, _repo_root) do
    timed(fn ->
      try do
        Mix.Task.rerun(task, args)
        true
      rescue
        Mix.Error -> false
      end
    end)
  end

  defp run_stage(%{kind: :bash, cmd: cmd, args: args}, _repo_root) do
    timed(fn ->
      case System.cmd("bash", [cmd | args], stderr_to_stdout: true) do
        {_out, 0} -> true
        _ -> false
      end
    end)
  end

  defp run_stage(%{kind: :zola, cwd: cwd}, _repo_root) do
    timed(fn ->
      case System.cmd("zola", ["check", "--skip-external-links"], cd: cwd, stderr_to_stdout: true) do
        {_out, 0} -> true
        _ -> false
      end
    end)
  end

  defp timed(fun) do
    started = System.monotonic_time(:millisecond)
    ok? = fun.()
    elapsed_ms = System.monotonic_time(:millisecond) - started
    {ok?, elapsed_ms}
  end

  defp summary(results, total_ms) do
    log("\npromo.validate summary")
    log(String.duplicate("-", 60))

    Enum.each(results, fn %{stage: name, ok?: ok?, ms: ms} ->
      log("  #{String.pad_trailing(name, 24)} [#{verdict(ok?)}]  #{ms} ms")
    end)

    log(String.duplicate("-", 60))
    log("  total                    #{total_ms} ms")
  end

  defp verdict(true), do: "OK"
  defp verdict(false), do: "FAIL"

  defp log(msg), do: Mix.shell().info(msg)

  defp repo_root! do
    case System.cmd("git", ["rev-parse", "--show-toplevel"]) do
      {top, 0} -> String.trim(top)
      _ -> Mix.raise("promo.validate must run inside a git repo")
    end
  end

  defp zola_buildable?(repo_root) do
    File.dir?(Path.join(repo_root, "sites/promo")) and System.find_executable("zola") != nil
  end
end
