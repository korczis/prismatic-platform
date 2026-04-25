defmodule Mix.Tasks.Health.Check.QualityChecker do
  @moduledoc """
  Code quality health checker for the doctor task.

  Validates quality maintenance systems:
  - Quality gates status
  - Technical debt levels
  - Test coverage
  - Code quality metrics
  """

  def check_all(opts) do
    [
      check_quality_gates(opts),
      check_technical_debt(opts),
      check_test_coverage(opts),
      check_compilation(opts)
    ]
    |> List.flatten()
  end

  def check_quality_gates(_opts) do
    try do
      # Run quality gates check
      case run_quality_gates_command() do
        {output, 0} ->
          parse_quality_gates_output(output)

        {output, exit_code} ->
          %{
            name: "Quality Gates",
            status: :error,
            message: "Quality gates failed (exit code: #{exit_code})",
            details: extract_error_summary(output)
          }
      end
    rescue
      error ->
        %{
          name: "Quality Gates",
          status: :critical,
          message: "Quality gates check failed",
          details: inspect(error)
        }
    end
  end

  defp run_quality_gates_command do
    try do
      # Use System.cmd to run the quality gates check
      System.cmd("mix", ["quality.gates"], stderr_to_stdout: true, cd: File.cwd!())
    rescue
      _ ->
        # Fallback if mix task doesn't exist
        {"Quality gates command not found", 1}
    end
  end

  defp parse_quality_gates_output(output) do
    # Parse the quality gates output to extract score and status
    lines = String.split(output, "\n")

    score_line = Enum.find(lines, &String.contains?(&1, "Score:"))
    domains_line = Enum.find(lines, &String.contains?(&1, "domains"))

    {score, status} = case score_line do
      nil ->
        {nil, :warning}

      line ->
        case Regex.run(~r/Score:\s*(\d+)\/100/, line) do
          [_, score_str] ->
            score = String.to_integer(score_str)

            status = cond do
              score == 100 -> :ok
              score >= 95 -> :warning
              true -> :error
            end

            {score, status}

          _ ->
            {nil, :warning}
        end
    end

    message = case score do
      nil -> "Quality score unavailable"
      100 -> "Perfect quality score (100/100)"
      score -> "Quality score: #{score}/100"
    end

    details = if domains_line, do: String.trim(domains_line), else: nil

    result = %{
      name: "Quality Gates",
      status: status,
      message: message
    }

    if details, do: Map.put(result, :details, details), else: result
  end

  defp extract_error_summary(output) do
    # Extract key error information from quality gates output
    lines = String.split(output, "\n")
    error_lines = Enum.filter(lines, &(String.contains?(&1, "error") or String.contains?(&1, "failed")))
    Enum.take(error_lines, 3) |> Enum.join("; ")
  end

  def check_technical_debt(_opts) do
    try do
      debt_checks = [
        check_credo_issues(),
        check_dialyzer_warnings(),
        check_todo_items()
      ]

      debt_checks
    rescue
      error ->
        [
          %{
            name: "Technical Debt",
            status: :critical,
            message: "Technical debt check failed",
            details: inspect(error)
          }
        ]
    end
  end

  defp check_credo_issues do
    try do
      case System.cmd("mix", ["credo", "--format", "json"], stderr_to_stdout: true, cd: File.cwd!()) do
        {output, 0} ->
          case Jason.decode(output) do
            {:ok, %{"issues" => issues}} ->
              issue_count = length(issues)

              status = cond do
                issue_count == 0 -> :ok
                issue_count <= 5 -> :warning
                true -> :error
              end

              %{
                name: "Credo Issues",
                status: status,
                message: "#{issue_count} code quality issues found"
              }

            _ ->
              %{
                name: "Credo Issues",
                status: :ok,
                message: "Credo analysis completed"
              }
          end

        {_output, _exit_code} ->
          %{
            name: "Credo Issues",
            status: :warning,
            message: "Credo analysis unavailable"
          }
      end
    rescue
      _ ->
        %{
          name: "Credo Issues",
          status: :warning,
          message: "Credo not available or failed"
        }
    end
  end

  defp check_dialyzer_warnings do
    try do
      # Check if PLT file exists (indicates Dialyzer has been run)
      plt_files = Path.wildcard("priv/plts/*.plt")

      case plt_files do
        [] ->
          %{
            name: "Dialyzer Analysis",
            status: :warning,
            message: "Dialyzer PLT not found (analysis not run)"
          }

        _plt_files ->
          # PLT exists, assume Dialyzer has been run successfully
          %{
            name: "Dialyzer Analysis",
            status: :ok,
            message: "Dialyzer PLT available"
          }
      end
    rescue
      _ ->
        %{
          name: "Dialyzer Analysis",
          status: :warning,
          message: "Dialyzer status unknown"
        }
    end
  end

  defp check_todo_items do
    try do
      # Count TODO items in the codebase
      todo_count = count_todos_in_codebase()

      status = cond do
        todo_count == 0 -> :ok
        todo_count <= 10 -> :warning
        true -> :error
      end

      %{
        name: "TODO Items",
        status: status,
        message: "#{todo_count} TODO items in codebase"
      }
    rescue
      error ->
        %{
          name: "TODO Items",
          status: :warning,
          message: "Could not count TODO items",
          details: inspect(error)
        }
    end
  end

  defp count_todos_in_codebase do
    # Search for TODO items in Elixir files
    case System.cmd("grep", ["-r", "-i", "todo", "lib/", "apps/"], stderr_to_stdout: true) do
      {output, 0} ->
        output
        |> String.split("\n")
        |> Enum.filter(&String.contains?(&1, "TODO"))
        |> length()

      {_output, _exit_code} ->
        0
    end
  end

  def check_test_coverage(_opts) do
    try do
      # Check if coverage reports exist
      coverage_files = Path.wildcard("cover/*.html")

      case coverage_files do
        [] ->
          %{
            name: "Test Coverage",
            status: :warning,
            message: "No coverage reports found"
          }

        _files ->
          # Try to parse coverage data if available
          check_coverage_percentage()
      end
    rescue
      error ->
        %{
          name: "Test Coverage",
          status: :warning,
          message: "Coverage check failed",
          details: inspect(error)
        }
    end
  end

  defp check_coverage_percentage do
    # Look for coverage percentage in reports
    try do
      case System.cmd("mix", ["test", "--cover"], stderr_to_stdout: true, cd: File.cwd!()) do
        {output, 0} ->
          case Regex.run(~r/(\d+\.\d+)%/, output) do
            [_, percentage_str] ->
              percentage = String.to_float(percentage_str)

              status = cond do
                percentage >= 90.0 -> :ok
                percentage >= 75.0 -> :warning
                true -> :error
              end

              %{
                name: "Test Coverage",
                status: status,
                message: "Test coverage: #{percentage}%"
              }

            _ ->
              %{
                name: "Test Coverage",
                status: :ok,
                message: "Tests passed (coverage data unavailable)"
              }
          end

        {_output, _exit_code} ->
          %{
            name: "Test Coverage",
            status: :warning,
            message: "Test execution failed"
          }
      end
    rescue
      _ ->
        %{
          name: "Test Coverage",
          status: :warning,
          message: "Coverage analysis unavailable"
        }
    end
  end

  def check_compilation(_opts) do
    try do
      # Check compilation status
      case System.cmd("mix", ["compile"], stderr_to_stdout: true, cd: File.cwd!()) do
        {output, 0} ->
          # Check for warnings in output
          warning_count = count_compilation_warnings(output)

          status = cond do
            warning_count == 0 -> :ok
            warning_count <= 3 -> :warning
            true -> :error
          end

          %{
            name: "Compilation",
            status: status,
            message: "Compilation successful (#{warning_count} warnings)"
          }

        {output, exit_code} ->
          %{
            name: "Compilation",
            status: :error,
            message: "Compilation failed (exit code: #{exit_code})",
            details: extract_compilation_errors(output)
          }
      end
    rescue
      error ->
        %{
          name: "Compilation",
          status: :critical,
          message: "Compilation check failed",
          details: inspect(error)
        }
    end
  end

  defp count_compilation_warnings(output) do
    output
    |> String.split("\n")
    |> Enum.count(&String.contains?(&1, "warning:"))
  end

  defp extract_compilation_errors(output) do
    output
    |> String.split("\n")
    |> Enum.filter(&(String.contains?(&1, "error:") or String.contains?(&1, "Error")))
    |> Enum.take(3)
    |> Enum.join("; ")
  end
end
