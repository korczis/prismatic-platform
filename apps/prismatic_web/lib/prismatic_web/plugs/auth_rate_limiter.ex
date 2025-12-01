defmodule PrismaticWeb.Plugs.AuthRateLimiter do
  @moduledoc """
  Authentication-specific rate limiting plug for protecting against brute-force attacks.

  Implements multiple layers of protection:
  - Per-IP rate limiting (5 attempts per 5 minutes)
  - Per-email rate limiting (3 attempts per 10 minutes)
  - Exponential backoff (5min → 15min → 1hr)
  - Automatic cleanup of old entries

  ## Security Features

  - Prevents password brute-forcing
  - Mitigates distributed attacks via per-email limiting
  - Protects against email enumeration
  - Reduces denial-of-service impact

  ## Usage

  This is NOT a Plug in the traditional sense - it's called directly from LoginLive:

      # Check before authentication
      case AuthRateLimiter.check_rate_limit(ip, email) do
        :ok -> proceed_with_authentication()
        {:error, :rate_limited, retry_after} -> show_error(retry_after)
      end

      # Track failed attempt
      AuthRateLimiter.record_failed_attempt(ip, email)

      # Clear on success
      AuthRateLimiter.clear_rate_limit(ip, email)

  ## Configuration

      config :prismatic_web, PrismaticWeb.Plugs.AuthRateLimiter,
        max_attempts_per_ip: 5,
        max_attempts_per_email: 3,
        ip_window_minutes: 5,
        email_window_minutes: 10,
        lockout_durations: [5, 15, 60]  # minutes
  """

  require Logger

  @table_name :auth_rate_limits
  @cleanup_key {:cleanup, :last_run}
  # 5 minutes
  @cleanup_interval_seconds 300

  # Configuration defaults
  @default_max_attempts_per_ip 5
  @default_max_attempts_per_email 3
  @default_ip_window_minutes 5
  @default_email_window_minutes 10
  # minutes: 5min, 15min, 1hr
  @default_lockout_durations [5, 15, 60]

  @type rate_limit_key :: {:ip, String.t()} | {:email, String.t()}
  @type rate_limit_state :: %{
          attempts: non_neg_integer(),
          first_attempt_at: DateTime.t(),
          locked_until: DateTime.t() | nil,
          lockout_level: non_neg_integer()
        }

  ## Public API

  @doc """
  Checks if a login attempt is allowed for the given IP and email.

  Returns `:ok` if the attempt is allowed, or `{:error, :rate_limited, retry_after_seconds}` if blocked.

  ## Examples

      iex> AuthRateLimiter.check_rate_limit("192.168.1.1", "user@example.com")
      :ok

      iex> AuthRateLimiter.check_rate_limit("192.168.1.1", "user@example.com")
      {:error, :rate_limited, 300}
  """
  @spec check_rate_limit(String.t(), String.t()) :: :ok | {:error, :rate_limited, non_neg_integer()}
  def check_rate_limit(ip, email) when is_binary(ip) and is_binary(email) do
    ensure_table_exists()
    maybe_cleanup()

    now = DateTime.truncate(DateTime.utc_now(), :second)

    # Check both IP and email rate limits
    with :ok <- check_limit({:ip, ip}, now, ip_config()),
         :ok <- check_limit({:email, email}, now, email_config()) do
      :ok
    else
      {:error, :rate_limited, retry_after} = error ->
        emit_telemetry(:blocked, %{ip: ip, email: email, retry_after: retry_after})
        error
    end
  end

  @doc """
  Records a failed login attempt for the given IP and email.

  Updates attempt counters and applies exponential backoff if thresholds are exceeded.

  ## Examples

      iex> AuthRateLimiter.record_failed_attempt("192.168.1.1", "user@example.com")
      :ok
  """
  @spec record_failed_attempt(String.t(), String.t()) :: :ok
  def record_failed_attempt(ip, email) when is_binary(ip) and is_binary(email) do
    ensure_table_exists()

    now = DateTime.truncate(DateTime.utc_now(), :second)

    # Record for both IP and email
    record_attempt({:ip, ip}, now, ip_config())
    record_attempt({:email, email}, now, email_config())

    emit_telemetry(:failed_attempt, %{ip: ip, email: email})

    :ok
  end

  @doc """
  Clears rate limit tracking for a successful login.

  Call this after successful authentication to reset counters.

  ## Examples

      iex> AuthRateLimiter.clear_rate_limit("192.168.1.1", "user@example.com")
      :ok
  """
  @spec clear_rate_limit(String.t(), String.t()) :: :ok
  def clear_rate_limit(ip, email) when is_binary(ip) and is_binary(email) do
    ensure_table_exists()

    :ets.delete(@table_name, {:ip, ip})
    :ets.delete(@table_name, {:email, email})

    emit_telemetry(:cleared, %{ip: ip, email: email})

    :ok
  end

  @doc """
  Gets the current rate limit status for debugging/monitoring.

  Returns a map with IP and email status.

  ## Examples

      iex> AuthRateLimiter.get_status("192.168.1.1", "user@example.com")
      %{
        ip: %{attempts: 2, locked_until: nil},
        email: %{attempts: 1, locked_until: nil}
      }
  """
  @spec get_status(String.t(), String.t()) :: map()
  def get_status(ip, email) when is_binary(ip) and is_binary(email) do
    ensure_table_exists()

    %{
      ip: get_state({:ip, ip}),
      email: get_state({:email, email})
    }
  end

  @doc """
  Manually clears all rate limit data (for testing/admin purposes).

  ## Examples

      iex> AuthRateLimiter.clear_all()
      :ok
  """
  @spec clear_all() :: :ok
  def clear_all do
    if table_exists?() do
      :ets.delete_all_objects(@table_name)
    end

    :ok
  end

  ## Private Functions

  defp check_limit(key, now, config) do
    case get_state(key) do
      nil ->
        :ok

      state ->
        cond do
          # Currently locked
          state.locked_until && DateTime.before?(now, state.locked_until) ->
            retry_after = DateTime.diff(state.locked_until, now)
            {:error, :rate_limited, retry_after}

          # Window expired, allow attempt
          window_expired?(state.first_attempt_at, now, config.window_minutes) ->
            :ok

          # Within window but under threshold
          state.attempts < config.max_attempts ->
            :ok

          # Threshold exceeded
          true ->
            retry_after = calculate_retry_after(state, now, config)
            {:error, :rate_limited, retry_after}
        end
    end
  end

  defp record_attempt(key, now, config) do
    state = get_state(key) || new_state(now)

    new_state =
      cond do
        # Window expired, start fresh
        window_expired?(state.first_attempt_at, now, config.window_minutes) ->
          new_state(now)

        # Threshold exceeded, apply lockout
        state.attempts >= config.max_attempts ->
          apply_lockout(state, now, config)

        # Increment attempt counter
        true ->
          %{state | attempts: state.attempts + 1}
      end

    :ets.insert(@table_name, {key, new_state})

    # Emit telemetry if lockout was extended
    if new_state.locked_until && new_state.lockout_level > state.lockout_level do
      emit_telemetry(:lockout_extended, %{
        key: key,
        level: new_state.lockout_level,
        locked_until: new_state.locked_until
      })
    end

    :ok
  end

  defp get_state(key) do
    case :ets.lookup(@table_name, key) do
      [{^key, state}] -> state
      [] -> nil
    end
  end

  defp new_state(now) do
    %{
      attempts: 1,
      first_attempt_at: now,
      locked_until: nil,
      lockout_level: 0
    }
  end

  defp apply_lockout(state, now, _config) do
    lockout_durations =
      :prismatic_web
      |> Application.get_env(__MODULE__, [])
      |> Keyword.get(:lockout_durations, @default_lockout_durations)

    # Get next lockout duration (exponential backoff)
    lockout_index = min(state.lockout_level, length(lockout_durations) - 1)
    lockout_minutes = Enum.at(lockout_durations, lockout_index)

    locked_until = DateTime.add(now, lockout_minutes * 60, :second)

    %{
      state
      | attempts: state.attempts + 1,
        locked_until: locked_until,
        lockout_level: state.lockout_level + 1
    }
  end

  defp window_expired?(first_attempt_at, now, window_minutes) do
    window_seconds = window_minutes * 60
    DateTime.diff(now, first_attempt_at) >= window_seconds
  end

  defp calculate_retry_after(state, now, config) do
    # Already locked
    if state.locked_until do
      DateTime.diff(state.locked_until, now)
    else
      # Calculate when window expires
      window_seconds = config.window_minutes * 60
      expires_at = DateTime.add(state.first_attempt_at, window_seconds, :second)
      max(DateTime.diff(expires_at, now), 0)
    end
  end

  defp ip_config do
    config = Application.get_env(:prismatic_web, __MODULE__, [])

    %{
      max_attempts: Keyword.get(config, :max_attempts_per_ip, @default_max_attempts_per_ip),
      window_minutes: Keyword.get(config, :ip_window_minutes, @default_ip_window_minutes)
    }
  end

  defp email_config do
    config = Application.get_env(:prismatic_web, __MODULE__, [])

    %{
      max_attempts: Keyword.get(config, :max_attempts_per_email, @default_max_attempts_per_email),
      window_minutes: Keyword.get(config, :email_window_minutes, @default_email_window_minutes)
    }
  end

  defp ensure_table_exists do
    if !table_exists?() do
      :ets.new(@table_name, [
        :set,
        :public,
        :named_table,
        {:write_concurrency, true},
        {:read_concurrency, true}
      ])
    end
  end

  defp table_exists? do
    :ets.whereis(@table_name) != :undefined
  end

  defp maybe_cleanup do
    now_seconds = System.system_time(:second)

    case :ets.lookup(@table_name, @cleanup_key) do
      [{@cleanup_key, last_cleanup}] ->
        if now_seconds - last_cleanup >= @cleanup_interval_seconds do
          spawn(fn -> DateTime.utc_now() |> DateTime.truncate(:second) |> cleanup_old_entries() end)
          :ets.insert(@table_name, {@cleanup_key, now_seconds})
        end

      [] ->
        :ets.insert(@table_name, {@cleanup_key, now_seconds})
    end
  end

  defp cleanup_old_entries(now) do
    config = Application.get_env(:prismatic_web, __MODULE__, [])
    ip_window = Keyword.get(config, :ip_window_minutes, @default_ip_window_minutes)
    email_window = Keyword.get(config, :email_window_minutes, @default_email_window_minutes)
    max_window = max(ip_window, email_window)

    # Keep entries for 2x the longest window
    cutoff = DateTime.add(now, -2 * max_window * 60, :second)

    # Delete expired entries
    deleted_count =
      :ets.select_delete(@table_name, [
        {{{:ip, :"$1"}, %{first_attempt_at: :"$2", locked_until: :"$3"}},
         [
           {:andalso, {:orelse, {:"=:=", :"$3", nil}, {:<, :"$3", {cutoff, :datetime}}},
            {:<, :"$2", {cutoff, :datetime}}}
         ], [true]},
        {{{:email, :"$1"}, %{first_attempt_at: :"$2", locked_until: :"$3"}},
         [
           {:andalso, {:orelse, {:"=:=", :"$3", nil}, {:<, :"$3", {cutoff, :datetime}}},
            {:<, :"$2", {cutoff, :datetime}}}
         ], [true]}
      ])

    if deleted_count > 0 do
      emit_telemetry(:cleanup, %{deleted_count: deleted_count})
    end

    deleted_count
  end

  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic_web, :auth, :rate_limit, event],
      %{count: 1},
      metadata
    )
  end
end
