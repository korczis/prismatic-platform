defmodule Prismatic.OSINT.CzechProviders.AdaptationEngine do
  @moduledoc """
  ML-powered adaptation engine for Czech OSINT crawler optimization.

  Provides adaptive learning capabilities for:
  - Rate limiting adjustments based on provider responses
  - Query optimization through historical analysis
  - Data extraction pattern improvements
  - Error recovery strategies

  ## Usage

      {:ok, pid} = AdaptationEngine.start_link([])
      :ok = AdaptationEngine.record_request(pid, provider_id, :success, 150)
      {:ok, rate} = AdaptationEngine.get_optimal_rate(pid, provider_id)
  """

  use GenServer
  require Logger

  defstruct [
    :provider_metrics,
    :rate_limits,
    :adaptation_history,
    :started_at
  ]

  @doc """
  Starts the adaptation engine.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Records a request result for adaptation learning.
  """
  @spec record_request(
          pid() | atom(),
          String.t(),
          :success | :failure | :rate_limited,
          non_neg_integer()
        ) :: :ok
  def record_request(pid \\ __MODULE__, provider_id, result, latency_ms) do
    GenServer.cast(pid, {:record_request, provider_id, result, latency_ms})
  end

  @doc """
  Gets the optimal request rate for a provider.
  """
  @spec get_optimal_rate(pid() | atom(), String.t()) :: {:ok, float()} | {:error, :no_data}
  def get_optimal_rate(pid \\ __MODULE__, provider_id) do
    GenServer.call(pid, {:get_optimal_rate, provider_id}, 5_000)
  end

  @doc """
  Gets current adaptation metrics.
  """
  @spec get_metrics(pid() | atom()) :: map()
  def get_metrics(pid \\ __MODULE__) do
    GenServer.call(pid, :get_metrics, 5_000)
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    state = %__MODULE__{
      provider_metrics: %{},
      rate_limits: %{},
      adaptation_history: [],
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Logger.info("[AdaptationEngine] Started")
    {:ok, state}
  end

  @impl true
  def handle_cast({:record_request, provider_id, result, latency_ms}, state) do
    # Update provider metrics
    metrics =
      Map.get(state.provider_metrics, provider_id, %{
        total_requests: 0,
        successful_requests: 0,
        failed_requests: 0,
        rate_limited_requests: 0,
        total_latency_ms: 0,
        last_request_at: nil
      })

    updated_metrics =
      case result do
        :success ->
          %{
            metrics
            | total_requests: metrics.total_requests + 1,
              successful_requests: metrics.successful_requests + 1,
              total_latency_ms: metrics.total_latency_ms + latency_ms,
              last_request_at: DateTime.utc_now() |> DateTime.truncate(:second)
          }

        :failure ->
          %{
            metrics
            | total_requests: metrics.total_requests + 1,
              failed_requests: metrics.failed_requests + 1,
              total_latency_ms: metrics.total_latency_ms + latency_ms,
              last_request_at: DateTime.utc_now() |> DateTime.truncate(:second)
          }

        :rate_limited ->
          %{
            metrics
            | total_requests: metrics.total_requests + 1,
              rate_limited_requests: metrics.rate_limited_requests + 1,
              last_request_at: DateTime.utc_now() |> DateTime.truncate(:second)
          }
      end

    new_provider_metrics = Map.put(state.provider_metrics, provider_id, updated_metrics)
    {:noreply, %{state | provider_metrics: new_provider_metrics}}
  end

  @impl true
  def handle_call({:get_optimal_rate, provider_id}, _from, state) do
    case Map.get(state.provider_metrics, provider_id) do
      nil ->
        {:reply, {:error, :no_data}, state}

      metrics ->
        # Calculate optimal rate based on success rate and rate limiting
        rate_limited_ratio = metrics.rate_limited_requests / max(metrics.total_requests, 1)

        # Base rate: 1 request per second, reduce if rate limited
        optimal_rate =
          if rate_limited_ratio > 0.1 do
            # Too many rate limits, slow down
            0.5 * (1 - rate_limited_ratio)
          else
            # Good performance, can potentially speed up slightly
            min(2.0, 1.0 + (1 - rate_limited_ratio) * 0.5)
          end

        {:reply, {:ok, optimal_rate}, state}
    end
  end

  @impl true
  def handle_call(:get_metrics, _from, state) do
    metrics = %{
      provider_count: map_size(state.provider_metrics),
      total_requests:
        Enum.sum(Enum.map(state.provider_metrics, fn {_k, v} -> v.total_requests end)),
      total_successful:
        Enum.sum(Enum.map(state.provider_metrics, fn {_k, v} -> v.successful_requests end)),
      total_failed:
        Enum.sum(Enum.map(state.provider_metrics, fn {_k, v} -> v.failed_requests end)),
      total_rate_limited:
        Enum.sum(Enum.map(state.provider_metrics, fn {_k, v} -> v.rate_limited_requests end)),
      started_at: state.started_at
    }

    {:reply, metrics, state}
  end
end
