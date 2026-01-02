defmodule Mix.Tasks.Darwin.Lineages do
  @shortdoc "Lists and manages Darwinization lineages"

  @moduledoc """
  Lists and manages Darwinization lineages with detailed information.

  ## Usage

      # List all lineages
      mix darwin.lineages

      # List lineages with filters
      mix darwin.lineages --task-type email_investigation
      mix darwin.lineages --status active
      mix darwin.lineages --min-fitness 0.8

      # Show detailed lineage information
      mix darwin.lineages --inspect lin_123

      # Verbose output with fitness breakdown
      mix darwin.lineages --verbose

      # Export to JSON
      mix darwin.lineages --format json

  ## Options

    * `--task-type TYPE` - Filter by task type
    * `--status STATUS` - Filter by status (active, experimental, deprecated)
    * `--min-fitness SCORE` - Minimum fitness score (0.0 to 1.0)
    * `--min-samples COUNT` - Minimum sample count
    * `--inspect ID` - Show detailed information for specific lineage
    * `--verbose` - Show fitness component breakdown
    * `--format FORMAT` - Output format (table, json, csv)
    * `--sort FIELD` - Sort by field (fitness, samples, name, created_at)

  ## Examples

      # List active email investigation lineages
      mix darwin.lineages --task-type email_investigation --status active

      # Show top performers
      mix darwin.lineages --min-fitness 0.8 --sort fitness

      # Inspect specific lineage
      mix darwin.lineages --inspect lin_abc123

      # Export all lineages to JSON
      mix darwin.lineages --format json > lineages.json
  """

  use Mix.Task
  alias Darwinization.{DarwinEngine, Fitness, Storage}
  alias IO.ANSI

  @impl true
  @spec run(term()) :: term()
  @doc """
  Executes run.

    iex> Mix.Tasks.Darwin.Lineages.run(arg_1)
    result

    iex> Mix.Tasks.Darwin.Lineages.run(arg_2)
    result

    iex> Mix.Tasks.Darwin.Lineages.run(arg_3)
    result
  """
  def run(argv) do
    {opts, _args, _invalid} = OptionParser.parse(argv,
      strict: [
        task_type: :string,
        status: :string,
        min_fitness: :float,
        min_samples: :integer,
        inspect: :string,
        verbose: :boolean,
        format: :string,
        sort: :string,
        help: :boolean
      ],
      aliases: [
        t: :task_type,
        s: :status,
        f: :min_fitness,
        i: :inspect,
        v: :verbose,
        h: :help
      ]
    )

    if Map.get(opts, :help) do
      show_help()
    else
      # Start necessary applications
      start_applications()

      cond do
        Map.get(opts, :inspect) -> inspect_lineage(Map.get(opts, :inspect), opts)
        true -> list_lineages(opts)
      end
    end
  end

  defp start_applications do
    Mix.Task.run("app.start", [])
  end

  defp show_help do
    IO.puts """
    #{@moduledoc}
    """
  end

  defp list_lineages(opts) do
    filters = build_filters(opts)

    lineages_with_stats = try do
      DarwinEngine.list_lineages(filters)
    rescue
      _ ->
        # Fallback to direct storage access if DarwinEngine not running
        lineages = Storage.list_lineages(filters)
        Enum.map(lineages, fn lineage ->
          case Storage.get_fitness_stats(lineage.id) do
            {:ok, stats} -> {lineage, stats}
            {:error, :not_found} -> {lineage, Darwinization.FitnessStats.empty()}
          end
        end)
    end

    sorted_lineages = sort_lineages(lineages_with_stats, Map.get(opts, :sort))

    case Map.get(opts, :format) do
      "json" -> output_json(sorted_lineages)
      "csv" -> output_csv(sorted_lineages)
      _ -> output_table(sorted_lineages, Map.get(opts, :verbose))
    end
  end

  defp inspect_lineage(lineage_id, opts) do
    case Storage.get_lineage(lineage_id) do
      {:ok, lineage} ->
        stats = case Storage.get_fitness_stats(lineage_id) do
          {:ok, s} -> s
          {:error, :not_found} -> Darwinization.FitnessStats.empty()
        end

        show_lineage_details(lineage, stats, Map.get(opts, :verbose))

      {:error, :not_found} ->
        IO.puts "#{ANSI.red()}Error: Lineage '#{lineage_id}' not found#{ANSI.reset()}"
        System.halt(1)
    end
  end

  defp build_filters(opts) do
    filters = []

    filters = if Map.get(opts, :task_type), do: [{:task_type, Map.get(opts, :task_type)} | filters], else: filters
    filters = if Map.get(opts, :min_fitness), do: [{:min_fitness, Map.get(opts, :min_fitness)} | filters], else: filters
    filters = if Map.get(opts, :min_samples), do: [{:min_samples, Map.get(opts, :min_samples)} | filters], else: filters

    if Map.get(opts, :status) do
      status = case String.downcase(Map.get(opts, :status)) do
        "active" -> :active
        "experimental" -> :experimental
        "deprecated" -> :deprecated
        other -> other
      end
      [{:status, status} | filters]
    else
      filters
    end
  end

  defp sort_lineages(lineages_with_stats, sort_field) do
    case sort_field do
      "fitness" ->
        Enum.sort_by(lineages_with_stats, fn {_lineage, stats} -> stats.fitness_score end, :desc)
      "samples" ->
        Enum.sort_by(lineages_with_stats, fn {_lineage, stats} -> stats.sample_count end, :desc)
      "name" ->
        Enum.sort_by(lineages_with_stats, fn {lineage, _stats} -> lineage.name end)
      "created_at" ->
        Enum.sort_by(lineages_with_stats, fn {lineage, _stats} -> lineage.created_at end, :desc)
      _ ->
        # Default sort by fitness score
        Enum.sort_by(lineages_with_stats, fn {_lineage, stats} -> stats.fitness_score end, :desc)
    end
  end

  defp output_table(lineages_with_stats, verbose) do
    if Enum.empty?(lineages_with_stats) do
      IO.puts "#{ANSI.yellow()}No lineages found matching the criteria.#{ANSI.reset()}"
    else

    IO.puts "\n#{ANSI.bright()}#{ANSI.blue()}Darwinization Lineages#{ANSI.reset()}\n"

    if verbose do
      output_verbose_table(lineages_with_stats)
    else
      output_compact_table(lineages_with_stats)
    end

    # Show summary
    show_summary(lineages_with_stats)
    end
  end

  defp output_compact_table(lineages_with_stats) do
    headers = ["ID", "Name", "Task Type", "Status", "Fitness", "Samples", "Success Rate", "Avg Latency"]

    # Calculate column widths
    widths = calculate_column_widths(headers, lineages_with_stats)

    # Print header
    print_table_row(headers, widths, :header)
    print_separator(widths)

    # Print rows
    Enum.each(lineages_with_stats, fn {lineage, stats} ->
      success_rate = if stats.sample_count > 0 do
        rate = Darwinization.FitnessStats.success_rate(stats)
        "#{Float.round(rate * 100, 1)}%"
      else
        "-"
      end

      avg_latency = if stats.average_latency_ms > 0 do
        "#{Float.round(stats.average_latency_ms, 0)}ms"
      else
        "-"
      end

      row = [
        String.slice(lineage.id, 0, 12) <> "...",
        String.slice(lineage.name, 0, 20),
        lineage.task_type,
        format_status(lineage.status),
        format_fitness_score(stats.fitness_score),
        to_string(stats.sample_count),
        success_rate,
        avg_latency
      ]

      print_table_row(row, widths, :data)
    end)
  end

  defp output_verbose_table(lineages_with_stats) do
    Enum.each(lineages_with_stats, fn {lineage, stats} ->
      show_lineage_summary(lineage, stats, true)
      IO.puts ""
    end)
  end

  defp output_json(lineages_with_stats) do
    data = Enum.map(lineages_with_stats, fn {lineage, stats} ->
      lineage_map = Map.from_struct(lineage)
      stats_map = Map.from_struct(stats)
      fitness_components = Fitness.score_components(stats)

      Map.merge(lineage_map, %{
        fitness_stats: stats_map,
        fitness_components: fitness_components
      })
    end)

    IO.puts Jason.encode!(data, pretty: true)
  end

  defp output_csv(lineages_with_stats) do
    headers = [
      "id", "name", "version", "task_type", "status", "origin",
      "fitness_score", "sample_count", "success_count", "failure_count",
      "success_rate", "avg_latency_ms", "avg_cost_units", "ir_errors", "ir_warnings",
      "created_at", "updated_at"
    ]

    IO.puts Enum.join(headers, ",")

    Enum.each(lineages_with_stats, fn {lineage, stats} ->
      success_rate = Darwinization.FitnessStats.success_rate(stats)

      values = [
        lineage.id,
        lineage.name,
        lineage.version,
        lineage.task_type,
        lineage.status,
        lineage.origin || "",
        stats.fitness_score,
        stats.sample_count,
        stats.success_count,
        stats.failure_count,
        success_rate,
        stats.average_latency_ms,
        stats.average_cost_units,
        stats.ir_lint_error_count,
        stats.ir_lint_warning_count,
        lineage.created_at,
        lineage.updated_at
      ]

      IO.puts Enum.join(values, ",")
    end)
  end

  defp show_lineage_details(lineage, stats, verbose) do
    IO.puts "\n#{ANSI.bright()}#{ANSI.blue()}Lineage Details#{ANSI.reset()}\n"

    IO.puts "#{ANSI.bright()}Basic Information:#{ANSI.reset()}"
    IO.puts "  ID:          #{lineage.id}"
    IO.puts "  Name:        #{lineage.name}"
    IO.puts "  Version:     #{lineage.version}"
    IO.puts "  Task Type:   #{lineage.task_type}"
    IO.puts "  Status:      #{format_status(lineage.status)}"
    IO.puts "  Origin:      #{lineage.origin || "root"}"
    IO.puts "  Created:     #{format_datetime(lineage.created_at)}"
    IO.puts "  Updated:     #{format_datetime(lineage.updated_at)}"

    if lineage.pvm_strategy do
      IO.puts "  PVM Strategy: #{inspect(lineage.pvm_strategy)}"
    end

    show_lineage_fitness_details(stats, verbose)

    if lineage.metadata && map_size(lineage.metadata) > 0 do
      IO.puts "\n#{ANSI.bright()}Metadata:#{ANSI.reset()}"
      IO.puts "  #{inspect(lineage.metadata, pretty: true)}"
    end

    IO.puts ""
  end

  defp show_lineage_fitness_details(stats, verbose) do
    IO.puts "\n#{ANSI.bright()}Fitness Statistics:#{ANSI.reset()}"
    IO.puts "  Sample Count:    #{stats.sample_count}"

    if stats.sample_count > 0 do
      IO.puts "  Fitness Score:   #{format_fitness_score(stats.fitness_score)}"
      IO.puts "  Success Rate:    #{format_percentage(Darwinization.FitnessStats.success_rate(stats))}"
      IO.puts "  Success Count:   #{stats.success_count}"
      IO.puts "  Failure Count:   #{stats.failure_count}"
      IO.puts "  Avg Latency:     #{Float.round(stats.average_latency_ms, 1)}ms"

      if stats.average_cost_units > 0 do
        IO.puts "  Avg Cost:        #{Float.round(stats.average_cost_units, 0)} units"
      end

      IO.puts "  IR Errors:       #{stats.ir_lint_error_count}"
      IO.puts "  IR Warnings:     #{stats.ir_lint_warning_count}"
      IO.puts "  Last Updated:    #{format_datetime(stats.last_updated)}"

      if verbose do
        show_fitness_component_breakdown(stats)
      end
    else
      IO.puts "  #{ANSI.yellow()}No execution data available${ANSI.reset()}"
    end
  end

  defp show_fitness_component_breakdown(stats) do
    components = Fitness.score_components(stats)

    IO.puts "\n#{ANSI.bright()}Fitness Component Breakdown:#{ANSI.reset()}"
    IO.puts "  Success Rate:    #{format_component_score(components.success_rate)} (40% weight)"
    IO.puts "  Performance:     #{format_component_score(components.performance)} (30% weight)"
    IO.puts "  Cost Efficiency: #{format_component_score(components.cost)} (20% weight)"
    IO.puts "  Quality:         #{format_component_score(components.quality)} (10% weight)"
    IO.puts "  #{ANSI.bright()}Weighted Total:  #{format_fitness_score(components.weighted_total)}#{ANSI.reset()}"
  end

  defp show_lineage_summary(lineage, stats, verbose) do
    IO.puts "#{ANSI.bright()}#{lineage.name} (#{lineage.id})#{ANSI.reset()}"
    IO.puts "  Task: #{lineage.task_type} | Status: #{format_status(lineage.status)} | Version: #{lineage.version}"

    if stats.sample_count > 0 do
      success_rate = Darwinization.FitnessStats.success_rate(stats)
      IO.puts "  Fitness: #{format_fitness_score(stats.fitness_score)} | Samples: #{stats.sample_count} | Success: #{format_percentage(success_rate)}"

      if verbose do
        IO.puts "  Latency: #{Float.round(stats.average_latency_ms, 1)}ms avg"
        if stats.average_cost_units > 0 do
          IO.puts "  Cost: #{Float.round(stats.average_cost_units, 0)} units avg"
        end
      end
    else
      IO.puts "  #{ANSI.yellow()}No execution data${ANSI.reset()}"
    end
  end

  defp show_summary(lineages_with_stats) do
    total = length(lineages_with_stats)
    active = Enum.count(lineages_with_stats, fn {lineage, _} -> lineage.status == :active end)
    experimental = Enum.count(lineages_with_stats, fn {lineage, _} -> lineage.status == :experimental end)
    deprecated = Enum.count(lineages_with_stats, fn {lineage, _} -> lineage.status == :deprecated end)

    total_samples = Enum.reduce(lineages_with_stats, 0, fn {_, stats}, acc ->
      acc + stats.sample_count
    end)

    avg_fitness = if total > 0 do
      total_fitness = Enum.reduce(lineages_with_stats, 0.0, fn {_, stats}, acc ->
        acc + stats.fitness_score
      end)
      total_fitness / total
    else
      0.0
    end

    IO.puts "\n#{ANSI.bright()}Summary:#{ANSI.reset()}"
    IO.puts "  Total Lineages:      #{total}"
    IO.puts "  Active:              #{active}"
    IO.puts "  Experimental:        #{experimental}"
    IO.puts "  Deprecated:          #{deprecated}"
    IO.puts "  Total Samples:       #{total_samples}"
    IO.puts "  Average Fitness:     #{format_fitness_score(avg_fitness)}"
  end

  # Formatting helpers

  defp format_status(:active), do: "#{ANSI.green()}active#{ANSI.reset()}"
  defp format_status(:experimental), do: "#{ANSI.yellow()}experimental#{ANSI.reset()}"
  defp format_status(:deprecated), do: "#{ANSI.red()}deprecated#{ANSI.reset()}"
  defp format_status(status), do: to_string(status)

  defp format_fitness_score(score) when score >= 0.8, do: "#{ANSI.green()}#{Float.round(score, 3)}#{ANSI.reset()}"
  defp format_fitness_score(score) when score >= 0.6, do: "#{ANSI.yellow()}#{Float.round(score, 3)}#{ANSI.reset()}"
  defp format_fitness_score(score), do: "#{ANSI.red()}#{Float.round(score, 3)}#{ANSI.reset()}"

  defp format_component_score(score), do: format_fitness_score(score)

  defp format_percentage(rate), do: "#{Float.round(rate * 100, 1)}%"

  defp format_datetime(%DateTime{} = dt) do
    dt |> DateTime.truncate(:second) |> DateTime.to_string()
  end

  # Table formatting helpers

  defp calculate_column_widths(headers, lineages_with_stats) do
    base_widths = Enum.map(headers, &String.length/1)

    # Calculate max width needed for each column based on data
    data_widths = Enum.reduce(lineages_with_stats, base_widths, fn {lineage, stats}, widths ->
      success_rate = if stats.sample_count > 0 do
        rate = Darwinization.FitnessStats.success_rate(stats)
        "#{Float.round(rate * 100, 1)}%"
      else
        "-"
      end

      avg_latency = if stats.average_latency_ms > 0 do
        "#{Float.round(stats.average_latency_ms, 0)}ms"
      else
        "-"
      end

      row_data = [
        String.slice(lineage.id, 0, 12) <> "...",
        String.slice(lineage.name, 0, 20),
        lineage.task_type,
        format_status(lineage.status) |> String.replace(~r/\e\[[0-9;]*m/, ""),  # Remove ANSI codes
        format_fitness_score(stats.fitness_score) |> String.replace(~r/\e\[[0-9;]*m/, ""),
        to_string(stats.sample_count),
        success_rate,
        avg_latency
      ]

      Enum.zip(widths, Enum.map(row_data, &String.length/1))
      |> Enum.map(fn {current, new} -> max(current, new) end)
    end)

    # Add some padding
    Enum.map(data_widths, &(&1 + 2))
  end

  defp print_table_row(values, widths, type) do
    formatted_values = Enum.zip(values, widths)
    |> Enum.map(fn {value, width} ->
      String.pad_trailing(value, width)
    end)

    case type do
      :header ->
        IO.puts "#{ANSI.bright()}#{Enum.join(formatted_values, " ")}#{ANSI.reset()}"
      :data ->
        IO.puts Enum.join(formatted_values, " ")
    end
  end

  defp print_separator(widths) do
    separator = widths
    |> Enum.map(&String.duplicate("-", &1))
    |> Enum.join(" ")

    IO.puts separator
  end
end
