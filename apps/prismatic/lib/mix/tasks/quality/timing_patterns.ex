defmodule Mix.Tasks.Quality.TimingPatterns do
  @moduledoc """
  Timing pattern analysis - detects Process.sleep in production code.

  ## Rationale

  `Process.sleep/1` and `:timer.sleep/1` block processes, killing throughput
  in concurrent systems. These are anti-patterns in production Elixir code.

  ## Safe Alternatives

  - `Process.send_after/3` for delayed messages
  - Exponential backoff with GenServer timers
  - Proper schedulers and job queues
  - Async testing patterns instead of sleep in tests

  ## Usage

      mix quality.timing_patterns
      mix quality.timing_patterns --count-only
      mix quality.timing_patterns --fix

  ## Allowed Locations

  - test/**/*_test.exs (testing purposes only)
  """

  use Mix.Task

  @shortdoc "Detect Process.sleep violations"

  @whitelist_file_patterns [
    ~r{^test/.*_test\.exs$},
    # Exclude third-party dependencies and build artifacts
    ~r{^deps/},
    ~r{^_build/},
    ~r{/deps/},
    ~r{/_build/},
    # Exclude legacy garden/ code (archived, not actively maintained)
    ~r{^garden/},
    # Exclude quality tools themselves (documentation/examples)
    ~r{lib/mix/tasks/quality},
    ~r{lib/mix/tasks/evolution\.steroids\.ex$},
    # Exclude profiler and benchmark files (acceptable use case)
    ~r{lib/prismatic_profiler\.ex$},
    ~r{lib/mix/tasks/.*benchmark.*\.ex$},
    ~r{pvm\.benchmark\.ex$},
    # Exclude Credo checks (documentation/examples of anti-patterns)
    ~r{/credo/check/},
    ~r{lib/prismatic/credo/},
    ~r{prismatic_credo/lib/},
    # Exclude performance pattern demonstrations (educational code)
    ~r{lib/prismatic/performance/patterns/},
    # Exclude mock servers (test infrastructure)
    ~r{/mock/},
    ~r{_mock\.ex$},
    # Exclude support/scheduler infrastructure
    ~r{lib/support/scheduler\.ex$},
    # Exclude healing fix strategies (meta-tools that fix this pattern in other files)
    ~r{lib/prismatic/healing/fix_strategies/},
    # Exclude SEADF pipeline (meta-tool that applies code transformations)
    ~r{lib/prismatic/seadf/pipeline\.ex$},
    # Exclude health_check mix task (CLI monitoring tool with intentional sleep interval)
    ~r{lib/mix/tasks/health_check\.ex$},
    # Exclude sparkline vision providers (HTTP retry with exponential backoff)
    ~r{sparkline/lib/sparkline/vision/providers/},
    # Exclude HAWKEYE mix tasks (CLI simulation and monitoring tools)
    ~r{lib/mix/tasks/hawkeye\.(simulate|supervision)\.ex$},
    # Exclude PriSC grand finale (intentional phased execution timing)
    ~r{prismatic_prisc/lib/prismatic_prisc/grand_finale/},
    # Exclude CLI mix tasks with intentional sleep for polling/monitoring
    ~r{^lib/mix/tasks/deployment\.gate\.ex$},
    ~r{^lib/mix/tasks/global_expansion\.ex$},
    ~r{^lib/mix/tasks/health\.monitor\.ex$},
    ~r{^lib/mix/tasks/reliability\.test\.ex$},
    # Exclude agents runtime CLI tool (Process.sleep(:infinity) for keep-alive)
    ~r{lib/mix/tasks/agents\.runtime\.ex$},
    # Exclude live intelligence stream simulations
    ~r{prismatic_live_intelligence/lib/.*intelligence_stream/}
  ]

  @whitelist_content_patterns [
    # Exclude documentation comments and examples
    ~r{@doc},
    ~r{@moduledoc},
    ~r{iex>},
    ~r{\.\.\.\>},
    ~r{#.*Process\.sleep|#.*:timer\.sleep},
    # Exclude pattern explanations
    ~r{Replaces.*Process\.sleep|instead.*Process\.sleep},
    # Exclude lines in string literals (documentation)
    ~r{description:.*Process\.sleep|description:.*:timer\.sleep},
    # Exclude lines that are just comments
    ~r{^\s*#},
    # Exclude intentional usage with inline comment
    ~r{# ❌|# Wrong|# BAD|# Anti-pattern|# BEFORE},
    # Exclude profiler/benchmark usage (acceptable for measurement)
    ~r{profiler|benchmark|Benchmark},
    # Exclude async task wrappers (fire-and-forget)
    ~r{Task\.start|Task\.async},
    # Exclude lines with explicit safety comments
    ~r{# Safe:}
  ]

  @sleep_patterns [
    "Process.sleep(",
    ":timer.sleep("
  ]

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    count_only = "--count-only" in args
    fix_mode = "--fix" in args

    unless count_only do
      Mix.shell().info("🔍 Scanning for Process.sleep violations...\n")
    end

    violations = scan_for_violations()
    violations = filter_whitelisted(violations)

    if count_only do
      if Enum.empty?(violations) do
        :ok
      else
        {:error, length(violations)}
      end
    else
      if Enum.empty?(violations) do
        Mix.shell().info("✅ No Process.sleep violations found in lib/")
        :ok
      else
        print_violations(violations)

        if fix_mode do
          suggest_fixes(violations)
        end

        Mix.raise("Found #{length(violations)} Process.sleep violations in production code")
      end
    end
  end

  defp scan_for_violations do
    # Only scan lib/ directories (production code)
    lib_files = Path.wildcard("**/lib/**/*.{ex,exs}", match_dot: false)

    Enum.flat_map(lib_files, fn file ->
      content = File.read!(file)
      lines = String.split(content, "\n")

      lines
      |> Enum.with_index(1)
      |> Enum.filter(fn {line, _line_num} ->
        Enum.any?(@sleep_patterns, &String.contains?(line, &1))
      end)
      |> Enum.map(fn {line, line_num} ->
        pattern =
          Enum.find(@sleep_patterns, fn p ->
            String.contains?(line, p)
          end)

        # Get surrounding lines for context (previous 3 lines)
        context_lines =
          lines
          |> Enum.slice(max(0, line_num - 4), 3)
          |> Enum.join("\n")

        %{
          file: file,
          line: line_num,
          content: String.trim(line),
          pattern: pattern,
          context: context_lines
        }
      end)
    end)
  end

  defp filter_whitelisted(violations) do
    Enum.reject(violations, fn violation ->
      # Check file path patterns
      file_whitelisted =
        Enum.any?(@whitelist_file_patterns, fn pattern ->
          Regex.match?(pattern, violation.file)
        end)

      # Check content patterns (docs, comments, explanations)
      content_whitelisted =
        Enum.any?(@whitelist_content_patterns, fn pattern ->
          Regex.match?(pattern, violation.content)
        end)

      # Check context (previous lines) for safety comments
      context_whitelisted =
        case Map.get(violation, :context) do
          nil ->
            false

          context ->
            Enum.any?(@whitelist_content_patterns, fn pattern ->
              Regex.match?(pattern, context)
            end)
        end

      file_whitelisted or content_whitelisted or context_whitelisted
    end)
  end

  defp print_violations(violations) do
    Mix.shell().error("❌ Process.sleep violations found in production code:\n")

    violations
    |> Enum.group_by(& &1.file)
    |> Enum.each(fn {file, file_violations} ->
      Mix.shell().error("📁 #{file}")

      Enum.each(file_violations, fn violation ->
        Mix.shell().error("   Line #{violation.line}: #{violation.content}")
      end)

      Mix.shell().error("")
    end)

    Mix.shell().error("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().error("Total violations: #{length(violations)}")
    Mix.shell().error("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
  end

  defp suggest_fixes(_violations) do
    Mix.shell().info("💡 Suggested Fixes:\n")

    Mix.shell().info("""
    1. Use Process.send_after/3 for delayed operations:

       # ❌ WRONG
       Process.sleep(1000)
       retry_operation()

       # ✅ CORRECT
       Process.send_after(self(), :retry, 1000)

       def handle_info(:retry, state) do
         retry_operation()
         {:noreply, state}
       end

    2. Implement exponential backoff:

       @spec retry_with_backoff(term(), term()) :: term()
       def retry_with_backoff(fun, attempt \\\\ 1, max \\\\ 5) do
         case fun.() do
           {:error, _} when attempt < max ->
             backoff = :math.pow(2, attempt) * 100 |> round()
             Process.send_after(self(), {:retry, fun, attempt + 1}, backoff)
             {:ok, :retrying}
           result -> result
         end
       end

    3. Use proper schedulers:

       # Use Quantum or Oban for scheduled jobs
       config :my_app, MyApp.Scheduler,
         jobs: [
           {"@daily", {MyApp.Jobs, :daily_task, []}}
         ]

    4. For testing, use async patterns:

       # ❌ WRONG in tests
       test "async operation" do
         start_async_operation()
         Process.sleep(100)
         assert completed?()
       end

       # ✅ CORRECT in tests
       test "async operation" do
         ref = start_async_operation()
         assert_receive {:completed, ^ref}, 1000
       end
    """)

    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
  end
end
