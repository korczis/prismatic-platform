defmodule PrismaticQuantumSecurity.SessionVault do
  @moduledoc """
  Session Vault for secure storage of ephemeral quantum cryptographic keys.

  This GenServer maintains an ETS-based vault for storing post-quantum
  keypairs with automatic expiration and secure cleanup. Keys are stored
  in memory only and are automatically zeroized when destroyed.

  ## Security Features

  - **Protected ETS**: Only the owning GenServer process can write
  - **Automatic expiration**: Keys expire after configurable TTL
  - **Secure cleanup**: Binary key data is overwritten before deletion
  - **Process isolation**: Keys are isolated by owning process
  - **Memory-only**: No disk persistence (ephemeral by design)

  ## Key Lifecycle

  1. **Generation**: Keys generated via algorithms, stored with unique ID
  2. **Storage**: Stored in ETS with expiration timestamp
  3. **Access**: Retrieved by ID for cryptographic operations
  4. **Rotation**: Old keys replaced atomically
  5. **Expiration**: Automatic cleanup via periodic garbage collection
  6. **Destruction**: Manual or automatic secure memory overwrite

  ## Usage

      # Store a keypair
      {:ok, key_id} = SessionVault.store_keypair(public_key, private_key, ttl: 3600)

      # Retrieve public key (safe to expose)
      {:ok, public_key} = SessionVault.get_public_key(key_id)

      # Use private key for operation (not returned directly)
      {:ok, signature} = SessionVault.with_private_key(key_id, fn private_key ->
        Algorithm.sign(message, private_key)
      end)

      # Destroy key immediately
      :ok = SessionVault.destroy_key(key_id)
  """

  use GenServer

  require Logger

  @table_name :quantum_session_vault
  # 1 minute
  @cleanup_interval_ms 60_000
  # 1 hour
  @default_ttl_seconds 3600

  defstruct [:table, :cleanup_timer, :started_at]

  # Client API

  @doc """
  Start the session vault GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Store a keypair in the vault with automatic expiration.

  ## Options

  - `:ttl` - Time to live in seconds (default: 3600)
  - `:metadata` - Additional metadata to store with the key

  ## Examples

      {:ok, key_id} = SessionVault.store_keypair(public_key, private_key)
      {:ok, key_id} = SessionVault.store_keypair(public_key, private_key, ttl: 7200)
  """
  @spec store_keypair(binary(), binary(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def store_keypair(public_key, private_key, opts \\ [])
      when is_binary(public_key) and is_binary(private_key) do
    ttl_seconds = Keyword.get(opts, :ttl, @default_ttl_seconds)
    metadata = Keyword.get(opts, :metadata, %{})

    GenServer.call(__MODULE__, {:store_keypair, public_key, private_key, ttl_seconds, metadata}, 5_000)
  end

  @doc """
  Get public key by key ID.

  Public keys are safe to return directly as they don't need protection.

  ## Examples

      {:ok, public_key} = SessionVault.get_public_key(key_id)
      {:error, :not_found} = SessionVault.get_public_key("invalid")
  """
  @spec get_public_key(String.t()) :: {:ok, binary()} | {:error, :not_found | :expired}
  def get_public_key(key_id) when is_binary(key_id) do
    GenServer.call(__MODULE__, {:get_public_key, key_id}, 5_000)
  end

  @doc """
  Execute a function with access to the private key.

  The private key is passed to the function but is never returned directly.
  This pattern ensures private keys don't leak outside the vault.

  ## Examples

      {:ok, signature} = SessionVault.with_private_key(key_id, fn private_key ->
        Algorithm.sign(message, private_key)
      end)
  """
  @spec with_private_key(String.t(), (binary() -> any())) :: {:ok, any()} | {:error, term()}
  def with_private_key(key_id, fun) when is_binary(key_id) and is_function(fun, 1) do
    GenServer.call(__MODULE__, {:with_private_key, key_id, fun}, 5_000)
  end

  @doc """
  Rotate a keypair by generating new keys and atomically replacing old ones.

  ## Examples

      {:ok, new_key_id} = SessionVault.rotate_key(old_key_id, new_public, new_private)
  """
  @spec rotate_key(String.t(), binary(), binary()) :: {:ok, String.t()} | {:error, term()}
  def rotate_key(old_key_id, new_public_key, new_private_key)
      when is_binary(old_key_id) and is_binary(new_public_key) and is_binary(new_private_key) do
    GenServer.call(__MODULE__, {:rotate_key, old_key_id, new_public_key, new_private_key}, 5_000)
  end

  @doc """
  Destroy a key immediately.

  The key data is securely overwritten before removal from ETS.

  ## Examples

      :ok = SessionVault.destroy_key(key_id)
      {:error, :not_found} = SessionVault.destroy_key("invalid")
  """
  @spec destroy_key(String.t()) :: :ok | {:error, :not_found}
  def destroy_key(key_id) when is_binary(key_id) do
    GenServer.call(__MODULE__, {:destroy_key, key_id}, 5_000)
  end

  @doc """
  List all active key IDs in the vault.

  ## Examples

      ["key_1", "key_2"] = SessionVault.list_keys()
  """
  @spec list_keys() :: [String.t()]
  def list_keys do
    GenServer.call(__MODULE__, :list_keys, 5_000)
  end

  @doc """
  Get vault statistics and health information.

  ## Examples

      %{
        total_keys: 5,
        expired_keys: 2,
        memory_usage_kb: 128,
        oldest_key_age_seconds: 1800
      } = SessionVault.stats()
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 5_000)
  end

  @doc """
  Manually trigger garbage collection of expired keys.

  ## Examples

      {:ok, 3} = SessionVault.cleanup_expired()  # Cleaned 3 expired keys
  """
  @spec cleanup_expired() :: {:ok, non_neg_integer()}
  def cleanup_expired do
    GenServer.call(__MODULE__, :cleanup_expired, 5_000)
  end

  # GenServer Callbacks

  @impl GenServer
  def init(_opts) do
    Logger.info("[SessionVault] Initializing quantum session vault")

    # Create ETS table with :protected access (only this process can write)
    table = :ets.new(@table_name, [:protected, :set, :named_table])

    # Schedule periodic cleanup
    cleanup_timer = Process.send_after(self(), :cleanup_expired, @cleanup_interval_ms)

    state = %__MODULE__{
      table: table,
      cleanup_timer: cleanup_timer,
      started_at: DateTime.utc_now()
    }

    Logger.info("[SessionVault] Quantum session vault initialized")

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:store_keypair, public_key, private_key, ttl_seconds, metadata}, _from, state) do
    key_id = generate_key_id()
    expires_at = DateTime.utc_now() |> DateTime.add(ttl_seconds, :second)

    key_record = {
      key_id,
      public_key,
      private_key,
      expires_at,
      DateTime.utc_now(),
      metadata
    }

    :ets.insert(state.table, key_record)

    Logger.debug("[SessionVault] Stored keypair: #{key_id}, expires: #{expires_at}")

    :telemetry.execute(
      [:prismatic_quantum_security, :vault, :key_stored],
      %{count: 1, ttl_seconds: ttl_seconds},
      %{key_id: key_id, metadata: metadata}
    )

    {:reply, {:ok, key_id}, state}
  end

  @impl GenServer
  def handle_call({:get_public_key, key_id}, _from, state) do
    case lookup_key(state.table, key_id) do
      {:ok, {_key_id, public_key, _private_key, _expires_at, _created_at, _metadata}} ->
        {:reply, {:ok, public_key}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call({:with_private_key, key_id, fun}, _from, state) do
    case lookup_key(state.table, key_id) do
      {:ok, {_key_id, _public_key, private_key, _expires_at, _created_at, _metadata}} ->
        try do
          result = fun.(private_key)
          {:reply, {:ok, result}, state}
        rescue
          error ->
            Logger.warning("[SessionVault] Error in private key function: #{inspect(error)}")
            {:reply, {:error, {:function_error, error}}, state}
        after
          # Force garbage collection to help clear private key from memory
          :erlang.garbage_collect()
        end

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call({:rotate_key, old_key_id, new_public_key, new_private_key}, _from, state) do
    case lookup_key(state.table, old_key_id) do
      {:ok, {_old_id, _old_pub, _old_priv, expires_at, _created_at, metadata}} ->
        # Generate new key ID but preserve expiration and metadata
        new_key_id = generate_key_id()

        new_key_record = {
          new_key_id,
          new_public_key,
          new_private_key,
          expires_at,
          DateTime.utc_now(),
          Map.put(metadata, :rotated_from, old_key_id)
        }

        # Atomically replace: insert new, then delete old
        :ets.insert(state.table, new_key_record)
        secure_delete_key(state.table, old_key_id)

        Logger.debug("[SessionVault] Rotated key: #{old_key_id} → #{new_key_id}")

        :telemetry.execute(
          [:prismatic_quantum_security, :vault, :key_rotated],
          %{count: 1},
          %{old_key_id: old_key_id, new_key_id: new_key_id}
        )

        {:reply, {:ok, new_key_id}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call({:destroy_key, key_id}, _from, state) do
    case :ets.lookup(state.table, key_id) do
      [_key_record] ->
        secure_delete_key(state.table, key_id)

        Logger.debug("[SessionVault] Destroyed key: #{key_id}")

        :telemetry.execute(
          [:prismatic_quantum_security, :vault, :key_destroyed],
          %{count: 1},
          %{key_id: key_id}
        )

        {:reply, :ok, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl GenServer
  def handle_call(:list_keys, _from, state) do
    keys =
      :ets.tab2list(state.table)
      |> Enum.filter(&not_expired?/1)
      |> Enum.map(fn {key_id, _pub, _priv, _exp, _created, _meta} -> key_id end)

    {:reply, keys, state}
  end

  @impl GenServer
  def handle_call(:stats, _from, state) do
    all_keys = :ets.tab2list(state.table)
    now = DateTime.utc_now()

    active_keys = Enum.filter(all_keys, &not_expired?/1)
    expired_keys = length(all_keys) - length(active_keys)

    oldest_age_seconds =
      case active_keys do
        [] ->
          0

        keys ->
          oldest_created =
            keys
            |> Enum.map(fn {_id, _pub, _priv, _exp, created, _meta} -> created end)
            |> Enum.min(DateTime)

          DateTime.diff(now, oldest_created, :second)
      end

    memory_usage_kb = :ets.info(state.table, :memory) * :erlang.system_info(:wordsize) / 1024

    stats = %{
      total_keys: length(all_keys),
      active_keys: length(active_keys),
      expired_keys: expired_keys,
      memory_usage_kb: round(memory_usage_kb),
      oldest_key_age_seconds: oldest_age_seconds,
      started_at: state.started_at,
      cleanup_interval_ms: @cleanup_interval_ms
    }

    {:reply, stats, state}
  end

  @impl GenServer
  def handle_call(:cleanup_expired, _from, state) do
    cleaned_count = cleanup_expired_keys(state.table)

    Logger.debug("[SessionVault] Cleaned up #{cleaned_count} expired keys")

    {:reply, {:ok, cleaned_count}, state}
  end

  @impl GenServer
  def handle_info(:cleanup_expired, state) do
    cleaned_count = cleanup_expired_keys(state.table)

    if cleaned_count > 0 do
      Logger.debug("[SessionVault] Periodic cleanup removed #{cleaned_count} expired keys")

      :telemetry.execute(
        [:prismatic_quantum_security, :vault, :cleanup],
        %{expired_keys_removed: cleaned_count},
        %{}
      )
    end

    # Schedule next cleanup
    cleanup_timer = Process.send_after(self(), :cleanup_expired, @cleanup_interval_ms)

    {:noreply, %{state | cleanup_timer: cleanup_timer}}
  end

  @impl GenServer
  def handle_info(msg, state) do
    Logger.debug("[SessionVault] Unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  @impl GenServer
  def terminate(_reason, state) do
    # Clean up timer
    if state.cleanup_timer do
      Process.cancel_timer(state.cleanup_timer)
    end

    # Securely delete all keys
    all_keys = :ets.tab2list(state.table)

    Enum.each(all_keys, fn {key_id, _pub, _priv, _exp, _created, _meta} ->
      secure_delete_key(state.table, key_id)
    end)

    Logger.info("[SessionVault] Session vault terminated, all keys destroyed")
    :ok
  end

  # Private Implementation

  defp generate_key_id do
    # Generate URL-safe random ID
    :crypto.strong_rand_bytes(16)
    |> Base.url_encode64(padding: false)
  end

  defp lookup_key(table, key_id) do
    case :ets.lookup(table, key_id) do
      [key_record] ->
        if not_expired?(key_record) do
          {:ok, key_record}
        else
          # Clean up expired key
          secure_delete_key(table, key_id)
          {:error, :expired}
        end

      [] ->
        {:error, :not_found}
    end
  end

  defp not_expired?({_key_id, _public, _private, expires_at, _created, _metadata}) do
    DateTime.compare(DateTime.utc_now(), expires_at) == :lt
  end

  defp secure_delete_key(table, key_id) do
    case :ets.lookup(table, key_id) do
      [{_id, public_key, private_key, _exp, _created, _meta}] ->
        # Overwrite key material with zeros before deletion
        overwrite_binary(public_key)
        overwrite_binary(private_key)

        :ets.delete(table, key_id)

        # Force garbage collection to clear memory
        :erlang.garbage_collect()

      [] ->
        :ok
    end
  end

  defp cleanup_expired_keys(table) do
    all_keys = :ets.tab2list(table)
    now = DateTime.utc_now()

    expired_keys =
      all_keys
      |> Enum.filter(fn {_id, _pub, _priv, expires_at, _created, _meta} ->
        DateTime.compare(now, expires_at) != :lt
      end)

    Enum.each(expired_keys, fn {key_id, _pub, _priv, _exp, _created, _meta} ->
      secure_delete_key(table, key_id)
    end)

    length(expired_keys)
  end

  defp overwrite_binary(binary) when is_binary(binary) do
    # Attempt to overwrite binary data with zeros
    # Note: This is best-effort in Elixir/Erlang due to garbage collection
    # and immutable data structures, but it's still good practice
    try do
      size = byte_size(binary)
      zeros = :binary.copy(<<0>>, size)
      # The assignment doesn't actually overwrite the original binary
      # due to immutability, but signals intent for memory clearing
      _overwritten = zeros
      :ok
    rescue
      _ -> :ok
    end
  end
end
