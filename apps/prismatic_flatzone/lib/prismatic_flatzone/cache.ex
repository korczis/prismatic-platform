defmodule PrismaticFlatzone.Cache do
  @moduledoc """
  ETS-backed cache pro parsovaná data Flat Zone reportů.

  Entry shape: `{report_id :: String.t(), data :: map(), expires_at_ms :: integer()}`.

  Veřejné API (`get/1`, `put/3`) provádí přímý `:ets.lookup` (O(1)) bez
  GenServer call — GenServer je jen owner tabulky a pisatel statistik.

  ## TTL

  `expires_at_ms` se počítá při `put/3` jako `System.system_time(:millisecond)
  + cache_ttl_ms`. `get/1` provede TTL check a expirovanou entry odstraní.
  """

  use GenServer

  @table_name :prismatic_flatzone_cache
  @stats_key :__flatzone_cache_stats__

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "Vrátí cached data pro report. `:not_cached` pokud chybí, `:expired` pokud TTL vypršelo."
  @spec get(String.t()) :: {:ok, map()} | {:error, :not_cached | :expired}
  def get(report_id) when is_binary(report_id) do
    case :ets.lookup(@table_name, report_id) do
      [{^report_id, data, expires_at}] ->
        if System.system_time(:millisecond) <= expires_at do
          increment_stat(:hits)
          {:ok, data}
        else
          :ets.delete(@table_name, report_id)
          increment_stat(:expirations)
          {:error, :expired}
        end

      [] ->
        increment_stat(:misses)
        {:error, :not_cached}
    end
  end

  @doc "Uloží data s TTL v ms. Pokud `ttl_ms` chybí, použije se konfigurace."
  @spec put(String.t(), map(), pos_integer() | nil) :: :ok
  def put(report_id, data, ttl_ms \\ nil) when is_binary(report_id) and is_map(data) do
    ttl = ttl_ms || Application.get_env(:prismatic_flatzone, :cache_ttl_ms, 300_000)
    expires_at = System.system_time(:millisecond) + ttl
    :ets.insert(@table_name, {report_id, data, expires_at})
    increment_stat(:puts)
    :ok
  end

  @doc "Odstraní entry pro report bez ohledu na TTL."
  @spec invalidate(String.t()) :: :ok
  def invalidate(report_id) when is_binary(report_id) do
    :ets.delete(@table_name, report_id)
    increment_stat(:invalidations)
    :ok
  end

  @doc "Vrátí cache statistiky (hits, misses, puts, expirations, invalidations)."
  @spec stats() :: map()
  def stats do
    case :ets.lookup(@table_name, @stats_key) do
      [{@stats_key, stats}] -> stats
      [] -> empty_stats()
    end
  end

  @doc "Smaže všechna data, resetuje statistiky."
  @spec clear() :: :ok
  def clear do
    GenServer.call(__MODULE__, :clear, 5_000)
  end

  @impl true
  def init(_opts) do
    table =
      :ets.new(@table_name, [
        :named_table,
        :set,
        :public,
        read_concurrency: true,
        write_concurrency: true
      ])

    :ets.insert(table, {@stats_key, empty_stats()})
    {:ok, %{table: table}}
  end

  @impl true
  def handle_call(:clear, _from, state) do
    :ets.delete_all_objects(@table_name)
    :ets.insert(@table_name, {@stats_key, empty_stats()})
    {:reply, :ok, state}
  end

  defp empty_stats do
    %{hits: 0, misses: 0, puts: 0, expirations: 0, invalidations: 0}
  end

  defp increment_stat(field) do
    case :ets.lookup(@table_name, @stats_key) do
      [{@stats_key, stats}] ->
        :ets.insert(@table_name, {@stats_key, Map.update(stats, field, 1, &(&1 + 1))})

      [] ->
        :ets.insert(@table_name, {@stats_key, Map.put(empty_stats(), field, 1)})
    end

    :ok
  end
end
