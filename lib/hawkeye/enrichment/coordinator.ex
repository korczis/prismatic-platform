defmodule Hawkeye.Enrichment.Coordinator do
  @moduledoc """
  Coordinates enrichment operations across multiple providers.

  Handles:
  - Parallel enrichment across multiple data types
  - Smart caching and deduplication
  - Result aggregation and confidence scoring
  - Enrichment waterfall (progressive enhancement)
  """

  use GenServer
  require Logger

  alias Hawkeye.Enrichment.Providers.Registry

  defstruct [
    :registry,
    :cache,
    :metrics,
    :config
  ]

  # Client API

  @doc """
  Start the enrichment coordinator.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Perform full enrichment on a visitor session.

  Enriches IP, domain, company, and person data in an optimized waterfall.
  """
  @spec enrich_visitor(map(), keyword()) :: {:ok, map()} | {:error, term()}
  def enrich_visitor(visitor_data, opts \\ []) do
    GenServer.call(__MODULE__, {:enrich_visitor, visitor_data, opts}, :timer.seconds(30))
  end

  @doc """
  Enrich a specific data point.
  """
  @spec enrich(atom(), term(), keyword()) :: {:ok, map()} | {:error, term()}
  def enrich(type, data, opts \\ []) do
    GenServer.call(__MODULE__, {:enrich, type, data, opts}, :timer.seconds(15))
  end

  @doc """
  Batch enrich multiple entities.
  """
  @spec batch_enrich(atom(), list(), keyword()) :: {:ok, list()} | {:error, term()}
  def batch_enrich(type, entities, opts \\ []) do
    GenServer.call(__MODULE__, {:batch_enrich, type, entities, opts}, :timer.seconds(60))
  end

  @doc """
  Get enrichment statistics.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 5_000)
  end

  # Server callbacks

  @impl true
  def init(opts) do
    state = %__MODULE__{
      registry: opts[:registry] || Registry,
      cache: init_cache(opts),
      metrics: init_metrics(),
      config: build_config(opts)
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:enrich_visitor, visitor_data, opts}, _from, state) do
    result = perform_visitor_enrichment(visitor_data, opts, state)
    new_state = update_metrics(state, result)
    {:reply, result, new_state}
  end

  @impl true
  def handle_call({:enrich, type, data, opts}, _from, state) do
    result = perform_single_enrichment(type, data, opts, state)
    new_state = update_metrics(state, result)
    {:reply, result, new_state}
  end

  @impl true
  def handle_call({:batch_enrich, type, entities, opts}, _from, state) do
    result = perform_batch_enrichment(type, entities, opts, state)
    new_state = update_metrics(state, result)
    {:reply, result, new_state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats = build_stats(state)
    {:reply, stats, state}
  end

  # Private functions

  defp perform_visitor_enrichment(visitor_data, opts, state) do
    start_time = System.monotonic_time(:millisecond)

    # Build enrichment pipeline based on available data
    pipeline = build_enrichment_pipeline(visitor_data)

    # Execute pipeline with progressive enhancement
    enriched_data =
      Enum.reduce(pipeline, visitor_data, fn {type, extractor}, acc ->
        case extractor.(acc) do
          nil ->
            acc

          data ->
            case perform_single_enrichment(type, data, opts, state) do
              {:ok, enrichment} ->
                merge_enrichment(acc, type, enrichment)

              {:error, reason} ->
                Logger.warning("Failed to enrich #{type}: #{inspect(reason)}")
                acc
            end
        end
      end)

    duration_ms = System.monotonic_time(:millisecond) - start_time

    enriched_data_with_metadata =
      enriched_data
      |> Map.put(:enrichment_complete, true)
      |> Map.put(:enrichment_duration_ms, duration_ms)
      |> Map.put(:enrichment_timestamp, DateTime.utc_now())
      |> calculate_composite_confidence()

    {:ok, enriched_data_with_metadata}
  end

  defp perform_single_enrichment(type, data, opts, state) do
    # Check cache first
    cache_key = build_cache_key(type, data)

    case get_from_cache(state.cache, cache_key) do
      {:ok, cached_result} ->
        Logger.debug("Cache hit for #{type}: #{inspect(data)}")
        {:ok, cached_result}

      :miss ->
        # Perform actual enrichment
        result = Registry.enrich_with_fallback(type, data, opts)

        case result do
          {:ok, enriched} = success ->
            # Cache successful results
            put_in_cache(state.cache, cache_key, enriched, state.config.cache_ttl)
            success

          error ->
            error
        end
    end
  end

  defp perform_batch_enrichment(type, entities, opts, state) do
    # Deduplicate entities
    unique_entities = Enum.uniq(entities)

    # Check cache for all entities
    {cached, uncached} = partition_by_cache(unique_entities, type, state.cache)

    # Enrich uncached entities
    newly_enriched =
      if uncached == [] do
        []
      else
        case Registry.enrich_with_fallback(:batch, {type, uncached}, opts) do
          {:ok, results} ->
            # Cache new results
            Enum.each(results, fn %{entity: entity, result: {:ok, data}} ->
              cache_key = build_cache_key(type, entity)
              put_in_cache(state.cache, cache_key, data, state.config.cache_ttl)
            end)
            results

          {:error, _} ->
            []
        end
      end

    # Combine cached and newly enriched results
    all_results = cached ++ newly_enriched

    # Map back to original order
    ordered_results =
      Enum.map(entities, fn entity ->
        Enum.find(all_results, fn
          %{entity: ^entity} -> true
          _ -> false
        end) || %{entity: entity, result: {:error, :not_found}, duration_ms: 0}
      end)

    {:ok, ordered_results}
  end

  defp build_enrichment_pipeline(visitor_data) do
    [
      {:ip, &Map.get(&1, :ip_address)},
      {:domain, &extract_domain(&1)},
      {:company, &extract_company_data(&1)},
      {:person, &extract_person_data(&1)}
    ]
  end

  defp extract_domain(data) do
    cond do
      domain = Map.get(data, :domain) -> domain
      email = Map.get(data, :email) -> extract_domain_from_email(email)
      referrer = Map.get(data, :referrer) -> extract_domain_from_url(referrer)
      true -> nil
    end
  end

  defp extract_company_data(data) do
    cond do
      company = Map.get(data, :company) -> company
      domain = extract_domain(data) -> %{domain: domain}
      true -> nil
    end
  end

  defp extract_person_data(data) do
    cond do
      person = Map.get(data, :person) -> person
      email = Map.get(data, :email) -> %{email: email}
      true -> nil
    end
  end

  defp extract_domain_from_email(email) do
    case String.split(email, "@") do
      [_, domain] -> domain
      _ -> nil
    end
  end

  defp extract_domain_from_url(url) do
    case URI.parse(url) do
      %URI{host: host} when is_binary(host) -> host
      _ -> nil
    end
  end

  defp merge_enrichment(data, type, enrichment) do
    key =
      case type do
        :ip -> :geo_enrichment
        :domain -> :domain_enrichment
        :company -> :company_enrichment
        :person -> :person_enrichment
        _ -> :"#{type}_enrichment"
      end

    Map.put(data, key, enrichment)
  end

  defp calculate_composite_confidence(data) do
    enrichments = [
      Map.get(data, :geo_enrichment),
      Map.get(data, :domain_enrichment),
      Map.get(data, :company_enrichment),
      Map.get(data, :person_enrichment)
    ]

    confidences =
      enrichments
      |> Enum.reject(&is_nil/1)
      |> Enum.map(fn enrichment -> Map.get(enrichment, :confidence, 0.0) end)

    composite_confidence =
      case confidences do
        [] -> 0.0
        scores -> Enum.sum(scores) / length(scores)
      end

    Map.put(data, :composite_confidence, Float.round(composite_confidence, 3))
  end

  defp build_cache_key(type, data) do
    data_hash =
      :crypto.hash(:sha256, :erlang.term_to_binary(data))
      |> Base.encode16(case: :lower)

    "#{type}:#{data_hash}"
  end

  defp get_from_cache(cache, key) do
    case :ets.lookup(cache, key) do
      [{^key, value, expiry}] ->
        if DateTime.compare(DateTime.utc_now(), expiry) == :lt do
          {:ok, value}
        else
          :ets.delete(cache, key)
          :miss
        end

      [] ->
        :miss
    end
  end

  defp put_in_cache(cache, key, value, ttl_seconds) do
    expiry = DateTime.add(DateTime.utc_now(), ttl_seconds, :second)
    :ets.insert(cache, {key, value, expiry})
  end

  defp partition_by_cache(entities, type, cache) do
    Enum.reduce(entities, {[], []}, fn entity, {cached_acc, uncached_acc} ->
      cache_key = build_cache_key(type, entity)

      case get_from_cache(cache, cache_key) do
        {:ok, cached_result} ->
          result = %{entity: entity, result: {:ok, cached_result}, duration_ms: 0}
          {[result | cached_acc], uncached_acc}

        :miss ->
          {cached_acc, [entity | uncached_acc]}
      end
    end)
  end

  defp init_cache(opts) do
    cache_name = opts[:cache_name] || :enrichment_cache
    :ets.new(cache_name, [:set, :public, read_concurrency: true])
  end

  defp init_metrics do
    %{
      enrichments_total: 0,
      enrichments_success: 0,
      enrichments_failed: 0,
      cache_hits: 0,
      cache_misses: 0,
      total_duration_ms: 0,
      by_type: %{}
    }
  end

  defp build_config(opts) do
    %{
      cache_ttl: opts[:cache_ttl] || :timer.minutes(30),
      max_parallel: opts[:max_parallel] || 10,
      timeout: opts[:timeout] || :timer.seconds(15)
    }
  end

  defp update_metrics(state, result) do
    metrics = state.metrics

    updated_metrics =
      case result do
        {:ok, _} ->
          %{metrics |
            enrichments_total: metrics.enrichments_total + 1,
            enrichments_success: metrics.enrichments_success + 1
          }

        {:error, _} ->
          %{metrics |
            enrichments_total: metrics.enrichments_total + 1,
            enrichments_failed: metrics.enrichments_failed + 1
          }
      end

    %{state | metrics: updated_metrics}
  end

  defp build_stats(state) do
    metrics = state.metrics

    success_rate =
      if metrics.enrichments_total > 0 do
        Float.round(metrics.enrichments_success / metrics.enrichments_total * 100, 2)
      else
        0.0
      end

    cache_hit_rate =
      total_cache_ops = metrics.cache_hits + metrics.cache_misses

      if total_cache_ops > 0 do
        Float.round(metrics.cache_hits / total_cache_ops * 100, 2)
      else
        0.0
      end

    %{
      total_enrichments: metrics.enrichments_total,
      successful: metrics.enrichments_success,
      failed: metrics.enrichments_failed,
      success_rate: success_rate,
      cache_hits: metrics.cache_hits,
      cache_misses: metrics.cache_misses,
      cache_hit_rate: cache_hit_rate,
      average_duration_ms:
        if metrics.enrichments_total > 0 do
          Float.round(metrics.total_duration_ms / metrics.enrichments_total, 2)
        else
          0.0
        end,
      by_type: metrics.by_type
    }
  end
end
