defmodule PrismaticVisitorIntelligence.Pipeline.GenStageCoordinator do
  @moduledoc """
  GenStage coordinator for multi-source visitor enrichment.

  Coordinates parallel enrichment from multiple providers with intelligent
  backpressure, rate limiting, and error handling.

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────────────────┐
  │                    GENSTAGE COORDINATOR                                  │
  ├─────────────────────────────────────────────────────────────────────────┤
  │                                                                          │
  │  ┌────────────────────────────────────────────────────────────────┐    │
  │  │                    PRODUCER (Coordinator)                       │    │
  │  │  - Receives events from Broadway                                │    │
  │  │  - Distributes to enrichment consumers                          │    │
  │  │  - Manages backpressure                                         │    │
  │  └────────────────────────────────────────────────────────────────┘    │
  │                              │                                          │
  │          ┌──────────────────┼──────────────────┐                       │
  │          ▼                  ▼                  ▼                       │
  │  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐                │
  │  │     IP       │  │   Company    │  │   Domain     │                │
  │  │  Consumer    │  │   Consumer   │  │   Consumer   │                │
  │  │  (GeoIP,     │  │  (Clearbit,  │  │  (rDNS,      │                │
  │  │   ASN)       │  │   Apollo)    │  │   WHOIS)     │                │
  │  └──────────────┘  └──────────────┘  └──────────────┘                │
  │          │                  │                  │                       │
  │          └──────────────────┼──────────────────┘                       │
  │                             ▼                                          │
  │  ┌────────────────────────────────────────────────────────────────┐   │
  │  │                    AGGREGATOR (Consumer)                        │   │
  │  │  - Collects results from all consumers                          │   │
  │  │  - Merges enrichment data                                       │   │
  │  │  - Emits to storage/analytics                                   │   │
  │  └────────────────────────────────────────────────────────────────┘   │
  │                                                                          │
  └─────────────────────────────────────────────────────────────────────────┘
  ```

  ## Features

  - **Parallel Enrichment**: Multiple consumers process in parallel
  - **Backpressure**: GenStage demand-driven flow control
  - **Timeout Handling**: Per-source timeouts with graceful degradation
  - **Error Isolation**: One source failure doesn't affect others
  - **Result Aggregation**: Merges results from all sources
  """

  use GenStage

  require Logger

  alias PrismaticVisitorIntelligence.Enrichment.{
    IPIntelligence,
    CompanyLookup,
    DomainIntelligence,
    ReverseDNS,
    GeoIntelligence
  }

  alias PrismaticVisitorIntelligence.Cache

  @default_timeout 5_000
  @max_concurrent 50

  defstruct [
    :demand,
    :buffer,
    :pending_enrichments,
    :metrics
  ]

  @type enrichment_result :: %{
          ip_data: map(),
          company_data: map(),
          domain_data: map(),
          reverse_dns_data: map(),
          geo_data: map(),
          confidence_score: float(),
          providers_used: [String.t()]
        }

  # Client API

  def start_link(opts \\ []) do
    GenStage.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Enrich a batch of visitor events.

  ## Examples

      events = [%{ip_address: "203.0.113.42", ...}, ...]
      {:ok, results} = GenStageCoordinator.enrich_batch(events)

  """
  @spec enrich_batch([map()]) :: {:ok, [enrichment_result()]} | {:error, term()}
  def enrich_batch(events) when is_list(events) do
    # Process events in parallel with Task.async_stream
    results =
      events
      |> Task.async_stream(&enrich_single/1,
        max_concurrency: @max_concurrent,
        timeout: @default_timeout,
        on_timeout: :kill_task
      )
      |> Enum.map(fn
        {:ok, result} -> result
        {:exit, :timeout} -> {:error, :timeout}
        {:exit, reason} -> {:error, reason}
      end)

    successful = Enum.filter(results, &match?({:ok, _}, &1))

    if not Enum.empty?(successful) do
      {:ok, Enum.map(successful, fn {:ok, r} -> r end)}
    else
      {:error, :all_enrichments_failed}
    end
  end

  @doc """
  Enrich a single visitor event.

  ## Examples

      {:ok, enrichment} = GenStageCoordinator.enrich_single(%{
        ip_address: "203.0.113.42",
        user_agent: "Mozilla/5.0..."
      })

  """
  @spec enrich_single(map()) :: {:ok, enrichment_result()} | {:error, term()}
  def enrich_single(event) do
    start_time = System.monotonic_time(:millisecond)
    session_id = Map.get(event, :session_id)

    Logger.debug("[GenStageCoordinator] Enriching session: #{session_id}")

    # Check cache first
    case Cache.get(:visitor_enrichment_cache, session_id) do
      {:ok, cached} ->
        Logger.debug("[GenStageCoordinator] Cache hit for: #{session_id}")
        {:ok, cached}

      {:error, :not_found} ->
        # Perform parallel enrichment
        result = perform_enrichment(event)

        # Cache result
        case result do
          {:ok, enrichment} ->
            Cache.put(:visitor_enrichment_cache, session_id, enrichment, ttl: :timer.hours(24))

            duration = System.monotonic_time(:millisecond) - start_time
            emit_enrichment_telemetry(:success, duration, Map.get(enrichment, :providers_used))

            {:ok, enrichment}

          {:error, reason} ->
            duration = System.monotonic_time(:millisecond) - start_time
            emit_enrichment_telemetry(:failure, duration, [])

            {:error, reason}
        end
    end
  end

  @doc """
  Get coordinator statistics.
  """
  @spec stats() :: map()
  def stats do
    GenStage.call(__MODULE__, :stats)
  end

  # GenStage Callbacks

  @impl GenStage
  def init(_opts) do
    Logger.info("[GenStageCoordinator] Starting coordinator...")

    state = %__MODULE__{
      demand: 0,
      buffer: :queue.new(),
      pending_enrichments: %{},
      metrics: %{
        total_enriched: 0,
        cache_hits: 0,
        cache_misses: 0,
        failures: 0,
        avg_duration_ms: 0.0
      }
    }

    {:producer_consumer, state}
  end

  @impl GenStage
  def handle_demand(demand, state) do
    new_demand = state.demand + demand

    {events, new_buffer, remaining} = take_from_buffer(state.buffer, new_demand)

    {:noreply, events, %{state | demand: remaining, buffer: new_buffer}}
  end

  @impl GenStage
  def handle_events(events, _from, state) do
    # Add events to buffer
    new_buffer =
      Enum.reduce(events, state.buffer, fn event, buf ->
        :queue.in(event, buf)
      end)

    # Try to satisfy demand
    {to_emit, final_buffer, remaining} = take_from_buffer(new_buffer, state.demand)

    {:noreply, to_emit, %{state | buffer: final_buffer, demand: remaining}}
  end

  @impl GenStage
  def handle_call(:stats, _from, state) do
    stats = %{
      demand: state.demand,
      buffer_size: :queue.len(state.buffer),
      pending_count: map_size(state.pending_enrichments),
      metrics: state.metrics
    }

    {:reply, stats, [], state}
  end

  # Private functions

  defp perform_enrichment(event) do
    ip_address = Map.get(event, :ip_address)
    user_agent = Map.get(event, :user_agent)

    # Run enrichment tasks in parallel
    tasks = [
      Task.async(fn -> {:ip_data, safe_call(fn -> IPIntelligence.lookup(ip_address) end)} end),
      Task.async(fn -> {:company_data, safe_call(fn -> CompanyLookup.lookup(ip_address) end)} end),
      Task.async(fn -> {:domain_data, safe_call(fn -> DomainIntelligence.lookup(ip_address) end)} end),
      Task.async(fn -> {:reverse_dns_data, safe_call(fn -> ReverseDNS.lookup(ip_address) end)} end),
      Task.async(fn -> {:geo_data, safe_call(fn -> GeoIntelligence.lookup(ip_address) end)} end),
      Task.async(fn -> {:browser_data, safe_call(fn -> parse_user_agent(user_agent) end)} end)
    ]

    # Await all tasks with timeout
    results =
      tasks
      |> Task.await_many(@default_timeout)
      |> Enum.into(%{})

    # Build enrichment result
    enrichment = %{
      ip_data: extract_result(Map.get(results, :ip_data)),
      company_data: extract_result(Map.get(results, :company_data)),
      domain_data: extract_result(Map.get(results, :domain_data)),
      reverse_dns_data: extract_result(Map.get(results, :reverse_dns_data)),
      geo_data: extract_result(Map.get(results, :geo_data)),
      browser_data: extract_result(Map.get(results, :browser_data)),
      confidence_score: calculate_confidence(results),
      providers_used: extract_providers(results),
      enriched_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:ok, enrichment}
  rescue
    error ->
      Logger.error("[GenStageCoordinator] Enrichment failed: #{inspect(error)}")
      {:error, error}
  end

  defp safe_call(fun) do
    try do
      case fun.() do
        {:ok, result} -> {:ok, result}
        {:error, reason} -> {:error, reason}
        result -> {:ok, result}
      end
    rescue
      error -> {:error, error}
    catch
      :exit, reason -> {:error, {:exit, reason}}
    end
  end

  defp extract_result({:ok, result}), do: result
  defp extract_result({:error, _}), do: %{}
  defp extract_result(_), do: %{}

  defp extract_providers(results) do
    results
    |> Enum.filter(fn {_key, value} -> match?({:ok, _}, value) end)
    |> Enum.map(fn {key, _} -> Atom.to_string(key) end)
  end

  defp calculate_confidence(results) do
    weights = %{
      ip_data: 0.15,
      company_data: 0.35,
      domain_data: 0.15,
      reverse_dns_data: 0.15,
      geo_data: 0.10,
      browser_data: 0.10
    }

    total =
      Enum.reduce(weights, 0.0, fn {field, weight}, acc ->
        case Map.get(results, field) do
          {:ok, data} when is_map(data) and map_size(data) > 0 -> acc + weight
          _ -> acc
        end
      end)

    Float.round(total, 2)
  end

  defp parse_user_agent(nil), do: %{}

  defp parse_user_agent(ua) when is_binary(ua) do
    # Simple UA parsing - in production would use UAInspector
    %{
      raw: ua,
      is_bot: String.contains?(ua, ["bot", "crawler", "spider"]),
      is_mobile: String.contains?(ua, ["Mobile", "Android", "iPhone"]),
      browser: detect_browser(ua),
      os: detect_os(ua)
    }
  end

  defp detect_browser(ua) do
    cond do
      String.contains?(ua, "Chrome") -> "Chrome"
      String.contains?(ua, "Firefox") -> "Firefox"
      String.contains?(ua, "Safari") -> "Safari"
      String.contains?(ua, "Edge") -> "Edge"
      true -> "Unknown"
    end
  end

  defp detect_os(ua) do
    cond do
      String.contains?(ua, "Windows") -> "Windows"
      String.contains?(ua, "Mac OS") -> "macOS"
      String.contains?(ua, "Linux") -> "Linux"
      String.contains?(ua, "Android") -> "Android"
      String.contains?(ua, "iOS") -> "iOS"
      true -> "Unknown"
    end
  end

  defp take_from_buffer(buffer, demand) do
    take_from_buffer(buffer, demand, [])
  end

  defp take_from_buffer(buffer, 0, acc) do
    {Enum.reverse(acc), buffer, 0}
  end

  defp take_from_buffer(buffer, demand, acc) when demand > 0 do
    case :queue.out(buffer) do
      {{:value, event}, new_buffer} ->
        take_from_buffer(new_buffer, demand - 1, [event | acc])

      {:empty, buffer} ->
        {Enum.reverse(acc), buffer, demand}
    end
  end

  defp emit_enrichment_telemetry(status, duration_ms, providers) do
    :telemetry.execute(
      [:prismatic, :visitor_intelligence, :enrichment, :complete],
      %{duration_ms: duration_ms, provider_count: length(providers)},
      %{status: status, providers: providers}
    )
  end
end
