defmodule Credo.Check.Warning.OptimizedIoPutsInProduction do
  @moduledoc """
  Optimized version of IoPutsInProduction check with performance enhancements.
  """

  use Credo.Check,
    category: :warning,
    base_priority: :high,
    exit_status: 2

  use Credo.Check.Performance.OptimizedAstCache

  alias Credo.Check.Params

  @explanation [
    check: """
    Optimized detection of IO.puts/1 in production code.
    See original IoPutsInProduction for full documentation.
    """
  ]

  @default_params [
    exclude_test_files: true,
    exclude_mix_tasks: true,
    exclude_scripts: true,
    max_violations_per_file: 30
  ]

  @doc false
  @impl true
  def run(source_file, params \\ []) do
    cached_check(source_file, params, &check_io_puts_optimized/3)
  end

  defp check_io_puts_optimized(source_file, params, issue_meta) do
    if should_check?(source_file, params) do
      violations = fast_traverse(source_file, [:io_puts])

      Enum.map(violations, fn violation ->
        format_issue(
          issue_meta,
          message:
            "IO.puts is debugging output that should not remain in production. Use Logger or telemetry instead.",
          trigger: "IO.puts",
          line_no: violation.line,
          severity: :high
        )
      end)
    else
      []
    end
  end

  defp should_check?(source_file, params) do
    exclude_test_files = Params.get(params, :exclude_test_files, @default_params)
    exclude_mix_tasks = Params.get(params, :exclude_mix_tasks, @default_params)
    exclude_scripts = Params.get(params, :exclude_scripts, @default_params)

    filename = source_file.filename

    not ((exclude_test_files and is_test_file?(filename)) or
           (exclude_mix_tasks and is_mix_task?(filename)) or
           (exclude_scripts and is_script?(filename)))
  end

  @test_file_pattern ~r/_test\.exs$|\/test\//
  @mix_task_pattern ~r/\/mix\/tasks\/|mix_tasks|\/lib\/mix\/.*\.ex$/
  @script_pattern ~r/\/scripts?\/|\.exs$(?!.*\/test\/)/

  defp is_test_file?(filename), do: Regex.match?(@test_file_pattern, filename)
  defp is_mix_task?(filename), do: Regex.match?(@mix_task_pattern, filename)
  defp is_script?(filename), do: Regex.match?(@script_pattern, filename)
end
