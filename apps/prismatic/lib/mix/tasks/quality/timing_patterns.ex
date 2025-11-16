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

  @whitelist_patterns [
    ~r{^test/.*_test\.exs$}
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

        %{
          file: file,
          line: line_num,
          content: String.trim(line),
          pattern: pattern
        }
      end)
    end)
  end

  defp filter_whitelisted(violations) do
    Enum.reject(violations, fn violation ->
      Enum.any?(@whitelist_patterns, fn pattern ->
        Regex.match?(pattern, violation.file)
      end)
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
