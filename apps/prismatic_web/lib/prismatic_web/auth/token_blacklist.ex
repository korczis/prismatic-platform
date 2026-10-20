defmodule PrismaticWeb.Auth.TokenBlacklist do
  @moduledoc """
  Token blacklist for revoking JWT tokens before expiration.

  Uses ETS for fast in-memory lookups. For production multi-instance deployments,
  consider upgrading to Redis-backed storage (see PLAT-2040).

  ## Features

  - Fast token blacklist checks (ETS-backed)
  - Automatic expiration cleanup (periodic purge)
  - Thread-safe concurrent access
  - Graceful fallback on errors

  ## Usage

      # Revoke a token
      TokenBlacklist.revoke_token(token, expires_at)

      # Check if token is blacklisted
      TokenBlacklist.blacklisted?(token)

  PLAT-2001: ✅ IMPLEMENTED - Token blacklist with ETS storage
  """

  use GenServer

  alias PrismaticCore.Utils.EtsInfo

  require Logger

  @table_name :token_blacklist
  @cleanup_interval to_timeout(minute: 5)

  ## Client API

  @doc """
  Starts the token blacklist GenServer.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Revokes a JWT token by adding it to the blacklist.

  ## Parameters

  - `token` - The JWT token string to revoke
  - `expires_at` - DateTime when token expires (for automatic cleanup)

  ## Returns

  - `:ok` - Token successfully blacklisted

  ## Examples

      iex> TokenBlacklist.revoke_token("eyJhbGc...", ~U[2025-12-31 23:59:59Z])
      :ok
  """
  @spec revoke_token(String.t(), DateTime.t()) :: :ok
  def revoke_token(token, expires_at) when is_binary(token) do
    GenServer.call(__MODULE__, {:revoke, token, expires_at}, 30_000)
  end

  @doc """
  Checks if a token is blacklisted.

  ## Parameters

  - `token` - The JWT token string to check

  ## Returns

  - `true` - Token is blacklisted (revoked)
  - `false` - Token is not blacklisted (valid)

  ## Examples

      iex> TokenBlacklist.blacklisted?("eyJhbGc...")
      false
  """
  @spec blacklisted?(String.t()) :: boolean()
  def blacklisted?(token) when is_binary(token) do
    case :ets.lookup(@table_name, token) do
      [{^token, _expires_at}] -> true
      [] -> false
    end
  rescue
    ArgumentError ->
      # ETS table doesn't exist yet (during startup)
      Logger.warning("TokenBlacklist ETS table not ready, allowing token")
      false
  end

  @doc """
  Returns count of blacklisted tokens (for monitoring).

  ## Returns

  - Integer count of currently blacklisted tokens
  - `nil` when the blacklist is not running (its table does not exist): the
    count was not read, so it is neither `0` nor `:undefined`. Before #2110 the
    same case returned the atom `:undefined` despite the integer spec. No lib
    code calls this function; a consumer must match `nil` before comparing
    (`nil > 0` is true in term order).
  """
  @spec count() :: non_neg_integer() | nil
  def count do
    # The former `|| 0` size fallback returned :undefined for a missing table
    # (truthy, so `||` never fell back), and :ets.info/2 on an atom name never
    # raises, so the former ArgumentError rescue could not fire.
    EtsInfo.size_or(@table_name, nil)
  end

  @doc """
  Clears all blacklisted tokens (for testing only).

  ## Returns

  - `:ok`
  """
  @spec clear_all() :: :ok
  def clear_all do
    GenServer.call(__MODULE__, :clear_all, 30_000)
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting TokenBlacklist with ETS storage")

    # Create ETS table for fast token lookups
    table =
      :ets.new(@table_name, [
        :named_table,
        :set,
        :public,
        read_concurrency: true,
        write_concurrency: true
      ])

    # Schedule periodic cleanup of expired tokens
    schedule_cleanup()

    # Emit telemetry event
    :telemetry.execute(
      [:prismatic_web, :auth, :token_blacklist, :started],
      %{},
      %{storage: :ets}
    )

    {:ok, %{table: table, cleanup_timer: nil}}
  end

  @impl true
  def handle_call({:revoke, token, expires_at}, _from, state) do
    Logger.info("Revoking token (expires: #{expires_at})")

    # Store token with expiration timestamp
    :ets.insert(@table_name, {token, expires_at})

    # Emit telemetry event
    :telemetry.execute(
      [:prismatic_web, :auth, :token_blacklist, :revoked],
      %{count: 1},
      %{expires_at: expires_at}
    )

    {:reply, :ok, state}
  end

  @impl true
  def handle_call(:clear_all, _from, state) do
    Logger.warning("Clearing all blacklisted tokens")
    :ets.delete_all_objects(@table_name)
    {:reply, :ok, state}
  end

  @impl true
  def handle_info(:cleanup_expired, state) do
    now = DateTime.truncate(DateTime.utc_now(), :second)

    # Find and delete expired tokens
    expired_count =
      :ets.select_delete(@table_name, [
        {{:"$1", :"$2"}, [{:<, :"$2", {:const, now}}], [true]}
      ])

    if expired_count > 0 do
      Logger.info("Cleaned up #{expired_count} expired tokens from blacklist")

      :telemetry.execute(
        [:prismatic_web, :auth, :token_blacklist, :cleanup],
        %{expired_count: expired_count},
        %{timestamp: now}
      )
    end

    # Schedule next cleanup
    schedule_cleanup()

    {:noreply, state}
  end

  ## Private Helpers

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup_expired, @cleanup_interval)
  end
end
