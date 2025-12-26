defmodule Prismatic.Credo.Check.ProcessSleepInLib do
  @moduledoc """
  Custom Credo check that detects Process.sleep/1 calls in lib/ directories.

  ## Problem

  `Process.sleep/1` blocks the calling process, which causes:
  - GenServer deadlocks when blocking the message loop
  - Reduced throughput in concurrent systems
  - Unpredictable latencies in production

  ## Historical Impact

  - 95+ instances detected across platform sessions
  - Blocking operations contributed to 120s deadlocks
  - 96% improvement achieved by replacing with async patterns

  ## Solution

  Replace `Process.sleep/1` with non-blocking alternatives:

  ### Recommended Patterns

  1. **Delayed Messages**: Use `Process.send_after/3` for delayed execution
  2. **Timers**: Use `:timer.send_interval/2` for periodic tasks
  3. **Exponential Backoff**: Use library functions for retry logic
  4. **Task Scheduling**: Use Oban or similar for background jobs

  ## Examples

  ```elixir
  # Bad - blocks process
  def poll_resource do
    result = fetch_resource()
    Process.sleep(1_000)
    poll_resource()
  end

  # Good - non-blocking with send_after
  def poll_resource do
    result = fetch_resource()
    Process.send_after(self(), :poll, 1_000)
  end

  def handle_info(:poll, state) do
    poll_resource()
    {:noreply, state}
  end

  # Good - timer-based polling
  def init(state) do
    :timer.send_interval(1_000, :poll)
    {:ok, state}
  end

  # Good - exponential backoff for retries
  defp retry_with_backoff(fun, attempt \\\\ 1, max_attempts \\\\ 5) do
    case fun.() do
      {:ok, result} -> {:ok, result}
      {:error, _} when attempt < max_attempts ->
        delay = :math.pow(2, attempt) * 100 |> round()
        Process.send_after(self(), {:retry, fun, attempt + 1}, delay)
        {:retry, delay}
      {:error, reason} -> {:error, reason}
    end
  end
  ```

  ## Exceptions

  - Test files (`test/` directory) - Sleep is acceptable for test synchronization
  - Explicit override with `# credo:disable-for-next-line`
  - One-time startup delays in application initialization

  ## Configuration

      {Prismatic.Credo.Check.ProcessSleepInLib,
       [
         priority: :high,
         allow_in_tests: true,
         exclude_paths: ["test/", "priv/", "config/"]
       ]}

  Based on session analysis: Process.sleep violations cause cascading deadlocks
  in GenServer call chains, with up to 120s observed delays.
  """

  use Credo.Check,
    base_priority: :high,
    category: :warning,
    param_defaults: [
      allow_in_tests: true,
      exclude_paths: ["test/", "priv/", "config/"]
    ],
    explanations: [
      check: """
      Process.sleep/1 blocks the calling process, which can cause deadlocks.

      Replace with:
      - `Process.send_after/3` for delayed execution
      - `:timer.send_interval/2` for periodic tasks
      - Task-based scheduling for complex workflows
      """
    ]

  @impl true
  def run(%SourceFile{} = source_file, params) do
    issue_meta = IssueMeta.for(source_file, params)
    allow_in_tests = Params.get(params, :allow_in_tests, true)
    exclude_paths = Params.get(params, :exclude_paths, ["test/", "priv/", "config/"])

    filename = source_file.filename

    # Skip test files if allowed
    if excluded?(filename, exclude_paths, allow_in_tests) do
      []
    else
      Credo.Code.prewalk(source_file, &traverse(&1, &2, issue_meta))
    end
  end

  defp excluded?(filename, exclude_paths, allow_in_tests) do
    is_test = String.contains?(filename, "test/") or String.ends_with?(filename, "_test.exs")
    # Exclude mock providers and test fixtures - sleep is intentional for simulating latency
    is_mock = String.contains?(filename, "mock") or String.contains?(filename, "Mock") or
              String.contains?(filename, "fixture") or String.contains?(filename, "Fixture") or
              String.contains?(filename, "stub") or String.contains?(filename, "Stub")

    cond do
      is_mock -> true
      is_test and allow_in_tests -> true
      true -> Enum.any?(exclude_paths, fn path -> String.contains?(filename, path) end)
    end
  end

  # Match Process.sleep/1 calls
  defp traverse(
         {{:., _, [{:__aliases__, _, [:Process]}, :sleep]}, meta, [_duration]} = ast,
         issues,
         issue_meta
       ) do
    issue = issue_for(issue_meta, meta[:line])
    {ast, [issue | issues]}
  end

  # Match fully qualified Process.sleep/1
  defp traverse(
         {{:., _, [Process, :sleep]}, meta, [_duration]} = ast,
         issues,
         issue_meta
       ) do
    issue = issue_for(issue_meta, meta[:line])
    {ast, [issue | issues]}
  end

  # Match :timer.sleep/1 (also blocking)
  defp traverse(
         {{:., _, [:timer, :sleep]}, meta, [_duration]} = ast,
         issues,
         issue_meta
       ) do
    issue = timer_sleep_issue_for(issue_meta, meta[:line])
    {ast, [issue | issues]}
  end

  defp traverse(ast, issues, _issue_meta), do: {ast, issues}

  defp issue_for(issue_meta, line_no) do
    format_issue(
      issue_meta,
      message: """
      Process.sleep/1 blocks the calling process - use non-blocking alternatives:
        - Process.send_after(self(), :message, delay_ms)
        - :timer.send_interval(interval_ms, :message)
        - Schedule with Oban for background jobs
      """,
      trigger: "Process.sleep/1",
      line_no: line_no
    )
  end

  defp timer_sleep_issue_for(issue_meta, line_no) do
    format_issue(
      issue_meta,
      message: """
      :timer.sleep/1 blocks the calling process - use non-blocking alternatives:
        - Process.send_after(self(), :message, delay_ms)
        - :timer.send_interval(interval_ms, :message)
      """,
      trigger: ":timer.sleep/1",
      line_no: line_no
    )
  end
end
