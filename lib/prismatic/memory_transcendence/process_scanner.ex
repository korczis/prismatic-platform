defmodule Prismatic.MemoryTranscendence.ProcessScanner do
  @moduledoc """
  Ultra-efficient process scanner for hibernation candidate identification.

  Provides high-performance scanning of all OTP processes to identify
  hibernation candidates based on memory usage, activity patterns, and
  process characteristics.

  NMND Doctrine: Production-grade scanning with zero shortcuts.
  NWB Doctrine: Permanent process monitoring with forward-only enhancement.

  ## Features

  - **Concurrent Process Scanning**: Parallel scanning of process information
  - **Memory Usage Analysis**: Detailed memory profiling per process
  - **Activity Pattern Detection**: Identifies idle and active processes
  - **Process Classification**: Categorizes processes by type and importance
  - **Performance Optimization**: Sub-millisecond scanning for thousands of processes
  - **Resource Monitoring**: Tracks CPU, memory, and message queue metrics

  ## Usage

  ```elixir
  # Scan hibernation candidates
  candidates = ProcessScanner.scan_hibernation_candidates()

  # Get detailed process information
  info = ProcessScanner.get_process_details(pid)

  # Scan memory-heavy processes
  heavy_processes = ProcessScanner.scan_memory_heavy_processes(threshold_mb: 64)

  # Get system-wide process statistics
  stats = ProcessScanner.get_system_stats()
  ```
  """

  require Logger

  @type process_info :: %{
    pid: pid(),
    memory: non_neg_integer(),
    message_queue_len: non_neg_integer(),
    status: atom(),
    reductions: non_neg_integer(),
    registered_name: atom() | nil,
    initial_call: {module(), atom(), arity()} | nil,
    current_function: {module(), atom(), arity()} | nil,
    process_type: atom(),
    priority: atom(),
    hibernation_candidate: boolean()
  }

  @type scan_options :: [
    min_memory_mb: non_neg_integer(),
    max_processes: non_neg_integer(),
    include_system_processes: boolean(),
    concurrent_scanning: boolean()
  ]

  # Default scanning parameters
  @default_scan_options [
    min_memory_mb: 1,
    max_processes: 10_000,
    include_system_processes: false,
    concurrent_scanning: true
  ]

  @hibernation_eligible_types [
    :genserver,
    :genstage,
    :task,
    :supervisor,
    :liveview
  ]

  @system_process_names [
    :kernel_sup,
    :logger,
    :application_controller,
    :code_server,
    :file_server_2,
    :inet_db,
    :global_name_server,
    :rex
  ]

  @doc """
  Scan all processes for hibernation candidates.

  Returns a list of {pid, process_info} tuples for processes that are
  eligible for hibernation based on memory usage and activity patterns.
  """
  @spec scan_hibernation_candidates(scan_options()) :: [{pid(), process_info()}]
  def scan_hibernation_candidates(opts \\ []) do
    options = Keyword.merge(@default_scan_options, opts)

    scan_start = System.monotonic_time(:microsecond)

    candidates = if options[:concurrent_scanning] do
      scan_processes_concurrent(options)
    else
      scan_processes_sequential(options)
    end

    scan_duration = System.monotonic_time(:microsecond) - scan_start

    Logger.debug("Process scan completed: #{length(candidates)} candidates found in #{div(scan_duration, 1000)}ms")

    emit_scan_telemetry(candidates, scan_duration)

    candidates
  end

  @doc """
  Get detailed information about a specific process.
  """
  @spec get_process_details(pid()) :: process_info() | nil
  def get_process_details(pid) when is_pid(pid) do
    case Process.info(pid, [
      :memory, :message_queue_len, :status, :reductions,
      :registered_name, :initial_call, :current_function,
      :priority, :trap_exit, :links, :monitors
    ]) do
      nil ->
        nil

      info_list ->
        process_info = Enum.into(info_list, %{})

        %{
          pid: pid,
          memory: process_info[:memory] || 0,
          message_queue_len: process_info[:message_queue_len] || 0,
          status: process_info[:status] || :unknown,
          reductions: process_info[:reductions] || 0,
          registered_name: process_info[:registered_name],
          initial_call: process_info[:initial_call],
          current_function: process_info[:current_function],
          process_type: classify_process_type(process_info),
          priority: process_info[:priority] || :normal,
          hibernation_candidate: is_hibernation_candidate?(process_info)
        }
    end
  end

  @doc """
  Scan for memory-heavy processes above a threshold.
  """
  @spec scan_memory_heavy_processes(keyword()) :: [{pid(), process_info()}]
  def scan_memory_heavy_processes(opts \\ []) do
    threshold_mb = Keyword.get(opts, :threshold_mb, 64)
    threshold_bytes = threshold_mb * 1024 * 1024

    all_processes = Process.list()

    all_processes
    |> Task.async_stream(fn pid ->
      case get_process_details(pid) do
        %{memory: memory} = info when memory > threshold_bytes ->
          {pid, info}
        _ ->
          nil
      end
    end, max_concurrency: System.schedulers_online() * 2, timeout: 5000)
    |> Stream.filter(fn
      {:ok, {_pid, _info}} -> true
      _ -> false
    end)
    |> Stream.map(fn {:ok, result} -> result end)
    |> Enum.to_list()
  end

  @doc """
  Get system-wide process statistics.
  """
  @spec get_system_stats() :: map()
  def get_system_stats do
    all_processes = Process.list()
    process_count = length(all_processes)

    # Sample processes for statistics
    sample_size = min(process_count, 1000)
    sample_processes = Enum.take_random(all_processes, sample_size)

    stats = sample_processes
            |> Task.async_stream(&get_process_details/1,
                 max_concurrency: System.schedulers_online(),
                 timeout: 5000)
            |> Stream.filter(fn
              {:ok, %{}} -> true
              _ -> false
            end)
            |> Stream.map(fn {:ok, info} -> info end)
            |> Enum.reduce(%{
              total_memory: 0,
              hibernating_count: 0,
              genserver_count: 0,
              task_count: 0,
              supervisor_count: 0,
              liveview_count: 0,
              high_memory_count: 0,
              idle_count: 0
            }, fn info, acc ->
              acc
              |> update_in([:total_memory], &(&1 + info.memory))
              |> update_in([process_counter_key(info.process_type)], &(&1 + 1))
              |> maybe_increment_hibernating(info)
              |> maybe_increment_high_memory(info)
              |> maybe_increment_idle(info)
            end)

    system_memory = :erlang.memory()

    Map.merge(stats, %{
      process_count: process_count,
      sample_size: sample_size,
      system_memory: system_memory,
      memory_per_process_avg: div(stats.total_memory, sample_size),
      hibernation_potential: stats.idle_count / sample_size
    })
  end

  @doc """
  Scan processes by type (GenServer, Task, Supervisor, etc.).
  """
  @spec scan_processes_by_type(atom(), scan_options()) :: [{pid(), process_info()}]
  def scan_processes_by_type(type, opts \\ []) do
    scan_hibernation_candidates(opts)
    |> Enum.filter(fn {_pid, info} -> info.process_type == type end)
  end

  @doc """
  Find processes with specific patterns (e.g., LiveView sessions, Chat sessions).
  """
  @spec find_processes_by_pattern(String.t(), scan_options()) :: [{pid(), process_info()}]
  def find_processes_by_pattern(pattern, opts \\ []) do
    scan_hibernation_candidates(opts)
    |> Enum.filter(fn {_pid, info} ->
      case info.initial_call do
        {module, _, _} ->
          module_name = to_string(module)
          String.contains?(module_name, pattern)
        _ ->
          false
      end
    end)
  end

  ## Private Functions

  defp scan_processes_concurrent(options) do
    all_processes = Process.list()
    max_processes = min(length(all_processes), options[:max_processes])
    processes_to_scan = Enum.take(all_processes, max_processes)

    processes_to_scan
    |> Task.async_stream(fn pid ->
      case get_detailed_process_info(pid, options) do
        %{hibernation_candidate: true} = info -> {pid, info}
        _ -> nil
      end
    end, max_concurrency: System.schedulers_online() * 2, timeout: 10_000)
    |> Stream.filter(fn
      {:ok, {_pid, _info}} -> true
      _ -> false
    end)
    |> Stream.map(fn {:ok, result} -> result end)
    |> Enum.to_list()
  end

  defp scan_processes_sequential(options) do
    all_processes = Process.list()
    max_processes = min(length(all_processes), options[:max_processes])

    all_processes
    |> Enum.take(max_processes)
    |> Enum.reduce([], fn pid, acc ->
      case get_detailed_process_info(pid, options) do
        %{hibernation_candidate: true} = info -> [{pid, info} | acc]
        _ -> acc
      end
    end)
    |> Enum.reverse()
  end

  defp get_detailed_process_info(pid, options) do
    case get_process_details(pid) do
      nil ->
        nil

      info ->
        if should_include_process?(info, options) do
          enhanced_info = enhance_process_info(info)
          %{enhanced_info | hibernation_candidate: is_hibernation_candidate?(enhanced_info)}
        else
          nil
        end
    end
  end

  defp should_include_process?(info, options) do
    memory_check = info.memory >= (options[:min_memory_mb] * 1024 * 1024)
    system_check = options[:include_system_processes] or not is_system_process?(info)

    memory_check and system_check
  end

  defp is_system_process?(info) do
    case info.registered_name do
      nil -> false
      name -> name in @system_process_names
    end
  end

  defp enhance_process_info(info) do
    # Add additional analysis
    idle_score = calculate_idle_score(info)
    memory_pressure_score = calculate_memory_pressure_score(info)
    hibernation_priority = calculate_hibernation_priority(info)

    Map.merge(info, %{
      idle_score: idle_score,
      memory_pressure_score: memory_pressure_score,
      hibernation_priority: hibernation_priority
    })
  end

  defp calculate_idle_score(info) do
    # Simple idle scoring based on message queue and status
    base_score = case info.status do
      :waiting -> 0.8
      :running -> 0.1
      :hibernating -> 1.0
      :suspended -> 0.9
      _ -> 0.5
    end

    # Adjust based on message queue
    queue_penalty = min(info.message_queue_len * 0.1, 0.5)

    max(base_score - queue_penalty, 0.0)
  end

  defp calculate_memory_pressure_score(info) do
    # Memory pressure scoring (0.0 = low pressure, 1.0 = high pressure)
    memory_mb = div(info.memory, 1024 * 1024)

    cond do
      memory_mb > 128 -> 1.0  # High pressure
      memory_mb > 64 -> 0.7   # Medium-high pressure
      memory_mb > 32 -> 0.5   # Medium pressure
      memory_mb > 16 -> 0.3   # Low-medium pressure
      true -> 0.1            # Low pressure
    end
  end

  defp calculate_hibernation_priority(info) do
    # Combine idle score and memory pressure for hibernation priority
    (info[:idle_score] || 0.0) * 0.6 + (info[:memory_pressure_score] || 0.0) * 0.4
  end

  defp classify_process_type(process_info) do
    case process_info[:initial_call] do
      {:gen_server, :init_it, 6} -> :genserver
      {:gen_server, :init_it, _} -> :genserver
      {:gen_statem, :init_it, 6} -> :genstatem
      {:gen_stage, :init_it, _} -> :genstage
      {:supervisor, :init, _} -> :supervisor
      {:supervisor2, :init, _} -> :supervisor
      {:task, :init, _} -> :task
      {:proc_lib, :init_p_do_apply, _} -> :proc_lib
      {Phoenix.LiveView.Channel, :init, _} -> :liveview
      {Phoenix.Channel, :init, _} -> :phoenix_channel
      {:ranch_conns_sup, :init, _} -> :ranch_connection
      {:cowboy_clear, :init, _} -> :cowboy_connection
      {module, _, _} when is_atom(module) ->
        module_name = to_string(module)
        cond do
          String.contains?(module_name, "LiveView") -> :liveview
          String.contains?(module_name, "Channel") -> :phoenix_channel
          String.contains?(module_name, "Supervisor") -> :supervisor
          String.contains?(module_name, "GenServer") -> :genserver
          String.contains?(module_name, "Task") -> :task
          String.contains?(module_name, "Agent") -> :agent
          true -> :other
        end
      _ ->
        :unknown
    end
  end

  defp is_hibernation_candidate?(process_info) do
    type_eligible = process_info[:process_type] in @hibernation_eligible_types
    not_hibernating = process_info[:status] != :hibernating
    not_system = not is_system_process?(process_info)
    sufficient_memory = process_info[:memory] > (1024 * 1024) # 1MB minimum

    type_eligible and not_hibernating and not_system and sufficient_memory
  end

  defp process_counter_key(:genserver), do: :genserver_count
  defp process_counter_key(:genstage), do: :genstage_count
  defp process_counter_key(:genstatem), do: :genstatem_count
  defp process_counter_key(:task), do: :task_count
  defp process_counter_key(:supervisor), do: :supervisor_count
  defp process_counter_key(:liveview), do: :liveview_count
  defp process_counter_key(:phoenix_channel), do: :channel_count
  defp process_counter_key(_), do: :other_count

  defp maybe_increment_hibernating(acc, %{status: :hibernating}),
    do: update_in(acc, [:hibernating_count], &(&1 + 1))
  defp maybe_increment_hibernating(acc, _), do: acc

  defp maybe_increment_high_memory(acc, %{memory: memory}) when memory > 64 * 1024 * 1024,
    do: update_in(acc, [:high_memory_count], &(&1 + 1))
  defp maybe_increment_high_memory(acc, _), do: acc

  defp maybe_increment_idle(acc, %{idle_score: score}) when score > 0.6,
    do: update_in(acc, [:idle_count], &(&1 + 1))
  defp maybe_increment_idle(acc, _), do: acc

  defp emit_scan_telemetry(candidates, scan_duration) do
    candidate_count = length(candidates)

    total_memory = candidates
                   |> Enum.map(fn {_pid, info} -> info.memory end)
                   |> Enum.sum()

    :telemetry.execute(
      [:prismatic, :memory_transcendence, :process_scan],
      %{
        candidate_count: candidate_count,
        total_memory: total_memory,
        scan_duration_us: scan_duration
      },
      %{
        scan_type: :hibernation_candidates
      }
    )
  end
end
