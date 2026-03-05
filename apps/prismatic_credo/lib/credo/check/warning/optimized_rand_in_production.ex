defmodule Credo.Check.Warning.OptimizedRandInProduction do
  @moduledoc """
  Optimized version of RandInProduction check with ETS caching and pattern pre-compilation.
  """

  use Credo.Check,
    category: :warning,
    base_priority: :high,
    exit_status: 2

  use Credo.Check.Performance.OptimizedAstCache

  alias Credo.Check.Params

  @explanation [
    check: """
    Optimized detection of :rand module functions which introduce non-determinism.
    See original RandInProduction for full documentation.
    """
  ]

  @default_params [
    exclude_test_files: true,
    exclude_seed_files: true,
    exclude_config_files: true,
    max_violations_per_file: 50
  ]

  @doc false
  @impl true
  def run(source_file, params \\ []) do
    cached_check(source_file, params, &check_rand_optimized/3)
  end

  defp check_rand_optimized(source_file, params, issue_meta) do
    if should_check?(source_file, params) do
      violations = fast_traverse(source_file, [:rand_functions])

      Enum.map(violations, fn violation ->
        format_issue(
          issue_meta,
          message:
            ":rand.#{violation.type} introduces non-determinism. Use :crypto for security or seeded generators for testing.",
          trigger: ":rand.#{violation.type}",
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
    exclude_seed_files = Params.get(params, :exclude_seed_files, @default_params)
    exclude_config_files = Params.get(params, :exclude_config_files, @default_params)

    filename = source_file.filename

    not ((exclude_test_files and is_test_file?(filename)) or
           (exclude_seed_files and is_seed_file?(filename)) or
           (exclude_config_files and is_config_file?(filename)))
  end

  @test_file_pattern ~r/_test\.exs$|\/test\//
  @seed_file_pattern ~r/seed|factory|fixture/
  @config_file_pattern ~r/\/config\/|config.*\.exs$/

  defp is_test_file?(filename), do: Regex.match?(@test_file_pattern, filename)
  defp is_seed_file?(filename), do: Regex.match?(@seed_file_pattern, filename)
  defp is_config_file?(filename), do: Regex.match?(@config_file_pattern, filename)
end
