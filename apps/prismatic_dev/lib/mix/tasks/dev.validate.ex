# TACH:EXEMPT — Mix.Task CLI shim; logic lives in Prismatic.Dev.Validation (fully tested).
defmodule Mix.Tasks.Dev.Validate do
  @shortdoc "Run the canonical validation graph (fast|standard|merge|full)"

  @moduledoc """
  The one canonical validation CLI.

      mix dev.validate fast                 # immediate developer feedback
      mix dev.validate standard             # affected apps + ratchets + tests
      mix dev.validate merge                # + merge-result validation
      mix dev.validate full                 # complete repository gates

  Options:

      --plan             print the plan without executing anything
      --explain          include scope WHY lines and per-node skip reasons
      --base SHA         resolve changed files against SHA...HEAD
      --staged           resolve changed files from the index (default)
      --format json      machine-readable output on stdout
      --context NAME     execution-context label for evidence
                         (developer|precommit|prepush|local-ci|gitlab-ci)
      --ci               shorthand for --context gitlab-ci
      --skip-tests       skip test nodes (mirrors legacy SKIP_TESTS=1)
      --fail-fast        stop at the first blocking failure
      --only a,b         run only the listed node ids (plus prerequisites)
      --with a,b         add named higher-profile nodes to this profile
                         (e.g. `standard --with credo_strict` = legacy
                         `wt test strict`, strictly stronger)
      --no-evidence      do not write the evidence file

  Exit status: 0 when no blocking node failed, 1 otherwise, 2 on usage error.

  PRECOMMIT and PREPUSH are execution contexts binding to profiles — not
  separate implementations: hooks call `mix dev.validate standard --context
  precommit` (policy layers such as bypass protection stay in the hooks).
  """

  use Mix.Task

  alias Prismatic.Dev.Validation

  @impl Mix.Task
  def run(argv) do
    {opts, positional, invalid} =
      OptionParser.parse(argv,
        strict: [
          plan: :boolean,
          explain: :boolean,
          base: :string,
          staged: :boolean,
          format: :string,
          context: :string,
          ci: :boolean,
          skip_tests: :boolean,
          fail_fast: :boolean,
          only: :string,
          with: :string,
          evidence: :boolean
        ]
      )

    with :ok <- reject_invalid(invalid),
         {:ok, profile} <- parse_positional(positional) do
      dispatch(profile, opts)
    else
      {:error, message} ->
        Mix.shell().error(message)
        exit({:shutdown, 2})
    end
  end

  # ── internals ──────────────────────────────────────────────────────────────

  defp reject_invalid([]), do: :ok

  defp reject_invalid(invalid) do
    {:error, "invalid options: #{inspect(invalid)} — see `mix help dev.validate`"}
  end

  defp parse_positional([]), do: {:ok, :fast}
  defp parse_positional([profile]), do: Validation.parse_profile(profile)

  defp parse_positional(other) do
    {:error, "expected exactly one profile argument, got: #{inspect(other)}"}
  end

  defp dispatch(profile, opts) do
    repo_root = repo_root!()

    common = [
      repo_root: repo_root,
      mode: mode(opts),
      skip_tests: Keyword.get(opts, :skip_tests, false),
      only: parse_node_list(opts, :only),
      with: parse_node_list(opts, :with) || [],
      context: context(opts),
      fail_fast: Keyword.get(opts, :fail_fast, false),
      write_evidence: Keyword.get(opts, :evidence, true)
    ]

    if Keyword.get(opts, :plan, false) do
      print_plan(profile, common, opts)
    else
      execute(profile, common, opts)
    end
  end

  defp execute(profile, common, opts) do
    case Validation.run(profile, common) do
      {:ok, evidence} ->
        emit(evidence, opts)

        if evidence.exit_status != 0 do
          exit({:shutdown, 1})
        end

      {:error, message} ->
        Mix.shell().error(message)
        exit({:shutdown, 2})
    end
  end

  defp print_plan(profile, common, opts) do
    case Validation.plan(profile, common) do
      {:ok, entries, scope} ->
        if Keyword.get(opts, :format) == "json" do
          plan_json(profile, entries, scope) |> IO.puts()
        else
          plan_text(profile, entries, scope, Keyword.get(opts, :explain, false))
        end

      {:error, message} ->
        Mix.shell().error(message)
        exit({:shutdown, 2})
    end
  end

  defp plan_json(profile, entries, scope) do
    JSON.encode!(%{
      schema: "prismatic.dev.validation-plan/1",
      profile: profile,
      scope: %{
        mode: inspect(scope.mode),
        changed_files: scope.changed_files,
        owning_apps: scope.owning_apps,
        affected_apps: scope.affected_apps,
        root_invalidated: scope.root_invalidated?,
        why: scope.why
      },
      plan:
        Enum.map(entries, fn {node, disposition, reason} ->
          %{
            id: node.id,
            disposition: disposition,
            reason: reason,
            class: node.class,
            profile: node.profile,
            command: inspect(node.command)
          }
        end)
    })
  end

  defp plan_text(profile, entries, scope, explain?) do
    Mix.shell().info("Plan for profile #{profile} (#{length(entries)} nodes):")

    if explain? do
      Enum.each(scope.why, &Mix.shell().info("  scope: #{&1}"))
    end

    Enum.each(entries, fn {node, disposition, reason} ->
      marker = if disposition == :selected, do: "RUN ", else: "skip"
      suffix = if explain? or disposition == :selected, do: " — #{reason}", else: ""
      Mix.shell().info("  [#{marker}] #{node.id} (#{node.class})#{suffix}")
    end)
  end

  defp emit(evidence, opts) do
    if Keyword.get(opts, :format) == "json" do
      evidence |> Prismatic.Dev.Validation.Evidence.encode() |> IO.puts()
    else
      totals = evidence.totals

      Mix.shell().info(
        "\n#{evidence.profile}: #{totals.passed} passed, #{totals.failed} failed, #{totals.advisory_failed} advisory, #{totals.timeout} timeout, #{totals.skipped} skipped (#{evidence.wall_ms} ms)"
      )

      case Map.fetch(evidence, :evidence_path) do
        {:ok, path} -> Mix.shell().info("evidence: #{path}")
        :error -> :ok
      end
    end
  end

  defp mode(opts) do
    case Keyword.fetch(opts, :base) do
      {:ok, sha} -> {:base, sha}
      :error -> :staged
    end
  end

  defp context(opts) do
    cond do
      Keyword.get(opts, :ci, false) -> "gitlab-ci"
      true -> Keyword.get(opts, :context, "developer")
    end
  end

  defp parse_node_list(opts, key) do
    case Keyword.fetch(opts, key) do
      {:ok, raw} ->
        raw
        |> String.split(",", trim: true)
        |> Enum.map(&String.trim/1)
        |> Enum.flat_map(fn name ->
          # Node ids are a closed set — resolve against the registry instead of
          # creating atoms from user input (ZERO doctrine).
          case Enum.find(
                 Prismatic.Dev.Validation.Profiles.nodes(),
                 &(Atom.to_string(&1.id) == name)
               ) do
            nil -> []
            node -> [node.id]
          end
        end)

      :error ->
        nil
    end
  end

  defp repo_root! do
    case System.cmd("git", ["rev-parse", "--show-toplevel"],
           env: Prismatic.Dev.Validation.GitEnv.scrubbed(),
           stderr_to_stdout: true
         ) do
      {out, 0} ->
        String.trim(out)

      {out, _code} ->
        Mix.shell().error("not inside a git repository: #{out}")
        exit({:shutdown, 2})
    end
  end
end
