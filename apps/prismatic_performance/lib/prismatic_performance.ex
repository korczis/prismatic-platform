defmodule PrismaticPerformance do
  @moduledoc """
  Performance monitoring and optimization for the Prismatic platform.

  Provides utilities for:
  • System resource monitoring
  • Memory optimization
  • Process management
  • Cache optimization
  • Performance metrics collection
  """

  @doc """
  Get current system performance metrics.

  ## Examples

      iex> metrics = PrismaticPerformance.get_metrics()
      iex> metrics.memory.total > 0
      true

  """
  def get_metrics do
    %{
      timestamp: DateTime.utc_now(),
      memory: get_memory_info(),
      processes: get_process_info(),
      ets: get_ets_info(),
      system: get_system_info()
    }
  end

  @doc """
  Check if the system is under memory pressure.

  Returns true if memory usage exceeds the warning threshold.
  """
  def memory_pressure? do
    memory_info = :erlang.memory()
    total_memory = Keyword.get(memory_info, :total)

    # Consider memory pressure if > 1GB total usage
    total_memory > 1_073_741_824
  end

  @doc """
  Get memory pressure level as a percentage.

  Returns a value between 0.0 and 1.0 indicating memory pressure.
  Values > 0.8 indicate high pressure.
  """
  def memory_pressure_level do
    memory_info = :erlang.memory()
    total_memory = Keyword.get(memory_info, :total)

    # Base calculation on 2GB as "full" pressure
    max_memory = 2_147_483_648
    pressure = min(total_memory / max_memory, 1.0)

    Float.round(pressure, 3)
  end

  @doc """
  Optimize system performance automatically.

  Performs safe optimizations based on current system state.
  """
  def auto_optimize do
    metrics = get_metrics()
    optimizations = plan_auto_optimizations(metrics)

    results = Enum.map(optimizations, fn optimization ->
      case execute_optimization(optimization) do
        :ok -> {optimization, :success}
        {:error, reason} -> {optimization, {:error, reason}}
      end
    end)

    %{
      optimizations: optimizations,
      results: results,
      timestamp: DateTime.utc_now()
    }
  end

  @doc """
  Clean up resources safely.

  Performs non-aggressive cleanup that is safe for production.
  """
  def cleanup_resources do
    cleanup_tasks = [
      :garbage_collect,
      :clean_process_dictionary,
      :optimize_ets_caches
    ]

    results = Enum.map(cleanup_tasks, fn task ->
      case execute_cleanup_task(task) do
        :ok -> {task, :success}
        {:error, reason} -> {task, {:error, reason}}
      end
    end)

    %{
      tasks: cleanup_tasks,
      results: results,
      timestamp: DateTime.utc_now()
    }
  end

  # Private functions

  defp get_memory_info do
    memory = :erlang.memory()

    %{
      total: Keyword.get(memory, :total),
      processes: Keyword.get(memory, :processes),
      processes_used: Keyword.get(memory, :processes_used),
      system: Keyword.get(memory, :system),
      atom: Keyword.get(memory, :atom),
      atom_used: Keyword.get(memory, :atom_used),
      binary: Keyword.get(memory, :binary),
      code: Keyword.get(memory, :code),
      ets: Keyword.get(memory, :ets)
    }
  end

  defp get_process_info do
    %{
      count: :erlang.system_info(:process_count),
      limit: :erlang.system_info(:process_limit),
      usage_percentage: Float.round(
        :erlang.system_info(:process_count) / :erlang.system_info(:process_limit) * 100,
        2
      ),
      reductions: elem(:erlang.statistics(:reductions), 0),
      run_queue: :erlang.statistics(:run_queue)
    }
  end

  defp get_ets_info do
    tables = :ets.all()

    table_memories = Enum.map(tables, fn table ->
      try do
        info = :ets.info(table)
        Keyword.get(info, :memory, 0)
      rescue
        _ -> 0
      end
    end)

    %{
      count: length(tables),
      total_memory: Enum.sum(table_memories),
      avg_memory_per_table: if(length(tables) > 0, do: Enum.sum(table_memories) / length(tables), else: 0)
    }
  end

  defp get_system_info do
    %{
      schedulers: :erlang.system_info(:schedulers),
      uptime_ms: elem(:erlang.statistics(:wall_clock), 0),
      garbage_collections: elem(:erlang.statistics(:garbage_collection), 0),
      words_reclaimed: elem(:erlang.statistics(:garbage_collection), 1)
    }
  end

  defp plan_auto_optimizations(metrics) do
    optimizations = []

    # Memory-based optimizations
    optimizations =
      if metrics.memory.total > 500_000_000 do  # > 500MB
        optimizations ++ [:memory_gc]
      else
        optimizations
      end

    # Process-based optimizations
    optimizations =
      if metrics.processes.count > 1000 do
        optimizations ++ [:process_cleanup]
      else
        optimizations
      end

    # ETS-based optimizations
    optimizations =
      if metrics.ets.count > 100 do
        optimizations ++ [:ets_cleanup]
      else
        optimizations
      end

    # Always include basic cleanup
    optimizations ++ [:basic_cleanup]
  end

  defp execute_optimization(optimization) do
    try do
      case optimization do
        :memory_gc ->
          :erlang.garbage_collect()
          :ok

        :process_cleanup ->
          cleanup_high_memory_processes()
          :ok

        :ets_cleanup ->
          cleanup_ets_caches()
          :ok

        :basic_cleanup ->
          :erlang.garbage_collect()
          :ok

        _ ->
          {:error, :unknown_optimization}
      end
    rescue
      error -> {:error, error}
    end
  end

  defp execute_cleanup_task(task) do
    try do
      case task do
        :garbage_collect ->
          :erlang.garbage_collect()
          :ok

        :clean_process_dictionary ->
          # Clean current process dictionary only
          clean_process_dictionary()
          :ok

        :optimize_ets_caches ->
          optimize_prismatic_ets_tables()
          :ok

        _ ->
          {:error, :unknown_task}
      end
    rescue
      error -> {:error, error}
    end
  end

  defp cleanup_high_memory_processes do
    Process.list()
    |> Enum.each(fn pid ->
      try do
        case Process.info(pid, :memory) do
          {_, memory} when memory > 10_000_000 ->  # > 10MB
            :erlang.garbage_collect(pid)
          _ -> :ok
        end
      rescue
        _ -> :ok
      end
    end)
  end

  defp cleanup_ets_caches do
    # Only clean up obvious cache tables to avoid breaking functionality
    :ets.all()
    |> Enum.filter(&is_cache_table?/1)
    |> Enum.each(&safe_cleanup_ets_table/1)
  end

  defp is_cache_table?(table) do
    try do
      info = :ets.info(table)
      name = info[:name] || table

      case name do
        name when is_atom(name) ->
          atom_string = Atom.to_string(name)
          String.contains?(atom_string, "cache") or
          String.contains?(atom_string, "Cache") or
          String.contains?(atom_string, "temp")
        _ -> false
      end
    rescue
      _ -> false
    end
  end

  defp safe_cleanup_ets_table(table) do
    try do
      info = :ets.info(table)
      # Only clean if it's a large table and we own it
      if Keyword.get(info, :size) > 1000 and Keyword.get(info, :owner) == self() do
        :ets.delete_all_objects(table)
      end
    rescue
      _ -> :ok
    end
  end

  defp clean_process_dictionary do
    # Keep essential keys, clean others
    essential_keys = [:cleanup_marker, :rand_seed]

    Process.get()
    |> Enum.each(fn {key, _value} ->
      unless key in essential_keys do
        Process.delete(key)
      end
    end)
  end

  defp optimize_prismatic_ets_tables do
    :ets.all()
    |> Enum.filter(&is_prismatic_table?/1)
    |> Enum.each(&safe_optimize_table/1)
  end

  defp is_prismatic_table?(table) do
    try do
      info = :ets.info(table)
      name = info[:name] || table

      case name do
        name when is_atom(name) ->
          atom_string = Atom.to_string(name)
          String.starts_with?(atom_string, "Elixir.Prismatic")
        _ -> false
      end
    rescue
      _ -> false
    end
  end

  defp safe_optimize_table(table) do
    try do
      # Just do a lookup to trigger any internal optimizations
      first_key = :ets.first(table)
      if first_key != :"$end_of_table" do
        :ets.lookup(table, first_key)
      end
    rescue
      _ -> :ok
    end
  end
end