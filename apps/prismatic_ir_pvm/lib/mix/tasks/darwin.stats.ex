defmodule Mix.Tasks.Darwin.Stats do
  @shortdoc "Shows Darwinization system statistics and health"

  @moduledoc """
  Displays comprehensive Darwinization system statistics and health information.

  ## Usage

      # Show general statistics
      mix darwin.stats

      # Show detailed breakdown by task type
      mix darwin.stats --by-task-type

      # Show fitness distribution
      mix darwin.stats --fitness-distribution

      # Show performance metrics
      mix darwin.stats --performance

      # Show health status
      mix darwin.stats --health

      # Show all information
      mix darwin.stats --all

      # Watch mode (refresh every 5 seconds)
      mix darwin.stats --watch

      # Export to JSON
      mix darwin.stats --format json

  ## Options

    * `--by-task-type` - Group statistics by task type
    * `--fitness-distribution` - Show fitness score distribution
    * `--performance` - Show performance metrics
    * `--health` - Show system health status
    * `--all` - Show all available information
    * `--watch` - Watch mode with auto-refresh
    * `--format FORMAT` - Output format (table, json)
    * `--help` - Show this help

  ## Examples

      # Quick overview
      mix darwin.stats

      # Detailed breakdown
      mix darwin.stats --all

      # Monitor in real-time
      mix darwin.stats --watch

      # Export for analysis
      mix darwin.stats --format json > darwin_stats.json
  """

  use Mix.Task
  alias Darwinization.{DarwinEngine, Storage, RuntimeIntegration}
  alias IO.ANSI

  @impl true
  @spec run(term()) :: term()
  @doc """
  Executes run.

    iex> Mix.Tasks.Darwin.Stats.run(arg_1)
    result

    iex> Mix.Tasks.Darwin.Stats.run(arg_2)
    result

    iex> Mix.Tasks.Darwin.Stats.run(arg_3)
    result
  """
  def run(argv) do
    {opts, _args, _invalid} = OptionParser.parse(argv,
      strict: [
        by_task_type: :boolean,
        fitness_distribution: :boolean,
        performance: :boolean,
        health: :boolean,
        all: :boolean,
        watch: :boolean,
        format: :string,
        help: :boolean
      ],
      aliases: [
        a: :all,
        w: :watch,
        h: :help
      ]
    )

    if Map.get(opts, :help) do
      show_help()
    else
      # Start necessary applications
      start_applications()

      if Map.get(opts, :watch) do
        watch_mode(opts)
      else
        show_stats_once(opts)
      end
    end
  end

  defp start_applications do
    Mix.Task.run("app.start", [])
  end

  defp show_help do
    IO.puts @moduledoc
  end

  defp show_stats_once(opts) do
    stats = collect_stats()

    case Map.get(opts, :format) do
      "json" -> output_json(stats)
      _ -> output_table(stats, opts)
    end
  end

  defp watch_mode(opts) do
    IO.puts "#{ANSI.bright()}Darwin Statistics - Watch Mode#{ANSI.reset()}"
    IO.puts "Press Ctrl+C to exit\n"

    watch_loop(opts)
  end

  defp watch_loop(opts) do
    # Clear screen and move cursor to top
    IO.write([ANSI.clear(), ANSI.cursor(0, 0)])

    IO.puts "#{ANSI.bright()}Darwin Statistics - #{format_timestamp()}#{ANSI.reset()}\n"

    stats = collect_stats()
    output_table(stats, opts, watch_mode: true)

    # Non-blocking wait for refresh
    Process.send_after(self(), :refresh_stats, 5000)
    receive do
      :refresh_stats -> watch_loop(opts)
    end
  end

  defp collect_stats do
    %{
      engine_stats: get_engine_stats(),
      storage_info: get_storage_info(),
      health_status: get_health_status(),
      lineage_breakdown: get_lineage_breakdown(),
      fitness_distribution: get_fitness_distribution(),
      performance_metrics: get_performance_metrics(),
      task_type_breakdown: get_task_type_breakdown()
    }
  end

  defp get_engine_stats do
    try do
      DarwinEngine.stats()
    rescue
      _ ->
        %{
          error: "Darwin Engine not running",
          total_lineages: 0,
          active_lineages: 0,
          experimental_lineages: 0,
          total_outcomes_recorded: 0,
          avg_fitness_score: 0.0
        }
    end
  end

  defp get_storage_info do
    try do
      Storage.info()
    rescue
      _ ->
        %{
          error: "Storage not accessible",
          mode: :unknown,
          lineage_count: 0
        }
    end
  end

  defp get_health_status do
    case RuntimeIntegration.health_check() do
      :ok -> %{status: :healthy, details: "All systems operational"}
      {:error, reason} -> %{status: :unhealthy, details: inspect(reason)}
    end
  end

  defp get_lineage_breakdown do
    lineages = try do
      Storage.list_lineages()
    rescue
      _ -> []
    end

    %{
      total: length(lineages),
      by_status: Enum.group_by(lineages, & &1.status) |> Enum.map(fn {status, list} ->
        {status, length(list)}
      end) |> Map.new()
    }
  end

  defp get_fitness_distribution do
    lineages_with_stats = try do
      DarwinEngine.list_lineages()
    rescue
      _ -> []
    end

    scores = Enum.map(lineages_with_stats, fn {_lineage, stats} -> stats.fitness_score end)

    if scores == [] do
      %{
        count: 0,
        ranges: []
      }
    else
      %{
        count: length(scores),
        min: Enum.min(scores),
        max: Enum.max(scores),
        avg: Enum.sum(scores) / length(scores),
        ranges: calculate_fitness_ranges(scores)
      }
    end
  end

  defp calculate_fitness_ranges(scores) do
    ranges = [
      {0.9, 1.0, "Excellent"},
      {0.8, 0.9, "Good"},
      {0.6, 0.8, "Fair"},
      {0.4, 0.6, "Poor"},
      {0.0, 0.4, "Very Poor"}
    ]

    Enum.map(ranges, fn {min, max, label} ->
      count = Enum.count(scores, &(&1 >= min and &1 < max))
      {label, count}
    end)
  end

  defp get_performance_metrics do
    lineages_with_stats = try do
      DarwinEngine.list_lineages()
    rescue
      _ -> []
    end

    if lineages_with_stats == [] do
      %{samples: 0}
    else
      stats_list = Enum.map(lineages_with_stats, fn {_lineage, stats} -> stats end)
      |> Enum.filter(&(&1.sample_count > 0))

      if stats_list == [] do
        %{samples: 0}
      else
        latencies = Enum.map(stats_list, & &1.average_latency_ms) |> Enum.filter(&(&1 > 0))
        costs = Enum.map(stats_list, & &1.average_cost_units) |> Enum.filter(&(&1 > 0))

        total_samples = Enum.sum(Enum.map(stats_list, & &1.sample_count))
        total_successes = Enum.sum(Enum.map(stats_list, & &1.success_count))

        %{
          samples: total_samples,
          overall_success_rate: (if total_samples > 0, do: total_successes / total_samples, else: 0.0),
          avg_latency: (if latencies != [], do: Enum.sum(latencies) / length(latencies), else: 0.0),
          avg_cost: (if costs != [], do: Enum.sum(costs) / length(costs), else: 0.0)
        }
      end
    end
  end

  defp get_task_type_breakdown do
    lineages = try do
      Storage.list_lineages()
    rescue
      _ -> []
    end

    task_types = Enum.group_by(lineages, & &1.task_type)

    Enum.map(task_types, fn {task_type, lineages_list} ->
      lineage_ids = Enum.map(lineages_list, & &1.id)

      # Get fitness stats for these lineages
      stats_list = Enum.map(lineage_ids, fn id ->
        case Storage.get_fitness_stats(id) do
          {:ok, stats} -> stats
          {:error, :not_found} -> nil
        end
      end)
      |> Enum.filter(& &1 != nil)

      total_samples = Enum.sum(Enum.map(stats_list, & &1.sample_count))
      avg_fitness = if stats_list != [] do
        Enum.sum(Enum.map(stats_list, & &1.fitness_score)) / length(stats_list)
      else
        0.0
      end

      {task_type, %{
        lineage_count: length(lineages_list),
        total_samples: total_samples,
        avg_fitness: avg_fitness,
        active: Enum.count(lineages_list, &(&1.status == :active)),
        experimental: Enum.count(lineages_list, &(&1.status == :experimental))
      }}
    end)
    |> Map.new()
  end

  defp output_json(stats) do
    IO.puts Jason.encode!(stats, pretty: true)
  end

  defp output_table(stats, opts, output_opts \\ []) do
    watch_mode = Keyword.get(output_opts, :watch_mode, false)

    show_general_stats(stats)

    cond do
      Map.get(opts, :all) ->
        show_health_status(stats)
        show_storage_info(stats)
        show_lineage_breakdown(stats)
        show_fitness_distribution(stats)
        show_performance_metrics(stats)
        show_task_type_breakdown(stats)

      Map.get(opts, :health) ->
        show_health_status(stats)

      Map.get(opts, :by_task_type) ->
        show_task_type_breakdown(stats)

      Map.get(opts, :fitness_distribution) ->
        show_fitness_distribution(stats)

      Map.get(opts, :performance) ->
        show_performance_metrics(stats)

      true ->
        if not watch_mode do
          show_health_status(stats)
          show_lineage_breakdown(stats)
        end
    end
  end

  defp show_general_stats(stats) do
    engine_stats = stats.engine_stats

    IO.puts "#{ANSI.bright()}#{ANSI.blue()}Darwin Engine Statistics#{ANSI.reset()}\n"

    if Map.has_key?(engine_stats, :error) do
      IO.puts "  #{ANSI.red()}Status: #{engine_stats.error}#{ANSI.reset()}"
    else
      IO.puts "  Total Lineages:          #{engine_stats.total_lineages}"
      IO.puts "  Active Lineages:         #{format_count_with_color(engine_stats.active_lineages)}"
      IO.puts "  Experimental Lineages:   #{format_count_with_color(engine_stats.experimental_lineages, :yellow)}"
      IO.puts "  Total Outcomes:          #{engine_stats.total_outcomes_recorded}"
      IO.puts "  Average Fitness Score:   #{format_fitness_score(engine_stats.avg_fitness_score)}"
    end
  end

  defp show_health_status(stats) do
    health = stats.health_status

    IO.puts "\n#{ANSI.bright()}System Health#{ANSI.reset()}\n"

    case health.status do
      :healthy ->
        IO.puts "  Status: #{ANSI.green()}HEALTHY#{ANSI.reset()}"
        IO.puts "  Details: #{health.details}"
      :unhealthy ->
        IO.puts "  Status: #{ANSI.red()}UNHEALTHY#{ANSI.reset()}"
        IO.puts "  Details: #{health.details}"
    end
  end

  defp show_storage_info(stats) do
    storage = stats.storage_info

    IO.puts "\n#{ANSI.bright()}Storage Information#{ANSI.reset()}\n"

    if Map.has_key?(storage, :error) do
      IO.puts "  #{ANSI.red()}Status: #{storage.error}#{ANSI.reset()}"
    else
      IO.puts "  Mode: #{storage.mode}"
      IO.puts "  Lineage Count: #{storage.lineage_count}"

      if Map.has_key?(storage, :ets_entries) do
        IO.puts "  ETS Entries: #{storage.ets_entries}"
      end
    end
  end

  defp show_lineage_breakdown(stats) do
    breakdown = stats.lineage_breakdown

    IO.puts "\n#{ANSI.bright()}Lineage Breakdown#{ANSI.reset()}\n"

    IO.puts "  Total: #{breakdown.total}"

    if breakdown.total > 0 do
      Enum.each(breakdown.by_status, fn {status, count} ->
        IO.puts "  #{format_status_label(status)}: #{format_count_with_color(count, status_color(status))}"
      end)
    else
      IO.puts "  #{ANSI.yellow()}No lineages found#{ANSI.reset()}"
    end
  end

  defp show_fitness_distribution(stats) do
    dist = stats.fitness_distribution

    IO.puts "\n#{ANSI.bright()}Fitness Distribution#{ANSI.reset()}\n"

    if dist.count == 0 do
      IO.puts "  #{ANSI.yellow()}No fitness data available#{ANSI.reset()}"
    else
      IO.puts "  Total Lineages: #{dist.count}"
      IO.puts "  Min Fitness: #{format_fitness_score(dist.min)}"
      IO.puts "  Max Fitness: #{format_fitness_score(dist.max)}"
      IO.puts "  Avg Fitness: #{format_fitness_score(dist.avg)}"

      IO.puts "\n  Distribution:"
      Enum.each(dist.ranges, fn {label, count} ->
        if count > 0 do
          percentage = Float.round(count / dist.count * 100, 1)
          bar = String.duplicate("█", min(20, round(percentage / 5)))
          IO.puts "    #{String.pad_trailing(label, 12)} #{String.pad_leading(to_string(count), 3)} (#{percentage}%) #{bar}"
        end
      end)
    end
  end

  defp show_performance_metrics(stats) do
    perf = stats.performance_metrics

    IO.puts "\n#{ANSI.bright()}Performance Metrics#{ANSI.reset()}\n"

    if perf.samples == 0 do
      IO.puts "  #{ANSI.yellow()}No performance data available#{ANSI.reset()}"
    else
      IO.puts "  Total Samples: #{perf.samples}"
      IO.puts "  Overall Success Rate: #{format_percentage(perf.overall_success_rate)}"

      if perf.avg_latency > 0 do
        IO.puts "  Average Latency: #{format_latency(perf.avg_latency)}"
      end

      if perf.avg_cost > 0 do
        IO.puts "  Average Cost: #{Float.round(perf.avg_cost, 0)} units"
      end
    end
  end

  defp show_task_type_breakdown(stats) do
    breakdown = stats.task_type_breakdown

    IO.puts "\n#{ANSI.bright()}Task Type Breakdown#{ANSI.reset()}\n"

    if breakdown == %{} do
      IO.puts "  #{ANSI.yellow()}No task types found#{ANSI.reset()}"
    else
      # Sort by total samples descending
      sorted_types = Enum.sort_by(breakdown, fn {_type, data} -> data.total_samples end, :desc)

      headers = ["Task Type", "Lineages", "Samples", "Avg Fitness", "Active", "Experimental"]
      widths = [20, 9, 8, 11, 6, 12]

      # Print header
      print_table_header(headers, widths)
      print_table_separator(widths)

      # Print rows
      Enum.each(sorted_types, fn {task_type, data} ->
        row = [
          String.slice(task_type, 0, 18),
          to_string(data.lineage_count),
          to_string(data.total_samples),
          format_fitness_score(data.avg_fitness) |> String.replace(~r/\e\[[0-9;]*m/, ""),
          to_string(data.active),
          to_string(data.experimental)
        ]

        print_table_row(row, widths)
      end)
    end
  end

  # Formatting helpers

  defp format_fitness_score(score) when score >= 0.8, do: "#{ANSI.green()}#{Float.round(score, 3)}#{ANSI.reset()}"
  defp format_fitness_score(score) when score >= 0.6, do: "#{ANSI.yellow()}#{Float.round(score, 3)}#{ANSI.reset()}"
  defp format_fitness_score(score), do: "#{ANSI.red()}#{Float.round(score, 3)}#{ANSI.reset()}"

  defp format_count_with_color(count, color \\ :green)
  defp format_count_with_color(count, :green) when count > 0, do: "#{ANSI.green()}#{count}#{ANSI.reset()}"
  defp format_count_with_color(count, :yellow) when count > 0, do: "#{ANSI.yellow()}#{count}#{ANSI.reset()}"
  defp format_count_with_color(count, :red) when count > 0, do: "#{ANSI.red()}#{count}#{ANSI.reset()}"
  defp format_count_with_color(count, _), do: to_string(count)

  defp format_status_label(:active), do: "Active"
  defp format_status_label(:experimental), do: "Experimental"
  defp format_status_label(:deprecated), do: "Deprecated"
  defp format_status_label(status), do: String.capitalize(to_string(status))

  defp status_color(:active), do: :green
  defp status_color(:experimental), do: :yellow
  defp status_color(:deprecated), do: :red
  defp status_color(_), do: :green

  defp format_percentage(rate) when is_float(rate) do
    percentage = Float.round(rate * 100, 1)
    cond do
      percentage >= 90.0 -> "#{ANSI.green()}#{percentage}%#{ANSI.reset()}"
      percentage >= 70.0 -> "#{ANSI.yellow()}#{percentage}%#{ANSI.reset()}"
      true -> "#{ANSI.red()}#{percentage}%#{ANSI.reset()}"
    end
  end
  defp format_percentage(_), do: "-"

  defp format_latency(latency_ms) when latency_ms < 1000 do
    "#{ANSI.green()}#{Float.round(latency_ms, 1)}ms#{ANSI.reset()}"
  end
  defp format_latency(latency_ms) when latency_ms < 5000 do
    "#{ANSI.yellow()}#{Float.round(latency_ms, 1)}ms#{ANSI.reset()}"
  end
  defp format_latency(latency_ms) do
    "#{ANSI.red()}#{Float.round(latency_ms, 1)}ms#{ANSI.reset()}"
  end

  defp format_timestamp do
    DateTime.utc_now() |> DateTime.to_time() |> Time.to_string()
  end

  # Table formatting helpers

  defp print_table_header(headers, widths) do
    formatted = Enum.zip(headers, widths)
    |> Enum.map(fn {header, width} -> String.pad_trailing(header, width) end)

    IO.puts "  #{ANSI.bright()}#{Enum.join(formatted, " ")}#{ANSI.reset()}"
  end

  defp print_table_separator(widths) do
    separator = widths
    |> Enum.map(&String.duplicate("-", &1))
    |> Enum.join(" ")

    IO.puts "  #{separator}"
  end

  defp print_table_row(values, widths) do
    formatted = Enum.zip(values, widths)
    |> Enum.map(fn {value, width} -> String.pad_trailing(value, width) end)

    IO.puts "  #{Enum.join(formatted, " ")}"
  end
end
