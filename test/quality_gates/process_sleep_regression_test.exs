defmodule QualityGates.ProcessSleepRegressionTest do
  @moduledoc """
  Regression test suite for Process.sleep timing violations.

  Ensures that Process.sleep/1 and :timer.sleep/1 are not introduced
  into production code (lib/ directories). These blocking calls cause:

  - GenServer deadlocks when blocking the message loop
  - Reduced throughput in concurrent systems (process blocked during sleep)
  - Unpredictable latencies in production
  - Resource waste (scheduler slot occupied doing nothing)

  Approved alternatives:
  - `receive do after N -> :ok end` for simple delays
  - `Process.send_after/3` for scheduled messages
  - `:timer.send_interval/2` for periodic tasks
  - GenServer timeout mechanisms
  - Task-based async patterns

  Whitelisted locations (sleep is acceptable):
  - Test files (*.exs in test/ directories)
  - Mock/stub/fixture modules (simulate latency)
  - Credo check modules (contain example code in docs)
  - Documentation strings (@moduledoc, @doc)
  - Comments
  - Quality tooling that detects sleep (meta-detection code)
  """

  use ExUnit.Case, async: true

  @moduletag :regression
  @moduletag :quality_gate
  @moduletag :process_sleep

  # Production code directories to scan
  @production_paths [
    "apps/*/lib/**/*.ex",
    "lib/**/*.ex"
  ]

  # Files whitelisted from Process.sleep checks
  # These contain either detection code, documentation examples, or mock providers
  @whitelisted_files [
    # Credo checks that detect Process.sleep (contain examples in docs)
    "lib/prismatic/credo/check/process_sleep_in_lib.ex",
    "apps/prismatic_credo/lib/credo/check/regression/process_sleep_in_lib.ex",
    # Quality tooling that scans for Process.sleep violations
    "lib/prismatic/credo/check/timing_patterns.ex",
    "apps/prismatic/lib/mix/tasks/quality/timing_patterns.ex",
    "apps/prismatic/lib/prismatic/healing/fix_strategies/memory_safety_fixer.ex",
    # Mock providers (sleep simulates latency intentionally) - moved to test/support
    "test/support/mock_provider.ex",
    # Quality tools that reference Process.sleep in detection logic
    "apps/prismatic_safety/lib/prismatic_safety/evolutionary_immunity.ex",
    "apps/prismatic_web/lib/prismatic_web/qdp_monitoring/calculator.ex",
    "apps/prismatic_web/lib/prismatic_web/qdp_monitoring/alert_manager.ex",
    # Performance pattern modules (contain examples in @moduledoc)
    "apps/prismatic/lib/prismatic/performance/patterns/circuit_breaker.ex",
    "apps/prismatic/lib/prismatic/performance/patterns/async_queue.ex",
    "apps/prismatic/lib/prismatic/performance/patterns/scheduled_execution.ex",
    "apps/prismatic/lib/prismatic/performance/patterns/token_bucket_rate_limiter.ex",
    "apps/prismatic/lib/prismatic/performance/patterns/non_blocking_retry.ex",
    # Scheduler module with Process.sleep in documentation examples only
    "apps/prismatic_core/lib/support/scheduler.ex"
  ]

  # Patterns that indicate the line is in a comment or documentation string
  @doc_comment_patterns [
    ~r/^\s*#/,
    ~r/^\s*@moduledoc/,
    ~r/^\s*@doc/,
    ~r/^\s*"""/,
    ~r/Process\.sleep.*#.*example/i,
    ~r/Process\.sleep.*#.*bad/i,
    ~r/Process\.sleep.*#.*violation/i,
    ~r/Process\.sleep.*#.*before/i,
    ~r/ARCHER SUPREME.*Process\.sleep/,
    ~r/Removed.*Process\.sleep/,
    ~r/Replace.*Process\.sleep/,
    ~r/replaces.*Process\.sleep/i,
    ~r/instead of Process\.sleep/i,
    ~r/".*Process\.sleep.*"/
  ]

  describe "Process.sleep production code regression" do
    test "no Process.sleep calls in production lib/ code" do
      violations = scan_production_code_for_sleep()

      if violations != [] do
        violation_report = format_violations(violations)

        flunk("""
        REGRESSION: Process.sleep detected in production code!

        #{violation_report}

        Fix by replacing with OTP-compliant alternatives:

          # Instead of:
          Process.sleep(delay_ms)

          # Use receive/after pattern:
          receive do
          after
            delay_ms -> :ok
          end

          # Or use Process.send_after for GenServer contexts:
          Process.send_after(self(), :delayed_action, delay_ms)

        Total violations: #{length(violations)}
        """)
      end
    end

    test "no :timer.sleep calls in production lib/ code" do
      violations = scan_production_code_for_timer_sleep()

      if violations != [] do
        violation_report = format_violations(violations)

        flunk("""
        REGRESSION: :timer.sleep detected in production code!

        #{violation_report}

        Fix by replacing with OTP-compliant alternatives:

          # Instead of:
          :timer.sleep(delay_ms)

          # Use receive/after pattern:
          receive do
          after
            delay_ms -> :ok
          end

        Total violations: #{length(violations)}
        """)
      end
    end

    test "production code uses OTP-compliant delay patterns" do
      # Verify that approved patterns are actually used in key modules
      approved_patterns_found = scan_for_approved_patterns()

      assert approved_patterns_found > 0,
             "Expected to find OTP-compliant delay patterns (receive/after, Process.send_after) in production code"
    end

    test "retry modules use non-blocking patterns" do
      retry_files = [
        "apps/prismatic_agents/lib/prismatic_agents/retry.ex",
        "apps/prismatic_storage/lib/prismatic_storage/retry_helper.ex",
        "apps/prismatic_web/lib/prismatic_web/llm/retry_policy.ex"
      ]

      for file <- retry_files do
        full_path = Path.join(project_root(), file)

        if File.exists?(full_path) do
          content = File.read!(full_path)

          refute Regex.match?(~r/^\s+Process\.sleep\(/m, content),
                 "#{file} contains blocking Process.sleep call in executable code"

          # Verify it uses receive/after or Process.send_after
          assert String.contains?(content, "receive do") or
                   String.contains?(content, "Process.send_after"),
                 "#{file} should use receive/after or Process.send_after for delays"
        end
      end
    end

    test "GenServer modules do not contain Process.sleep" do
      genserver_violations =
        find_production_files()
        |> Enum.filter(&contains_genserver?/1)
        |> Enum.flat_map(&find_executable_sleep_violations/1)

      if genserver_violations != [] do
        violation_report = format_violations(genserver_violations)

        flunk("""
        CRITICAL REGRESSION: Process.sleep in GenServer module!

        GenServer processes MUST NOT use Process.sleep as it blocks the
        entire message loop, preventing handle_info/handle_call/handle_cast
        from processing messages.

        #{violation_report}

        Use GenServer timeout or Process.send_after instead.
        """)
      end
    end

    test "rate limiter modules use non-blocking patterns" do
      rate_limiter_files =
        find_production_files()
        |> Enum.filter(fn path ->
          String.contains?(path, "rate_limiter") or
            String.contains?(path, "rate_limit") or
            String.contains?(path, "token_bucket")
        end)

      for file <- rate_limiter_files do
        violations = find_executable_sleep_violations(file)

        assert violations == [],
               "Rate limiter #{file} contains Process.sleep - use token bucket with async refill instead"
      end
    end

    test "whitelisted files count does not increase" do
      # Guard against whitelist creep - if someone adds a new whitelist entry,
      # they must justify it by updating this count
      max_allowed_whitelisted = length(@whitelisted_files)

      assert max_allowed_whitelisted <= 16,
             """
             Whitelist has grown to #{max_allowed_whitelisted} entries.
             Maximum allowed: 16.
             Remove Process.sleep from production code instead of whitelisting.
             """
    end
  end

  describe "Process.sleep statistics" do
    test "total production violations below threshold" do
      all_violations =
        find_production_files()
        |> Enum.flat_map(&find_all_sleep_references/1)

      # This count includes doc references and comments
      # The important thing is executable violations = 0
      executable_violations =
        find_production_files()
        |> Enum.reject(&whitelisted?/1)
        |> Enum.flat_map(&find_executable_sleep_violations/1)

      assert Enum.empty?(executable_violations),
             """
             Found #{length(executable_violations)} executable Process.sleep violations in production code.
             Total references (including docs/comments): #{length(all_violations)}
             All executable violations must be eliminated.
             """
    end
  end

  # --- Private Implementation ---

  defp project_root do
    Path.expand("../..", __DIR__)
  end

  defp find_production_files do
    @production_paths
    |> Enum.flat_map(fn pattern ->
      Path.wildcard(Path.join(project_root(), pattern))
    end)
    |> Enum.uniq()
    |> Enum.sort()
  end

  defp scan_production_code_for_sleep do
    find_production_files()
    |> Enum.reject(&whitelisted?/1)
    |> Enum.flat_map(&find_executable_sleep_violations/1)
  end

  defp scan_production_code_for_timer_sleep do
    find_production_files()
    |> Enum.reject(&whitelisted?/1)
    |> Enum.flat_map(&find_executable_timer_sleep_violations/1)
  end

  defp scan_for_approved_patterns do
    find_production_files()
    |> Enum.map(fn path ->
      content = File.read!(path)

      cond do
        Regex.match?(~r/receive do\s+after\s+/s, content) -> 1
        String.contains?(content, "Process.send_after") -> 1
        String.contains?(content, ":timer.send_interval") -> 1
        true -> 0
      end
    end)
    |> Enum.sum()
  end

  defp whitelisted?(file_path) do
    relative = Path.relative_to(file_path, project_root())

    Enum.any?(@whitelisted_files, fn whitelisted ->
      relative == whitelisted or String.ends_with?(relative, whitelisted)
    end)
  end

  defp contains_genserver?(file_path) do
    content = File.read!(file_path)
    String.contains?(content, "use GenServer")
  end

  defp find_executable_sleep_violations(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        content
        |> String.split("\n")
        |> Enum.with_index(1)
        |> Enum.filter(fn {line, _line_no} ->
          is_executable_sleep_call?(line, content)
        end)
        |> Enum.map(fn {line, line_no} ->
          relative = Path.relative_to(file_path, project_root())
          %{file: relative, line: line_no, content: String.trim(line)}
        end)

      {:error, _} ->
        []
    end
  end

  defp find_executable_timer_sleep_violations(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        content
        |> String.split("\n")
        |> Enum.with_index(1)
        |> Enum.filter(fn {line, _line_no} ->
          is_executable_timer_sleep_call?(line, content)
        end)
        |> Enum.map(fn {line, line_no} ->
          relative = Path.relative_to(file_path, project_root())
          %{file: relative, line: line_no, content: String.trim(line)}
        end)

      {:error, _} ->
        []
    end
  end

  defp find_all_sleep_references(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        content
        |> String.split("\n")
        |> Enum.with_index(1)
        |> Enum.filter(fn {line, _line_no} ->
          String.contains?(line, "Process.sleep") or String.contains?(line, ":timer.sleep")
        end)
        |> Enum.map(fn {line, line_no} ->
          relative = Path.relative_to(file_path, project_root())
          %{file: relative, line: line_no, content: String.trim(line)}
        end)

      {:error, _} ->
        []
    end
  end

  defp is_executable_sleep_call?(line, full_content) do
    trimmed = String.trim(line)

    # Must contain Process.sleep( as executable code
    has_sleep = Regex.match?(~r/Process\.sleep\s*\(/, trimmed)

    if has_sleep do
      # Exclude if it is a comment, doc string, or known non-executable context
      not is_in_non_executable_context?(trimmed, full_content)
    else
      false
    end
  end

  defp is_executable_timer_sleep_call?(line, full_content) do
    trimmed = String.trim(line)

    has_timer_sleep = Regex.match?(~r/:timer\.sleep\s*\(/, trimmed)

    if has_timer_sleep do
      not is_in_non_executable_context?(trimmed, full_content)
    else
      false
    end
  end

  defp is_in_non_executable_context?(line, _full_content) do
    # Check if the line is a comment
    String.starts_with?(line, "#") or
      # Check if line is inside a string literal (rough heuristic)
      Regex.match?(~r/^".*Process\.sleep.*"$/, line) or
      Regex.match?(~r/^'.*Process\.sleep.*'$/, line) or
      # Check against known doc/comment patterns
      Enum.any?(@doc_comment_patterns, fn pattern ->
        Regex.match?(pattern, line)
      end) or
      # Inside a @moduledoc or @doc heredoc (starts with whitespace + content marker)
      Regex.match?(~r/^\s+(Process\.sleep|:timer\.sleep).*#.*(?:BAD|BEFORE|blocking|violation)/i, line) or
      # String interpolation or Logger message containing the text
      Regex.match?(~r/Logger\.\w+\(".*Process\.sleep/, line) or
      Regex.match?(~r/".*Process\.sleep.*"/, line) or
      Regex.match?(~r/~[sS].*Process\.sleep/, line) or
      # Regex pattern matching the string (detection code)
      Regex.match?(~r/~r.*Process\.sleep/, line) or
      Regex.match?(~r/Regex\./, line) or
      # String.contains? checks (detection code)
      Regex.match?(~r/String\.contains\?.*Process\.sleep/, line) or
      # Inspect or description references
      Regex.match?(~r/description.*Process\.sleep/i, line) or
      Regex.match?(~r/message.*Process\.sleep/i, line)
  end

  defp format_violations(violations) do
    violations
    |> Enum.map(fn %{file: file, line: line, content: content} ->
      "  #{file}:#{line} -> #{content}"
    end)
    |> Enum.join("\n")
  end
end
