defmodule PrismaticTrinityNexus.OSINTEngine.ResultAggregator do
  @moduledoc """
  Aggregates and deduplicates OSINT results from multiple sources
  into a unified intelligence picture per investigation.

  Responsibilities:
  - Collects raw results from all active source workers
  - Deduplicates overlapping data (e.g., same email from multiple sources)
  - Normalizes heterogeneous source formats into canonical structures
  - Calculates aggregate confidence scores from multi-source corroboration
  - Maintains a running summary that updates as new results arrive
  - Broadcasts aggregated updates via PubSub for real-time dashboard consumption
  """

  use GenServer
  require Logger

  @flush_interval 5_000
  @max_results_per_investigation 10_000

  defstruct [
    :investigations,
    :pending_results,
    :statistics
  ]

  # --- Public API ---

  @doc """
  Adds a raw result from an OSINT source.

  The result will be normalized, deduplicated, and merged into
  the investigation's aggregate.
  """
  @spec add_result(String.t(), String.t(), map()) :: :ok
  def add_result(investigation_id, source_name, result) do
    GenServer.cast(__MODULE__, {:add_result, investigation_id, source_name, result})
  end

  @doc """
  Returns the current aggregated results for an investigation.
  """
  @spec get_aggregate(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_aggregate(investigation_id) do
    GenServer.call(__MODULE__, {:get_aggregate, investigation_id})
  end

  @doc """
  Returns a summary of all active investigation aggregates.
  """
  @spec get_summary() :: map()
  def get_summary do
    GenServer.call(__MODULE__, :get_summary)
  end

  @doc """
  Initializes aggregation tracking for a new investigation.
  """
  @spec init_investigation(String.t(), [String.t()]) :: :ok
  def init_investigation(investigation_id, expected_sources) do
    GenServer.call(__MODULE__, {:init_investigation, investigation_id, expected_sources})
  end

  @doc """
  Marks an investigation's aggregation as complete and finalizes the aggregate.
  """
  @spec finalize_investigation(String.t()) :: {:ok, map()} | {:error, :not_found}
  def finalize_investigation(investigation_id) do
    GenServer.call(__MODULE__, {:finalize_investigation, investigation_id})
  end

  # --- GenServer ---

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    state = %__MODULE__{
      investigations: %{},
      pending_results: %{},
      statistics: %{
        total_results_received: 0,
        total_results_deduplicated: 0,
        total_investigations_tracked: 0,
        total_investigations_finalized: 0
      }
    }

    schedule_flush()

    Logger.info("ResultAggregator initialized")
    {:ok, state}
  end

  @impl true
  def handle_call({:init_investigation, investigation_id, expected_sources}, _from, state) do
    investigation_aggregate = %{
      investigation_id: investigation_id,
      expected_sources: MapSet.new(expected_sources),
      completed_sources: MapSet.new(),
      failed_sources: MapSet.new(),
      results_by_source: %{},
      entities: %{},
      dedup_hashes: MapSet.new(),
      total_results: 0,
      confidence_score: 0.0,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      last_updated: DateTime.utc_now() |> DateTime.truncate(:second),
      status: :collecting
    }

    new_investigations = Map.put(state.investigations, investigation_id, investigation_aggregate)

    new_stats = %{
      state.statistics
      | total_investigations_tracked: state.statistics.total_investigations_tracked + 1
    }

    {:reply, :ok, %{state | investigations: new_investigations, statistics: new_stats}}
  end

  @impl true
  def handle_call({:get_aggregate, investigation_id}, _from, state) do
    case Map.get(state.investigations, investigation_id) do
      nil -> {:reply, {:error, :not_found}, state}
      aggregate -> {:reply, {:ok, build_aggregate_report(aggregate)}, state}
    end
  end

  @impl true
  def handle_call(:get_summary, _from, state) do
    summary = %{
      active_investigations: map_size(state.investigations),
      statistics: state.statistics,
      investigations:
        state.investigations
        |> Enum.into(%{}, fn {id, agg} ->
          {id, %{
            status: agg.status,
            total_results: agg.total_results,
            sources_completed: MapSet.size(agg.completed_sources),
            sources_expected: MapSet.size(agg.expected_sources),
            confidence_score: Float.round(agg.confidence_score, 3),
            last_updated: agg.last_updated
          }}
        end)
    }

    {:reply, summary, state}
  end

  @impl true
  def handle_call({:finalize_investigation, investigation_id}, _from, state) do
    case Map.get(state.investigations, investigation_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      aggregate ->
        finalized = %{
          aggregate
          | status: :finalized,
            confidence_score: calculate_final_confidence(aggregate)
        }

        new_investigations = Map.put(state.investigations, investigation_id, finalized)

        new_stats = %{
          state.statistics
          | total_investigations_finalized: state.statistics.total_investigations_finalized + 1
        }

        report = build_aggregate_report(finalized)

        broadcast_finalized(investigation_id, report)

        {:reply, {:ok, report}, %{state | investigations: new_investigations, statistics: new_stats}}
    end
  end

  @impl true
  def handle_cast({:add_result, investigation_id, source_name, result}, state) do
    pending = Map.get(state.pending_results, investigation_id, [])
    new_pending_entry = %{source: source_name, result: result, received_at: System.monotonic_time(:millisecond)}
    new_pending = Map.put(state.pending_results, investigation_id, [new_pending_entry | pending])

    new_stats = %{
      state.statistics
      | total_results_received: state.statistics.total_results_received + 1
    }

    {:noreply, %{state | pending_results: new_pending, statistics: new_stats}}
  end

  @impl true
  def handle_info(:flush_pending, state) do
    new_state = flush_all_pending(state)
    schedule_flush()
    {:noreply, new_state}
  end

  # --- Private implementation ---

  defp flush_all_pending(state) do
    Enum.reduce(state.pending_results, state, fn {investigation_id, pending_results}, acc_state ->
      case Map.get(acc_state.investigations, investigation_id) do
        nil ->
          # Auto-initialize investigation if not tracked
          auto_init = %{
            investigation_id: investigation_id,
            expected_sources: MapSet.new(),
            completed_sources: MapSet.new(),
            failed_sources: MapSet.new(),
            results_by_source: %{},
            entities: %{},
            dedup_hashes: MapSet.new(),
            total_results: 0,
            confidence_score: 0.0,
            started_at: DateTime.utc_now() |> DateTime.truncate(:second),
            last_updated: DateTime.utc_now() |> DateTime.truncate(:second),
            status: :collecting
          }

          merge_pending_into_aggregate(acc_state, investigation_id, auto_init, pending_results)

        aggregate ->
          merge_pending_into_aggregate(acc_state, investigation_id, aggregate, pending_results)
      end
    end)
    |> Map.put(:pending_results, %{})
  end

  defp merge_pending_into_aggregate(state, investigation_id, aggregate, pending_results) do
    {updated_aggregate, dedup_count} =
      Enum.reduce(pending_results, {aggregate, 0}, fn pending, {agg, dedup_acc} ->
        result_hash = compute_result_hash(pending.source, pending.result)

        if MapSet.member?(agg.dedup_hashes, result_hash) do
          {agg, dedup_acc + 1}
        else
          normalized = normalize_result(pending.source, pending.result)

          source_results = Map.get(agg.results_by_source, pending.source, [])

          capped_results =
            if length(source_results) < @max_results_per_investigation do
              [normalized | source_results]
            else
              source_results
            end

          new_entities = extract_entities(normalized, agg.entities)

          updated = %{
            agg
            | results_by_source: Map.put(agg.results_by_source, pending.source, capped_results),
              dedup_hashes: MapSet.put(agg.dedup_hashes, result_hash),
              entities: new_entities,
              total_results: agg.total_results + 1,
              last_updated: DateTime.utc_now() |> DateTime.truncate(:second),
              confidence_score: recalculate_confidence(agg)
          }

          {updated, dedup_acc}
        end
      end)

    new_investigations = Map.put(state.investigations, investigation_id, updated_aggregate)

    new_stats = %{
      state.statistics
      | total_results_deduplicated: state.statistics.total_results_deduplicated + dedup_count
    }

    # Broadcast incremental update
    if updated_aggregate.total_results > aggregate.total_results do
      broadcast_update(investigation_id, updated_aggregate)
    end

    %{state | investigations: new_investigations, statistics: new_stats}
  end

  defp normalize_result(source_name, result) do
    %{
      source: source_name,
      data: result,
      normalized_at: DateTime.utc_now() |> DateTime.truncate(:second),
      category: categorize_source(source_name),
      data_types: detect_data_types(result)
    }
  end

  defp categorize_source(source_name) do
    cond do
      source_name in ["whois", "dns_records", "certificate_transparency"] -> :technical
      source_name in ["haveibeenpwned", "dehashed"] -> :security
      source_name in ["ares_cz", "justice_cz", "isir_cz"] -> :legal
      source_name in ["linkedin", "facebook_graph", "twitter"] -> :social
      source_name in ["hunter_io", "clearbit", "fullcontact", "pipl"] -> :identity
      source_name in ["shodan", "censys"] -> :infrastructure
      true -> :general
    end
  end

  defp detect_data_types(result) when is_map(result) do
    types = []

    types = if Map.has_key?(result, :email) or Map.has_key?(result, "email"), do: [:email | types], else: types
    types = if Map.has_key?(result, :domain) or Map.has_key?(result, "domain"), do: [:domain | types], else: types
    types = if Map.has_key?(result, :ip) or Map.has_key?(result, "ip"), do: [:ip_address | types], else: types
    types = if Map.has_key?(result, :breaches) or Map.has_key?(result, "breaches"), do: [:breach_data | types], else: types
    types = if Map.has_key?(result, :ico) or Map.has_key?(result, "ico"), do: [:business_record | types], else: types

    if types == [], do: [:raw_data], else: types
  end

  defp detect_data_types(_result), do: [:raw_data]

  defp extract_entities(normalized_result, existing_entities) do
    data = normalized_result.data
    source = normalized_result.source

    entities = existing_entities

    entities =
      case extract_value(data, [:email, "email"]) do
        nil -> entities
        email -> add_entity(entities, :email, email, source)
      end

    entities =
      case extract_value(data, [:domain, "domain"]) do
        nil -> entities
        domain -> add_entity(entities, :domain, domain, source)
      end

    entities =
      case extract_value(data, [:name, "name"]) do
        nil -> entities
        name -> add_entity(entities, :name, name, source)
      end

    entities =
      case extract_value(data, [:ico, "ico"]) do
        nil -> entities
        ico -> add_entity(entities, :business_id, ico, source)
      end

    entities
  end

  defp extract_value(map, keys) when is_map(map) do
    Enum.find_value(keys, fn key -> Map.get(map, key) end)
  end

  defp extract_value(_data, _keys), do: nil

  defp add_entity(entities, type, value, source) do
    key = "#{type}:#{String.downcase(to_string(value))}"

    existing = Map.get(entities, key, %{
      type: type,
      value: value,
      sources: MapSet.new(),
      first_seen: DateTime.utc_now() |> DateTime.truncate(:second),
      occurrence_count: 0
    })

    updated = %{
      existing
      | sources: MapSet.put(existing.sources, source),
        occurrence_count: existing.occurrence_count + 1
    }

    Map.put(entities, key, updated)
  end

  defp compute_result_hash(source_name, result) do
    payload = :erlang.term_to_binary({source_name, result})
    :crypto.hash(:sha256, payload) |> Base.encode16(case: :lower) |> binary_part(0, 32)
  end

  defp recalculate_confidence(aggregate) do
    source_count = map_size(aggregate.results_by_source)
    expected_count = max(MapSet.size(aggregate.expected_sources), 1)
    entity_count = map_size(aggregate.entities)

    source_coverage = min(1.0, source_count / expected_count)

    multi_source_entities =
      aggregate.entities
      |> Enum.count(fn {_key, entity} -> MapSet.size(entity.sources) > 1 end)

    corroboration = if entity_count > 0, do: min(1.0, multi_source_entities / entity_count), else: 0.0

    result_depth = min(1.0, aggregate.total_results / 10.0)

    source_coverage * 0.4 + corroboration * 0.35 + result_depth * 0.25
  end

  defp calculate_final_confidence(aggregate) do
    base = recalculate_confidence(aggregate)

    completed_ratio =
      if MapSet.size(aggregate.expected_sources) > 0 do
        MapSet.size(aggregate.completed_sources) / MapSet.size(aggregate.expected_sources)
      else
        1.0
      end

    failed_penalty =
      if MapSet.size(aggregate.expected_sources) > 0 do
        MapSet.size(aggregate.failed_sources) / MapSet.size(aggregate.expected_sources) * 0.2
      else
        0.0
      end

    min(1.0, base * completed_ratio - failed_penalty)
  end

  defp build_aggregate_report(aggregate) do
    %{
      investigation_id: aggregate.investigation_id,
      status: aggregate.status,
      total_results: aggregate.total_results,
      sources: %{
        expected: MapSet.to_list(aggregate.expected_sources),
        completed: MapSet.to_list(aggregate.completed_sources),
        failed: MapSet.to_list(aggregate.failed_sources),
        active: MapSet.to_list(
          MapSet.difference(
            aggregate.expected_sources,
            MapSet.union(aggregate.completed_sources, aggregate.failed_sources)
          )
        )
      },
      entities: format_entities(aggregate.entities),
      confidence_score: Float.round(aggregate.confidence_score, 3),
      categories:
        aggregate.results_by_source
        |> Enum.map(fn {source, _results} -> categorize_source(source) end)
        |> Enum.uniq(),
      started_at: aggregate.started_at,
      last_updated: aggregate.last_updated
    }
  end

  defp format_entities(entities) do
    entities
    |> Enum.map(fn {_key, entity} ->
      %{
        type: entity.type,
        value: entity.value,
        source_count: MapSet.size(entity.sources),
        sources: MapSet.to_list(entity.sources),
        occurrence_count: entity.occurrence_count,
        multi_source_confirmed: MapSet.size(entity.sources) > 1
      }
    end)
    |> Enum.sort_by(fn e -> {-e.source_count, -e.occurrence_count} end)
  end

  defp broadcast_update(investigation_id, aggregate) do
    Phoenix.PubSub.broadcast(
      PrismaticTrinityNexus.PubSub,
      "osint_results:#{investigation_id}",
      {:aggregate_updated, investigation_id, %{
        total_results: aggregate.total_results,
        confidence_score: Float.round(aggregate.confidence_score, 3),
        entity_count: map_size(aggregate.entities)
      }}
    )
  end

  defp broadcast_finalized(investigation_id, report) do
    Phoenix.PubSub.broadcast(
      PrismaticTrinityNexus.PubSub,
      "osint_results:#{investigation_id}",
      {:aggregation_finalized, investigation_id, report}
    )
  end

  defp schedule_flush do
    Process.send_after(self(), :flush_pending, @flush_interval)
  end
end
