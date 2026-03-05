defmodule Credo.Check.Warning.IoPutsInProduction do
  @moduledoc """
  Detects usage of IO.puts/1 in production code which is considered debugging output.

  ## Rationale

  Based on NMND (No Mercy, No Doubts) doctrine enforcement, IO.puts/1 calls
  are typically used for debugging and should not remain in production code.
  They can leak sensitive information, clutter logs, and indicate incomplete
  development practices.

  ## Historical Context

  - NMND optimized scanner: Multiple lines warn on IO.puts usage patterns
  - Production issues: Sensitive data leaked through debug prints
  - Log pollution: Unstructured output mixing with proper logs
  - Performance impact: Synchronous I/O operations in production paths

  ## Safe Alternatives

  - Use Logger.info/1, Logger.debug/1 for structured logging
  - Use telemetry events for metrics and monitoring
  - Use proper debugging tools (IEx.pry, :debugger) during development
  - Use conditional compilation for debug-only output
  - Use IO.puts/1 only in Mix tasks, scripts, and CLI applications

  ## Example

      # Bad
      def process_user(user) do
        IO.puts("Processing user: \#{user.email}")  # ❌ Debug print in production
        # ... business logic
        IO.puts("User processed successfully")  # ❌ Unstructured logging
      end

      def authenticate(token) do
        IO.puts("Token: \#{token}")  # ❌ Security leak
        # ... authentication logic
      end

      # Good - Structured logging
      def process_user(user) do
        Logger.info("Processing user", user_id: user.id)  # ✅ Structured logging
        # ... business logic
        Logger.info("User processed successfully", user_id: user.id)  # ✅ Proper logging
      end

      # Good - Telemetry events
      def process_user(user) do
        :telemetry.execute([:app, :user, :processing], %{count: 1}, %{user_id: user.id})  # ✅ Metrics
        # ... business logic
        :telemetry.execute([:app, :user, :processed], %{count: 1}, %{user_id: user.id})  # ✅ Metrics
      end

      # Good - Conditional compilation for debugging
      def process_user(user) do
        if Mix.env() == :dev do
          IO.puts("Processing user: \#{user.email}")  # ✅ Development only
        end
        # ... business logic
      end

      # Good - Mix task (CLI context)
      defmodule MyApp.Mix.Tasks.ImportUsers do
        def run(_args) do
          IO.puts("Starting user import...")  # ✅ CLI application context
          # ... task logic
        end
      end
  """

  @explanation [check: @moduledoc]
  @default_params [
    exclude_test_files: true,
    exclude_mix_tasks: true,
    exclude_scripts: true
  ]

  use Credo.Check,
    category: :warning,
    base_priority: :high,
    exit_status: 2

  alias Credo.Check.Params
  alias Credo.IssueMeta
  alias Credo.IssueMeta

  @doc false
  @impl true
  def run(source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)
    exclude_test_files = Params.get(params, :exclude_test_files, @default_params)
    exclude_mix_tasks = Params.get(params, :exclude_mix_tasks, @default_params)
    exclude_scripts = Params.get(params, :exclude_scripts, @default_params)

    if should_check?(source_file.filename, exclude_test_files, exclude_mix_tasks, exclude_scripts) do
      Credo.Code.prewalk(source_file, &traverse(&1, &2, issue_meta))
    else
      []
    end
  end

  defp should_check?(filename, exclude_test_files, exclude_mix_tasks, exclude_scripts) do
    # Skip test files if configured
    is_test_file =
      String.ends_with?(filename, "_test.exs") or
        String.contains?(filename, "/test/")

    # Skip Mix tasks that legitimately use IO.puts for CLI output
    is_mix_task =
      String.contains?(filename, "/mix/tasks/") or
        String.contains?(filename, "mix_tasks") or
        (String.contains?(filename, "/lib/mix/") and String.ends_with?(filename, ".ex"))

    # Skip scripts that are CLI applications
    is_script =
      String.contains?(filename, "/scripts/") or
        String.contains?(filename, "/script/") or
        (String.ends_with?(filename, ".exs") and not String.contains?(filename, "/test/"))

    cond do
      exclude_test_files and is_test_file -> false
      exclude_mix_tasks and is_mix_task -> false
      exclude_scripts and is_script -> false
      true -> true
    end
  end

  # Match IO.puts(message)
  defp traverse(
         {{:., meta, [{:__aliases__, _, [:IO]}, :puts]}, _, [_message]} = ast,
         issues,
         issue_meta
       ) do
    line_no = extract_line_number(meta)
    {ast, [issue_for(issue_meta, line_no, "IO.puts") | issues]}
  end

  # Match IO.puts(device, message)
  defp traverse(
         {{:., meta, [{:__aliases__, _, [:IO]}, :puts]}, _, [_device, _message]} = ast,
         issues,
         issue_meta
       ) do
    line_no = extract_line_number(meta)
    {ast, [issue_for(issue_meta, line_no, "IO.puts") | issues]}
  end

  defp traverse(ast, issues, _issue_meta) do
    {ast, issues}
  end

  defp extract_line_number(meta) do
    case meta do
      %{line: line} -> line
      meta when is_list(meta) -> Keyword.get(meta, :line)
      _ -> 1
    end
  end

  defp issue_for(issue_meta, line_no, trigger) do
    format_issue(
      issue_meta,
      message:
        "#{trigger} is debugging output that should not remain in production. Use Logger or telemetry instead.",
      trigger: trigger,
      line_no: line_no,
      severity: :high
    )
  end
end
