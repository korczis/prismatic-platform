defmodule Prismatic.Epistemic.MycelialIntegration do
  @moduledoc """
  Mycelial network integration for epistemic pipeline.

  Propagates epistemic patterns through the mycelial intelligence network:
  - SourceSpec contracts as network nodes
  - Assertions as information flow
  - Conflicts as network stress points
  - Cross-domain pattern sharing

  ## Mycelial Pattern Types

  1. **Evidence Patterns**: How evidence flows from source to assertion
  2. **Conflict Patterns**: Where conflicts typically arise
  3. **Trust Patterns**: Source reliability over time
  4. **Gap Patterns**: Where data is commonly missing

  ## Cross-References

  - Mycelial Network: apps/prismatic/lib/prismatic/mycelium/
  - Living Intelligence: apps/prismatic/lib/prismatic/mycelium/living/
  - Pattern Evolution: apps/prismatic/lib/prismatic/evolution/
  """

  require Logger

  alias Prismatic.Epistemic.{Assertion, ConflictDetector, SourceSpec}
  # Reserved for future entity correlation features:
  # alias Prismatic.Epistemic.Entity

  @mycelial_namespace :epistemic_pipeline

  @doc """
  Propagate evidence patterns through mycelial network.
  """
  @spec propagate_evidence(Assertion.t()) :: :ok | {:error, term()}
  def propagate_evidence(%Assertion{} = assertion) do
    pattern = %{
      namespace: @mycelial_namespace,
      type: :evidence,
      source: assertion.source_id,
      claim: assertion.claim,
      confidence: assertion.confidence,
      timestamp: assertion.created_at
    }

    broadcast_pattern(pattern)
  end

  @doc """
  Propagate conflict patterns for cross-domain learning.
  """
  @spec propagate_conflict(map()) :: :ok | {:error, term()}
  def propagate_conflict(conflict) do
    pattern = %{
      namespace: @mycelial_namespace,
      type: :conflict,
      conflict_type: conflict.type,
      sources: conflict.sources,
      severity: conflict.severity,
      timestamp: conflict.detected_at
    }

    broadcast_pattern(pattern)
  end

  @doc """
  Register source spec in mycelial network.
  """
  @spec register_source(atom()) :: :ok | {:error, term()}
  def register_source(source_id) do
    case SourceSpec.get(source_id) do
      nil ->
        {:error, :source_not_found}

      spec ->
        pattern = %{
          namespace: @mycelial_namespace,
          type: :source_registration,
          source_id: source_id,
          category: spec.category,
          trust_profile: spec.trust_profile,
          timestamp: DateTime.utc_now()
        }

        broadcast_pattern(pattern)
    end
  end

  @doc """
  Query mycelial network for similar patterns.
  """
  @spec query_similar_patterns(atom(), map()) :: [map()]
  def query_similar_patterns(pattern_type, criteria) do
    # Query the mycelial ETS tables for matching patterns
    # This is a simplified implementation

    Logger.debug(
      "[MycelialIntegration] Querying patterns: type=#{pattern_type}, criteria=#{inspect(criteria)}"
    )

    # Future: Query actual mycelial tables
    # :ets.match_object(:mycelial_patterns, {pattern_type, :_, criteria})

    []
  end

  @doc """
  Initialize epistemic pipeline in mycelial network.
  """
  @spec initialize_network() :: :ok
  def initialize_network do
    Logger.info("[MycelialIntegration] Initializing epistemic pipeline in mycelial network")

    # Register all Wave-1 sources
    SourceSpec.list_ids()
    |> Enum.each(&register_source/1)

    # Broadcast initialization pattern
    pattern = %{
      namespace: @mycelial_namespace,
      type: :initialization,
      wave: 1,
      sources: SourceSpec.list_ids(),
      timestamp: DateTime.utc_now()
    }

    broadcast_pattern(pattern)

    Logger.info(
      "[MycelialIntegration] Epistemic pipeline registered with #{length(SourceSpec.list_ids())} sources"
    )

    :ok
  end

  @doc """
  Get network health for epistemic subsystem.
  """
  @spec network_health() :: map()
  def network_health do
    sources = SourceSpec.list_ids()

    %{
      namespace: @mycelial_namespace,
      registered_sources: length(sources),
      sources: sources,
      status: :healthy,
      last_check: DateTime.utc_now()
    }
  end

  @doc """
  Evolve patterns based on conflict feedback.
  """
  @spec evolve_from_conflicts([map()]) :: :ok
  def evolve_from_conflicts(conflicts) do
    Logger.info("[MycelialIntegration] Evolving from #{length(conflicts)} conflicts")

    # Analyze conflict patterns for evolution
    conflict_summary = ConflictDetector.summarize(conflicts)

    # Broadcast evolution signal
    pattern = %{
      namespace: @mycelial_namespace,
      type: :evolution,
      trigger: :conflict_feedback,
      conflict_summary: conflict_summary,
      timestamp: DateTime.utc_now()
    }

    broadcast_pattern(pattern)

    :ok
  end

  # Private functions

  defp broadcast_pattern(pattern) do
    # Broadcast to PubSub for mycelial network
    topic = "mycelial:#{@mycelial_namespace}"

    case Phoenix.PubSub.broadcast(Prismatic.PubSub, topic, {:pattern, pattern}) do
      :ok ->
        Logger.debug("[MycelialIntegration] Pattern broadcast: #{pattern.type}")
        :ok

      error ->
        Logger.warning("[MycelialIntegration] Broadcast failed: #{inspect(error)}")
        :ok
    end
  end
end
