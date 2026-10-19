defmodule PrismaticOsintCore.Infrastructure.RateLimiter do
  @moduledoc """
  Production-grade rate limiter for external API calls using token bucket algorithm.

  Ensures compliance with API rate limits and prevents excessive requests that could
  lead to API bans or degraded service.

  ## Features

  - **Token Bucket Algorithm** - Smooth rate limiting with burst capacity
  - **Per-Source Limits** - Different limits for each data source
  - **ETS Storage** - High-performance concurrent access
  - **Automatic Refill** - Background process refills tokens periodically
  - **Graceful Degradation** - Returns `:rate_limited` instead of crashing

  ## Configuration

  Rate limits are configured per source with three parameters:

  - `max_tokens` - Maximum burst capacity (requests that can be made immediately)
  - `refill_rate` - Tokens added per second
  - `refill_interval` - How often to refill (milliseconds)

  ## Usage

      # Check if request is allowed
      case RateLimiter.check_rate_limit("czech_ares") do
        :ok ->
          # Proceed with API call
          make_api_call()
        {:error, :rate_limited} ->
          # Wait or skip
          {:error, :rate_limited}
      end

      # Wait for rate limit to clear
      RateLimiter.wait_for_rate_limit("czech_ares", timeout: 5_000)

  ## Architecture

  Uses ETS table for O(1) token lookups with atomic operations.
  Background GenServer refills tokens periodically based on configured rates.

  ## Token accounting

  Callers spend tokens from their own processes while the limiter refills the
  same rows, so neither side writes a row computed from a copy it read earlier
  (GitLab #2115):

  - A spend is one `:ets.select_replace/2` that takes a token only from a row
    holding at least one, so two callers can never take the same token.
  - A source's row is created on its first request with `:ets.insert_new/2`,
    so callers racing on that first request never overwrite a row another
    caller has already created and spent from.
  - The refill updates each bucket by compare-and-swap: it writes the refilled
    row only if the row still holds exactly what it read, and otherwise reads
    it again. It used to rewrite every row from one `:ets.tab2list/1` snapshot,
    which gave back each token spent between the snapshot and the write.
  - A bucket that loses every attempt in a tick keeps its row and is refilled
    for the whole elapsed time on a later tick. Each tick emits the telemetry
    event `[:prismatic_osint_core, :rate_limiter, :refill]` with measurements
    `%{buckets: n, contended: n}` and metadata `%{contended_sources: [name]}`.

  ## Ownership

  One process owns the named table `:osint_rate_limits`. In the umbrella it runs
  under `Prismatic.Supervisors.OSINTSupervisor`; `Prismatic.OSINT.RateLimiter`
  delegates here instead of keeping a second copy (GitLab #2102). A start while
  another process owns the table fails with `{:error, {:table_owned_by, pid}}`
  rather than adopting the table and resetting its buckets.

  **Phase 3 - Mission Bravo**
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

  @table_name :osint_rate_limits
  # Refill every 1 second
  @refill_interval 1_000
  # Compare-and-swap attempts per bucket and refill tick. A bucket that loses
  # them all to spends keeps its row and its last_refill, so the next tick adds
  # the whole elapsed time: the refill is late, never lost or doubled.
  @refill_attempts 16
  # Emitted once per refill tick: %{buckets, contended}, %{contended_sources}.
  @refill_event [:prismatic_osint_core, :rate_limiter, :refill]

  # Rate limit configurations per source (requests per second)
  @source_limits %{
    # Czech sources - conservative limits
    "czech_ares" => %{max_tokens: 10, refill_rate: 2, refill_interval: @refill_interval},
    "czech_justice" => %{max_tokens: 5, refill_rate: 1, refill_interval: @refill_interval},
    "czech_media" => %{max_tokens: 10, refill_rate: 2, refill_interval: @refill_interval},
    "cuzk" => %{max_tokens: 5, refill_rate: 1, refill_interval: @refill_interval},

    # Email validation - moderate limits
    "email_validator" => %{max_tokens: 20, refill_rate: 5, refill_interval: @refill_interval},
    "breach_database" => %{max_tokens: 10, refill_rate: 2, refill_interval: @refill_interval},

    # Social sources - strict limits (often have aggressive rate limiting)
    "linkedin" => %{max_tokens: 5, refill_rate: 1, refill_interval: @refill_interval},
    "twitter" => %{max_tokens: 15, refill_rate: 3, refill_interval: @refill_interval},
    "facebook" => %{max_tokens: 10, refill_rate: 2, refill_interval: @refill_interval},

    # Default for unknown sources
    "default" => %{max_tokens: 10, refill_rate: 2, refill_interval: @refill_interval}
  }

  defstruct [:source_name, :current_tokens, :max_tokens, :refill_rate, :last_refill]

  @type t :: %__MODULE__{
          source_name: String.t(),
          current_tokens: float(),
          max_tokens: non_neg_integer(),
          refill_rate: non_neg_integer(),
          last_refill: integer()
        }

  ## Client API

  @doc """
  Starts the rate limiter GenServer, registered under this module's name.

  Returns `{:error, {:already_started, pid}}` when the limiter already runs and
  `{:error, {:table_owned_by, pid}}` (or `{:error, :table_name_taken}` on a
  creation race) when some other process owns `:osint_rate_limits`.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Checks if a request to the given source is allowed under current rate limits.

  Returns `:ok` if allowed, or `{:error, :rate_limited}` if limit exceeded.

  ## Examples

      iex> RateLimiter.check_rate_limit("czech_ares")
      :ok

      iex> RateLimiter.check_rate_limit("czech_ares")
      {:error, :rate_limited}
  """
  @spec check_rate_limit(String.t()) :: :ok | {:error, :rate_limited}
  def check_rate_limit(source_name) do
    case spend_token(source_name) do
      1 ->
        :ok

      0 ->
        first_request(source_name)
    end
  end

  # The spend found no token: either the bucket is empty or the source has no
  # row yet. The row is created only if it is still missing (insert_new/2), and
  # that first request is let through as before. A caller that loses the race to
  # create it spends from the row the winner created instead of overwriting it,
  # which would give back every token spent from it in between (GitLab #2115).
  @spec first_request(String.t()) :: :ok | {:error, :rate_limited}
  defp first_request(source_name) do
    if :ets.insert_new(@table_name, new_bucket(source_name)) do
      :ok
    else
      case spend_token(source_name) do
        1 -> :ok
        0 -> {:error, :rate_limited}
      end
    end
  end

  # Takes one token in a single ETS operation: the row is rewritten only while
  # it holds at least one token, so a token read by two callers at once goes to
  # one of them. Returns the number of rows changed (0 or 1). The key is bound
  # in the match head, so ETS looks up the one row instead of scanning.
  @spec spend_token(String.t()) :: non_neg_integer()
  defp spend_token(source_name) do
    :ets.select_replace(@table_name, [
      {{source_name, :"$1", :"$2", :"$3", :"$4"}, [{:>=, :"$1", 1.0}],
       [{{{:const, source_name}, {:-, :"$1", 1.0}, :"$2", :"$3", :"$4"}}]}
    ])
  end

  @doc """
  Waits for rate limit to clear for the given source.

  Polls every 100ms until tokens are available or timeout is reached.

  ## Options

  - `:timeout` - Maximum time to wait in milliseconds (default: 5000)
  - `:poll_interval` - How often to check in milliseconds (default: 100)

  ## Examples

      # Wait for rate limit with 5 second timeout
      PrismaticOsintCore.Infrastructure.RateLimiter.wait_for_rate_limit("czech_ares", timeout: 5_000)
      #=> :ok

      # Timeout if rate limit doesn't clear
      PrismaticOsintCore.Infrastructure.RateLimiter.wait_for_rate_limit("exhausted_source", timeout: 100)
      #=> {:error, :timeout}
  """
  @spec wait_for_rate_limit(String.t(), keyword()) :: :ok | {:error, :timeout}
  def wait_for_rate_limit(source_name, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 5_000)
    poll_interval = Keyword.get(opts, :poll_interval, 100)

    wait_for_rate_limit_loop(
      source_name,
      timeout,
      poll_interval,
      System.monotonic_time(:millisecond)
    )
  end

  # ARCHER SUPREME FIX: Replace blocking Process.sleep with async receive/after
  defp wait_for_rate_limit_loop(source_name, timeout, poll_interval, start_time) do
    case check_rate_limit(source_name) do
      :ok ->
        :ok

      {:error, :rate_limited} ->
        elapsed = System.monotonic_time(:millisecond) - start_time

        if elapsed >= timeout do
          {:error, :timeout}
        else
          # ARCHER SUPREME: Use receive/after instead of blocking Process.sleep
          receive do
            :retry_now ->
              wait_for_rate_limit_loop(source_name, timeout, poll_interval, start_time)
          after
            poll_interval ->
              wait_for_rate_limit_loop(source_name, timeout, poll_interval, start_time)
          end
        end
    end
  end

  @doc """
  Gets current rate limit status for a source.

  Returns a map with current tokens, max tokens, and refill rate.

  ## Examples

      PrismaticOsintCore.Infrastructure.RateLimiter.get_status("czech_ares")
      #=> %{source: "czech_ares", current_tokens: 8.5, max_tokens: 10, refill_rate: 2, last_refill: ...}
  """
  @spec get_status(String.t()) :: map() | nil
  def get_status(source_name) do
    case :ets.lookup(@table_name, source_name) do
      [] ->
        nil

      [{^source_name, current_tokens, max_tokens, refill_rate, last_refill}] ->
        %{
          source: source_name,
          current_tokens: current_tokens,
          max_tokens: max_tokens,
          refill_rate: refill_rate,
          last_refill: last_refill
        }
    end
  end

  @doc """
  Resets rate limit for a source (sets tokens to maximum).

  Useful for testing or manual intervention.

  ## Examples

      PrismaticOsintCore.Infrastructure.RateLimiter.reset("czech_ares")
      #=> :ok
  """
  @spec reset(String.t()) :: :ok
  def reset(source_name) do
    case :ets.lookup(@table_name, source_name) do
      [] ->
        initialize_source(source_name)
        :ok

      [{^source_name, _current, max_tokens, refill_rate, _last}] ->
        :ets.insert(
          @table_name,
          {source_name, max_tokens, max_tokens, refill_rate, System.monotonic_time(:millisecond)}
        )

        :ok
    end
  end

  @doc """
  Lists all sources and their current rate limit status.

  Returns a list of maps with status for each source.

  ## Examples

      PrismaticOsintCore.Infrastructure.RateLimiter.list_all()
      #=> [%{source: "czech_ares", current_tokens: 8, max_tokens: 10, refill_rate: 2}, ...]
  """
  @spec list_all() :: [map()]
  def list_all do
    :ets.tab2list(@table_name)
    |> Enum.map(fn {source_name, current_tokens, max_tokens, refill_rate, last_refill} ->
      %{
        source: source_name,
        current_tokens: current_tokens,
        max_tokens: max_tokens,
        refill_rate: refill_rate,
        last_refill: last_refill
      }
    end)
  end

  ## Server Callbacks

  # The table must belong to this process. Adopting a table another process owns
  # (what this callback used to do, GitLab #2102) re-seeds every bucket of the
  # running limiter and leaves the table to die with its real owner, so a second
  # owner is refused instead. ETS deletes a table when its owner exits (no heir is
  # set), so an existing table always has a live owner other than this new process.
  @impl true
  def init(_opts) do
    case create_table() do
      :ok ->
        # Initialize all configured sources
        Enum.each(@source_limits, fn {source_name, config} ->
          initialize_source(source_name, config)
        end)

        # Schedule periodic refill
        schedule_refill()

        Logger.debug("Rate limiter started with #{map_size(@source_limits)} configured sources")

        {:ok, %{}}

      {:error, reason} ->
        Logger.error("Rate limiter refused to start: #{inspect(reason)}")
        {:stop, reason}
    end
  end

  @spec create_table() :: :ok | {:error, {:table_owned_by, pid()} | :table_name_taken}
  defp create_table do
    case :ets.whereis(@table_name) do
      :undefined ->
        :ets.new(@table_name, [
          :named_table,
          :set,
          :public,
          read_concurrency: true,
          write_concurrency: true
        ])

        :ok

      existing_tid ->
        case :ets.info(existing_tid, :owner) do
          owner when is_pid(owner) -> {:error, {:table_owned_by, owner}}
          # The owner exited after whereis/1; the name was taken a moment ago.
          :undefined -> {:error, :table_name_taken}
        end
    end
  rescue
    # Another process created the table between whereis/1 and new/2.
    ArgumentError -> {:error, :table_name_taken}
  end

  @impl true
  def handle_info(:refill_tokens, state) do
    refill_all_sources()
    schedule_refill()
    {:noreply, state}
  end

  ## Private Functions

  defp initialize_source(source_name, config \\ nil) do
    :ets.insert(@table_name, new_bucket(source_name, config))
  end

  # A full bucket for the source, from its configured limits or the default.
  defp new_bucket(source_name, config \\ nil) do
    config = config || Map.get(@source_limits, source_name, @source_limits["default"])

    {source_name, config.max_tokens, config.max_tokens, config.refill_rate,
     System.monotonic_time(:millisecond)}
  end

  # Only the keys are read up front; every bucket is refilled from the row as
  # it is when the refill reaches it (GitLab #2115). Each tick reports how many
  # buckets it visited and which ones lost every compare-and-swap attempt, so a
  # source whose refill keeps arriving late is visible.
  defp refill_all_sources do
    current_time = System.monotonic_time(:millisecond)
    sources = :ets.select(@table_name, [{{:"$1", :_, :_, :_, :_}, [], [:"$1"]}])

    contended =
      Enum.filter(sources, &(refill_source(&1, current_time, @refill_attempts) == :contended))

    :telemetry.execute(
      @refill_event,
      %{buckets: length(sources), contended: length(contended)},
      %{contended_sources: contended}
    )
  end

  @spec refill_source(String.t(), integer(), non_neg_integer()) :: :ok | :not_found | :contended
  defp refill_source(_source_name, _current_time, 0), do: :contended

  defp refill_source(source_name, current_time, attempts_left) do
    case :ets.lookup(@table_name, source_name) do
      # Gone between the key listing and this lookup.
      [] ->
        :not_found

      [{^source_name, current_tokens, max_tokens, refill_rate, last_refill} = row] ->
        # A reset or a first request may have stamped the row after
        # current_time was taken; never move last_refill back or add a
        # negative amount.
        elapsed_seconds = max(current_time - last_refill, 0) / 1000.0

        # Add refill_rate tokens per second, capped at max_tokens
        new_tokens = min(current_tokens + refill_rate * elapsed_seconds, max_tokens)

        refilled =
          {source_name, new_tokens, max_tokens, refill_rate, max(current_time, last_refill)}

        case :ets.select_replace(@table_name, compare_and_swap(row, refilled)) do
          1 -> :ok
          # A spend (or a reset) changed the row after the lookup: start over
          # from what it holds now instead of writing back the stale count.
          0 -> refill_source(source_name, current_time, attempts_left - 1)
        end
    end
  end

  # Replaces `expected` with `replacement` only while the row still equals
  # `expected` field by field (=:=, so 1 and 1.0 differ). The key is bound in
  # the head, so ETS checks the one row instead of scanning the table.
  defp compare_and_swap(
         {source_name, tokens, max_tokens, refill_rate, last_refill},
         replacement
       ) do
    [
      {{source_name, :"$1", :"$2", :"$3", :"$4"},
       [
         {:"=:=", :"$1", {:const, tokens}},
         {:"=:=", :"$2", {:const, max_tokens}},
         {:"=:=", :"$3", {:const, refill_rate}},
         {:"=:=", :"$4", {:const, last_refill}}
       ], [{:const, replacement}]}
    ]
  end

  defp schedule_refill do
    Process.send_after(self(), :refill_tokens, @refill_interval)
  end
end
