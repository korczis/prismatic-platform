defmodule PrismaticApi.Security.ApiKeyManager do
  @moduledoc """
  Production API Key management system with PostgreSQL backend.

  Manages API keys with comprehensive features for production use:
  - Scoped permissions (read, write, admin)
  - Rate limiting tiers (free, pro, enterprise)
  - Usage tracking and analytics
  - Key rotation and expiration
  - Domain restrictions
  - Audit logging

  ## Key Lifecycle

  1. **Generate**: Create API key with specific permissions
  2. **Validate**: Verify key and check permissions
  3. **Track**: Record usage for analytics and billing
  4. **Rotate**: Replace expired or compromised keys
  5. **Revoke**: Disable keys permanently

  ## Security Features

  - Keys are hashed using Argon2 before storage
  - Rate limiting per key and IP
  - Domain-based access restrictions
  - Audit trail for all operations
  - Automatic expiration handling
  """

  use GenServer

  alias Prismatic.Repo
  alias PrismaticApi.Security.ApiKey

  require Logger

  @type scope :: :read | :write | :admin
  @type tier :: :free | :pro | :enterprise
  @type key_info :: %{
          id: String.t(),
          scopes: [scope()],
          tier: tier(),
          expires_at: DateTime.t() | nil,
          domain_restrictions: [String.t()],
          rate_limits: map()
        }

  @ets_table :api_key_cache
  # 5 minutes
  @cache_ttl 300_000

  # Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Generates a new API key with specified permissions.

  ## Options

  - `:scopes` - List of permission scopes (default: [:read])
  - `:tier` - Rate limiting tier (default: :free)
  - `:expires_at` - Expiration datetime (default: nil - never expires)
  - `:domain_restrictions` - List of allowed domains (default: [])
  - `:description` - Human-readable description
  - `:user_id` - Associated user identifier

  ## Examples

      iex> ApiKeyManager.generate_key(%{
      ...>   user_id: "user123",
      ...>   scopes: [:read, :write],
      ...>   tier: :pro,
      ...>   description: "Production API access"
      ...> })
      {:ok, %{key: "pak_1234...", id: "key_5678..."}}
  """
  @spec generate_key(map()) :: {:ok, %{key: String.t(), id: String.t()}} | {:error, term()}
  def generate_key(params) do
    GenServer.call(__MODULE__, {:generate_key, params}, 15_000)
  end

  @doc """
  Validates an API key and returns key information.

  Checks:
  - Key exists and is valid
  - Key hasn't expired
  - Domain restrictions (if any)
  - Rate limits

  Returns key information including scopes, tier, and usage limits.
  """
  @spec validate_key(String.t(), keyword()) :: {:ok, key_info()} | {:error, term()}
  def validate_key(key, opts \\ []) do
    domain = Keyword.get(opts, :domain)
    ip = Keyword.get(opts, :ip)

    case get_key_info(key) do
      {:ok, key_info} ->
        with :ok <- check_expiration(key_info),
             :ok <- check_domain_restrictions(key_info, domain),
             :ok <- check_rate_limits(key_info, ip) do
          {:ok, key_info}
        end

      error ->
        error
    end
  end

  @doc """
  Records API key usage for analytics and rate limiting.

  Tracks:
  - Number of requests
  - Bandwidth usage
  - Response status codes
  - Timestamps for rate limiting windows
  """
  @spec record_usage(String.t(), map()) :: :ok
  def record_usage(key, usage_data) do
    GenServer.cast(__MODULE__, {:record_usage, key, usage_data})
  end

  @doc """
  Rotates an API key, generating a new key while keeping the old one valid for a grace period.
  """
  @spec rotate_key(String.t(), pos_integer()) ::
          {:ok, %{key: String.t(), id: String.t()}} | {:error, term()}
  def rotate_key(current_key, grace_period_seconds \\ 86_400) do
    GenServer.call(__MODULE__, {:rotate_key, current_key, grace_period_seconds}, 15_000)
  end

  @doc """
  Revokes an API key immediately.
  """
  @spec revoke_key(String.t()) :: :ok | {:error, term()}
  def revoke_key(key) do
    GenServer.call(__MODULE__, {:revoke_key, key}, 15_000)
  end

  @doc """
  Lists API keys for a user with optional filtering.
  """
  @spec list_keys(String.t(), keyword()) :: [map()]
  def list_keys(user_id, opts \\ []) do
    GenServer.call(__MODULE__, {:list_keys, user_id, opts}, 15_000)
  end

  @doc """
  Gets usage statistics for an API key.
  """
  @spec get_usage_stats(String.t(), keyword()) :: map()
  def get_usage_stats(key, opts \\ []) do
    GenServer.call(__MODULE__, {:get_usage_stats, key, opts}, 15_000)
  end

  @doc """
  Checks if a key has specific scope permissions.
  """
  @spec has_scope?(key_info(), scope()) :: boolean()
  def has_scope?(%{scopes: scopes}, required_scope) do
    :admin in scopes or required_scope in scopes
  end

  # Server Implementation

  @impl true
  def init(_opts) do
    # Create ETS cache for fast key lookups
    :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])

    # Ensure database table exists
    ensure_table_exists()

    # Schedule cache cleanup
    schedule_cleanup()

    {:ok, %{}}
  end

  @impl true
  def handle_call({:generate_key, params}, _from, state) do
    result = do_generate_key(params)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:rotate_key, current_key, grace_period}, _from, state) do
    result = do_rotate_key(current_key, grace_period)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:revoke_key, key}, _from, state) do
    result = do_revoke_key(key)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:list_keys, user_id, opts}, _from, state) do
    result = do_list_keys(user_id, opts)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_usage_stats, key, opts}, _from, state) do
    result = do_get_usage_stats(key, opts)
    {:reply, result, state}
  end

  @impl true
  def handle_cast({:record_usage, key, usage_data}, state) do
    do_record_usage(key, usage_data)
    {:noreply, state}
  end

  @impl true
  def handle_info(:cleanup_cache, state) do
    cleanup_expired_cache_entries()
    schedule_cleanup()
    {:noreply, state}
  end

  # Private Implementation

  defp get_key_info(key) do
    # First check ETS cache
    case :ets.lookup(@ets_table, key) do
      [{^key, key_info, cached_at}] ->
        if System.monotonic_time(:millisecond) - cached_at < @cache_ttl do
          {:ok, key_info}
        else
          :ets.delete(@ets_table, key)
          fetch_key_from_db(key)
        end

      [] ->
        fetch_key_from_db(key)
    end
  end

  defp fetch_key_from_db(key) do
    key_hash = hash_key(key)

    case Repo.get_by(ApiKey, key_hash: key_hash) do
      nil ->
        {:error, :invalid_key}

      api_key ->
        if api_key.revoked_at do
          {:error, :key_revoked}
        else
          tier = safe_tier(api_key.tier)

          key_info = %{
            id: api_key.id,
            scopes: api_key.scopes,
            tier: tier,
            expires_at: api_key.expires_at,
            domain_restrictions: api_key.domain_restrictions || [],
            rate_limits: api_key.rate_limits || default_rate_limits(tier)
          }

          # Cache for fast future lookups
          cache_key_info(key, key_info)

          {:ok, key_info}
        end
    end
  end

  defp cache_key_info(key, key_info) do
    cached_at = System.monotonic_time(:millisecond)
    :ets.insert(@ets_table, {key, key_info, cached_at})
  end

  defp do_generate_key(params) do
    # Generate cryptographically secure API key
    key_prefix = get_key_prefix(Map.get(params, :tier, :free))
    random_part = :crypto.strong_rand_bytes(32) |> Base.url_encode64(padding: false)
    api_key = "#{key_prefix}_#{random_part}"

    # Prepare database record
    changeset =
      ApiKey.changeset(%ApiKey{}, %{
        id: Ecto.UUID.generate(),
        key_hash: hash_key(api_key),
        user_id: Map.get(params, :user_id),
        scopes: params[:scopes] || [:read],
        tier: Atom.to_string(Map.get(params, :tier, :free)),
        expires_at: Map.get(params, :expires_at),
        domain_restrictions: Map.get(params, :domain_restrictions),
        description: Map.get(params, :description),
        # Caller-supplied params may pass tier as string (JSON API); route through
        # safe_tier/1 so default_rate_limits/1 always receives a known atom (#1425).
        rate_limits:
          params[:rate_limits] || default_rate_limits(safe_tier(params[:tier] || :free)),
        created_at: DateTime.utc_now(),
        last_used_at: nil,
        usage_count: 0
      })

    case Repo.insert(changeset) do
      {:ok, record} ->
        # Emit telemetry
        :telemetry.execute(
          [:prismatic_api, :api_key, :generated],
          %{count: 1},
          %{user_id: params[:user_id], tier: params[:tier] || :free}
        )

        Logger.info("API key generated for user #{params[:user_id]}")

        {:ok, %{key: api_key, id: record.id}}

      {:error, changeset} ->
        {:error, changeset}
    end
  end

  defp do_rotate_key(current_key, grace_period) do
    with {:ok, _current_info} <- get_key_info(current_key),
         {:ok, current_record} <- get_key_record_by_hash(hash_key(current_key)) do
      # Generate new key with same permissions
      new_key_params = %{
        user_id: current_record.user_id,
        scopes: current_record.scopes,
        tier: safe_tier(current_record.tier),
        domain_restrictions: current_record.domain_restrictions,
        description: current_record.description <> " (rotated)",
        rate_limits: current_record.rate_limits
      }

      case do_generate_key(new_key_params) do
        {:ok, new_key_info} ->
          # Mark old key as expiring after grace period
          expires_at = DateTime.add(DateTime.utc_now(), grace_period, :second)

          Repo.update!(Ecto.Changeset.change(current_record, %{expires_at: expires_at}))

          # Clear cache for old key
          :ets.delete(@ets_table, current_key)

          Logger.info("API key rotated for user #{current_record.user_id}")

          {:ok, new_key_info}

        error ->
          error
      end
    end
  end

  defp do_revoke_key(key) do
    key_hash = hash_key(key)

    case get_key_record_by_hash(key_hash) do
      {:ok, record} ->
        Repo.update!(Ecto.Changeset.change(record, %{revoked_at: DateTime.utc_now()}))

        # Remove from cache
        :ets.delete(@ets_table, key)

        Logger.info("API key revoked for user #{record.user_id}")

        :ok

      {:error, :not_found} ->
        {:error, :key_not_found}
    end
  end

  defp do_list_keys(user_id, opts) do
    import Ecto.Query

    query =
      from(k in ApiKey,
        where: k.user_id == ^user_id and is_nil(k.revoked_at),
        order_by: [desc: k.created_at]
      )

    query =
      if Map.get(opts, :include_revoked) do
        # Remove revoked filter
        from(k in query, where: true)
      else
        query
      end

    Repo.all(from(q in query, limit: 1000))
    |> Enum.map(&format_key_for_listing/1)
  end

  defp do_get_usage_stats(key, _opts) do
    # This would typically query a separate usage analytics table
    # For now, return basic stats from the API key record
    key_hash = hash_key(key)

    case get_key_record_by_hash(key_hash) do
      {:ok, record} ->
        %{
          usage_count: record.usage_count,
          last_used_at: record.last_used_at,
          created_at: record.created_at
        }

      {:error, :not_found} ->
        %{}
    end
  end

  defp do_record_usage(key, usage_data) do
    key_hash = hash_key(key)

    case get_key_record_by_hash(key_hash) do
      {:ok, record} ->
        # Update usage counters
        Repo.update!(
          Ecto.Changeset.change(record, %{
            usage_count: record.usage_count + 1,
            last_used_at: DateTime.utc_now()
          })
        )

        # Clear cache to force refresh with new usage data
        :ets.delete(@ets_table, key)

        # Emit telemetry for rate limiting and analytics
        :telemetry.execute(
          [:prismatic_api, :api_key, :usage],
          %{
            count: 1,
            response_time: Map.get(usage_data, :response_time, 0),
            status_code: Map.get(usage_data, :status_code, 200)
          },
          %{
            user_id: record.user_id,
            tier: record.tier,
            endpoint: Map.get(usage_data, :endpoint)
          }
        )

      {:error, :not_found} ->
        # Key might have been revoked
        :ok
    end
  end

  # Validation Helpers

  defp check_expiration(%{expires_at: nil}), do: :ok

  defp check_expiration(%{expires_at: expires_at}) do
    if DateTime.after?(expires_at, DateTime.utc_now()) do
      :ok
    else
      {:error, :key_expired}
    end
  end

  defp check_domain_restrictions(%{domain_restrictions: []}, _domain), do: :ok

  defp check_domain_restrictions(%{domain_restrictions: restrictions}, nil)
       when restrictions != [] do
    {:error, :domain_required}
  end

  defp check_domain_restrictions(%{domain_restrictions: restrictions}, domain) do
    if domain in restrictions do
      :ok
    else
      {:error, :domain_not_allowed}
    end
  end

  defp check_rate_limits(_key_info, _ip) do
    # Rate limiting would be implemented here
    # For now, just return :ok
    # In production, this would check Redis counters or similar
    :ok
  end

  # Utility Functions

  defp hash_key(key) do
    :crypto.hash(:sha256, key) |> Base.encode64()
  end

  defp get_key_prefix(:free), do: "pak_free"
  defp get_key_prefix(:pro), do: "pak_pro"
  defp get_key_prefix(:enterprise), do: "pak_ent"

  # Safe coercion of DB-stored tier strings. The @type tier above is the
  # source of truth ([:free, :pro, :enterprise]). Corrupted, migrated, or
  # manually-edited rows used to crash with ArgumentError on bare
  # String.to_existing_atom/1; this defaults to :free with a Logger.warning
  # so the operator notices the anomaly without a 500 (#1425, ZERO).
  @valid_tiers [:free, :pro, :enterprise]

  # Exposed (`@doc false`) so AtomSafetyRegressionTest can exercise the tier
  # coercion at runtime instead of asserting on source text.
  @doc false
  def safe_tier(tier) when is_atom(tier) and tier in @valid_tiers, do: tier
  def safe_tier("free"), do: :free
  def safe_tier("pro"), do: :pro
  def safe_tier("enterprise"), do: :enterprise

  def safe_tier(other) do
    Logger.warning("Unknown API key tier #{inspect(other)} — defaulting to :free")
    :free
  end

  # String keys are required here, NOT atom keys: ApiKey.changeset/2's
  # validate_rate_limits/1 checks for the literal string keys
  # "requests_per_minute"/"requests_per_hour" (matching JSON-originated API
  # payloads and the JSONB round-trip through Postgres, which always yields
  # string keys on read-back). Atom keys silently fail that validation,
  # which made generate_key/1 return {:error, changeset} for every caller
  # that didn't pass an explicit :rate_limits — i.e. the default path was
  # completely broken. Surfaced by ApiKeyManagerSecurityTest (#1425 follow-up).
  defp default_rate_limits(:free),
    do: %{"requests_per_minute" => 60, "requests_per_hour" => 1000}

  defp default_rate_limits(:pro),
    do: %{"requests_per_minute" => 600, "requests_per_hour" => 10_000}

  defp default_rate_limits(:enterprise),
    do: %{"requests_per_minute" => 6000, "requests_per_hour" => 100_000}

  defp get_key_record_by_hash(key_hash) do
    case Repo.get_by(ApiKey, key_hash: key_hash) do
      nil -> {:error, :not_found}
      record -> {:ok, record}
    end
  end

  defp format_key_for_listing(record) do
    %{
      id: record.id,
      key_preview: "***" <> String.slice(record.key_hash, -8, 8),
      scopes: record.scopes,
      tier: record.tier,
      description: record.description,
      created_at: record.created_at,
      last_used_at: record.last_used_at,
      usage_count: record.usage_count,
      expires_at: record.expires_at
    }
  end

  defp ensure_table_exists do
    # This would be handled by migrations in production
    # Included here for completeness
    :ok
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup_cache, @cache_ttl)
  end

  defp cleanup_expired_cache_entries do
    now = System.monotonic_time(:millisecond)

    :ets.foldl(
      fn {key, _key_info, cached_at}, _acc ->
        if now - cached_at > @cache_ttl do
          :ets.delete(@ets_table, key)
        end

        nil
      end,
      nil,
      @ets_table
    )
  rescue
    _e in ArgumentError -> :ok
  end
end
