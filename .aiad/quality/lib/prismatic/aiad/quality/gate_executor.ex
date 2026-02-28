defmodule Prismatic.AIAD.Quality.GateExecutor do
  @moduledoc """
  Quality gate execution engine for the Mycelial Quality Organism.

  Executes individual quality gates according to the 3NL architecture:
  - L1 Logic: Formal correctness (compile, dialyzer, credo, format)
  - L2 Neural: Pattern recognition (memory safety, timing patterns, guards)
  - L3 Linguistic: Communication (documentation, tests, TODO management)

  ## Usage

      result = GateExecutor.execute_gate(:compile, contract, mode_config, context)
      # => %{passed?: true, duration_ms: 1234, violations: []}
  """

  @compile_timeout 120_000
  @dialyzer_timeout 300_000
  @credo_timeout 60_000
  @format_timeout 30_000

  def execute_gate(gate_name, contract, mode_config, context) when is_atom(gate_name) do
    # Find gate configuration
    gate_config = find_gate_config(gate_name, contract)

    if gate_config do
      execute_gate_with_config(gate_name, gate_config, mode_config, context)
    else
      %{
        passed?: false,
        error: "Gate configuration not found: #{gate_name}",
        violations: [],
        duration_ms: 0
      }
    end
  end

  def execute_gate({layer, gate_name}, contract, mode_config, context) do
    gate_config = contract.gates[layer][gate_name]

    if gate_config do
      execute_gate_with_config(gate_name, gate_config, mode_config, context)
    else
      %{
        passed?: false,
        error: "Gate configuration not found: #{layer}.#{gate_name}",
        violations: [],
        duration_ms: 0
      }
    end
  end

  # ============================================================================
  # L1 LOGIC GATES
  # ============================================================================

  defp execute_gate_with_config(:compile, gate_config, _mode_config, context) do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Run compilation with warnings as errors
      {output, exit_code} = System.cmd(
        "mix",
        ["compile", "--warnings-as-errors", "--force"],
        stderr_to_stdout: true,
        timeout: @compile_timeout
      )

      duration_ms = System.monotonic_time(:millisecond) - start_time

      violations = parse_compile_violations(output)

      passed? = exit_code == 0 and
                 length(violations) <= gate_config.thresholds[:errors] and
                 count_warnings(violations) <= gate_config.thresholds[:warnings]

      %{
        passed?: passed?,
        violations: violations,
        duration_ms: duration_ms,
        output: output
      }
    rescue
      error ->
        duration_ms = System.monotonic_time(:millisecond) - start_time

        %{
          passed?: false,
          error: "Compilation crashed: #{inspect(error)}",
          violations: [],
          duration_ms: duration_ms
        }
    end
  end

  defp execute_gate_with_config(:dialyzer, gate_config, _mode_config, context) do
    start_time = System.monotonic_time(:millisecond)

    try do
      {output, exit_code} = System.cmd(
        "mix",
        ["dialyzer"],
        stderr_to_stdout: true,
        timeout: @dialyzer_timeout
      )

      duration_ms = System.monotonic_time(:millisecond) - start_time

      violations = parse_dialyzer_violations(output)

      passed? = exit_code == 0 and
                 length(violations) <= gate_config.thresholds[:violations]

      %{
        passed?: passed?,
        violations: violations,
        duration_ms: duration_ms,
        output: output
      }
    rescue
      error ->
        duration_ms = System.monotonic_time(:millisecond) - start_time

        %{
          passed?: false,
          error: "Dialyzer crashed: #{inspect(error)}",
          violations: [],
          duration_ms: duration_ms
        }
    end
  end

  defp execute_gate_with_config(:credo_strict, gate_config, _mode_config, context) do
    start_time = System.monotonic_time(:millisecond)

    try do
      {output, exit_code} = System.cmd(
        "mix",
        ["credo", "--strict", "--format", "json"],
        stderr_to_stdout: true,
        timeout: @credo_timeout
      )

      duration_ms = System.monotonic_time(:millisecond) - start_time

      violations = parse_credo_violations(output)
      violation_counts = count_credo_violations(violations)

      thresholds = gate_config.thresholds

      passed? = violation_counts.design <= (thresholds[:design_violations] || 0) and
                 violation_counts.readability <= (thresholds[:readability_violations] || 0) and
                 violation_counts.refactoring <= (thresholds[:refactoring_opportunities] || 0) and
                 violation_counts.consistency <= (thresholds[:consistency_violations] || 0) and
                 violation_counts.warning <= (thresholds[:warning_violations] || 0)

      %{
        passed?: passed?,
        violations: violations,
        violation_counts: violation_counts,
        duration_ms: duration_ms
      }
    rescue
      error ->
        duration_ms = System.monotonic_time(:millisecond) - start_time

        %{
          passed?: false,
          error: "Credo crashed: #{inspect(error)}",
          violations: [],
          duration_ms: duration_ms
        }
    end
  end

  defp execute_gate_with_config(:format, gate_config, _mode_config, context) do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Check formatting without modifying files
      {output, exit_code} = System.cmd(
        "mix",
        ["format", "--check-formatted"],
        stderr_to_stdout: true,
        timeout: @format_timeout
      )

      duration_ms = System.monotonic_time(:millisecond) - start_time

      violations = parse_format_violations(output)

      passed? = exit_code == 0 and
                 length(violations) <= gate_config.thresholds[:unformatted_files]

      %{
        passed?: passed?,
        violations: violations,
        duration_ms: duration_ms
      }
    rescue
      error ->
        duration_ms = System.monotonic_time(:millisecond) - start_time

        %{
          passed?: false,
          error: "Format check crashed: #{inspect(error)}",
          violations: [],
          duration_ms: duration_ms
        }
    end
  end

  # ============================================================================
  # L2 NEURAL GATES
  # ============================================================================

  defp execute_gate_with_config(:memory_safety, gate_config, _mode_config, context) do
    start_time = System.monotonic_time(:millisecond)

    try do
      violations = scan_memory_safety_violations(context.changed_files)

      unsafe_atom_count = count_violations(violations, :unsafe_to_atom)
      string_to_atom_count = count_violations(violations, :string_to_atom)

      passed? = unsafe_atom_count <= gate_config.thresholds[:unsafe_to_atom] and
                 string_to_atom_count <= gate_config.thresholds[:string_to_atom_violations]

      duration_ms = System.monotonic_time(:millisecond) - start_time

      %{
        passed?: passed?,
        violations: violations,
        duration_ms: duration_ms,
        metrics: %{
          unsafe_to_atom: unsafe_atom_count,
          string_to_atom_violations: string_to_atom_count
        }
      }
    rescue
      error ->
        duration_ms = System.monotonic_time(:millisecond) - start_time

        %{
          passed?: false,
          error: "Memory safety check crashed: #{inspect(error)}",
          violations: [],
          duration_ms: duration_ms
        }
    end
  end

  defp execute_gate_with_config(:timing_patterns, gate_config, _mode_config, context) do
    start_time = System.monotonic_time(:millisecond)

    try do
      violations = scan_timing_violations(context.changed_files)

      process_sleep_count = count_violations(violations, :process_sleep_in_lib)
      infinity_timeout_count = count_violations(violations, :infinity_timeout)

      passed? = process_sleep_count <= gate_config.thresholds[:process_sleep_in_lib] and
                 infinity_timeout_count <= gate_config.thresholds[:infinity_timeouts]

      duration_ms = System.monotonic_time(:millisecond) - start_time

      %{
        passed?: passed?,
        violations: violations,
        duration_ms: duration_ms,
        metrics: %{
          process_sleep_in_lib: process_sleep_count,
          infinity_timeouts: infinity_timeout_count
        }
      }
    rescue
      error ->
        duration_ms = System.monotonic_time(:millisecond) - start_time

        %{
          passed?: false,
          error: "Timing pattern check crashed: #{inspect(error)}",
          violations: [],
          duration_ms: duration_ms
        }
    end
  end

  defp execute_gate_with_config(:guard_functions, gate_config, _mode_config, context) do
    start_time = System.monotonic_time(:millisecond)

    try do
      violations = scan_guard_violations(context.changed_files)

      decimal_count = count_violations(violations, :decimal_in_guards)
      unsafe_map_count = count_violations(violations, :unsafe_map_access)

      passed? = decimal_count <= gate_config.thresholds[:decimal_in_guards] and
                 unsafe_map_count <= gate_config.thresholds[:unsafe_map_access]

      duration_ms = System.monotonic_time(:millisecond) - start_time

      %{
        passed?: passed?,
        violations: violations,
        duration_ms: duration_ms,
        metrics: %{
          decimal_in_guards: decimal_count,
          unsafe_map_access: unsafe_map_count
        }
      }
    rescue
      error ->
        duration_ms = System.monotonic_time(:millisecond) - start_time

        %{
          passed?: false,
          error: "Guard function check crashed: #{inspect(error)}",
          violations: [],
          duration_ms: duration_ms
        }
    end
  end

  # ============================================================================
  # L3 LINGUISTIC GATES
  # ============================================================================

  defp execute_gate_with_config(:test_quality, gate_config, _mode_config, context) do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Run tests with coverage
      {test_output, test_exit_code} = System.cmd(
        "mix",
        ["test", "--cover"],
        stderr_to_stdout: true,
        timeout: gate_config[:time_budget_ms] || 300_000
      )

      # Parse test results and coverage
      test_violations = parse_test_violations(test_output)
      coverage_percent = extract_coverage_percentage(test_output)
      runtime_seconds = extract_test_runtime(test_output)

      passed? = test_exit_code == 0 and
                 coverage_percent >= gate_config.thresholds[:coverage_percent] and
                 count_violations(test_violations, :flaky_tests) <= gate_config.thresholds[:flaky_tests] and
                 runtime_seconds <= gate_config.thresholds[:test_runtime_seconds]

      duration_ms = System.monotonic_time(:millisecond) - start_time

      %{
        passed?: passed?,
        violations: test_violations,
        duration_ms: duration_ms,
        metrics: %{
          coverage_percent: coverage_percent,
          runtime_seconds: runtime_seconds,
          flaky_tests: count_violations(test_violations, :flaky_tests)
        }
      }
    rescue
      error ->
        duration_ms = System.monotonic_time(:millisecond) - start_time

        %{
          passed?: false,
          error: "Test quality check crashed: #{inspect(error)}",
          violations: [],
          duration_ms: duration_ms
        }
    end
  end

  defp execute_gate_with_config(:todo_management, gate_config, _mode_config, context) do
    start_time = System.monotonic_time(:millisecond)

    try do
      violations = scan_todo_violations(context.changed_files)

      malformed_count = count_violations(violations, :malformed_todos)
      expired_count = count_violations(violations, :expired_todos)
      debt_ratio = calculate_todo_debt_ratio(violations, context.changed_files)

      passed? = malformed_count <= gate_config.thresholds[:malformed_todos] and
                 expired_count <= gate_config.thresholds[:expired_todos] and
                 debt_ratio <= gate_config.thresholds[:todo_debt_ratio]

      duration_ms = System.monotonic_time(:millisecond) - start_time

      %{
        passed?: passed?,
        violations: violations,
        duration_ms: duration_ms,
        metrics: %{
          malformed_todos: malformed_count,
          expired_todos: expired_count,
          todo_debt_ratio: debt_ratio
        }
      }
    rescue
      error ->
        duration_ms = System.monotonic_time(:millisecond) - start_time

        %{
          passed?: false,
          error: "TODO management check crashed: #{inspect(error)}",
          violations: [],
          duration_ms: duration_ms
        }
    end
  end

  # ============================================================================
  # PARSING AND UTILITY FUNCTIONS
  # ============================================================================

  defp find_gate_config(gate_name, contract) do
    # Search across all layers for the gate
    Enum.find_value(contract.gates, fn {_layer, layer_gates} ->
      layer_gates[gate_name]
    end)
  end

  defp parse_compile_violations(output) do
    output
    |> String.split("\n")
    |> Enum.filter(&String.contains?(&1, "warning:"))
    |> Enum.map(fn line ->
      %{
        type: :compile_warning,
        message: String.trim(line),
        file: extract_file_from_warning(line),
        line: extract_line_from_warning(line)
      }
    end)
  end

  defp parse_dialyzer_violations(output) do
    # Parse Dialyzer output format
    output
    |> String.split("\n")
    |> Enum.filter(&String.contains?(&1, ":"))
    |> Enum.filter(&(not String.starts_with?(&1, "Checking")))
    |> Enum.map(fn line ->
      %{
        type: :dialyzer_violation,
        message: String.trim(line),
        file: extract_file_from_dialyzer_line(line)
      }
    end)
  end

  defp parse_credo_violations(output) do
    try do
      case Jason.decode(output) do
        {:ok, %{"issues" => issues}} when is_list(issues) ->
          Enum.map(issues, fn issue ->
            %{
              type: :credo_violation,
              category: issue["category"],
              message: issue["message"],
              file: issue["filename"],
              line: issue["line_no"],
              priority: issue["priority"]
            }
          end)

        _ ->
          []
      end
    rescue
      _ -> []
    end
  end

  defp parse_format_violations(output) do
    output
    |> String.split("\n")
    |> Enum.filter(&String.ends_with?(&1, "not formatted"))
    |> Enum.map(fn line ->
      %{
        type: :format_violation,
        file: String.trim(line) |> String.replace(" not formatted", ""),
        message: "File not formatted"
      }
    end)
  end

  defp scan_memory_safety_violations(changed_files) do
    Enum.flat_map(changed_files, &scan_file_for_memory_violations/1)
  end

  defp scan_file_for_memory_violations(file_path) do
    if File.exists?(file_path) and String.ends_with?(file_path, ".ex") do
      content = File.read!(file_path)

      violations = []

      # Check for String.to_atom usage
      violations = violations ++
        case Regex.scan(~r/String\.to_atom/, content) do
          [] -> []
          matches -> [%{type: :unsafe_to_atom, file: file_path, pattern: "String.to_atom"}]
        end

      # Check for Module.concat with atoms
      violations = violations ++
        case Regex.scan(~r/Module\.concat.*:/, content) do
          [] -> []
          matches -> [%{type: :string_to_atom, file: file_path, pattern: "Module.concat with atom"}]
        end

      violations
    else
      []
    end
  end

  defp scan_timing_violations(changed_files) do
    Enum.flat_map(changed_files, &scan_file_for_timing_violations/1)
  end

  defp scan_file_for_timing_violations(file_path) do
    if File.exists?(file_path) and String.ends_with?(file_path, ".ex") do
      content = File.read!(file_path)

      violations = []

      # Check for Process.sleep in lib files
      violations = violations ++
        if String.contains?(file_path, "lib/") do
          case Regex.scan(~r/Process\.sleep/, content) do
            [] -> []
            matches -> [%{type: :process_sleep_in_lib, file: file_path, pattern: "Process.sleep"}]
          end
        else
          []
        end

      # Check for :infinity timeouts
      violations = violations ++
        case Regex.scan(~r/:infinity/, content) do
          [] -> []
          matches -> [%{type: :infinity_timeout, file: file_path, pattern: ":infinity timeout"}]
        end

      violations
    else
      []
    end
  end

  defp scan_guard_violations(changed_files) do
    Enum.flat_map(changed_files, &scan_file_for_guard_violations/1)
  end

  defp scan_file_for_guard_violations(file_path) do
    if File.exists?(file_path) and String.ends_with?(file_path, ".ex") do
      content = File.read!(file_path)

      violations = []

      # Check for Decimal usage in guards
      violations = violations ++
        case Regex.scan(~r/when.*Decimal/, content) do
          [] -> []
          matches -> [%{type: :decimal_in_guards, file: file_path, pattern: "Decimal in guard"}]
        end

      # Check for unsafe map access (map.key syntax)
      violations = violations ++
        case Regex.scan(~r/\w+\.\w+(?!\()/, content) do
          [] -> []
          matches -> [%{type: :unsafe_map_access, file: file_path, pattern: "map.key access"}]
        end

      violations
    else
      []
    end
  end

  defp scan_todo_violations(changed_files) do
    Enum.flat_map(changed_files, &scan_file_for_todo_violations/1)
  end

  defp scan_file_for_todo_violations(file_path) do
    if File.exists?(file_path) do
      content = File.read!(file_path)

      # TODO pattern: # TODO(author): description
      todos = Regex.scan(~r/# TODO.*/, content)

      Enum.map(todos, fn [todo_line] ->
        %{
          type: if(todo_properly_formatted?(todo_line), do: :todo, else: :malformed_todos),
          file: file_path,
          content: String.trim(todo_line),
          expired: todo_expired?(todo_line)
        }
      end)
    else
      []
    end
  end

  defp count_violations(violations, type) do
    Enum.count(violations, &(&1.type == type))
  end

  defp count_warnings(violations) do
    Enum.count(violations, &(&1.type in [:compile_warning]))
  end

  defp count_credo_violations(violations) do
    %{
      design: Enum.count(violations, &(&1.category == "design")),
      readability: Enum.count(violations, &(&1.category == "readability")),
      refactoring: Enum.count(violations, &(&1.category == "refactor")),
      consistency: Enum.count(violations, &(&1.category == "consistency")),
      warning: Enum.count(violations, &(&1.category == "warning"))
    }
  end

  defp extract_file_from_warning(line) do
    case Regex.run(~r/^([^:]+):/, line) do
      [_, file] -> file
      _ -> "unknown"
    end
  end

  defp extract_line_from_warning(line) do
    case Regex.run(~r/:(\d+):/, line) do
      [_, line_num] -> String.to_integer(line_num)
      _ -> 0
    end
  end

  defp extract_file_from_dialyzer_line(line) do
    case Regex.run(~r/^([^:]+):/, line) do
      [_, file] -> file
      _ -> "unknown"
    end
  end

  defp extract_coverage_percentage(output) do
    case Regex.run(~r/(\d+\.\d+)%/, output) do
      [_, percentage] -> String.to_float(percentage)
      _ -> 0.0
    end
  end

  defp extract_test_runtime(output) do
    case Regex.run(~r/Finished in (\d+\.\d+) seconds/, output) do
      [_, seconds] -> String.to_float(seconds)
      _ -> 0.0
    end
  end

  defp todo_properly_formatted?(todo_line) do
    # Check for format: # TODO(author): description
    Regex.match?(~r/# TODO\([^)]+\):/, todo_line)
  end

  defp todo_expired?(todo_line) do
    # For now, consider no TODOs expired (would need date parsing logic)
    false
  end

  defp calculate_todo_debt_ratio(violations, changed_files) do
    todo_files = violations |> Enum.map(& &1.file) |> Enum.uniq() |> length()
    total_files = length(changed_files)

    if total_files > 0 do
      todo_files / total_files
    else
      0.0
    end
  end

  defp parse_test_violations(output) do
    # Parse test failures for flaky test detection
    failures = Regex.scan(~r/\d+\) (.+) \((.+)\)/, output)

    Enum.map(failures, fn [_, test_name, module] ->
      %{
        type: :test_failure,
        test: test_name,
        module: module,
        # Simple heuristic: if it contains "timeout" or "race", consider flaky
        flaky: String.contains?(test_name, ["timeout", "race", "flaky", "intermittent"])
      }
    end)
  end
end