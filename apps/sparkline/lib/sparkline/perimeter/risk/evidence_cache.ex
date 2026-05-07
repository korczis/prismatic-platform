defmodule Sparkline.Perimeter.Risk.EvidenceCache do
  @moduledoc """
  High-performance evidence caching system using ETS.

  Features:
  - TTL-based expiration
  - LRU eviction
  - Memory-aware caching
  - Compression for large evidence sets
  """

  use GenServer
  require Logger

  @table_name :risk_evidence_cache
  @max_cache_size_mb 500
  @default_ttl_seconds 3600
  @cleanup_interval :timer.minutes(5)
  @compression_threshold_kb 10

  # HMAC algorithm for integrity verification
  @hmac_algorithm :sha256

  # ============================================================================
  # Cache Integrity - HMAC Verification
  # ============================================================================

  @doc """
  Computes HMAC for cache entry integrity verification.

  The HMAC key is derived from:
  1. Environment variable PRISMATIC_CACHE_HMAC_KEY
  2. Or machine-specific entropy (for development)

  ## Example

      iex> compute_cache_hmac("example.com", %{score: 85})
      "a1b2c3..."
  """
  @spec compute_cache_hmac(String.t(), term()) :: binary()
  def compute_cache_hmac(domain, data) do
    hmac_key = get_hmac_key()
    canonical = canonical_data(domain, data)
    :crypto.mac(:hmac, @hmac_algorithm, hmac_key, canonical)
  end

  @doc """
  Verifies HMAC integrity of cached data.

  Returns true if the HMAC matches, false if data was tampered.

  ## Example

      iex> verify_cache_integrity("example.com", %{score: 85}, stored_hmac)
      true
  """
  @spec verify_cache_integrity(String.t(), term(), binary()) :: boolean()
  def verify_cache_integrity(domain, data, stored_hmac) do
    computed_hmac = compute_cache_hmac(domain, data)
    secure_compare(computed_hmac, stored_hmac)
  end

  @doc """
  Generates a new HMAC key for key rotation.

  Key rotation process:
  1. Generate new key
  2. Store as PRISMATIC_CACHE_HMAC_KEY_NEW
  3. During transition, verify with both keys
  4. After migration, promote new key to primary
  """
  @spec generate_hmac_key() :: binary()
  def generate_hmac_key do
    :crypto.strong_rand_bytes(32)
  end

  defp get_hmac_key do
    case System.get_env("PRISMATIC_CACHE_HMAC_KEY") do
      nil ->
        # Development fallback - derive from machine-specific entropy
        # In production, this MUST be set via environment
        derive_development_key()

      key ->
        Base.decode64!(key)
    end
  end

  defp derive_development_key do
    # Deterministic key for development, based on machine identity
    entropy =
      [
        :erlang.system_info(:system_architecture),
        :erlang.system_info(:otp_release),
        node()
      ]
      |> Enum.join(":")

    :crypto.hash(:sha256, entropy)
  end

  defp canonical_data(domain, data) do
    # Canonical representation for deterministic HMAC
    # Sort keys for consistent ordering
    canonical_json = Jason.encode!(%{domain: domain, data: data}, keys: :atoms!)
    # Add versioning for future schema changes
    "v1:" <> canonical_json
  end

  defp secure_compare(a, b) when byte_size(a) == byte_size(b) do
    # Constant-time comparison to prevent timing attacks
    :crypto.hash_equals(a, b)
  end

  defp secure_compare(_, _), do: false

  defstruct [
    :table,
    :max_size_bytes,
    :current_size_bytes,
    :hit_count,
    :miss_count,
    :eviction_count
  ]

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get cached evidence for a domain.

  Verifies HMAC integrity before returning data.
  If integrity check fails, deletes entry and returns :integrity_error.
  """
  def get(domain) do
    case :ets.lookup(@table_name, domain) do
      [{^domain, entry, expiry, _access_time, stored_hmac}] ->
        if DateTime.compare(DateTime.utc_now(), expiry) == :lt do
          # Decompress if needed
          data = maybe_decompress(entry)

          # SECURITY: Verify HMAC integrity before returning data
          if verify_cache_integrity(domain, data, stored_hmac) do
            # Update access time for LRU
            :ets.update_element(@table_name, domain, {4, DateTime.utc_now()})

            # Increment hit counter
            :ets.update_counter(@table_name, :stats, {2, 1}, {:stats, 0, 0})

            {:ok, data}
          else
            # SECURITY: Tampering detected - delete entry and alert
            Logger.warning("[CACHE SECURITY] Integrity verification failed for domain: #{domain}")
            :ets.delete(@table_name, domain)

            :telemetry.execute(
              [:sparkline, :cache, :integrity_violation],
              %{timestamp: System.system_time()},
              %{domain: domain}
            )

            {:error, :integrity_violation}
          end
        else
          # Entry expired
          :ets.delete(@table_name, domain)
          GenServer.cast(__MODULE__, {:update_size, -byte_size(:erlang.term_to_binary(entry))})

          # Increment miss counter
          :ets.update_counter(@table_name, :stats, {3, 1}, {:stats, 0, 0})
          :miss
        end

      # Legacy format without HMAC - treat as miss for security
      [{^domain, _entry, _expiry}] ->
        Logger.info("[CACHE] Evicting legacy entry without HMAC: #{domain}")
        :ets.delete(@table_name, domain)
        :miss

      [] ->
        # Increment miss counter
        :ets.update_counter(@table_name, :stats, {3, 1}, {:stats, 0, 0})
        :miss
    end
  end

  @doc """
  Store evidence in cache with TTL.
  """
  def put(domain, data, ttl_seconds \\ @default_ttl_seconds) do
    GenServer.call(__MODULE__, {:put, domain, data, ttl_seconds}, 5_000)
  end

  @doc """
  Clear specific domain from cache.
  """
  def delete(domain) do
    GenServer.call(__MODULE__, {:delete, domain}, 5_000)
  end

  @doc """
  Clear all cached evidence.
  """
  def clear_all do
    GenServer.call(__MODULE__, :clear_all, 5_000)
  end

  @doc """
  Get cache statistics.
  """
  def stats do
    GenServer.call(__MODULE__, :stats, 5_000)
  end

  @doc """
  Warm up cache with batch of domains.
  """
  def warmup(domains, calculator_fn) when is_list(domains) do
    tasks =
      domains
      |> Enum.chunk_every(10)
      |> Enum.map(fn chunk ->
        Task.async(fn ->
          Enum.each(chunk, fn domain ->
            case calculator_fn.(domain) do
              {:ok, data} -> put(domain, data)
              _ -> :ok
            end
          end)
        end)
      end)

    Task.await_many(tasks, :timer.seconds(30))
    :ok
  end

  # Server callbacks

  @impl true
  def init(opts) do
    # Create ETS table
    table =
      :ets.new(@table_name, [
        :named_table,
        :public,
        :set,
        read_concurrency: true,
        write_concurrency: true
      ])

    # Initialize stats
    :ets.insert(@table_name, {:stats, 0, 0})

    state = %__MODULE__{
      table: table,
      max_size_bytes: Keyword.get(opts, :max_size_mb, @max_cache_size_mb) * 1_048_576,
      current_size_bytes: 0,
      hit_count: 0,
      miss_count: 0,
      eviction_count: 0
    }

    # Schedule periodic cleanup
    Process.send_after(self(), :cleanup, @cleanup_interval)

    {:ok, state}
  end

  @impl true
  def handle_call({:put, domain, data, ttl_seconds}, _from, state) do
    # Calculate entry size
    entry = maybe_compress(data)
    entry_size = byte_size(:erlang.term_to_binary(entry))

    # Check if eviction needed
    new_state = maybe_evict(state, entry_size)

    # SECURITY: Compute HMAC for integrity verification
    hmac = compute_cache_hmac(domain, data)

    # Store in cache with HMAC
    expiry = DateTime.add(DateTime.utc_now(), ttl_seconds, :second)
    access_time = DateTime.utc_now()
    :ets.insert(@table_name, {domain, entry, expiry, access_time, hmac})

    # Update size (include HMAC size)
    total_entry_size = entry_size + byte_size(hmac)

    updated_state = %{
      new_state
      | current_size_bytes: new_state.current_size_bytes + total_entry_size
    }

    {:reply, :ok, updated_state}
  end

  @impl true
  def handle_call({:delete, domain}, _from, state) do
    case :ets.lookup(@table_name, domain) do
      [{^domain, entry, _, _, hmac}] ->
        # 5-tuple format: {domain, entry, expiry, access_time, hmac}
        :ets.delete(@table_name, domain)
        entry_size = byte_size(:erlang.term_to_binary(entry)) + byte_size(hmac)

        {:reply, :ok,
         %{state | current_size_bytes: max(0, state.current_size_bytes - entry_size)}}

      [{^domain, entry, _, _}] ->
        # Legacy 4-tuple format without HMAC
        :ets.delete(@table_name, domain)
        entry_size = byte_size(:erlang.term_to_binary(entry))

        {:reply, :ok,
         %{state | current_size_bytes: max(0, state.current_size_bytes - entry_size)}}

      [] ->
        {:reply, :ok, state}
    end
  end

  @impl true
  def handle_call(:clear_all, _from, state) do
    :ets.delete_all_objects(@table_name)
    :ets.insert(@table_name, {:stats, 0, 0})

    {:reply, :ok, %{state | current_size_bytes: 0, eviction_count: 0}}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    [{:stats, hits, misses}] = :ets.lookup(@table_name, :stats)

    cache_stats = %{
      size_mb: state.current_size_bytes / 1_048_576,
      max_size_mb: state.max_size_bytes / 1_048_576,
      utilization: state.current_size_bytes / state.max_size_bytes * 100,
      # Exclude stats entry
      entries: :ets.info(@table_name, :size) - 1,
      hit_count: hits,
      miss_count: misses,
      hit_rate: calculate_hit_rate(hits, misses),
      eviction_count: state.eviction_count
    }

    {:reply, cache_stats, state}
  end

  @impl true
  def handle_cast({:update_size, delta}, state) do
    {:noreply, %{state | current_size_bytes: max(0, state.current_size_bytes + delta)}}
  end

  @impl true
  def handle_info(:cleanup, state) do
    # Remove expired entries
    now = DateTime.utc_now()

    expired_size =
      :ets.foldl(
        fn
          {:stats, _, _}, acc ->
            acc

          {domain, entry, expiry, _}, acc ->
            if DateTime.compare(now, expiry) == :gt do
              :ets.delete(@table_name, domain)
              acc + byte_size(:erlang.term_to_binary(entry))
            else
              acc
            end
        end,
        0,
        @table_name
      )

    # Schedule next cleanup
    Process.send_after(self(), :cleanup, @cleanup_interval)

    {:noreply, %{state | current_size_bytes: max(0, state.current_size_bytes - expired_size)}}
  end

  # Private functions

  defp maybe_compress(data) do
    binary = :erlang.term_to_binary(data)

    if byte_size(binary) > @compression_threshold_kb * 1024 do
      {:compressed, :zlib.compress(binary)}
    else
      data
    end
  end

  defp maybe_decompress({:compressed, compressed_data}) do
    compressed_data
    |> :zlib.uncompress()
    |> :erlang.binary_to_term([:safe])
  end

  defp maybe_decompress(data), do: data

  defp maybe_evict(state, needed_bytes) do
    available = state.max_size_bytes - state.current_size_bytes

    if available >= needed_bytes do
      state
    else
      # Need to evict - use LRU strategy
      # Free 10% extra
      bytes_to_free = needed_bytes - available + state.max_size_bytes * 0.1

      entries =
        :ets.tab2list(@table_name)
        |> Enum.reject(fn
          {:stats, _, _} -> true
          _ -> false
        end)
        |> Enum.sort_by(fn {_, _, _, access_time} -> access_time end)

      {freed_bytes, evicted_count} =
        Enum.reduce_while(entries, {0, 0}, fn {domain, entry, _, _}, {freed, count} ->
          if freed >= bytes_to_free do
            {:halt, {freed, count}}
          else
            :ets.delete(@table_name, domain)
            entry_size = byte_size(:erlang.term_to_binary(entry))
            {:cont, {freed + entry_size, count + 1}}
          end
        end)

      Logger.info(
        "Cache eviction: freed #{freed_bytes} bytes by evicting #{evicted_count} entries"
      )

      %{
        state
        | current_size_bytes: max(0, state.current_size_bytes - freed_bytes),
          eviction_count: state.eviction_count + evicted_count
      }
    end
  end

  defp calculate_hit_rate(0, 0), do: 0.0

  defp calculate_hit_rate(hits, misses) do
    hits / (hits + misses) * 100
  end
end
