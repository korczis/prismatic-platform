defmodule PrismaticApi.Enterprise.ApiKeyManager do
  @moduledoc """
  API key generation and management for the Prismatic API.

  Provides:
  - Secure API key generation
  - Key validation and lookup
  - Key rotation
  - Usage tracking per key
  - Scoped permissions

  ## Key Format

  API keys follow the format: `prism_<prefix>_<random>`

  - `prism_` - Standard prefix for all keys
  - `<prefix>` - Optional tenant/type prefix
  - `<random>` - 32 character random string

  ## Usage

      # Generate a new API key
      {:ok, key_data} = ApiKeyManager.generate_key(%{
        name: "Production API Key",
        owner_id: "user_123",
        scopes: [:read, :write]
      })

      # Validate a key
      {:ok, key_data} = ApiKeyManager.validate_key("prism_xxx...")

      # Revoke a key
      :ok = ApiKeyManager.revoke_key("prism_xxx...")
  """

  use GenServer

  require Logger

  @type key_id :: String.t()
  @type api_key :: String.t()
  @type scope :: atom()

  @type api_key_data :: %{
          id: key_id(),
          key_hash: String.t(),
          key_prefix: String.t(),
          name: String.t(),
          owner_id: String.t(),
          tenant_id: String.t() | nil,
          scopes: [scope()],
          created_at: DateTime.t(),
          expires_at: DateTime.t() | nil,
          last_used_at: DateTime.t() | nil,
          revoked_at: DateTime.t() | nil,
          metadata: map()
        }

  # ETS table for keys
  @ets_table :prismatic_api_keys
  @ets_lookup_table :prismatic_api_key_lookup

  # Key generation settings
  @key_prefix "prism_"
  @key_random_bytes 24

  # Scopes
  @valid_scopes [:read, :write, :admin, :graphql, :realtime]

  # Client API

  @doc """
  Starts the ApiKeyManager GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Generates a new API key.

  ## Options

  - `:name` - Display name for the key (required)
  - `:owner_id` - ID of the key owner (required)
  - `:tenant_id` - Tenant ID for multi-tenant setups
  - `:scopes` - List of permission scopes (default: [:read])
  - `:expires_in` - Expiration in seconds (optional)
  - `:metadata` - Additional metadata

  ## Returns

  Returns `{:ok, %{key: "prism_xxx...", data: %{...}}}` with the plaintext key
  (only returned once) and the key data.

  ## Examples

      {:ok, %{key: key, data: data}} = ApiKeyManager.generate_key(%{
        name: "My API Key",
        owner_id: "user_123",
        scopes: [:read, :write]
      })
  """
  @spec generate_key(map()) :: {:ok, %{key: api_key(), data: api_key_data()}} | {:error, term()}
  def generate_key(params) do
    GenServer.call(__MODULE__, {:generate_key, params}, 15_000)
  end

  @doc """
  Validates an API key and returns its data if valid.

  Updates the `last_used_at` timestamp on successful validation.

  ## Returns

  - `{:ok, key_data}` - Key is valid
  - `{:error, :invalid_key}` - Key doesn't exist
  - `{:error, :key_revoked}` - Key has been revoked
  - `{:error, :key_expired}` - Key has expired
  """
  @spec validate_key(api_key()) :: {:ok, api_key_data()} | {:error, term()}
  def validate_key(api_key) do
    GenServer.call(__MODULE__, {:validate_key, api_key}, 15_000)
  end

  @doc """
  Looks up key data by key ID (not the key itself).
  """
  @spec get_key(key_id()) :: {:ok, api_key_data()} | {:error, :not_found}
  def get_key(key_id) do
    GenServer.call(__MODULE__, {:get_key, key_id}, 15_000)
  end

  @doc """
  Lists all keys for an owner.
  """
  @spec list_keys(String.t(), keyword()) :: [api_key_data()]
  def list_keys(owner_id, opts \\ []) do
    GenServer.call(__MODULE__, {:list_keys, owner_id, opts}, 15_000)
  end

  @doc """
  Revokes an API key.
  """
  @spec revoke_key(key_id()) :: :ok | {:error, term()}
  def revoke_key(key_id) do
    GenServer.call(__MODULE__, {:revoke_key, key_id}, 15_000)
  end

  @doc """
  Rotates an API key, revoking the old one and generating a new one.
  """
  @spec rotate_key(key_id()) :: {:ok, %{key: api_key(), data: api_key_data()}} | {:error, term()}
  def rotate_key(key_id) do
    GenServer.call(__MODULE__, {:rotate_key, key_id}, 15_000)
  end

  @doc """
  Updates key metadata or settings.
  """
  @spec update_key(key_id(), map()) :: {:ok, api_key_data()} | {:error, term()}
  def update_key(key_id, updates) do
    GenServer.call(__MODULE__, {:update_key, key_id, updates}, 15_000)
  end

  @doc """
  Checks if a key has a specific scope.
  """
  @spec has_scope?(api_key_data(), scope()) :: boolean()
  def has_scope?(key_data, scope) do
    scope in key_data.scopes or :admin in key_data.scopes
  end

  @doc """
  Returns the list of valid scopes.
  """
  @spec valid_scopes() :: [scope()]
  def valid_scopes, do: @valid_scopes

  @doc """
  Returns key statistics.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 15_000)
  end

  # Server callbacks

  @impl true
  def init(_opts) do
    # Create ETS tables
    :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])
    :ets.new(@ets_lookup_table, [:set, :named_table, :public, read_concurrency: true])

    state = %{
      total_generated: 0,
      total_revoked: 0,
      total_validations: 0
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:generate_key, params}, _from, state) do
    case validate_key_params(params) do
      :ok ->
        {plaintext_key, key_data} = do_generate_key(params)

        # Store key data by ID
        :ets.insert(@ets_table, {key_data.id, key_data})

        # Store lookup by key hash
        :ets.insert(@ets_lookup_table, {key_data.key_hash, key_data.id})

        Logger.info("API key generated: #{key_data.id} for owner #{key_data.owner_id}")

        state = %{state | total_generated: state.total_generated + 1}
        {:reply, {:ok, %{key: plaintext_key, data: key_data}}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:validate_key, api_key}, _from, state) do
    state = %{state | total_validations: state.total_validations + 1}
    key_hash = hash_key(api_key)

    result =
      case :ets.lookup(@ets_lookup_table, key_hash) do
        [{^key_hash, key_id}] ->
          case :ets.lookup(@ets_table, key_id) do
            [{^key_id, key_data}] ->
              validate_key_state(key_data)

            [] ->
              {:error, :invalid_key}
          end

        [] ->
          {:error, :invalid_key}
      end

    # Update last_used_at on success
    case result do
      {:ok, key_data} ->
        updated = %{key_data | last_used_at: DateTime.utc_now()}
        :ets.insert(@ets_table, {key_data.id, updated})
        {:reply, {:ok, updated}, state}

      error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:get_key, key_id}, _from, state) do
    result =
      case :ets.lookup(@ets_table, key_id) do
        [{^key_id, key_data}] -> {:ok, key_data}
        [] -> {:error, :not_found}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call({:list_keys, owner_id, opts}, _from, state) do
    include_revoked = Keyword.get(opts, :include_revoked, false)

    keys =
      :ets.tab2list(@ets_table)
      |> Enum.map(fn {_id, data} -> data end)
      |> Enum.filter(fn data ->
        data.owner_id == owner_id and (include_revoked or data.revoked_at == nil)
      end)
      |> Enum.sort_by(& &1.created_at, {:desc, DateTime})

    {:reply, keys, state}
  end

  @impl true
  def handle_call({:revoke_key, key_id}, _from, state) do
    case :ets.lookup(@ets_table, key_id) do
      [{^key_id, key_data}] ->
        if key_data.revoked_at do
          {:reply, {:error, :already_revoked}, state}
        else
          updated = %{key_data | revoked_at: DateTime.utc_now()}
          :ets.insert(@ets_table, {key_id, updated})
          Logger.info("API key revoked: #{key_id}")
          state = %{state | total_revoked: state.total_revoked + 1}
          {:reply, :ok, state}
        end

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:rotate_key, key_id}, _from, state) do
    case :ets.lookup(@ets_table, key_id) do
      [{^key_id, old_key_data}] ->
        # Revoke old key
        old_updated = %{old_key_data | revoked_at: DateTime.utc_now()}
        :ets.insert(@ets_table, {key_id, old_updated})

        # Generate new key with same settings
        params = %{
          name: old_key_data.name <> " (rotated)",
          owner_id: old_key_data.owner_id,
          tenant_id: old_key_data.tenant_id,
          scopes: old_key_data.scopes,
          metadata: Map.put(old_key_data.metadata, :rotated_from, key_id)
        }

        {plaintext_key, new_key_data} = do_generate_key(params)
        :ets.insert(@ets_table, {new_key_data.id, new_key_data})
        :ets.insert(@ets_lookup_table, {new_key_data.key_hash, new_key_data.id})

        Logger.info("API key rotated: #{key_id} -> #{new_key_data.id}")

        state = %{
          state
          | total_generated: state.total_generated + 1,
            total_revoked: state.total_revoked + 1
        }

        {:reply, {:ok, %{key: plaintext_key, data: new_key_data}}, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:update_key, key_id, updates}, _from, state) do
    case :ets.lookup(@ets_table, key_id) do
      [{^key_id, key_data}] ->
        # Only allow updating certain fields
        allowed_updates = Map.take(updates, [:name, :scopes, :metadata, :expires_at])

        updated =
          key_data
          |> Map.merge(allowed_updates)
          |> Map.put(:updated_at, DateTime.utc_now())

        :ets.insert(@ets_table, {key_id, updated})
        {:reply, {:ok, updated}, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call(:stats, _from, state) do
    all_keys = :ets.tab2list(@ets_table) |> Enum.map(fn {_id, data} -> data end)

    stats = %{
      total_keys: length(all_keys),
      active_keys: Enum.count(all_keys, &(&1.revoked_at == nil)),
      revoked_keys: Enum.count(all_keys, &(&1.revoked_at != nil)),
      total_generated: state.total_generated,
      total_validations: state.total_validations,
      by_scope:
        all_keys
        |> Enum.flat_map(& &1.scopes)
        |> Enum.frequencies()
    }

    {:reply, stats, state}
  end

  # Private functions

  defp validate_key_params(params) do
    cond do
      not Map.has_key?(params, :name) ->
        {:error, :name_required}

      not Map.has_key?(params, :owner_id) ->
        {:error, :owner_id_required}

      Map.get(params, :scopes) && not valid_scopes?(params.scopes) ->
        {:error, :invalid_scopes}

      true ->
        :ok
    end
  end

  defp valid_scopes?(scopes) do
    Enum.all?(scopes, &(&1 in @valid_scopes))
  end

  defp do_generate_key(params) do
    key_id = generate_key_id()
    random_part = generate_random_part()
    tenant_prefix = if Map.get(params, :tenant_id), do: "#{params.tenant_id}_", else: ""

    plaintext_key = "#{@key_prefix}#{tenant_prefix}#{random_part}"
    key_hash = hash_key(plaintext_key)

    key_data = %{
      id: key_id,
      key_hash: key_hash,
      key_prefix: String.slice(plaintext_key, 0, 12) <> "...",
      name: params.name,
      owner_id: params.owner_id,
      tenant_id: Map.get(params, :tenant_id),
      scopes: params[:scopes] || [:read],
      created_at: DateTime.utc_now(),
      expires_at: calculate_expiration(Map.get(params, :expires_in)),
      last_used_at: nil,
      revoked_at: nil,
      metadata: Map.get(params, :metadata, %{})
    }

    {plaintext_key, key_data}
  end

  defp validate_key_state(key_data) do
    cond do
      key_data.revoked_at != nil ->
        {:error, :key_revoked}

      key_data.expires_at && DateTime.compare(DateTime.utc_now(), key_data.expires_at) == :gt ->
        {:error, :key_expired}

      true ->
        {:ok, key_data}
    end
  end

  defp generate_key_id do
    "key_" <> (:crypto.strong_rand_bytes(12) |> Base.url_encode64(padding: false))
  end

  defp generate_random_part do
    :crypto.strong_rand_bytes(@key_random_bytes)
    |> Base.url_encode64(padding: false)
  end

  defp hash_key(key) do
    :crypto.hash(:sha256, key) |> Base.encode16(case: :lower)
  end

  defp calculate_expiration(nil), do: nil

  defp calculate_expiration(seconds) when is_integer(seconds) do
    DateTime.utc_now() |> DateTime.add(seconds, :second)
  end
end
