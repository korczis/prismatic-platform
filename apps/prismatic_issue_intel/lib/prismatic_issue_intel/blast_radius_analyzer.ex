defmodule PrismaticIssueIntel.BlastRadiusAnalyzer do
  @moduledoc """
  Computes `Issue.BlastRadius` from a list of affected modules.

  Combines:

    * `SourceGraph.transitive_deps/3` — for transitive module count
    * Heuristic prefix-matching — for `potentially_affected_systems`

  Per Source Cognition substrate. Does NOT consume worktree state.

  ## Heuristic prefix → system map

  | Prefix                      | Affected system                          |
  |-----------------------------|------------------------------------------|
  | `*Web.*` / `*.LiveView`     | Web request lifecycle / LiveView UI      |
  | `*Api.*` / `*.Endpoint`     | API request lifecycle                    |
  | `*Auth*` / `*Security*`     | Authorization middleware pipeline        |
  | `*Telemetry*` / `*Metric*`  | Telemetry correlation                    |
  | `*Audit*` / `*Logger*`      | Audit logging                            |
  | `*Repo` / `*Database*`      | Database / persistence layer             |
  | `*.Application`             | Startup supervision                      |

  Unknown prefixes contribute "Unclassified module subsystem" entry.
  """

  alias PrismaticIssueIntel.Issue
  alias PrismaticIssueIntel.Issue.BlastRadius
  alias PrismaticIssueIntel.SourceGraph

  @typedoc "Affected-module entry as in Issue.affected_module_t."
  @type affected_module :: %{
          module: String.t(),
          file: String.t(),
          confidence: atom()
        }

  @type opts :: [
          {:source_graph, SourceGraph.t() | nil},
          {:max_depth, pos_integer()},
          {:default_severity, Issue.severity_t()}
        ]

  @default_depth 2

  @prefix_to_system [
    {~r/Web\.|LiveView/, "Web request lifecycle"},
    {~r/Api\.|Endpoint/, "API request lifecycle"},
    {~r/Auth|Security/, "Authorization middleware pipeline"},
    {~r/Telemetry|Metric/, "Telemetry correlation"},
    {~r/Audit|Logger/, "Audit logging"},
    {~r/Repo$|Database|Schema$/, "Database / persistence layer"},
    {~r/\.Application$/, "Startup supervision"},
    {~r/Storage|Persist/, "Storage backend"},
    {~r/Pipeline|Stage/, "Pipeline orchestration"},
    {~r/PubSub|Phoenix\.Channel/, "Realtime / PubSub"}
  ]

  @doc """
  Analyze affected modules and produce a populated `BlastRadius` struct.

  When `:source_graph` option is provided, transitive deps count is
  computed. Otherwise it falls back to `length(affected_modules)`.

  Returns `BlastRadius.t()` (always — no `{:ok, _}` wrapping; analyzer is
  total).
  """
  @spec analyze([affected_module()], opts()) :: BlastRadius.t()
  def analyze(affected_modules, opts \\ []) when is_list(affected_modules) do
    source_graph = Keyword.get(opts, :source_graph)
    max_depth = Keyword.get(opts, :max_depth, @default_depth)
    severity = Keyword.get(opts, :default_severity, :p2)

    module_names = Enum.map(affected_modules, & &1.module)
    systems = infer_systems(module_names)
    transitive_count = compute_transitive_count(module_names, source_graph, max_depth)
    impact = infer_external_impact(systems, severity)
    risk_data = infer_data_at_risk(systems)

    %BlastRadius{
      potentially_affected_systems: systems,
      worst_case_scenario: build_worst_case_scenario(systems, impact, severity),
      transitive_module_count: transitive_count,
      external_consumer_impact: impact,
      data_at_risk: risk_data
    }
  end

  # ── Internal ──────────────────────────────────────────────────────

  @spec infer_systems([String.t()]) :: [String.t()]
  defp infer_systems(module_names) do
    module_names
    |> Enum.flat_map(fn name ->
      matches =
        @prefix_to_system
        |> Enum.filter(fn {regex, _system} -> Regex.match?(regex, name) end)
        |> Enum.map(fn {_regex, system} -> system end)

      if matches == [], do: ["Unclassified module subsystem"], else: matches
    end)
    |> Enum.uniq()
  end

  @spec compute_transitive_count([String.t()], SourceGraph.t() | nil, pos_integer()) ::
          non_neg_integer()
  defp compute_transitive_count(module_names, nil, _max_depth) do
    length(module_names)
  end

  defp compute_transitive_count(module_names, source_graph, max_depth) do
    module_names
    |> Enum.reduce(MapSet.new(module_names), fn module, acc ->
      case SourceGraph.transitive_deps(source_graph, module, max_depth) do
        {:ok, deps} -> MapSet.union(acc, MapSet.new(deps))
        :not_found -> acc
      end
    end)
    |> MapSet.size()
  end

  @spec infer_external_impact([String.t()], Issue.severity_t()) ::
          BlastRadius.external_consumer_impact_t()
  defp infer_external_impact(systems, severity) do
    cond do
      Enum.any?(systems, &String.contains?(&1, "API")) and severity in [:p0, :p1] -> :outage
      Enum.any?(systems, &String.contains?(&1, "API")) -> :degraded
      Enum.any?(systems, &String.contains?(&1, "Web")) and severity in [:p0, :p1] -> :outage
      Enum.any?(systems, &String.contains?(&1, "Web")) -> :degraded
      Enum.any?(systems, &String.contains?(&1, "Authorization")) -> :degraded
      true -> :none
    end
  end

  @spec infer_data_at_risk([String.t()]) :: [String.t()]
  defp infer_data_at_risk(systems) do
    base =
      systems
      |> Enum.flat_map(fn system ->
        cond do
          String.contains?(system, "Authorization") -> ["session_tokens", "audit_trails"]
          String.contains?(system, "Audit") -> ["audit_trails"]
          String.contains?(system, "Database") -> ["persisted_state"]
          String.contains?(system, "Storage") -> ["persisted_state"]
          true -> []
        end
      end)
      |> Enum.uniq()

    base
  end

  @spec build_worst_case_scenario(
          [String.t()],
          BlastRadius.external_consumer_impact_t(),
          Issue.severity_t()
        ) :: String.t()
  defp build_worst_case_scenario(systems, impact, severity) do
    systems_str = systems |> Enum.take(3) |> Enum.join(", ")

    severity_modifier =
      case severity do
        :p0 -> "Critical"
        :p1 -> "Significant"
        :p2 -> "Moderate"
        :p3 -> "Limited"
      end

    impact_str =
      case impact do
        :outage -> "external consumers experience outage"
        :degraded -> "external consumers experience degraded responses"
        :none -> "no external consumer impact expected"
      end

    "#{severity_modifier} regression in #{systems_str} where #{impact_str}; " <>
      "auto-derived from affected_modules + SourceGraph transitive analysis. " <>
      "Manual override recommended for production-critical fixes."
  end
end
