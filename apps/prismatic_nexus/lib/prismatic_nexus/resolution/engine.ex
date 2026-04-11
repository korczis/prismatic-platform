defmodule PrismaticNexus.Resolution.Engine do
  @moduledoc """
  Core entity resolution engine.

  The Resolution Engine is the central coordinator for transforming streaming
  OSINT data from Hydra into canonical entities for Nexus. It orchestrates:

  1. **Candidate Finding**: Search indexes for potential matches
  2. **Rule Evaluation**: Apply resolution rules to score candidates
  3. **Confidence Scoring**: Compute match confidence using multi-signal model
  4. **Conflict Resolution**: Handle disagreements between sources
  5. **Entity Merging**: Combine matched entities into canonical form
  6. **Temporal Tracking**: Record entity state changes over time

  ## Resolution Flow

  ```
  Incoming Entity
      |
      v
  Find Candidates (CanonicalStore indexes)
      |
      v
  Evaluate Rules (Rules.evaluate_match)
      |
      v
  Score Confidence (Confidence.compute)
      |
      v
  [Match Found?]
      |              |
    Yes             No
      |              |
      v              v
  Resolve       Store as
  Conflicts     New Entity
      |
      v
  Merge Entities
      |
      v
  Record Temporal Snapshot
      |
      v
  Store Canonical Entity
  ```

  ## Usage

      # Resolve a single entity
      {:ok, result} = Engine.resolve(incoming_entity)

      # Batch resolution
      {:ok, results} = Engine.resolve_batch([entity_a, entity_b, ...])

      # Get resolution statistics
      stats = Engine.stats()
  """

  use GenServer

  alias PrismaticNexus.Entity.Canonical
  alias PrismaticNexus.Entity.Evidence
  alias PrismaticNexus.Resolution.CanonicalStore
  alias PrismaticNexus.Resolution.Confidence
  alias PrismaticNexus.Resolution.Conflict
  alias PrismaticNexus.Resolution.Rules
  alias PrismaticNexus.Resolution.Temporal

  @type resolution_result :: %{
          entity: Canonical.t(),
          action: :created | :merged | :updated,
          match_confidence: float(),
          matched_with: String.t() | nil,
          rule_used: String.t() | nil,
          conflict_count: non_neg_integer(),
          processing_time_us: non_neg_integer()
        }

  @type engine_stats :: %{
          entities_resolved: non_neg_integer(),
          entities_created: non_neg_integer(),
          entities_merged: non_neg_integer(),
          entities_updated: non_neg_integer(),
          conflicts_resolved: non_neg_integer(),
          avg_resolution_time_us: float(),
          started_at: DateTime.t()
        }

  # Minimum confidence to consider a match valid
  @match_confidence_threshold 0.70

  # -- Public API --

  @doc """
  Starts the resolution engine GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Resolves an incoming entity against the canonical store.

  Finds candidates, evaluates matches, resolves conflicts, and produces
  a canonical entity.
  """
  @spec resolve(Canonical.t()) :: {:ok, resolution_result()}
  def resolve(%Canonical{} = entity) do
    GenServer.call(__MODULE__, {:resolve, entity}, 15_000)
  end

  @doc """
  Resolves a batch of entities.

  Processes entities sequentially to maintain consistency. Returns results
  in the same order as input.
  """
  @spec resolve_batch([Canonical.t()]) :: {:ok, [resolution_result()]}
  def resolve_batch(entities) when is_list(entities) do
    GenServer.call(__MODULE__, {:resolve_batch, entities}, 60_000)
  end

  @doc """
  Returns resolution engine statistics.
  """
  @spec stats() :: engine_stats()
  def stats do
    GenServer.call(__MODULE__, :stats, 15_000)
  end

  @doc """
  Resets engine statistics.
  """
  @spec reset_stats() :: :ok
  def reset_stats do
    GenServer.call(__MODULE__, :reset_stats, 15_000)
  end

  # -- GenServer Callbacks --

  @impl true
  @spec init(keyword()) :: {:ok, map()}
  def init(_opts) do
    state = %{
      stats: initial_stats(),
      total_resolution_time_us: 0
    }

    emit_telemetry(:engine_started, %{})
    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), GenServer.from(), map()) :: {:reply, term(), map()}
  def handle_call({:resolve, entity}, _from, state) do
    {result, new_state} = do_resolve(entity, state)
    {:reply, {:ok, result}, new_state}
  end

  def handle_call({:resolve_batch, entities}, _from, state) do
    {results, final_state} =
      Enum.map_reduce(entities, state, fn entity, acc_state ->
        do_resolve(entity, acc_state)
      end)

    {:reply, {:ok, results}, final_state}
  end

  def handle_call(:stats, _from, state) do
    total = state.stats.entities_resolved

    avg_time =
      if total > 0 do
        Float.round(state.total_resolution_time_us / total, 2)
      else
        0.0
      end

    stats = Map.put(state.stats, :avg_resolution_time_us, avg_time)
    {:reply, stats, state}
  end

  def handle_call(:reset_stats, _from, state) do
    {:reply, :ok, %{state | stats: initial_stats(), total_resolution_time_us: 0}}
  end

  # -- Private Functions --

  @spec do_resolve(Canonical.t(), map()) :: {resolution_result(), map()}
  defp do_resolve(entity, state) do
    start_time = System.monotonic_time(:microsecond)

    # Step 1: Check if exact same entity (same ID) already exists
    {result, action, best_match} =
      case CanonicalStore.get(entity.id) do
        {:ok, existing_entity} ->
          # Entity with same ID exists - merge with it
          result = process_existing_entity_merge(entity, existing_entity)
          {result, :updated, :same_id_merge}

        {:error, :not_found} ->
          # Step 2: Find candidates with different IDs
          candidates = CanonicalStore.find_candidates(entity)

          # Step 3: Evaluate rules against candidates
          rules = Rules.for_entity_type(entity.type)
          best_match = find_best_match(entity, candidates, rules)

          # Step 4: Process based on match result
          case best_match do
            {:match, candidate, match_result} ->
              {result_entity, result_action} = process_match(entity, candidate, match_result)
              {result_entity, result_action, best_match}

            :no_match ->
              {process_new_entity(entity), :created, :no_match}
          end
      end

    end_time = System.monotonic_time(:microsecond)
    processing_time = end_time - start_time

    resolution_result = %{
      entity: result,
      action: action,
      match_confidence: get_match_confidence(best_match),
      matched_with: get_matched_id(best_match),
      rule_used: get_rule_id(best_match),
      conflict_count: get_conflict_count(best_match, entity),
      processing_time_us: processing_time
    }

    new_state = update_stats(state, action, processing_time)

    emit_telemetry(:entity_resolved, %{
      entity_id: result.id,
      action: action,
      processing_time_us: processing_time,
      match_confidence: resolution_result.match_confidence
    })

    {resolution_result, new_state}
  end

  @spec find_best_match(Canonical.t(), [Canonical.t()], [Rules.rule()]) ::
          {:match, Canonical.t(), Rules.match_result()} | :no_match
  defp find_best_match(_entity, [], _rules), do: :no_match

  defp find_best_match(entity, candidates, rules) do
    entity_map = canonical_to_map(entity)

    results =
      Enum.flat_map(candidates, fn candidate ->
        candidate_map = canonical_to_map(candidate)

        case Rules.evaluate_match(entity_map, candidate_map, rules) do
          {:ok, match_result} ->
            # Compute full confidence score
            confidence_input = build_confidence_input(entity, candidate, match_result)
            confidence_result = Confidence.compute(confidence_input)

            if confidence_result.score >= @match_confidence_threshold do
              [{candidate, match_result, confidence_result.score}]
            else
              []
            end

          {:error, :no_match} ->
            []
        end
      end)

    case Enum.sort_by(results, fn {_c, _m, score} -> score end, :desc) do
      [{candidate, match_result, _score} | _] ->
        {:match, candidate, match_result}

      [] ->
        :no_match
    end
  end

  @spec process_match(Canonical.t(), Canonical.t(), Rules.match_result()) ::
          {Canonical.t(), :merged | :updated}
  defp process_match(incoming, existing, match_result) do
    # Determine merge strategy from the rule
    merge_strategy =
      case Rules.merge_strategy_for(match_result.rule_id) do
        {:ok, strategy} -> strategy
        {:error, :rule_not_found} -> :prefer_higher_confidence
      end

    # Resolve conflicts
    incoming_map = canonical_to_map(incoming)
    existing_map = canonical_to_map(existing)
    conflicts = Conflict.detect_conflicts(incoming_map, existing_map)

    # Merge entities
    merged = merge_entities(existing, incoming, conflicts, merge_strategy)

    # Record temporal snapshot
    record_temporal(merged, "resolution_merge")

    # Store the merged entity
    CanonicalStore.put(merged)

    action = if conflicts == [], do: :updated, else: :merged
    {merged, action}
  end

  @spec process_existing_entity_merge(Canonical.t(), Canonical.t()) :: Canonical.t()
  defp process_existing_entity_merge(incoming, existing) do
    # Merge entities - use same logic as regular merge but without conflict resolution
    merged = merge_entities(existing, incoming, [], :prefer_higher_confidence)

    # Record temporal snapshot
    record_temporal(merged, "resolution_same_id_merge")

    # Store the merged entity
    CanonicalStore.put(merged)

    merged
  end

  @spec process_new_entity(Canonical.t()) :: Canonical.t()
  defp process_new_entity(entity) do
    # Record temporal snapshot
    record_temporal(entity, "resolution_new")

    # Store the new entity
    CanonicalStore.put(entity)

    entity
  end

  @spec merge_entities(Canonical.t(), Canonical.t(), [Conflict.conflict()], atom()) ::
          Canonical.t()
  defp merge_entities(existing, incoming, conflicts, merge_strategy) do
    # Resolve conflicts
    %{resolved_fields: resolved} = Conflict.resolve_all(conflicts, merge_strategy)

    # Merge identifiers (union)
    merged_identifiers = Map.merge(existing.identifiers, incoming.identifiers)

    # Merge attributes (resolved conflicts override)
    merged_attributes =
      existing.attributes
      |> Map.merge(incoming.attributes)
      |> Map.merge(resolved)

    # Merge evidence chains (deduplicate by ID)
    merged_evidence = deduplicate_evidence(existing.evidence_chain ++ incoming.evidence_chain)

    # Merge tags
    merged_tags = MapSet.union(existing.tags, incoming.tags)

    # Recompute confidence
    new_confidence = Confidence.aggregate_evidence_confidence(merged_evidence)

    # Count unique sources
    source_count =
      merged_evidence
      |> Enum.map(fn
        %Evidence{source_adapter: a} -> a
        %{source_adapter: a} -> a
        _ -> nil
      end)
      |> Enum.reject(&is_nil/1)
      |> Enum.uniq()
      |> length()

    %{
      existing
      | identifiers: merged_identifiers,
        attributes: merged_attributes,
        evidence_chain: merged_evidence,
        confidence: new_confidence,
        source_count: source_count,
        tags: merged_tags,
        last_seen: DateTime.utc_now()
    }
  end

  @spec deduplicate_evidence([Evidence.t() | map()]) :: [Evidence.t() | map()]
  defp deduplicate_evidence(chain) do
    Enum.uniq_by(chain, fn
      %Evidence{id: id} -> id
      %{id: id} -> id
      other -> :erlang.phash2(other)
    end)
  end

  @spec canonical_to_map(Canonical.t()) :: map()
  defp canonical_to_map(%Canonical{} = entity) do
    Map.from_struct(entity)
  end

  @spec build_confidence_input(Canonical.t(), Canonical.t(), Rules.match_result()) ::
          Confidence.confidence_input()
  defp build_confidence_input(incoming, existing, match_result) do
    all_evidence = incoming.evidence_chain ++ existing.evidence_chain

    source_confidences =
      Enum.map(all_evidence, fn
        %Evidence{confidence: c} when is_number(c) -> c
        _ -> 0.0
      end)

    source_categories =
      Enum.map(all_evidence, fn
        %Evidence{source_category: cat} -> cat
        _ -> :unknown
      end)

    evidence_ages =
      Enum.map(all_evidence, fn
        %Evidence{retrieved_at: rt} when not is_nil(rt) ->
          DateTime.diff(DateTime.utc_now(), rt, :second) |> max(0)

        _ ->
          0
      end)

    %{
      source_confidences: source_confidences,
      source_categories: source_categories,
      evidence_count: length(all_evidence),
      match_score: match_result.score,
      matched_fields: match_result.matched_fields,
      entity_type: incoming.type,
      evidence_ages_seconds: evidence_ages
    }
  end

  @spec record_temporal(Canonical.t(), String.t()) :: :ok
  defp record_temporal(entity, trigger_source) do
    entity_state = Canonical.to_map(entity)

    case Temporal.record_snapshot(entity.id, entity_state, trigger_source) do
      {:ok, _snapshot} -> :ok
      _other -> :ok
    end
  rescue
    # Temporal tracking is non-critical; do not fail resolution
    _ -> :ok
  end

  @spec get_match_confidence({:match, Canonical.t(), Rules.match_result()} | :no_match | :same_id_merge) :: float()
  defp get_match_confidence({:match, _candidate, match_result}), do: match_result.confidence
  defp get_match_confidence(:no_match), do: 0.0
  defp get_match_confidence(:same_id_merge), do: 1.0

  @spec get_matched_id({:match, Canonical.t(), Rules.match_result()} | :no_match | :same_id_merge) ::
          String.t() | nil
  defp get_matched_id({:match, candidate, _match_result}), do: candidate.id
  defp get_matched_id(:no_match), do: nil
  defp get_matched_id(:same_id_merge), do: nil

  @spec get_rule_id({:match, Canonical.t(), Rules.match_result()} | :no_match | :same_id_merge) ::
          String.t() | nil
  defp get_rule_id({:match, _candidate, match_result}), do: match_result.rule_id
  defp get_rule_id(:no_match), do: nil
  defp get_rule_id(:same_id_merge), do: "same_id_merge"

  @spec get_conflict_count(
          {:match, Canonical.t(), Rules.match_result()} | :no_match | :same_id_merge,
          Canonical.t()
        ) :: non_neg_integer()
  defp get_conflict_count({:match, candidate, _match_result}, entity) do
    entity_map = canonical_to_map(entity)
    candidate_map = canonical_to_map(candidate)
    length(Conflict.detect_conflicts(entity_map, candidate_map))
  end

  defp get_conflict_count(:no_match, _entity), do: 0
  defp get_conflict_count(:same_id_merge, _entity), do: 0

  @spec initial_stats() :: engine_stats()
  defp initial_stats do
    %{
      entities_resolved: 0,
      entities_created: 0,
      entities_merged: 0,
      entities_updated: 0,
      conflicts_resolved: 0,
      avg_resolution_time_us: 0.0,
      started_at: DateTime.utc_now()
    }
  end

  @spec update_stats(map(), :created | :merged | :updated, non_neg_integer()) :: map()
  defp update_stats(state, action, processing_time) do
    stats = state.stats

    updated_stats =
      stats
      |> Map.update!(:entities_resolved, &(&1 + 1))
      |> Map.update!(action_stat_key(action), &(&1 + 1))

    %{
      state
      | stats: updated_stats,
        total_resolution_time_us: state.total_resolution_time_us + processing_time
    }
  end

  @spec action_stat_key(:created | :merged | :updated) :: atom()
  defp action_stat_key(:created), do: :entities_created
  defp action_stat_key(:merged), do: :entities_merged
  defp action_stat_key(:updated), do: :entities_updated

  @spec emit_telemetry(atom(), map()) :: :ok
  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic_nexus, :resolution, :engine, event],
      %{system_time: System.system_time()},
      metadata
    )
  end
end
