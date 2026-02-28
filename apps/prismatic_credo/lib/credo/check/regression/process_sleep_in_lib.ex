defmodule Credo.Check.Regression.ProcessSleepInLib do
  @moduledoc """
  Prevents Process.sleep/1 and :timer.sleep/1 in production code (lib/ directories).

  ## Rationale

  Based on 700+ violations eliminated in 23 ARCHER SUPREME campaigns, Process.sleep
  blocks processes and kills throughput in concurrent systems.

  ## Historical Context

  - Wave 7: 33 integration test sleep violations
  - Wave 6: 123 Process.sleep eliminations
  - Wave 5: 111 Process.sleep eliminations
  - Wave 4: 91 eliminations
  - Total: 700+ eliminations across codebase

  ## Safe Alternatives

  - `Process.send_after/3` for delayed messages
  - Exponential backoff with GenServer timers
  - Async testing patterns (assert_receive)

  ## Example

      # Bad
      defmodule MyLib do
        def retry do
          Process.sleep(1000)  # ❌ Blocks process
          retry_operation()
        end
      end

      # Good
      defmodule MyLib do
        def retry do
          Process.send_after(self(), :retry, 1000)  # ✅ Non-blocking
        end

        def handle_info(:retry, state) do
          retry_operation()
          {:noreply, state}
        end
      end
  """

  @explanation [check: @moduledoc]
  @default_params [allow_in_tests: true]

  use Credo.Check, category: :warning, base_priority: :high

  alias Credo.Check.Params

  @doc false
  @impl true
  def run(source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)
    allow_in_tests = Params.get(params, :allow_in_tests, @default_params)

    if should_check?(source_file.filename, allow_in_tests) do
      Credo.Code.prewalk(source_file, &traverse(&1, &2, issue_meta))
    else
      []
    end
  end

  defp should_check?(filename, allow_in_tests) do
    # Skip mock providers and test fixture files - sleep is intentional for latency simulation
    whitelisted =
      String.contains?(filename, "mock") or
        String.contains?(filename, "Mock") or
        String.contains?(filename, "fixture") or
        String.contains?(filename, "Fixture") or
        String.contains?(filename, "stub") or
        String.contains?(filename, "Stub")

    if whitelisted do
      false
    else
      is_lib_file = String.contains?(filename, "/lib/") or String.starts_with?(filename, "lib/")
      is_test_file = String.ends_with?(filename, "_test.exs")

      # Check lib files, and also check test files if allow_in_tests is false
      is_lib_file or (is_test_file and not allow_in_tests)
    end
  end

  defp traverse({:., _, [{:__aliases__, meta, [:Process]}, :sleep]} = ast, issues, issue_meta) do
    {ast, [issue_for(issue_meta, Keyword.get(meta, :line), "Process.sleep") | issues]}
  end

  defp traverse({{:., _, [:timer, :sleep]}, meta, _} = ast, issues, issue_meta) do
    {ast, [issue_for(issue_meta, Keyword.get(meta, :line), ":timer.sleep") | issues]}
  end

  defp traverse(ast, issues, _issue_meta) do
    {ast, issues}
  end

  defp issue_for(issue_meta, line_no, trigger) do
    format_issue(
      issue_meta,
      message:
        "#{trigger} blocks processes in production code. Use Process.send_after/3 instead.",
      trigger: trigger,
      line_no: line_no
    )
  end
end
