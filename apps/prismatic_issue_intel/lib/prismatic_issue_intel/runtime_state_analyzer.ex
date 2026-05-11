defmodule PrismaticIssueIntel.RuntimeStateAnalyzer do
  @moduledoc """
  Computes `Issue.RuntimeState` matrix heuristically from affected modules.

  Per OTP system patterns, derives expected behavior + risk per runtime
  state (cold_startup, hot_reload, missing_config, partial_dependency_outage).

  Phase 3.C scope: HEURISTIC analysis based on module name patterns.
  Phase 3.E or later may add real supervision-tree introspection
  (`Application.get_env/3`, `Supervisor.which_children/1`).

  ## Heuristic patterns

  | Module shape           | Cold-startup risk | Hot-reload risk | Missing-config risk |
  |------------------------|:-----------------:|:---------------:|:-------------------:|
  | `*.Supervisor`         | high              | medium          | high                |
  | `*.Endpoint`           | medium            | low             | high                |
  | `*Auth*` / `*Security*`| medium            | medium          | high (fail-closed)  |
  | `*Repo` / `*Database*` | high              | high            | high                |
  | `*Web.*` (LiveView)    | low               | medium          | medium              |
  | `*.Telemetry*`         | low               | low             | low                 |
  | (other)                | low               | low             | medium              |
  """

  alias PrismaticIssueIntel.Issue.RuntimeState

  @type affected_module :: %{
          module: String.t(),
          file: String.t(),
          confidence: atom()
        }

  @doc """
  Build a `RuntimeState` from affected modules.

  Returns `RuntimeState.t()` (always — analyzer is total).
  """
  @spec analyze([affected_module()], keyword()) :: RuntimeState.t()
  def analyze(affected_modules, _opts \\ []) when is_list(affected_modules) do
    module_names = Enum.map(affected_modules, & &1.module)
    profile = aggregate_risk_profile(module_names)

    %RuntimeState{
      cold_startup: build_state_entry(:cold_startup, profile),
      hot_reload: build_state_entry(:hot_reload, profile),
      missing_config: build_state_entry(:missing_config, profile),
      partial_dependency_outage: build_state_entry(:partial_dependency_outage, profile),
      supervision_tree_impact: infer_supervision_impact(module_names),
      distributed_node_behavior: infer_distributed_behavior(module_names)
    }
  end

  # ── Internal ──────────────────────────────────────────────────────

  @typep risk_profile :: %{
           cold_startup: RuntimeState.risk_level_t(),
           hot_reload: RuntimeState.risk_level_t(),
           missing_config: RuntimeState.risk_level_t(),
           partial_dependency_outage: RuntimeState.risk_level_t()
         }

  @spec aggregate_risk_profile([String.t()]) :: risk_profile()
  defp aggregate_risk_profile(module_names) do
    individual_profiles = Enum.map(module_names, &profile_for/1)

    %{
      cold_startup: max_risk(individual_profiles, :cold_startup),
      hot_reload: max_risk(individual_profiles, :hot_reload),
      missing_config: max_risk(individual_profiles, :missing_config),
      partial_dependency_outage: max_risk(individual_profiles, :partial_dependency_outage)
    }
  end

  @spec profile_for(String.t()) :: risk_profile()
  defp profile_for(name) do
    cond do
      String.ends_with?(name, ".Supervisor") ->
        %{
          cold_startup: :high,
          hot_reload: :medium,
          missing_config: :high,
          partial_dependency_outage: :high
        }

      String.ends_with?(name, ".Endpoint") ->
        %{
          cold_startup: :medium,
          hot_reload: :low,
          missing_config: :high,
          partial_dependency_outage: :high
        }

      Regex.match?(~r/Auth|Security/, name) ->
        %{
          cold_startup: :medium,
          hot_reload: :medium,
          missing_config: :high,
          partial_dependency_outage: :high
        }

      String.ends_with?(name, ".Repo") or Regex.match?(~r/Database|Schema$/, name) ->
        %{
          cold_startup: :high,
          hot_reload: :high,
          missing_config: :high,
          partial_dependency_outage: :critical
        }

      Regex.match?(~r/Web\.|LiveView/, name) ->
        %{
          cold_startup: :low,
          hot_reload: :medium,
          missing_config: :medium,
          partial_dependency_outage: :medium
        }

      Regex.match?(~r/Telemetry|Metric/, name) ->
        %{
          cold_startup: :low,
          hot_reload: :low,
          missing_config: :low,
          partial_dependency_outage: :low
        }

      true ->
        %{
          cold_startup: :low,
          hot_reload: :low,
          missing_config: :medium,
          partial_dependency_outage: :medium
        }
    end
  end

  @spec max_risk([risk_profile()], atom()) :: RuntimeState.risk_level_t()
  defp max_risk([], _key), do: :low

  defp max_risk(profiles, key) do
    profiles
    |> Enum.map(&Map.fetch!(&1, key))
    |> Enum.max_by(&risk_rank/1)
  end

  @spec risk_rank(RuntimeState.risk_level_t()) :: integer()
  defp risk_rank(:low), do: 1
  defp risk_rank(:medium), do: 2
  defp risk_rank(:high), do: 3
  defp risk_rank(:critical), do: 4

  @spec build_state_entry(atom(), risk_profile()) :: RuntimeState.state_entry_t()
  defp build_state_entry(state, profile) do
    risk = Map.fetch!(profile, state)
    %{expected: expected_behavior(state, risk), risk: risk}
  end

  @spec expected_behavior(atom(), RuntimeState.risk_level_t()) :: String.t()
  defp expected_behavior(:cold_startup, :high),
    do: "Module initialization order matters; verify supervision tree start sequence"

  defp expected_behavior(:cold_startup, :medium),
    do: "Module reachable after dependent supervisors start; verify boot order"

  defp expected_behavior(:cold_startup, _),
    do: "Module operates correctly during cold startup"

  defp expected_behavior(:hot_reload, :high),
    do: "State migration required; hot reload may corrupt in-flight operations"

  defp expected_behavior(:hot_reload, :medium),
    do: "Module reload may briefly interrupt request processing"

  defp expected_behavior(:hot_reload, _),
    do: "Module hot-reloads cleanly without state loss"

  defp expected_behavior(:missing_config, :high),
    do: "Fail closed — module MUST refuse operation when config absent (security boundary)"

  defp expected_behavior(:missing_config, :medium),
    do: "Module degrades to safe default when config absent; warn-log expected"

  defp expected_behavior(:missing_config, _),
    do: "Module operates with implicit defaults when config absent"

  defp expected_behavior(:partial_dependency_outage, :critical),
    do: "Module cannot serve requests when upstream is down; verify circuit-breaker"

  defp expected_behavior(:partial_dependency_outage, :high),
    do: "Module returns degraded but deterministic responses during partial outage"

  defp expected_behavior(:partial_dependency_outage, :medium),
    do: "Module retries with backoff; eventual success when dependency recovers"

  defp expected_behavior(:partial_dependency_outage, _),
    do: "Module is independent of external dependencies"

  @spec infer_supervision_impact([String.t()]) :: [String.t()]
  defp infer_supervision_impact(module_names) do
    module_names
    |> Enum.flat_map(fn name ->
      cond do
        String.ends_with?(name, ".Supervisor") -> [name]
        String.contains?(name, "Api.") -> [extract_app_supervisor(name) <> ".Supervisor"]
        String.contains?(name, "Web.") -> [extract_app_supervisor(name) <> ".Supervisor"]
        true -> []
      end
    end)
    |> Enum.uniq()
  end

  @spec extract_app_supervisor(String.t()) :: String.t()
  defp extract_app_supervisor(module_name) do
    module_name
    |> String.split(".")
    |> Enum.take(2)
    |> Enum.join(".")
  end

  @spec infer_distributed_behavior([String.t()]) :: String.t() | nil
  defp infer_distributed_behavior(module_names) do
    distributed_pattern = ~r/Distributed|Cluster|Phoenix\.PubSub|Cache/

    if Enum.any?(module_names, &Regex.match?(distributed_pattern, &1)) do
      "Multi-node coordination matters; verify behavior under split-brain or partial cluster connectivity"
    else
      nil
    end
  end
end
