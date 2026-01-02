defmodule Mix.Tasks.Darwin.Promote do
  @shortdoc "Promotes experimental lineages to active status"

  @moduledoc """
  Promotes experimental lineages to active status after validation.

  ## Usage

      # Promote specific lineage
      mix darwin.promote lin_abc123

      # Promote with validation override
      mix darwin.promote lin_abc123 --force

      # Show promotion candidates
      mix darwin.promote --list-candidates

      # Auto-promote all eligible lineages
      mix darwin.promote --auto

      # Show promotion criteria
      mix darwin.promote --criteria

  ## Options

    * `--force` - Skip validation criteria (dangerous!)
    * `--list-candidates` - Show lineages eligible for promotion
    * `--auto` - Auto-promote all eligible lineages
    * `--criteria` - Show promotion criteria
    * `--min-samples COUNT` - Override minimum sample requirement
    * `--min-fitness SCORE` - Override minimum fitness requirement
    * `--help` - Show this help

  ## Promotion Criteria

  By default, experimental lineages are promoted to active when:
  - Sample count >= 50
  - Fitness score >= 0.7
  - Success rate >= 80%
  - No critical IR lint errors

  ## Examples

      # Promote a specific lineage
      mix darwin.promote lin_experimental_123

      # Force promotion (skip validation)
      mix darwin.promote lin_experimental_123 --force

      # See what's ready for promotion
      mix darwin.promote --list-candidates

      # Auto-promote all eligible
      mix darwin.promote --auto
  """

  use Mix.Task
  alias Darwinization.{DarwinEngine, Storage, FitnessStats}
  alias IO.ANSI

  @impl true
  @spec run(term()) :: term()
  @doc """
  Executes run.

    iex> Mix.Tasks.Darwin.Promote.run(arg_1)
    result

    iex> Mix.Tasks.Darwin.Promote.run(arg_2)
    result

    iex> Mix.Tasks.Darwin.Promote.run(arg_3)
    result
  """
  def run(argv) do
    {opts, args, _invalid} = OptionParser.parse(argv,
      strict: [
        force: :boolean,
        list_candidates: :boolean,
        auto: :boolean,
        criteria: :boolean,
        min_samples: :integer,
        min_fitness: :float,
        help: :boolean
      ],
      aliases: [
        f: :force,
        l: :list_candidates,
        a: :auto,
        c: :criteria,
        h: :help
      ]
    )

    if Map.get(opts, :help) do
      show_help()
    else
      # Start necessary applications
      start_applications()

      cond do
        Map.get(opts, :criteria) -> show_criteria()
        Map.get(opts, :list_candidates) -> list_candidates(opts)
        Map.get(opts, :auto) -> auto_promote(opts)
        length(args) == 1 -> promote_lineage(List.first(args), opts)
        true -> show_usage_and_candidates()
      end
    end
  end

  defp start_applications do
    Mix.Task.run("app.start", [])
  end

  defp show_help do
    IO.puts @moduledoc
  end

  defp show_usage_and_candidates do
    IO.puts "Usage: mix darwin.promote <lineage_id> [options]"
    IO.puts "       mix darwin.promote --list-candidates"
    IO.puts "       mix darwin.promote --auto"
    IO.puts ""
    list_candidates([])
  end

  defp show_criteria do
    IO.puts "\n#{ANSI.bright()}#{ANSI.blue()}Promotion Criteria#{ANSI.reset()}\n"

    IO.puts "Experimental lineages are eligible for promotion when they meet:"
    IO.puts ""
    IO.puts "  #{ANSI.bright()}Required Criteria:#{ANSI.reset()}"
    IO.puts "  • Sample Count:    >= 50 executions"
    IO.puts "  • Fitness Score:   >= 0.7 (out of 1.0)"
    IO.puts "  • Success Rate:    >= 80%"
    IO.puts "  • IR Lint Errors:  = 0 (no critical errors)"
    IO.puts ""
    IO.puts "  #{ANSI.bright()}Additional Considerations:#{ANSI.reset()}"
    IO.puts "  • Performance stability (latency variance)"
    IO.puts "  • Cost efficiency compared to active lineages"
    IO.puts "  • Time since creation (minimum age: 24 hours)"
    IO.puts ""
    IO.puts "  #{ANSI.yellow()}Note: Use --force to override criteria validation${ANSI.reset()}"
    IO.puts ""
  end

  defp list_candidates(opts) do
    experimental_lineages = try do
      Storage.list_lineages(status: :experimental)
    rescue
      e ->
        IO.puts "#{ANSI.red()}Error accessing storage: #{inspect(e)}#{ANSI.reset()}"
        []
    end

    if experimental_lineages == [] do
      IO.puts "\n#{ANSI.yellow()}No experimental lineages found.#{ANSI.reset()}"
      :ok
    else

    IO.puts "\n#{ANSI.bright()}#{ANSI.blue()}Promotion Candidates#{ANSI.reset()}\n"

    # Get fitness stats and evaluate each lineage
    candidates_with_stats = Enum.map(experimental_lineages, fn lineage ->
      stats = case Storage.get_fitness_stats(lineage.id) do
        {:ok, s} -> s
        {:error, :not_found} -> FitnessStats.empty()
      end

      eligibility = evaluate_promotion_eligibility(lineage, stats, opts)
      {lineage, stats, eligibility}
    end)

    # Group by eligibility
    {eligible, not_eligible} = Enum.split_with(candidates_with_stats, fn {_, _, eligibility} ->
      eligibility.eligible?
    end)

    if eligible != [] do
      IO.puts "#{ANSI.bright()}#{ANSI.green()}Ready for Promotion:#{ANSI.reset()}"
      show_candidate_table(eligible)
    end

    if not_eligible != [] do
      IO.puts "\n#{ANSI.bright()}#{ANSI.yellow()}Not Yet Ready:#{ANSI.reset()}"
      show_candidate_table(not_eligible, show_reasons: true)
    end

    if eligible != [] do
      IO.puts "\n#{ANSI.bright()}Next Steps:#{ANSI.reset()}"
      IO.puts "  • Promote individual: mix darwin.promote <lineage_id>"
      IO.puts "  • Promote all ready: mix darwin.promote --auto"
    end
    end
  end

  defp auto_promote(opts) do
    experimental_lineages = Storage.list_lineages(status: :experimental)

    eligible_lineages = Enum.filter(experimental_lineages, fn lineage ->
      stats = case Storage.get_fitness_stats(lineage.id) do
        {:ok, s} -> s
        {:error, :not_found} -> FitnessStats.empty()
      end

      eligibility = evaluate_promotion_eligibility(lineage, stats, opts)
      eligibility.eligible?
    end)

    if eligible_lineages == [] do
      IO.puts "\n#{ANSI.yellow()}No lineages are currently eligible for promotion.#{ANSI.reset()}"
      IO.puts "Run 'mix darwin.promote --list-candidates' to see current status."
    else

    IO.puts "\n#{ANSI.bright()}Auto-Promoting #{length(eligible_lineages)} lineages:${ANSI.reset()}\n"

    results = Enum.map(eligible_lineages, fn lineage ->
      IO.write "  Promoting #{lineage.name} (#{lineage.id})... "

      case DarwinEngine.promote_lineage(lineage.id) do
        :ok ->
          IO.puts "#{ANSI.green()}SUCCESS#{ANSI.reset()}"
          {:ok, lineage}
        {:error, reason} ->
          IO.puts "#{ANSI.red()}FAILED: #{inspect(reason)}#{ANSI.reset()}"
          {:error, lineage, reason}
      end
    end)

    # Summary
    successes = Enum.count(results, &match?({:ok, _}, &1))
    failures = Enum.count(results, &match?({:error, _, _}, &1))

    IO.puts "\n#{ANSI.bright()}Auto-Promotion Summary:#{ANSI.reset()}"
    IO.puts "  Successful: #{ANSI.green()}#{successes}#{ANSI.reset()}"

    if failures > 0 do
      IO.puts "  Failed: #{ANSI.red()}#{failures}#{ANSI.reset()}"
    end
    end
  end

  defp promote_lineage(lineage_id, opts) do
    # Get lineage and validate it exists
    lineage = case Storage.get_lineage(lineage_id) do
      {:ok, l} -> l
      {:error, :not_found} ->
        IO.puts "#{ANSI.red()}Error: Lineage '#{lineage_id}' not found.#{ANSI.reset()}"
        System.halt(1)
    end

    # Check if it's experimental
    if lineage.status != :experimental do
      IO.puts "#{ANSI.red()}Error: Lineage '#{lineage_id}' is not experimental (current status: #{lineage.status}).#{ANSI.reset()}"
      System.halt(1)
    end

    # Get fitness stats
    stats = case Storage.get_fitness_stats(lineage_id) do
      {:ok, s} -> s
      {:error, :not_found} -> FitnessStats.empty()
    end

    # Show current status
    show_lineage_promotion_status(lineage, stats)

    # Check eligibility unless forced
    unless Map.get(opts, :force) do
      eligibility = evaluate_promotion_eligibility(lineage, stats, opts)

      if not eligibility.eligible? do
        IO.puts "\n#{ANSI.red()}Promotion Failed:#{ANSI.reset()}"
        Enum.each(eligibility.reasons, fn reason ->
          IO.puts "  • #{reason}"
        end)
        IO.puts "\nUse --force to override these checks (not recommended)."
        System.halt(1)
      end
    end

    # Confirm unless forced
    confirmed = if Map.get(opts, :force) do
      true
    else
      confirm_promotion(lineage)
    end

    if confirmed do
      # Perform promotion
      IO.write "\nPromoting lineage to active status... "

      case DarwinEngine.promote_lineage(lineage_id) do
        :ok ->
          IO.puts "#{ANSI.green()}SUCCESS#{ANSI.reset()}"
          IO.puts "\nLineage '#{lineage.name}' is now active and will receive production traffic."

        {:error, reason} ->
          IO.puts "#{ANSI.red()}FAILED#{ANSI.reset()}"
          IO.puts "Error: #{inspect(reason)}"
          System.halt(1)
      end
    else
      IO.puts "Promotion cancelled."
    end
  end

  defp show_lineage_promotion_status(lineage, stats) do
    IO.puts "\n#{ANSI.bright()}#{ANSI.blue()}Promotion Status#{ANSI.reset()}\n"

    IO.puts "#{ANSI.bright()}Lineage Information:#{ANSI.reset()}"
    IO.puts "  ID:          #{lineage.id}"
    IO.puts "  Name:        #{lineage.name}"
    IO.puts "  Version:     #{lineage.version}"
    IO.puts "  Task Type:   #{lineage.task_type}"
    IO.puts "  Created:     #{format_datetime(lineage.created_at)}"

    IO.puts "\n#{ANSI.bright()}Performance Metrics:#{ANSI.reset()}"
    IO.puts "  Sample Count:    #{stats.sample_count}"

    if stats.sample_count > 0 do
      success_rate = FitnessStats.success_rate(stats)
      IO.puts "  Fitness Score:   #{format_fitness_score(stats.fitness_score)}"
      IO.puts "  Success Rate:    #{format_success_rate(success_rate)}"
      IO.puts "  Success Count:   #{stats.success_count}"
      IO.puts "  Failure Count:   #{stats.failure_count}"
      IO.puts "  Avg Latency:     #{Float.round(stats.average_latency_ms, 1)}ms"
      IO.puts "  IR Errors:       #{format_ir_errors(stats.ir_lint_error_count)}"
      IO.puts "  IR Warnings:     #{stats.ir_lint_warning_count}"
    else
      IO.puts "  #{ANSI.yellow()}No execution data available${ANSI.reset()}"
    end
  end

  defp evaluate_promotion_eligibility(lineage, stats, opts) do
    min_samples = Keyword.get(opts, :min_samples, 50)
    min_fitness = Keyword.get(opts, :min_fitness, 0.7)
    min_success_rate = 0.8
    max_ir_errors = 0

    reasons = []

    # Check sample count
    reasons = if stats.sample_count < min_samples do
      ["Insufficient samples: #{stats.sample_count} < #{min_samples}"] ++ reasons
    else
      reasons
    end

    # Check fitness score
    reasons = if stats.fitness_score < min_fitness do
      ["Low fitness score: #{Float.round(stats.fitness_score, 3)} < #{min_fitness}"] ++ reasons
    else
      reasons
    end

    # Check success rate
    success_rate = FitnessStats.success_rate(stats)
    reasons = if success_rate < min_success_rate do
      ["Low success rate: #{Float.round(success_rate * 100, 1)}% < #{Float.round(min_success_rate * 100, 1)}%"] ++ reasons
    else
      reasons
    end

    # Check IR lint errors
    reasons = if stats.ir_lint_error_count > max_ir_errors do
      ["IR lint errors: #{stats.ir_lint_error_count} > #{max_ir_errors}"] ++ reasons
    else
      reasons
    end

    # Check age (minimum 24 hours for stability)
    age_hours = DateTime.diff(DateTime.utc_now(), lineage.created_at, :hour)
    reasons = if age_hours < 24 do
      ["Too recent: #{age_hours}h < 24h (needs time for stability assessment)"] ++ reasons
    else
      reasons
    end

    %{
      eligible?: reasons == [],
      reasons: Enum.reverse(reasons)
    }
  end

  defp show_candidate_table(candidates_with_stats, opts \\ []) do
    show_reasons = Keyword.get(opts, :show_reasons, false)

    headers = if show_reasons do
      ["Name", "Samples", "Fitness", "Success%", "Issues"]
    else
      ["Name", "Samples", "Fitness", "Success%", "Ready"]
    end

    # Calculate column widths
    widths = if show_reasons do
      [25, 8, 8, 8, 40]
    else
      [25, 8, 8, 8, 6]
    end

    # Print header
    print_table_header(headers, widths)
    print_table_separator(widths)

    # Print rows
    Enum.each(candidates_with_stats, fn {lineage, stats, eligibility} ->
      success_rate = if stats.sample_count > 0 do
        FitnessStats.success_rate(stats) * 100
      else
        0.0
      end

      ready_or_issues = if show_reasons do
        if eligibility.eligible? do
          "Ready"
        else
          Enum.take(eligibility.reasons, 1) |> List.first() || "Unknown issue"
        end
      else
        if eligibility.eligible? do "Yes" else "No" end
      end

      row = [
        String.slice(lineage.name, 0, 23),
        to_string(stats.sample_count),
        Float.round(stats.fitness_score, 3) |> to_string(),
        "#{Float.round(success_rate, 1)}%",
        ready_or_issues
      ]

      print_table_row(row, widths)
    end)
  end

  defp confirm_promotion(lineage) do
    IO.puts "\n#{ANSI.yellow()}This will promote '#{lineage.name}' to active status.#{ANSI.reset()}"
    IO.puts "Active lineages receive production traffic and cannot be easily reverted."
    IO.write "\nProceed? [y/N]: "

    case IO.gets("") |> String.trim() |> String.downcase() do
      "y" -> true
      "yes" -> true
      _ -> false
    end
  end

  # Formatting helpers

  defp format_fitness_score(score) when score >= 0.8, do: "#{ANSI.green()}#{Float.round(score, 3)}#{ANSI.reset()}"
  defp format_fitness_score(score) when score >= 0.6, do: "#{ANSI.yellow()}#{Float.round(score, 3)}#{ANSI.reset()}"
  defp format_fitness_score(score), do: "#{ANSI.red()}#{Float.round(score, 3)}#{ANSI.reset()}"

  defp format_success_rate(rate) when rate >= 0.9, do: "#{ANSI.green()}#{Float.round(rate * 100, 1)}%#{ANSI.reset()}"
  defp format_success_rate(rate) when rate >= 0.8, do: "#{ANSI.yellow()}#{Float.round(rate * 100, 1)}%#{ANSI.reset()}"
  defp format_success_rate(rate), do: "#{ANSI.red()}#{Float.round(rate * 100, 1)}%#{ANSI.reset()}"

  defp format_ir_errors(0), do: "#{ANSI.green()}0#{ANSI.reset()}"
  defp format_ir_errors(count), do: "#{ANSI.red()}#{count}#{ANSI.reset()}"

  defp format_datetime(%DateTime{} = dt) do
    dt |> DateTime.truncate(:second) |> DateTime.to_string()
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
    |> Enum.map(fn {value, width} -> String.pad_trailing(to_string(value), width) end)

    IO.puts "  #{Enum.join(formatted, " ")}"
  end
end
