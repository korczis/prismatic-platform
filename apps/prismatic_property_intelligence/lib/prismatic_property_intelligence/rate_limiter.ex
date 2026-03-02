defmodule PrismaticPropertyIntelligence.RateLimiter do
  @moduledoc """
  Rate limiter for API calls to external services.

  Implements token bucket algorithm with automatic replenishment.
  Prevents exceeding API rate limits and ensures fair usage.

  ## Configuration

      config :prismatic_property_intelligence, RateLimiter,
        cuzk_rate_limit: 30,  # requests per minute
        cuzk_burst: 5         # burst allowance

  """

  use GenServer
  use PrismaticCore.InvariantAnnotation

  invariant :rate_limit_non_negative,
    level: :L1,
    description: "Rate limit counters are always non-negative",
    verification: :test

  invariant :token_replenishment_bounded,
    level: :L1,
    description: "Token replenishment does not exceed maximum capacity",
    verification: :test

  require Logger

  @rate_limits %{
    cuzk: %{
      requests_per_minute: 30,
      burst: 5
    }
  }

  defmodule State do
    @moduledoc false

    defstruct buckets: %{}, config: %{}

    @type t :: %__MODULE__{
            buckets: map(),
            config: map()
          }
  end

  # Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Checks if a request can be made for the given service.

  ## Parameters

    * `service` - Service identifier (e.g., :cuzk)

  ## Returns

    * `:ok` - Request allowed
    * `{:error, :rate_limit_exceeded}` - Rate limit exceeded

  """
  @spec check_rate_limit(atom()) :: :ok | {:error, :rate_limit_exceeded}
  def check_rate_limit(service) do
    GenServer.call(__MODULE__, {:check, service}, 30_000)
  end

  @doc """
  Gets current rate limit status for a service.

  ## Returns

    * `{:ok, status}` - Current status including remaining requests

  """
  @spec get_status(atom()) :: {:ok, map()}
  def get_status(service) do
    GenServer.call(__MODULE__, {:status, service}, 30_000)
  end

  # Server callbacks

  @impl true
  @spec init(term()) :: {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  def init(_opts) do
    # Initialize buckets for all services
    buckets =
      @rate_limits
      |> Enum.map(fn {service, config} ->
        {service, %{
          tokens: config.requests_per_minute,
          max_tokens: config.requests_per_minute,
          burst: config.burst,
          last_refill: System.monotonic_time(:millisecond)
        }}
      end)
      |> Map.new()

    # Schedule periodic refill
    schedule_refill()

    {:ok, %State{buckets: buckets, config: @rate_limits}}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  def handle_call({:check, service}, _from, state) do
    case Map.get(state.buckets, service) do
      nil ->
        {:reply, {:error, :unknown_service}, state}

      bucket ->
        if bucket.tokens >= 1 do
          # Consume token
          updated_bucket = %{bucket | tokens: bucket.tokens - 1}
          updated_buckets = Map.put(state.buckets, service, updated_bucket)

          {:reply, :ok, %{state | buckets: updated_buckets}}
        else
          Logger.warning("Rate limit exceeded for service: #{service}")
          {:reply, {:error, :rate_limit_exceeded}, state}
        end
    end
  end

  @impl true
  def handle_call({:status, service}, _from, state) do
    case Map.get(state.buckets, service) do
      nil ->
        {:reply, {:error, :unknown_service}, state}

      bucket ->
        status = %{
          service: service,
          remaining_requests: bucket.tokens,
          max_requests: bucket.max_tokens,
          burst_capacity: bucket.burst,
          last_refill: bucket.last_refill
        }

        {:reply, {:ok, status}, state}
    end
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  def handle_info(:refill, state) do
    now = System.monotonic_time(:millisecond)

    updated_buckets =
      Enum.map(state.buckets, fn {service, bucket} ->
        elapsed_minutes = (now - bucket.last_refill) / 60_000.0
        refill_amount = elapsed_minutes * bucket.max_tokens

        new_tokens = min(bucket.tokens + refill_amount, bucket.max_tokens + bucket.burst)

        updated_bucket = %{bucket | tokens: new_tokens, last_refill: now}

        {service, updated_bucket}
      end)
      |> Map.new()

    schedule_refill()

    {:noreply, %{state | buckets: updated_buckets}}
  end

  # Private functions

  defp schedule_refill do
    # Refill every 10 seconds
    Process.send_after(self(), :refill, 10_000)
  end
end
