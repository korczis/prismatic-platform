# DOCS:NO_DOCTEST_OK - Mix shell output helpers; covered by test/mix/tasks/milestone/*_test.exs
defmodule Mix.Tasks.Milestone.Shared do
  @moduledoc """
  Helpers shared by the `mix milestone.*` tasks: environment bootstrap
  without booting the platform, spec loading with uniform errors, GitLab
  client resolution (overridable for tests via application config) and text
  rendering of validations, readiness and drift.
  """

  require Logger

  alias Prismatic.Milestones.{Doctrine, Finding, Graph, Validation}
  alias Prismatic.Milestones.GitLab.Projection

  @doc """
  Loads application config (including `config/runtime.exs`) and starts the
  libraries the tasks need, without starting the `:prismatic` application.
  """
  @spec bootstrap() :: :ok
  def bootstrap do
    Mix.Task.run("app.config", [])
    {:ok, _apps} = Application.ensure_all_started([:yaml_elixir, :jason, :req, :telemetry])
    # The adapter logs every request at debug/info; keep task output (and
    # `--format json`) clean without touching the global level, which tests
    # and other tasks in the same VM rely on.
    Logger.put_module_level(Prismatic.Issues.Adapters.GitLab, :warning)
    :ok
  end

  @doc "Raises on unknown or malformed switches — a typo must never change behaviour silently."
  @spec check_switches!([{String.t(), String.t() | nil}]) :: :ok
  def check_switches!([]), do: :ok

  def check_switches!(invalid) do
    Mix.raise("unknown or invalid option(s): " <> Enum.map_join(invalid, ", ", &elem(&1, 0)))
  end

  @doc "Output format from options; only `text` and `json` exist."
  @spec format!(keyword()) :: String.t()
  def format!(opts) do
    case Keyword.get(opts, :format, "text") do
      format when format in ["text", "json"] -> format
      other -> Mix.raise("unknown --format #{inspect(other)} (use text or json)")
    end
  end

  @doc "Loads a spec or raises a Mix error with a precise reason."
  @spec load!(String.t() | nil) :: {Prismatic.Milestones.Spec.t(), Path.t()}
  def load!(nil), do: Mix.raise("usage: mix milestone.<task> <key-or-path> [options]")

  def load!(key_or_path) do
    case Prismatic.Milestones.load(key_or_path) do
      {:ok, spec, path} ->
        {spec, path}

      {:error, {:not_found, path}} ->
        Mix.raise(
          "spec not found: #{path} (looked in #{Prismatic.Milestones.Spec.Loader.spec_dir()})"
        )

      {:error, {:unsupported_format, path}} ->
        Mix.raise("unsupported spec format: #{path} (use .yaml, .yml or .json)")

      {:error, {:decode_error, path, message}} ->
        Mix.raise("cannot decode #{path}: #{message}")

      {:error, {:invalid_spec, path, reason}} ->
        Mix.raise("invalid spec #{path}: #{inspect(reason)}")
    end
  end

  @doc """
  GitLab client options for the projection.

  Tests point the tasks at a fake client with `config :prismatic,
  Prismatic.Milestones, gitlab_client: Module, gitlab_client_opts: [...]`.
  Otherwise the canonical adapter is used; because its application config is
  only set in production (`config/runtime.exs`), the tasks pass the
  credentials from the environment explicitly — `GITLAB_TOKEN`,
  `GITLAB_PROJECT_ID`, optional `GITLAB_API_BASE` — so a developer can run
  them without booting the platform. Only present variables are passed; a
  missing one surfaces as the adapter's `:missing_token` / `:missing_project_id`.
  """
  @spec client_opts(%{optional(String.t()) => String.t()}) :: keyword()
  def client_opts(env \\ System.get_env()) do
    config = Application.get_env(:prismatic, Prismatic.Milestones, [])

    case Keyword.get(config, :gitlab_client) do
      nil ->
        [client_opts: [config: env_config(env)]]

      client ->
        [client: client, client_opts: Keyword.get(config, :gitlab_client_opts, [])]
    end
  end

  defp env_config(env) do
    token = Map.get(env, "GITLAB_TOKEN")

    [
      token: token,
      project_id: Map.get(env, "GITLAB_PROJECT_ID"),
      api_base: Map.get(env, "GITLAB_API_BASE"),
      auth_scheme: auth_scheme(token, Map.get(env, "GITLAB_AUTH_SCHEME"))
    ]
    |> Enum.reject(fn {_key, value} -> value in [nil, ""] end)
    |> Map.new()
  end

  # Personal access tokens (`glpat-…`) go in `PRIVATE-TOKEN`; an OAuth access
  # token — what `glab auth status --show-token` prints for a browser login,
  # 64 hex characters — must be sent as `Authorization: Bearer`. The scheme can
  # always be forced with GITLAB_AUTH_SCHEME=bearer|private_token.
  defp auth_scheme(_token, "bearer"), do: :bearer
  defp auth_scheme(_token, "private_token"), do: :private_token
  defp auth_scheme(nil, _forced), do: nil

  defp auth_scheme(token, _forced) do
    if Regex.match?(~r/^[0-9a-f]{64}$/, token), do: :bearer, else: nil
  end

  @doc "Prints a validation report as text."
  @spec print_validation(Validation.t()) :: :ok
  def print_validation(%Validation{} = validation) do
    spec = validation.spec
    summary = Validation.summary(validation)

    shell(
      "== Milestone #{spec.key || "?"} — #{spec.title || "(untitled)"} (revision #{Prismatic.Milestones.Spec.revision(spec)})"
    )

    shell(
      "issues #{summary.issues} · ready #{summary.ready} · blocked #{summary.blocked} · done #{summary.done} · " <>
        "errors #{summary.errors} · warnings #{summary.warnings}"
    )

    print_findings(validation.findings)
    print_graph(validation.graph)
    print_readiness(validation)
    print_autonomy(validation)
    :ok
  end

  @doc "Prints findings grouped by severity."
  @spec print_findings([Finding.t()]) :: :ok
  def print_findings([]), do: shell("\nFindings: none")

  def print_findings(findings) do
    shell("\nFindings:")

    findings
    |> Enum.sort_by(&{severity_rank(&1.severity), &1.path})
    |> Enum.each(fn finding ->
      shell(
        "  [#{severity_tag(finding.severity)}] #{Finding.label(finding.code)} #{finding.path}: #{finding.message}"
      )
    end)
  end

  @doc "Prints the DAG levels and critical path."
  @spec print_graph(Graph.t()) :: :ok
  def print_graph(%Graph{} = graph) do
    shell("\nDependency graph:")

    case graph.order do
      nil ->
        shell(
          "  cyclic — " <> Enum.map_join(graph.cycles, "; ", &Enum.join(&1 ++ [hd(&1)], " -> "))
        )

      _order ->
        graph.levels
        |> Enum.with_index()
        |> Enum.each(fn {keys, level} -> shell("  level #{level}: " <> Enum.join(keys, ", ")) end)

        shell("  critical path: #{Enum.join(Graph.critical_path(graph), " -> ")}")
    end
  end

  @doc "Prints ready/blocked/done issues with reasons."
  @spec print_readiness(Validation.t()) :: :ok
  def print_readiness(%Validation{} = validation) do
    shell("\nReady: " <> list_or_none(validation.ready))
    shell("Done: " <> list_or_none(validation.done))
    shell("Blocked:")

    if validation.blocked == %{} do
      shell("  none")
    else
      Enum.each(validation.blocked, fn {key, reasons} ->
        shell("  #{key} — " <> Enum.map_join(reasons, "; ", &reason/1))
      end)
    end
  end

  @doc "Prints the autonomy verdict."
  @spec print_autonomy(Validation.t()) :: :ok
  def print_autonomy(%Validation{autonomy: %{verdict: :allowed, level: level}}) do
    shell("\nAUTONOMOUS EXECUTION: ALLOWED (L#{level})")
  end

  def print_autonomy(%Validation{autonomy: %{verdict: :blocked, reasons: reasons}}) do
    shell("\nAUTONOMOUS EXECUTION: BLOCKED")
    Enum.each(reasons, &shell("  - " <> &1))
  end

  @doc "Prints doctrine applicability for the milestone."
  @spec print_doctrine(Doctrine.applicability()) :: :ok
  def print_doctrine(applicability) do
    shell("\nDoctrine applicability (milestone):")

    applicability
    |> Enum.sort_by(fn {pillar, _} -> Atom.to_string(pillar) end)
    |> Enum.each(fn {pillar, class} -> shell("  #{pillar}: #{Doctrine.describe(class)}") end)
  end

  @doc "Prints planned or executed operations."
  @spec print_ops([map()]) :: :ok
  def print_ops([]), do: shell("Operations: none")

  def print_ops(ops) do
    shell("Operations:")
    Enum.each(ops, &shell("  - " <> Projection.describe(&1)))
  end

  @doc "Prints reconciliation drift."
  @spec print_drift([map()]) :: :ok
  def print_drift([]), do: shell("\nDrift: none")

  def print_drift(drift) do
    shell("\nDrift:")
    Enum.each(drift, fn d -> shell("  #{d.key || "milestone"}: #{d.kind} — #{d.detail}") end)
  end

  @doc "Writes JSON to stdout."
  @spec print_json(term()) :: :ok
  def print_json(term), do: IO.puts(Jason.encode!(term, pretty: true))

  @doc "Prints one line through the Mix shell."
  @spec shell(String.t()) :: :ok
  def shell(line), do: Mix.shell().info(line)

  @doc "Terminates the task with a non-zero status without a stack trace."
  @spec fail(String.t()) :: no_return()
  def fail(message) do
    Mix.shell().error(message)
    exit({:shutdown, 1})
  end

  # -- private ------------------------------------------------------------------

  defp list_or_none([]), do: "none"
  defp list_or_none(items), do: Enum.join(items, ", ")

  defp reason({:requires_open, dep}), do: "requires #{dep}"
  defp reason({:blocked, {:needs_decision, ids}}), do: "needs decision " <> Enum.join(ids, ", ")
  defp reason({:blocked, other}), do: "blocked: #{inspect(other)}"
  defp reason({:superseded_by, key}), do: "superseded by #{key}"
  defp reason({:missing_dependency, dep}), do: "unknown dependency #{dep}"
  defp reason({:in_cycle, cycle}), do: "in cycle " <> Enum.join(cycle, " -> ")
  defp reason(other), do: inspect(other)

  defp severity_rank(:error), do: 0
  defp severity_rank(:warning), do: 1
  defp severity_rank(:info), do: 2

  defp severity_tag(:error), do: "ERROR"
  defp severity_tag(:warning), do: "WARN "
  defp severity_tag(:info), do: "INFO "
end
