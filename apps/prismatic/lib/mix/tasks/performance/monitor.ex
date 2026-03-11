defmodule Mix.Tasks.Performance.Monitor do
  @shortdoc "Monitor system performance and resource usage"

  @moduledoc """
  Monitor system performance and resource usage for the Prismatic platform.

  ## Examples

      mix performance.monitor           # Show current metrics
      mix performance.monitor --watch   # Continuous monitoring
      mix performance.monitor --memory  # Memory-focused monitoring
      mix performance.monitor --json    # JSON output for automation

  """

  use Mix.Task

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    {options, _, _} =
      OptionParser.parse(args,
        switches: [
          watch: :boolean,
          memory: :boolean,
          json: :boolean,
          interval: :integer,
          help: :boolean
        ],
        aliases: [
          w: :watch,
          m: :memory,
          j: :json,
          i: :interval,
          h: :help
        ]
      )

    if Map.get(options, :help) do
      show_help()
    else
      monitor_performance(options)
    end
  end

  defp monitor_performance(options) do
    interval = Map.get(options, :interval, 5000)

    if Map.get(options, :watch) do
      watch_performance(options, interval)
    else
      show_current_metrics(options)
    end
  end

  defp watch_performance(options, interval) do
    Mix.Shell.IO.info("🔄 Performance monitoring (Ctrl+C to stop)")
    Mix.Shell.IO.info("📊 Refresh interval: #{interval}ms")
    Mix.Shell.IO.info("")

    Stream.repeatedly(fn ->
      show_current_metrics(options)

      receive do
      after
        interval -> :ok
      end

      clear_screen()
    end)
    # Prevent infinite loop
    |> Enum.take(1000)
  end

  defp show_current_metrics(options) do
    metrics = collect_metrics()

    if Map.get(options, :json) do
      show_json_metrics(metrics)
    else
      show_formatted_metrics(metrics, options)
    end
  end

  defp collect_metrics do
    %{
      timestamp: DateTime.utc_now(),
      memory: collect_memory_metrics(),
      processes: collect_process_metrics(),
      ets: collect_ets_metrics(),
      otp: collect_otp_metrics(),
      system: collect_system_metrics()
    }
  end

  defp collect_memory_metrics do
    memory_info = :erlang.memory()

    %{
      total: Map.get(memory_info, :total),
      process: Map.get(memory_info, :processes),
      process_used: Map.get(memory_info, :processes_used),
      system: Map.get(memory_info, :system),
      atom: Map.get(memory_info, :atom),
      atom_used: Map.get(memory_info, :atom_used),
      binary: Map.get(memory_info, :binary),
      code: Map.get(memory_info, :code),
      ets: Map.get(memory_info, :ets)
    }
  end

  defp collect_process_metrics do
    %{
      count: :erlang.system_info(:process_count),
      limit: :erlang.system_info(:process_limit),
      reductions: :erlang.statistics(:reductions),
      run_queue: :erlang.statistics(:run_queue)
    }
  end

  defp collect_ets_metrics do
    tables = :ets.all()

    table_info =
      Enum.map(tables, fn table ->
        try do
          info = :ets.info(table)

          %{
            name: table,
            size: Map.get(info, :size, 0),
            memory: Map.get(info, :memory, 0),
            type: Map.get(info, :type)
          }
        rescue
          _ -> nil
        end
      end)
      |> Enum.reject(&is_nil/1)
      |> Enum.sort_by(& &1.memory, :desc)

    %{
      count: length(tables),
      total_memory: Enum.sum(Enum.map(table_info, & &1.memory)),
      largest_tables: Enum.take(table_info, 10)
    }
  end

  defp collect_otp_metrics do
    applications = Application.started_applications()

    %{
      applications_count: length(applications),
      applications:
        Enum.map(applications, fn {app, _, version} ->
          %{name: app, version: version}
        end),
      supervisors: count_supervisors()
    }
  end

  defp collect_system_metrics do
    %{
      schedulers: :erlang.system_info(:schedulers),
      uptime: :erlang.statistics(:wall_clock),
      io: :erlang.statistics(:io),
      garbage_collection: :erlang.statistics(:garbage_collection)
    }
  end

  defp count_supervisors do
    Process.list()
    |> Enum.count(fn pid ->
      try do
        Process.info(pid, :dictionary)
        |> case do
          {_, dictionary} when is_list(dictionary) ->
            Keyword.get(dictionary, :"$initial_call")
            |> case do
              {module, _, _} ->
                module_name = to_string(module)
                String.contains?(module_name, "Supervisor")

              _ ->
                false
            end

          _ ->
            false
        end
      rescue
        _ -> false
      end
    end)
  end

  defp show_formatted_metrics(metrics, options) do
    show_timestamp(metrics.timestamp)

    if Map.get(options, :memory) do
      show_memory_details(metrics)
    else
      show_overview(metrics)
    end
  end

  defp show_timestamp(timestamp) do
    formatted = DateTime.to_string(timestamp)
    Mix.Shell.IO.info("📅 #{formatted}")
    Mix.Shell.IO.info("")
  end

  defp show_overview(metrics) do
    memory = metrics.memory
    processes = metrics.processes
    ets = metrics.ets

    Mix.Shell.IO.info("🧠 MEMORY OVERVIEW")
    Mix.Shell.IO.info("  Total:     #{format_bytes(memory.total)}")

    Mix.Shell.IO.info(
      "  Process:   #{format_bytes(memory.process)} (#{format_bytes(memory.process_used)} used)"
    )

    Mix.Shell.IO.info("  System:    #{format_bytes(memory.system)}")
    Mix.Shell.IO.info("  Binary:    #{format_bytes(memory.binary)}")
    Mix.Shell.IO.info("  ETS:       #{format_bytes(memory.ets)}")
    Mix.Shell.IO.info("")

    Mix.Shell.IO.info("⚡ PROCESSES")
    Mix.Shell.IO.info("  Count:     #{processes.count}/#{processes.limit}")
    Mix.Shell.IO.info("  Usage:     #{Float.round(processes.count / processes.limit * 100, 1)}%")
    Mix.Shell.IO.info("  Run Queue: #{processes.run_queue}")
    Mix.Shell.IO.info("")

    Mix.Shell.IO.info("🗃️  ETS TABLES")
    Mix.Shell.IO.info("  Count:     #{ets.count}")
    Mix.Shell.IO.info("  Memory:    #{format_bytes(ets.total_memory)}")

    if length(ets.largest_tables) > 0 do
      Mix.Shell.IO.info("  Largest:")

      Enum.take(ets.largest_tables, 5)
      |> Enum.each(fn table ->
        Mix.Shell.IO.info(
          "    #{table.name}: #{format_bytes(table.memory)} (#{table.size} items)"
        )
      end)
    end

    Mix.Shell.IO.info("")
  end

  defp show_memory_details(metrics) do
    memory = metrics.memory

    Mix.Shell.IO.info("🧠 DETAILED MEMORY BREAKDOWN")
    Mix.Shell.IO.info("")

    total = memory.total

    categories = [
      {"Processes", memory.process},
      {"System", memory.system},
      {"Atom", memory.atom},
      {"Binary", memory.binary},
      {"Code", memory.code},
      {"ETS", memory.ets}
    ]

    Enum.each(categories, fn {name, value} ->
      percentage = Float.round(value / total * 100, 1)
      bar = create_bar(percentage)

      Mix.Shell.IO.info(
        "  #{String.pad_trailing(name, 12)} #{format_bytes(value)} #{bar} #{percentage}%"
      )
    end)

    Mix.Shell.IO.info("")
    Mix.Shell.IO.info("📊 ETS TABLE DETAILS")

    if length(metrics.ets.largest_tables) > 0 do
      Enum.take(metrics.ets.largest_tables, 10)
      |> Enum.with_index(1)
      |> Enum.each(fn {table, index} ->
        Mix.Shell.IO.info("  #{index}. #{table.name}")
        Mix.Shell.IO.info("     Memory: #{format_bytes(table.memory)}")
        Mix.Shell.IO.info("     Items:  #{table.size}")
        Mix.Shell.IO.info("     Type:   #{table.type}")
        Mix.Shell.IO.info("")
      end)
    end
  end

  defp show_json_metrics(metrics) do
    json = Jason.encode!(metrics, pretty: true)
    Mix.Shell.IO.info(json)
  end

  defp format_bytes(bytes) when is_integer(bytes) do
    cond do
      bytes >= 1_073_741_824 -> "#{Float.round(bytes / 1_073_741_824, 2)} GB"
      bytes >= 1_048_576 -> "#{Float.round(bytes / 1_048_576, 2)} MB"
      bytes >= 1024 -> "#{Float.round(bytes / 1024, 2)} KB"
      true -> "#{bytes} B"
    end
  end

  defp format_bytes(_), do: "N/A"

  defp create_bar(percentage) do
    bar_length = 20
    filled = round(percentage * bar_length / 100)
    empty = bar_length - filled

    filled_chars = String.duplicate("█", filled)
    empty_chars = String.duplicate("░", empty)

    "[#{filled_chars}#{empty_chars}]"
  end

  defp clear_screen do
    IO.write("\e[2J\e[H")
  end

  defp show_help do
    Mix.Shell.IO.info("""
    Performance Monitor - System Resource Monitoring Tool

    USAGE:
        mix performance.monitor [options]

    OPTIONS:
        --watch, -w      Continuous monitoring mode
        --memory, -m     Show detailed memory breakdown
        --json, -j       Output metrics in JSON format
        --interval, -i   Monitoring interval in ms (default: 5000)
        --help, -h       Show this help message

    EXAMPLES:
        mix performance.monitor                    # Show current metrics
        mix performance.monitor --watch            # Continuous monitoring
        mix performance.monitor --memory           # Detailed memory view
        mix performance.monitor --watch --memory   # Continuous memory monitoring
        mix performance.monitor --json             # JSON output
        mix performance.monitor -w -i 2000         # Watch with 2s interval

    MONITORING AREAS:
        • Memory usage (total, process, system, ETS)
        • Process count and limits
        • ETS table statistics
        • OTP application status
        • System metrics (schedulers, I/O, GC)

    Press Ctrl+C to stop continuous monitoring.
    """)
  end
end
