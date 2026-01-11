defmodule PrismaticNabla.Connectors.L10DecompositionConnector do
  @moduledoc """
  L10 Belief Decomposition Connector for Dark Ops integration.

  Provides specialized interface to Level 10 (Belief Decomposition) for
  crisis handling and belief system reconstruction. This level activates
  when the belief system becomes incoherent and requires decomposition
  into manageable components.

  ## Dark Ops Role

  L10 handles active crises by decomposing fragmented belief systems.
  When this level activates, the system is in ∇∞ territory and requires
  careful reconstruction rather than optimization.

  ## Decomposition Stages

  1. **Detection**: Identify belief system fragmentation
  2. **Isolation**: Separate conflicting belief clusters
  3. **Analysis**: Assess each cluster's coherence
  4. **Reconstruction**: Build coherent belief subsets
  5. **Integration**: Attempt controlled reintegration

  ## Usage

      {:ok, result} = L10DecompositionConnector.decompose(beliefs, context)
      if result.crisis_active, do: activate_dark_ops_intervention()

  """

  alias PrismaticNabla.Core.LevelCoordinator

  require Logger

  @type belief_cluster :: %{
          id: String.t(),
          beliefs: [map()],
          coherence: float(),
          isolation_reason: atom(),
          reconstructable: boolean()
        }

  @type decomposition_result :: %{
          clusters: [belief_cluster()],
          cluster_count: non_neg_integer(),
          crisis_active: boolean(),
          fragmentation_score: float(),
          reconstruction_plan: map() | nil,
          dark_ops_indicators: map()
        }

  @fragmentation_threshold 0.6
  @crisis_cluster_threshold 3

  @doc """
  Decomposes belief system for Dark Ops crisis analysis.
  """
  @spec decompose(term(), map()) :: {:ok, decomposition_result()} | {:error, term()}
  def decompose(input, context \\ %{}) do
    context = Map.put(context, :mode, :dark_ops)

    case LevelCoordinator.process_level(10, input, context: context) do
      {:ok, %{output: output}} ->
        result = enrich_for_dark_ops(output)
        {:ok, result}

      {:error, reason} ->
        {:error, {:l10_decomposition_failed, reason}}
    end
  rescue
    e -> {:error, {:l10_exception, e}}
  end

  @doc """
  Checks if decomposition indicates active crisis.

  Crisis is active when:
  - Multiple isolated clusters exist
  - Fragmentation exceeds threshold
  - Reconstruction is blocked
  """
  @spec crisis_active?(decomposition_result()) :: boolean()
  def crisis_active?(%{crisis_active: true}), do: true

  def crisis_active?(%{cluster_count: count}) when count >= @crisis_cluster_threshold, do: true

  def crisis_active?(%{fragmentation_score: score}) when score > @fragmentation_threshold,
    do: true

  def crisis_active?(_), do: false

  @doc """
  Calculates fragmentation score indicating belief system coherence loss.

  Score ranges from 0.0 (coherent) to 1.0 (completely fragmented).
  Values above 0.6 indicate ∇∞ state.
  """
  @spec fragmentation_score(decomposition_result()) :: float()
  def fragmentation_score(%{clusters: clusters}) when is_list(clusters) do
    if Enum.empty?(clusters) do
      0.0
    else
      coherences = Enum.map(clusters, &Map.get(&1, :coherence, 0.5))
      avg_coherence = Enum.sum(coherences) / length(coherences)

      # More clusters and lower coherence = higher fragmentation
      cluster_factor = min(1.0, length(clusters) * 0.15)
      coherence_factor = 1.0 - avg_coherence

      Float.round(min(1.0, cluster_factor + coherence_factor * 0.7), 4)
    end
  end

  def fragmentation_score(_), do: 0.0

  @doc """
  Checks if fragmentation indicates ∇∞.
  """
  @spec nabla_infinity?(decomposition_result()) :: boolean()
  def nabla_infinity?(result) do
    fragmentation_score(result) > @fragmentation_threshold or
      crisis_active?(result)
  end

  @doc """
  Extracts non-reconstructable clusters requiring intervention.

  These represent fundamental structural problems that cannot be
  automatically repaired.
  """
  @spec blocked_clusters(decomposition_result()) :: [belief_cluster()]
  def blocked_clusters(%{clusters: clusters}) do
    Enum.filter(clusters, fn c ->
      Map.get(c, :reconstructable) == false
    end)
  end

  def blocked_clusters(_), do: []

  @doc """
  Generates reconstruction plan for recoverable clusters.

  Only called when crisis is manageable (not full ∇∞).
  """
  @spec plan_reconstruction(decomposition_result()) :: {:ok, map()} | {:error, :crisis_too_severe}
  def plan_reconstruction(%{clusters: clusters} = result) do
    if fragmentation_score(result) > 0.85 do
      {:error, :crisis_too_severe}
    else
      reconstructable =
        Enum.filter(clusters, &Map.get(&1, :reconstructable, false))

      plan = %{
        phases: build_reconstruction_phases(reconstructable),
        priority_order: prioritize_clusters(reconstructable),
        estimated_coherence: estimate_final_coherence(reconstructable),
        risk_factors: identify_risks(clusters)
      }

      {:ok, plan}
    end
  end

  def plan_reconstruction(_), do: {:error, :crisis_too_severe}

  @doc """
  Analyzes isolation patterns to understand fragmentation causes.
  """
  @spec analyze_isolation_patterns([belief_cluster()]) :: map()
  def analyze_isolation_patterns(clusters) when is_list(clusters) do
    reasons =
      clusters
      |> Enum.map(&Map.get(&1, :isolation_reason, :unknown))
      |> Enum.frequencies()

    primary_cause =
      reasons
      |> Enum.max_by(fn {_, count} -> count end, fn -> {:unknown, 0} end)
      |> elem(0)

    %{
      reason_distribution: reasons,
      primary_cause: primary_cause,
      multi_causal: map_size(reasons) > 2,
      systemic: Map.get(reasons, :structural, 0) > 0
    }
  end

  def analyze_isolation_patterns(_), do: %{reason_distribution: %{}, primary_cause: :unknown}

  # ===========================================================================
  # Private
  # ===========================================================================

  defp enrich_for_dark_ops(output) when is_map(output) do
    clusters = Map.get(output, :clusters, [])
    count = Map.get(output, :cluster_count, length(clusters))
    crisis = Map.get(output, :crisis_detected, false)

    fragmentation = fragmentation_score(%{clusters: clusters})
    blocked = blocked_clusters(%{clusters: clusters})

    reconstruction =
      if fragmentation < 0.85 do
        case plan_reconstruction(%{clusters: clusters}) do
          {:ok, plan} -> plan
          _ -> nil
        end
      else
        nil
      end

    dark_ops_indicators = %{
      fragmentation: fragmentation,
      crisis_severity: calculate_severity(fragmentation, blocked),
      blocked_cluster_count: length(blocked),
      isolation_analysis: analyze_isolation_patterns(clusters),
      nabla_infinity_risk: calculate_risk(fragmentation, count, blocked)
    }

    %{
      clusters: clusters,
      cluster_count: count,
      crisis_active:
        crisis or crisis_active?(%{cluster_count: count, fragmentation_score: fragmentation}),
      fragmentation_score: fragmentation,
      reconstruction_plan: reconstruction,
      dark_ops_indicators: dark_ops_indicators
    }
  end

  defp enrich_for_dark_ops(_),
    do: %{
      clusters: [],
      cluster_count: 0,
      crisis_active: false,
      fragmentation_score: 0.0,
      reconstruction_plan: nil,
      dark_ops_indicators: %{fragmentation: 0.0, nabla_infinity_risk: :low}
    }

  defp calculate_severity(fragmentation, blocked) do
    blocked_count = length(blocked)

    cond do
      fragmentation > 0.85 or blocked_count >= 3 -> :critical
      fragmentation > 0.7 or blocked_count >= 2 -> :high
      fragmentation > 0.5 or blocked_count >= 1 -> :medium
      true -> :low
    end
  end

  defp calculate_risk(fragmentation, count, blocked) do
    blocked_count = length(blocked)

    cond do
      fragmentation > 0.8 and blocked_count >= 2 -> :critical
      fragmentation > 0.6 or blocked_count >= 2 or count >= 5 -> :high
      fragmentation > 0.4 or blocked_count >= 1 or count >= 3 -> :medium
      true -> :low
    end
  end

  defp build_reconstruction_phases(clusters) do
    clusters
    |> Enum.with_index()
    |> Enum.map(fn {cluster, idx} ->
      %{
        phase: idx + 1,
        cluster_id: Map.get(cluster, :id),
        action: :reconstruct,
        dependencies: []
      }
    end)
  end

  defp prioritize_clusters(clusters) do
    clusters
    |> Enum.sort_by(&Map.get(&1, :coherence, 0), :desc)
    |> Enum.map(&Map.get(&1, :id))
  end

  defp estimate_final_coherence(clusters) do
    if Enum.empty?(clusters) do
      1.0
    else
      coherences = Enum.map(clusters, &Map.get(&1, :coherence, 0.5))
      avg = Enum.sum(coherences) / length(coherences)
      Float.round(min(1.0, avg + 0.1), 4)
    end
  end

  defp identify_risks(clusters) do
    blocked = blocked_clusters(%{clusters: clusters})

    []
    |> add_blocked_risk(blocked)
    |> add_cluster_count_risk(clusters)
  end

  defp add_blocked_risk(risks, [_ | _]), do: ["Non-reconstructable clusters present" | risks]
  defp add_blocked_risk(risks, []), do: risks

  # Pattern match for more than 5 elements - O(1)
  defp add_cluster_count_risk(risks, [_, _, _, _, _, _ | _]),
    do: ["High cluster count may indicate systemic issues" | risks]

  defp add_cluster_count_risk(risks, _), do: risks
end
