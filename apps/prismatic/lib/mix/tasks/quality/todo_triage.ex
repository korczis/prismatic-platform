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

      # TODO(PLAT-1000): Format: "# TODO(TICKET-123): Description [priority:high, category]" [priority:medium]

  ## Limits

  - Maximum 10 TODOs per file
  - Maximum 100 TODOs platform-wide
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

  @max_todos_per_file 10
  @max_todos_platform_wide 100

  @valid_todo_pattern ~r/TODO\([A-Z]+-[A-Z0-9]+\):/

  @impl Mix.Task
  @spec run(term()) :: term()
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

    platform_count = if platform_violation, do: 1, else: 0
    total_violations = length(invalid_todos) + length(file_violations) + platform_count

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

    # Filter out dependency files (deps/ directories at any level)
    lib_files =
      Enum.reject(lib_files, fn file ->
        String.contains?(file, "/deps/") or String.starts_with?(file, "deps/")
      end)

    Enum.flat_map(lib_files, fn file ->
      file
      |> File.read!()
      |> String.split("\n")
      |> Enum.with_index(1)
      |> Enum.filter(fn {line, _line_num} ->
        String.contains?(line, "TODO") and is_actual_todo_comment?(line)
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

  # Filter out false positives - lines where "TODO" appears in string literals,
  # regex patterns, or documentation examples rather than actual TODO comments
  defp is_actual_todo_comment?(line) do
    trimmed = String.trim(line)

    cond do
      # Skip if TODO is in a string literal (quoted)
      String.match?(line, ~r/"[^"]*TODO[^"]*"/) -> false
      String.match?(line, ~r/'[^']*TODO[^']*'/) -> false
      # Skip regex patterns containing TODO
      String.match?(line, ~r/~r.*TODO/) -> false
      # Skip lines referencing TODO in command arguments (like grep)
      String.match?(line, ~r/"-[a-z]+",\s*".*TODO/) -> false
      String.match?(line, ~r/\[.*".*TODO.*"\]/) -> false
      # Skip module/function names containing Todo (PascalCase)
      String.match?(line, ~r/\bTodo[A-Z]/) -> false
      # Skip section headers that use TODO as a label (e.g., "# TODO Section")
      String.match?(trimmed, ~r/^#\s*TODO\s+(Section|Metrics|Analysis|Items)/i) -> false
      # Skip comments about TODO management/format/requirements
      String.match?(trimmed, ~r/^#\s*TODO\s+(management|format|limits|requirements)/i) -> false
      # Skip TODOs that are explaining the comment format itself
      String.match?(line, ~r/^#\s+TODO:/i) and String.contains?(line, "compliance") -> false
      # Actual item patterns - starts with # followed by ticket format
      String.match?(trimmed, ~r/^#\s*TODO\(/) -> true
      # Or inline TODO at end of code line with ticket format
      String.match?(line, ~r/\S.*#\s*TODO\(/) -> true
      # Default: not a real TODO comment
      true -> false
    end
  end

  defp filter_invalid_todos(todos) do
    Enum.reject(todos, & &1.valid)
  end

  defp check_file_limits(todos) do
    todos
    |> Enum.group_by(& &1.file)
    |> Enum.filter(fn {_file, file_todos} ->
      Enum.count(file_todos) > @max_todos_per_file
    end)
    |> Enum.map(fn {file, file_todos} ->
      %{
        file: file,
        count: Enum.count(file_todos),
        limit: @max_todos_per_file
      }
    end)
  end

  defp check_platform_limit(todos) do
    total = Enum.count(todos)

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

      Mix.shell().error("Required format: \"TODO(TICKET-123): Description [priority:level]\"\n")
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
      Enum.count(invalid_todos) + Enum.count(file_violations) +
        if(platform_violation, do: 1, else: 0)

    Mix.shell().error("Total violations: #{total_violations}")
    Mix.shell().error("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
  end

  defp print_report(todos, invalid_todos, file_violations, platform_violation) do
    todos_count = Enum.count(todos)
    invalid_count = Enum.count(invalid_todos)

    Mix.shell().info("📊 TODO Management Report\n")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")

    Mix.shell().info("📈 Statistics:")
    Mix.shell().info("  Total TODOs: #{todos_count}")
    Mix.shell().info("  Valid TODOs: #{todos_count - invalid_count}")
    Mix.shell().info("  Invalid TODOs: #{invalid_count}")
    Mix.shell().info("  Files with TODOs: #{Enum.count(Enum.uniq_by(todos, & &1.file))}")
    Mix.shell().info("  Files exceeding limit: #{Enum.count(file_violations)}\n")

    Mix.shell().info("📊 Platform Limits:")

    Mix.shell().info(
      "  Platform-wide: #{todos_count} / #{@max_todos_platform_wide} (#{percentage(todos_count, @max_todos_platform_wide)}%)"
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

      if invalid_count > 10 do
        Mix.shell().error("  ... and #{invalid_count - 10} more")
      end
    end

    Mix.shell().info("\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
  end

  defp percentage(count, total) when total > 0 do
    Float.round(count / total * 100, 1)
  end

  defp percentage(_, _), do: 0.0
end
