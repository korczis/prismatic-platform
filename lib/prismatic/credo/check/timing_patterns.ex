defmodule Prismatic.Credo.Check.TimingPatterns do
  @moduledoc """
  Custom Credo check to enforce timing pattern restrictions.

  Detects and reports Process.sleep and :timer.sleep usage in production code.

  ## What it checks

  This check will report Process.sleep and :timer.sleep violations that could
  block processes and degrade concurrent performance.

  ## Why it matters

  In Elixir/OTP applications:
  - Process.sleep/1 blocks the current process completely
  - Blocks the GenServer from handling other messages
  - Prevents proper supervision tree shutdown
  - Violates Actor Model principles of non-blocking message passing

  ## Allowed locations

  - test/ directories (for test timing)
  - config/ files (configuration delays)
  - priv/repo/migrations/ (database migrations)

  ## Recommended replacements

  - Use Process.send_after/3 for delayed execution
  - Use :timer.apply_after/4 for delayed function calls
  - Use GenServer.handle_info/2 with timeout
  - Use Task.async/1 + Task.await/2 for parallel operations

  ## Configuration

      {Prismatic.Credo.Check.TimingPatterns, [
        priority: :high,
        exclude_paths: ["test/", "priv/repo/migrations/"],
        whitelist_modules: [],
        max_violations: 0
      ]}
  """

  use Credo.Check,
    category: :warning,
    base_priority: :high,
    explanations: [
      check: """
      Process.sleep and :timer.sleep calls should not be used in production code
      as they block processes and violate Elixir concurrency patterns.

      Problematic patterns:

      - Process.sleep(1000)
      - :timer.sleep(5000)
      - Process.sleep(timeout)

      Preferred alternatives:

      - Process.send_after(self(), :delayed_action, 1000)
      - :timer.apply_after(1000, module, :function, [])
      - GenServer with handle_info timeout handling
      - Task.async for parallel operations
      """
    ]

  alias Credo.Check.Params

  @default_params [
    priority: :high,
    exclude_paths: [
      "test/",
      "config/",
      "priv/repo/migrations/",
      # Exclude deps/ directories (third-party code)
      "/deps/",
      "deps/",
      # Exclude build artifacts
      "_build/"
    ],
    whitelist_modules: [],
    max_violations: 0
  ]

  @sleep_patterns [
    "Process.sleep",
    ":timer.sleep"
  ]

  @impl Credo.Check
  def run(%SourceFile{filename: filename} = source_file, params \\ []) do
    params = Params.merge(@default_params, params)

    if should_check_file?(filename, params) do
      source_file
      |> Credo.Code.prewalk(&traverse(&1, &2, params, source_file))
    else
      []
    end
  end

  defp should_check_file?(filename, params) do
    exclude_paths = Params.get(params, :exclude_paths, [])

    not Enum.any?(exclude_paths, fn exclude_path ->
      String.contains?(filename, exclude_path)
    end)
  end

  defp traverse(
         {{:., _, [{:__aliases__, _, [:Process]}, :sleep]}, meta, _args} = ast,
         issues,
         params,
         source_file
       ) do
    {ast, add_issue(issues, meta, "Process.sleep", params, source_file)}
  end

  defp traverse(
         {{:., _, [:timer, :sleep]}, meta, _args} = ast,
         issues,
         params,
         source_file
       ) do
    {ast, add_issue(issues, meta, ":timer.sleep", params, source_file)}
  end

  # Handle module attribute references (like @timeout)
  defp traverse(
         {{:., _, [{:__aliases__, _, [:Process]}, :sleep]}, meta, [{:@, _, _}]} = ast,
         issues,
         params,
         source_file
       ) do
    {ast, add_issue(issues, meta, "Process.sleep", params, source_file)}
  end

  defp traverse(ast, issues, _params, _source_file) do
    {ast, issues}
  end

  defp add_issue(issues, meta, pattern, params, source_file) do
    line_no = meta[:line] || 0

    issue = %Issue{
      check: __MODULE__,
      category: :warning,
      filename: source_file.filename,
      line_no: line_no,
      priority: Params.get(params, :priority, :high),
      message: message_for(pattern),
      trigger: pattern,
      scope: nil
    }

    [issue | issues]
  end

  defp message_for("Process.sleep") do
    "Process.sleep/1 blocks the current process. Use Process.send_after/3 or GenServer timeout instead."
  end

  defp message_for(":timer.sleep") do
    ":timer.sleep/1 blocks the current process. Use :timer.apply_after/4 or GenServer timeout instead."
  end

  @doc false
  def format_issue(%Issue{trigger: trigger, line_no: line_no}, %SourceFile{} = _source_file) do
    "#{trigger} on line #{line_no}"
  end
end
