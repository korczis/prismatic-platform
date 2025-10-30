defmodule Mix.Tasks.Quality.TodoTriage do
  @moduledoc """
  TODO management analysis - validates TODO format and enforces limits.

  ## Rationale

  TODO comments without ticket references become technical debt that's
  never addressed. Proper TODO management requires:
  - Ticket reference for tracking
  - Priority classification
  - Context and severity

  ## Required Format

      # TODO(TICKET-123): Description [priority:high, category]

  ## Limits

  - Maximum 5 TODOs per file
  - Maximum 50 TODOs platform-wide
  - All TODOs must have ticket references

  ## Usage

      mix quality.todo_triage
      mix quality.todo_triage --count-only
      mix quality.todo_triage --report

  ## Valid Priorities

  - critical: Production-blocking issue
  - high: Important but not blocking
  - medium: Should be addressed soon
  - low: Nice to have

  ## Valid Categories

  - security: Security-related
  - performance: Performance optimization
  - technical-debt: Code quality improvement
  - feature: New feature work
  - bug: Bug fix needed
  """

  use Mix.Task

  @shortdoc "Validate TODO format and enforce limits"

  @max_todos_per_file 5
  @max_todos_platform_wide 50

  @valid_todo_pattern ~r/TODO\([A-Z]+-\d+\):/
  @invalid_todo_pattern ~r/TODO[^(]|TODO$/

  @impl Mix.Task
  def run(args) do
    count_only = "--count-only" in args
    report_mode = "--report" in args

    unless count_only do
      Mix.shell().info("🔍 Analyzing TODO comments...\n")
    end

    todos = scan_for_todos()
    invalid_todos = filter_invalid_todos(todos)
    file_violations = check_file_limits(todos)
    platform_violation = check_platform_limit(todos)

    total_violations = length(invalid_todos) + length(file_violations)

    if platform_violation do
      total_violations = total_violations + 1
    end

    if count_only do
      if total_violations == 0 do
        :ok
      else
        {:error, total_violations}
      end
    else
      if report_mode do
        print_report(todos, invalid_todos, file_violations, platform_violation)
      else
        print_violations(invalid_todos, file_violations, platform_violation)
      end

      if total_violations > 0 do
        Mix.raise("Found #{total_violations} TODO violations")
      end

      :ok
    end
  end

  defp scan_for_todos do
    lib_files = Path.wildcard("**/lib/**/*.{ex,exs}", match_dot: false)

    Enum.flat_map(lib_files, fn file ->
      file
      |> File.read!()
      |> String.split("\n")
      |> Enum.with_index(1)
      |> Enum.filter(fn {line, _line_num} ->
        String.contains?(line, "TODO")
      end)
      |> Enum.map(fn {line, line_num} ->
        valid = Regex.match?(@valid_todo_pattern, line)

        %{
          file: file,
          line: line_num,
          content: String.trim(line),
          valid: valid
        }
      end)
    end)
  end

  defp filter_invalid_todos(todos) do
    Enum.reject(todos, & &1.valid)
  end

  defp check_file_limits(todos) do
    todos
    |> Enum.group_by(& &1.file)
    |> Enum.filter(fn {_file, file_todos} ->
      length(file_todos) > @max_todos_per_file
    end)
    |> Enum.map(fn {file, file_todos} ->
      %{
        file: file,
        count: length(file_todos),
        limit: @max_todos_per_file
      }
    end)
  end

  defp check_platform_limit(todos) do
    total = length(todos)

    if total > @max_todos_platform_wide do
      %{
        count: total,
        limit: @max_todos_platform_wide
      }
    else
      nil
    end
  end

  defp print_violations(invalid_todos, file_violations, platform_violation) do
    unless Enum.empty?(invalid_todos) do
      Mix.shell().error("❌ Invalid TODO format:\n")

      invalid_todos
      |> Enum.group_by(& &1.file)
      |> Enum.each(fn {file, todos} ->
        Mix.shell().error("📁 #{file}")

        Enum.each(todos, fn todo ->
          Mix.shell().error("   Line #{todo.line}: #{todo.content}")
        end)

        Mix.shell().error("")
      end)

      Mix.shell().error("Required format: # TODO(TICKET-123): Description [priority:level]\n")
    end

    unless Enum.empty?(file_violations) do
      Mix.shell().error("❌ File TODO limits exceeded:\n")

      Enum.each(file_violations, fn violation ->
        Mix.shell().error(
          "📁 #{violation.file}: #{violation.count} TODOs (limit: #{violation.limit})"
        )
      end)

      Mix.shell().error("")
    end

    if platform_violation do
      Mix.shell().error("❌ Platform TODO limit exceeded:\n")

      Mix.shell().error(
        "Total TODOs: #{platform_violation.count} (limit: #{platform_violation.limit})\n"
      )
    end

    Mix.shell().error("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    total_violations =
      length(invalid_todos) + length(file_violations) + if(platform_violation, do: 1, else: 0)

    Mix.shell().error("Total violations: #{total_violations}")
    Mix.shell().error("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
  end

  defp print_report(todos, invalid_todos, file_violations, platform_violation) do
    Mix.shell().info("📊 TODO Management Report\n")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")

    Mix.shell().info("📈 Statistics:")
    Mix.shell().info("  Total TODOs: #{length(todos)}")
    Mix.shell().info("  Valid TODOs: #{length(todos) - length(invalid_todos)}")
    Mix.shell().info("  Invalid TODOs: #{length(invalid_todos)}")
    Mix.shell().info("  Files with TODOs: #{length(Enum.uniq_by(todos, & &1.file))}")
    Mix.shell().info("  Files exceeding limit: #{length(file_violations)}\n")

    Mix.shell().info("📊 Platform Limits:")

    Mix.shell().info(
      "  Platform-wide: #{length(todos)} / #{@max_todos_platform_wide} (#{percentage(length(todos), @max_todos_platform_wide)}%)"
    )

    Mix.shell().info("  Per-file limit: #{@max_todos_per_file}\n")

    if platform_violation do
      Mix.shell().error("⚠️  Platform-wide TODO limit exceeded!")
    else
      Mix.shell().info("✅ Within platform-wide TODO limit")
    end

    unless Enum.empty?(file_violations) do
      Mix.shell().error("\n⚠️  Files exceeding per-file limit:")

      Enum.each(file_violations, fn violation ->
        Mix.shell().error("  #{Path.relative_to_cwd(violation.file)}: #{violation.count}")
      end)
    end

    unless Enum.empty?(invalid_todos) do
      Mix.shell().error("\n⚠️  Invalid TODO format:")

      invalid_todos
      |> Enum.take(10)
      |> Enum.each(fn todo ->
        Mix.shell().error("  #{Path.relative_to_cwd(todo.file)}:#{todo.line}")
        Mix.shell().error("    #{todo.content}")
      end)

      if length(invalid_todos) > 10 do
        Mix.shell().error("  ... and #{length(invalid_todos) - 10} more")
      end
    end

    Mix.shell().info("\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
  end

  defp percentage(count, total) when total > 0 do
    Float.round(count / total * 100, 1)
  end

  defp percentage(_, _), do: 0.0
end
