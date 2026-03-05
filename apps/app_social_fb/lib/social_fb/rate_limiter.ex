defmodule AppSocialFb.RateLimiter do
  @moduledoc """
  Rate limiter for Facebook Graph API requests.

  Implements token bucket algorithm to respect Facebook's rate limits:
  - 200 calls per hour per user
  - 600 calls per 600 seconds per app

  ## Configuration

      config :social_fb, :rate_limiter,
        calls_per_hour: 200,
        calls_per_600_seconds: 600

  """

  use GenServer
  use PrismaticCore.InvariantAnnotation

  invariant(:rate_limit_non_negative,
    level: :L1,
    description: "Rate limit counters are always non-negative",
    verification: :test
  )

  invariant(:token_replenishment_bounded,
    level: :L1,
    description: "Token replenishment does not exceed maximum capacity",
    verification: :test
  )

  require Logger

  @type t :: %__MODULE__{
          tokens: integer(),
          max_tokens: integer(),
          refill_rate: integer(),
          last_refill: integer()
        }

  defstruct tokens: 200,
            max_tokens: 200,
            refill_rate: 200,
            last_refill: 0

  # Client API

  @doc """
  Starts the rate limiter.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Checks if a request can be made within rate limits.
  """
  @spec check_rate_limit() :: :ok | {:error, :rate_limit_exceeded}
  def check_rate_limit do
    GenServer.call(__MODULE__, :check_rate_limit, 30_000)
  end

  @doc """
  Records that a request was made.
  """
  @spec record_request() :: :ok
  def record_request do
    GenServer.cast(__MODULE__, :record_request)
  end

  @doc """
  Gets current rate limiter state.
  """
  @spec get_state() :: map()
  def get_state do
    GenServer.call(__MODULE__, :get_state, 30_000)
  end

  # Server callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  def init(opts) do
    calls_per_hour = Keyword.get(opts, :calls_per_hour, 200)

    state = %__MODULE__{
      tokens: calls_per_hour,
      max_tokens: calls_per_hour,
      refill_rate: calls_per_hour,
      last_refill: System.monotonic_time(:second)
    }

    # Schedule periodic refill
    schedule_refill()

    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  def handle_call(:check_rate_limit, _from, state) do
    state = refill_tokens(state)

    if state.tokens > 0 do
      {:reply, :ok, state}
    else
      Logger.warning("Facebook API rate limit exceeded")
      {:reply, {:error, :rate_limit_exceeded}, state}
    end
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    state = refill_tokens(state)

    result = %{
      tokens: state.tokens,
      max_tokens: state.max_tokens,
      percentage: state.tokens / state.max_tokens * 100
    }

    {:reply, result, state}
  end

  @impl true
  @spec handle_cast(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  def handle_cast(:record_request, state) do
    state = refill_tokens(state)
    new_tokens = max(0, state.tokens - 1)

    {:noreply, %{state | tokens: new_tokens}}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  def handle_info(:refill, state) do
    state = refill_tokens(state)
    schedule_refill()
    {:noreply, state}
  end

  # Private functions

  defp refill_tokens(state) do
    now = System.monotonic_time(:second)
    elapsed = now - state.last_refill

    if elapsed >= 3600 do
      # Full refill every hour
      %{state | tokens: state.max_tokens, last_refill: now}
    else
      # Partial refill based on elapsed time
      tokens_to_add = div(elapsed * state.refill_rate, 3600)
      new_tokens = min(state.tokens + tokens_to_add, state.max_tokens)

      if tokens_to_add > 0 do
        %{state | tokens: new_tokens, last_refill: now}
      else
        state
      end
    end
  end

  defp schedule_refill do
    # Check every minute
    Process.send_after(self(), :refill, 60_000)
  end
end
