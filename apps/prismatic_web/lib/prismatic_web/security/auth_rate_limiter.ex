defmodule PrismaticWeb.Security.AuthRateLimiter do
  @moduledoc """
  Rate limiting for authentication attempts to prevent brute-force attacks.

  Uses ETS for fast, in-memory tracking of login attempts per IP and email.
  Implements sliding window rate limiting with configurable thresholds.
  """

  use GenServer

  require Logger

  @table_name :auth_rate_limits
  @cleanup_interval to_timeout(minute: 5)

  # Rate limit configuration
  @max_attempts 5
  # 5 minutes
  @window_seconds 300
  # 15 minutes after max attempts
  @lockout_duration 900

  ## Client API

  @doc """
  Starts the rate limiter GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Checks if a login attempt is allowed for the given IP and email.

  Returns:
  - `{:ok, :allowed}` if the attempt is allowed
  - `{:error, :rate_limited, retry_after_seconds}` if rate limited
  """
  @spec check_rate_limit(term(), term()) :: term()
  def check_rate_limit(ip, email) do
    key = rate_limit_key(ip, email)
    now = System.system_time(:second)

    case :ets.lookup(@table_name, key) do
      [] ->
        {:ok, :allowed}

      [{^key, attempts, first_attempt, locked_until}] ->
        cond do
          # Still locked from previous violations
          locked_until && locked_until > now ->
            retry_after = locked_until - now
            {:error, :rate_limited, retry_after}

          # Window expired, allow attempt
          now - first_attempt > @window_seconds ->
            {:ok, :allowed}

          # Too many attempts in window
          attempts >= @max_attempts ->
            # Extend lockout
            new_locked_until = now + @lockout_duration
            :ets.insert(@table_name, {key, attempts, first_attempt, new_locked_until})
            {:error, :rate_limited, @lockout_duration}

          # Within limits
          true ->
            {:ok, :allowed}
        end
    end
  end

  @doc """
  Records a failed login attempt.
  """
  @spec record_failed_attempt(term(), term()) :: term()
  def record_failed_attempt(ip, email) do
    key = rate_limit_key(ip, email)
    now = System.system_time(:second)

    case :ets.lookup(@table_name, key) do
      [] ->
        # First failed attempt
        :ets.insert(@table_name, {key, 1, now, nil})

      [{^key, attempts, first_attempt, locked_until}] ->
        if now - first_attempt > @window_seconds do
          # Window expired, reset counter
          :ets.insert(@table_name, {key, 1, now, nil})
        else
          # Increment counter
          new_attempts = attempts + 1

          new_locked_until =
            if new_attempts >= @max_attempts do
              now + @lockout_duration
            else
              locked_until
            end

          :ets.insert(@table_name, {key, new_attempts, first_attempt, new_locked_until})
        end
    end

    :ok
  end

  @doc """
  Clears rate limit for successful login.
  """
  @spec clear_rate_limit(term(), term()) :: term()
  def clear_rate_limit(ip, email) do
    key = rate_limit_key(ip, email)
    :ets.delete(@table_name, key)
    :ok
  end

  @doc """
  Gets current rate limit status for debugging/admin purposes.
  """
  @spec get_rate_limit_status(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_rate_limit_status(ip, email) do
    key = rate_limit_key(ip, email)

    case :ets.lookup(@table_name, key) do
      [] ->
        %{attempts: 0, locked: false}

      [{^key, attempts, first_attempt, locked_until}] ->
        now = System.system_time(:second)
        locked = locked_until && locked_until > now

        %{
          attempts: attempts,
          locked: locked,
          first_attempt: DateTime.from_unix!(first_attempt),
          locked_until: if(locked_until, do: DateTime.from_unix!(locked_until)),
          window_expires: DateTime.from_unix!(first_attempt + @window_seconds)
        }
    end
  end

  ## GenServer Callbacks

  @spec init(term()) :: {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init(_opts) do
    # Create ETS table
    :ets.new(@table_name, [:named_table, :public, :set, read_concurrency: true])

    # Schedule periodic cleanup
    schedule_cleanup()

    Logger.info("AuthRateLimiter started with table: #{@table_name}")
    {:ok, %{}}
  end

  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_info(:cleanup, state) do
    cleanup_expired_entries()
    schedule_cleanup()
    {:noreply, state}
  end

  # Defining any handle_info/2 clause replaces the GenServer default fallback, so without
  # this catch-all a single unexpected message (a late :DOWN, a stray monitor reply, a
  # transport message) would crash the limiter. The crash is not a harmless restart: this
  # process owns the @table_name ETS table, so restarting it wipes every accumulated attempt
  # counter and active lockout. Attackers mid-lockout would silently regain a full attempt
  # budget, and nothing in the request path would report that the limit had been reset.
  # Warn rather than ignore — an unexpected message here means something is sending to a
  # security-critical process for reasons we do not yet understand.
  def handle_info(message, state) do
    Logger.warning("AuthRateLimiter received unexpected message: #{inspect(message)}")
    {:noreply, state}
  end

  ## Private Functions

  defp rate_limit_key(ip, email) do
    # Combine IP and email for tracking
    # Use both to prevent IP-hopping attacks
    ip_string = format_ip(ip)
    "#{ip_string}:#{String.downcase(email)}"
  end

  defp format_ip(ip) when is_binary(ip), do: ip
  defp format_ip({a, b, c, d}), do: "#{a}.#{b}.#{c}.#{d}"
  defp format_ip({a, b, c, d, e, f, g, h}), do: "#{a}:#{b}:#{c}:#{d}:#{e}:#{f}:#{g}:#{h}"

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, @cleanup_interval)
  end

  defp cleanup_expired_entries do
    now = System.system_time(:second)

    expired_count =
      :ets.select_delete(@table_name, [
        {{:"$1", :"$2", :"$3", :"$4"}, [{:andalso, {:"/=", :"$4", nil}, {:<, :"$4", now}}], [true]}
      ])

    if expired_count > 0 do
      Logger.debug("Cleaned up #{expired_count} expired rate limit entries")
    end
  end
end
