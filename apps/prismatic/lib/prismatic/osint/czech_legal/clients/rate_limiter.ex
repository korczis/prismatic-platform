defmodule Prismatic.OSINT.CzechLegal.Clients.RateLimiter do
  @moduledoc """
  Token bucket rate limiter with adaptive learning for Czech legal OSINT clients.

  Features:
  - Per-client rate limits with configurable token refill rates
  - Adaptive limit reduction on 429 (Too Many Requests) responses
  - ETS-based token storage for high-performance concurrent access
  - Telemetry integration for monitoring and alerting
  - Automatic token refill via GenServer

  ## Usage

      # Check if request is allowed
      case RateLimiter.check_rate(MyClient, {2, :second}) do
        :ok ->
          # Make request
          case do_request() do
            {:error, :rate_limited} ->
              RateLimiter.handle_rate_limit_hit(MyClient)
            result -> result
          end
        {:error, :rate_limited} ->
          # ARCHER SUPREME FIX: Use async waiting instead of blocking
          # Wait before retrying with receive/after pattern
          receive do
            :retry_now -> :ok
          after
            1000 -> :retry_after_delay
          end
      end

  ## Token Bucket Algorithm

  Each client has a bucket with a maximum capacity of tokens. Operations consume tokens.
  Tokens are refilled at a constant rate. If the bucket is empty, requests are denied.

  ## Request spacing

  `reserve/2` spaces the requests of one source `interval_ms` apart across
  every process of the VM. The sources are the clients that call
  `Base.rate_limit/2`: `CommercialRegister` (the public register) and `ISIR`.
  ISIR requests sent through `Prismatic.Registries.JusticeClient` (the due
  diligence pipeline, `CzechRegistryClient`) do not pass through here and are
  not spaced, against each other or against `ISIR`. The reservations are
  made one at a time inside this GenServer, so N callers that ask at once get
  waits of 0, d, 2d, ... `Prismatic.OSINT.CzechLegal.Clients.Base.rate_limit/2`
  is the caller. Before GitLab #2094 (item 12) the pause was taken in the
  calling process alone, so concurrent callers sent their requests together.

  A caller that dies before its slot comes never sends its request, so its
  slot is not held for it: the next reservation of that source may take it
  (GitLab #2115). A slot whose time has come stays held until one interval
  after it even if its caller dies then, because the request may be on the
  wire.

  ## Adaptive Learning

  When a 429 response is received, the rate limit is reduced by 20% to prevent
  further rate limit violations. The system learns from the server's feedback.

  ## Telemetry Events

  - `[:prismatic_osint, :rate_limit, :check]` - Emitted on every rate check
  - `[:prismatic_osint, :rate_limit, :allowed]` - Request allowed
  - `[:prismatic_osint, :rate_limit, :denied]` - Request denied
  - `[:prismatic_osint, :rate_limit, :adjusted]` - Rate limit adjusted after 429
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

  # Not :osint_rate_limits: PrismaticOsintCore.Infrastructure.RateLimiter owns
  # that name and stores 5-tuples there. Sharing it meant this module either
  # failed to start (the name was taken) or, through check_rate/2, wrote its
  # 4-tuples into the general table, whose refill then crashed with a
  # FunctionClauseError.
  @table_name :osint_czech_legal_rate_limits
  @default_bucket_size 10
  # 1 second
  @refill_interval 1000
  # Reduce by 20% on 429
  @adaptive_reduction_factor 0.8

  # Client API

  @doc """
  Start the rate limiter GenServer.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Check if a rate-limited operation is allowed for the given client.

  Returns `:ok` if allowed, `{:error, :rate_limited}` if denied, and
  `{:error, :rate_limiter_not_started}` when the limiter process (which owns the
  token table) is not running — the request is refused rather than sent
  unthrottled.

  ## Parameters

  - `client_module` - The module name of the client (e.g., `MyClient`)
  - `rate` - Tuple of `{requests, :second | :minute}` (e.g., `{2, :second}`)

  ## Example

      alias Prismatic.OSINT.CzechLegal.Clients.RateLimiter
      RateLimiter.check_rate(MyClient, {2, :second})
      # => :ok (first request initializes bucket)
      # => {:error, :rate_limited} (when tokens exhausted)
  """
  @spec check_rate(module(), {pos_integer(), :second | :minute}) ::
          :ok | {:error, :rate_limited | :rate_limiter_not_started}
  def check_rate(client_module, rate) do
    if table_ready?() do
      check_rate_in_table(client_module, rate)
    else
      Logger.warning("Rate limiter not started - refusing request for #{inspect(client_module)}")
      {:error, :rate_limiter_not_started}
    end
  rescue
    # The table dies with its owner: a limiter that stops between table_ready?/0 and the
    # lookup makes :ets raise ArgumentError, which is the same refusal, not a crash.
    ArgumentError -> {:error, :rate_limiter_not_started}
  end

  defp check_rate_in_table(client_module, {requests, unit}) do
    client_key = client_to_key(client_module)
    # Each operation costs 1 token
    cost = 1

    start_time = System.monotonic_time(:microsecond)

    result =
      case :ets.lookup(@table_name, client_key) do
        [{^client_key, tokens, _max_tokens, _refill_rate}] when tokens >= cost ->
          # Consume token
          :ets.update_element(@table_name, client_key, {2, tokens - cost})
          :ok

        [{^client_key, _tokens, _max_tokens, _refill_rate}] ->
          # Not enough tokens
          {:error, :rate_limited}

        [] ->
          # First request for this client - initialize bucket
          initialize_client(client_module, {requests, unit})
          :ok
      end

    duration = System.monotonic_time(:microsecond) - start_time

    # Emit telemetry - determine result status
    result_status =
      case result do
        :ok -> :allowed
        {:error, _} -> :denied
      end

    :telemetry.execute(
      [:prismatic_osint, :rate_limit, :check],
      %{duration: duration},
      %{client: client_module, result: result_status}
    )

    case result do
      :ok ->
        :telemetry.execute(
          [:prismatic_osint, :rate_limit, :allowed],
          %{tokens_consumed: cost},
          %{client: client_module}
        )

      {:error, :rate_limited} ->
        :telemetry.execute(
          [:prismatic_osint, :rate_limit, :denied],
          %{},
          %{client: client_module}
        )
    end

    result
  end

  @doc """
  Reserve the next request slot of `source`.

  Slots of one source are `interval_ms` apart, whichever process reserved the
  previous one; distinct sources do not wait for each other. Returns
  `{:ok, wait_ms}`: the caller sends its request `wait_ms` from now. Without
  the limiter process the answer is `{:error, :rate_limiter_not_started}`,
  never an unspaced request.

  The slot belongs to the calling process. If that process dies before the
  slot comes, the slot is free again for the next caller of `source`.

  ## Example

      alias Prismatic.OSINT.CzechLegal.Clients.RateLimiter
      RateLimiter.reserve(MyClient, 2_000)
      # => {:ok, 0} (the first request goes now)
      RateLimiter.reserve(MyClient, 2_000)
      # => {:ok, 2000} (the next one two seconds after it)
  """
  @spec reserve(term(), non_neg_integer()) ::
          {:ok, non_neg_integer()}
          | {:error, :rate_limiter_not_started | {:rate_limiter_unavailable, term()}}
  def reserve(source, interval_ms) when is_integer(interval_ms) and interval_ms >= 0 do
    GenServer.call(__MODULE__, {:reserve, source, interval_ms}, 30_000)
  catch
    # Not registered: the limiter was never started or has stopped.
    :exit, {:noproc, _call} -> {:error, :rate_limiter_not_started}
    # Registered but did not answer (stopped mid-call, timed out).
    :exit, reason -> {:error, {:rate_limiter_unavailable, reason}}
  end

  @doc """
  Get statistics for a specific client's rate limiting.

  Returns current token count, max tokens, and refill rate.

  ## Example

      alias Prismatic.OSINT.CzechLegal.Clients.RateLimiter
      RateLimiter.get_stats(MyClient)
      # => {:ok, %{tokens: 8, max_tokens: 10, refill_rate: 2, refill_unit: :second}}
  """
  @spec get_stats(module()) :: {:ok, map()} | {:error, :not_found | :rate_limiter_not_started}
  def get_stats(client_module) do
    client_key = client_to_key(client_module)

    if table_ready?() do
      case :ets.lookup(@table_name, client_key) do
        [{^client_key, tokens, max_tokens, refill_rate}] ->
          {:ok,
           %{
             tokens: tokens,
             max_tokens: max_tokens,
             refill_rate: refill_rate,
             refill_unit: :second
           }}

        [] ->
          {:error, :not_found}
      end
    else
      {:error, :rate_limiter_not_started}
    end
  rescue
    # Same race as check_rate/2: the owner stopped after table_ready?/0 answered.
    ArgumentError -> {:error, :rate_limiter_not_started}
  end

  @doc """
  Configure rate limiting for a specific client.

  ## Options

  - `:rate` - Tuple of `{requests, :second | :minute}` (required)
  - `:bucket_size` - Maximum token capacity (default: 10)

  ## Example

      alias Prismatic.OSINT.CzechLegal.Clients.RateLimiter
      RateLimiter.configure(MyClient, rate: {5, :second}, bucket_size: 20)
      # => :ok
  """
  @spec configure(module(), keyword()) :: :ok
  def configure(client_module, opts) do
    GenServer.call(__MODULE__, {:configure, client_module, opts}, 30_000)
  end

  @doc """
  Handle a rate limit hit (429 response) by reducing the client's rate limit.

  This implements adaptive learning - when the server tells us we're going too fast,
  we automatically reduce our rate by 20% to prevent future violations.

  ## Example

      alias Prismatic.OSINT.CzechLegal.Clients.RateLimiter
      RateLimiter.handle_rate_limit_hit(MyClient)
      # => :ok (automatically reduces rate by 20%)
  """
  @spec handle_rate_limit_hit(module()) :: :ok
  def handle_rate_limit_hit(client_module) do
    GenServer.cast(__MODULE__, {:rate_limit_hit, client_module})
  end

  @doc """
  Reset rate limit for a client to its configured maximum.

  Useful for testing or manual intervention.
  """
  @spec reset(module()) :: :ok
  def reset(client_module) do
    GenServer.call(__MODULE__, {:reset, client_module}, 30_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    # Create ETS table for token storage
    :ets.new(@table_name, [
      :named_table,
      :public,
      :set,
      {:read_concurrency, true},
      {:write_concurrency, true},
      {:decentralized_counters, true}
    ])

    # Schedule periodic token refill
    schedule_refill()

    Logger.info("Rate limiter started with table #{@table_name}")

    # reservations: source => [{slot_ms, interval_ms, caller}], the slots of
    # that source that still space a request (see live_reservations/2).
    {:ok, %{reservations: %{}}}
  end

  @impl true
  def handle_call({:configure, client_module, opts}, _from, state) do
    rate = Keyword.fetch!(opts, :rate)
    bucket_size = Keyword.get(opts, :bucket_size, @default_bucket_size)

    initialize_client(client_module, rate, bucket_size)

    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:reserve, source, interval_ms}, {caller, _tag}, state) do
    now = System.monotonic_time(:millisecond)
    held = state.reservations |> Map.get(source, []) |> live_reservations(now)
    slot = first_free_slot(held, now, interval_ms)

    reservations = Map.put(state.reservations, source, [{slot, interval_ms, caller} | held])
    {:reply, {:ok, slot - now}, %{state | reservations: reservations}}
  end

  @impl true
  def handle_call({:reset, client_module}, _from, state) do
    client_key = client_to_key(client_module)

    case :ets.lookup(@table_name, client_key) do
      [{^client_key, _tokens, max_tokens, refill_rate}] ->
        :ets.insert(@table_name, {client_key, max_tokens, max_tokens, refill_rate})
        Logger.info("Reset rate limit for #{client_module} to #{max_tokens} tokens")

      [] ->
        Logger.warning("Cannot reset rate limit for #{client_module} - not configured")
    end

    {:reply, :ok, state}
  end

  @impl true
  def handle_cast({:rate_limit_hit, client_module}, state) do
    client_key = client_to_key(client_module)

    case :ets.lookup(@table_name, client_key) do
      [{^client_key, tokens, max_tokens, refill_rate}] ->
        # Reduce rate by 20%
        new_refill_rate = max(1, trunc(refill_rate * @adaptive_reduction_factor))
        new_max_tokens = max(1, trunc(max_tokens * @adaptive_reduction_factor))

        :ets.insert(@table_name, {client_key, tokens, new_max_tokens, new_refill_rate})

        Logger.warning(
          "Rate limit hit for #{client_module} - reducing rate from #{refill_rate}/s to #{new_refill_rate}/s, " <>
            "max tokens from #{max_tokens} to #{new_max_tokens}"
        )

        :telemetry.execute(
          [:prismatic_osint, :rate_limit, :adjusted],
          %{
            old_rate: refill_rate,
            new_rate: new_refill_rate,
            old_max: max_tokens,
            new_max: new_max_tokens
          },
          %{client: client_module}
        )

      [] ->
        Logger.warning("Rate limit hit for #{client_module} but no config found")
    end

    {:noreply, state}
  end

  @impl true
  def handle_info(:refill_tokens, state) do
    # Refill tokens for all clients
    refill_all_tokens()

    # Schedule next refill
    schedule_refill()

    {:noreply, %{state | reservations: prune_reservations(state.reservations)}}
  end

  # Private Functions

  @typep reservation :: {slot :: integer(), interval_ms :: non_neg_integer(), caller :: pid()}

  # Drops the reservations that no longer space anything, so a source left
  # alone does not keep its callers' pids.
  @spec prune_reservations(%{optional(term()) => [reservation()]}) ::
          %{optional(term()) => [reservation()]}
  defp prune_reservations(reservations) do
    now = System.monotonic_time(:millisecond)

    reservations
    |> Map.new(fn {source, held} -> {source, live_reservations(held, now)} end)
    |> Map.reject(fn {_source, held} -> held == [] end)
  end

  # A reservation spaces requests until one interval after its slot. Before its
  # slot it is kept only while its caller lives (GitLab #2115): a caller killed
  # while it waits never sends, and holding its slot made every later caller of
  # the source wait one interval longer. Once the slot has come the request
  # may have gone out, so it is kept whatever happens to the caller.
  @spec live_reservations([reservation()], integer()) :: [reservation()]
  defp live_reservations(held, now) do
    Enum.filter(held, fn {slot, interval_ms, caller} ->
      slot + interval_ms > now and (slot <= now or caller_alive?(caller))
    end)
  end

  # Process.alive?/1 only answers for local pids; a caller on another node is
  # assumed alive, which keeps its slot as before.
  defp caller_alive?(pid) when node(pid) == node(), do: Process.alive?(pid)
  defp caller_alive?(_remote_pid), do: true

  # The earliest time from `now` on that is at least one interval after every
  # held slot before it and leaves one interval before every held slot after
  # it. With no freed slot that is one interval after the last one, as before;
  # a slot freed by a dead caller is taken by the next caller that fits in it.
  #
  # One pass over the held slots in start order (O(n log n) per reserve): the
  # candidate is pushed past each held slot it would overlap and taken at the
  # first gap long enough for `interval_ms`, or after the last held slot.
  @spec first_free_slot([reservation()], integer(), non_neg_integer()) :: integer()
  defp first_free_slot(held, now, interval_ms) do
    held
    |> Enum.map(fn {slot, held_interval, _caller} -> {slot, slot + held_interval} end)
    |> Enum.sort()
    |> Enum.reduce_while(now, fn {start, stop}, candidate ->
      if candidate + interval_ms <= start do
        {:halt, candidate}
      else
        {:cont, max(candidate, stop)}
      end
    end)
  end

  # The table belongs to the limiter process and disappears with it; without
  # this check every lookup would raise ArgumentError in the caller.
  defp table_ready?, do: :ets.whereis(@table_name) != :undefined

  defp client_to_key(client_module) when is_atom(client_module) do
    client_module
  end

  defp initialize_client(client_module, {requests, unit}, bucket_size \\ @default_bucket_size) do
    # Convert rate to tokens per second
    refill_rate =
      case unit do
        :second -> requests
        :minute -> div(requests, 60)
      end

    client_key = client_to_key(client_module)

    # Initialize with full bucket
    :ets.insert(@table_name, {client_key, bucket_size, bucket_size, refill_rate})

    Logger.debug(
      "Initialized rate limiter for #{client_module}: " <>
        "#{bucket_size} tokens, refill #{refill_rate}/second"
    )
  end

  defp schedule_refill do
    Process.send_after(self(), :refill_tokens, @refill_interval)
  end

  defp refill_all_tokens do
    # Iterate through all clients and refill tokens
    :ets.foldl(
      fn {client_key, tokens, max_tokens, refill_rate}, acc ->
        new_tokens = min(max_tokens, tokens + refill_rate)

        if new_tokens != tokens do
          :ets.update_element(@table_name, client_key, {2, new_tokens})
        end

        acc
      end,
      nil,
      @table_name
    )
  end
end
