defmodule Credo.Check.Warning.OptimizedEnumRandomInProduction do
  @moduledoc """
  Optimized version of EnumRandomInProduction check with ETS caching.

  Performance improvements:
  - ETS-based AST pattern caching
  - Pre-compiled pattern matching
  - Early termination for large files
  - Adaptive concurrency

  Target Performance:
  - Single file: <500ms
  - Batch processing: <2s for 10 files
  - Full scan: <10s (vs original ~25s)
  """

  use Credo.Check,
    category: :warning,
    base_priority: :high,
    exit_status: 2

  use Credo.Check.Performance.OptimizedAstCache

  alias Credo.Check.Params

  @explanation [
    check: """
    Optimized detection of Enum.random/1 which introduces non-determinism.
    See original EnumRandomInProduction for full documentation.
    """
  ]

  @default_params [
    exclude_test_files: true,
    exclude_seed_files: true,
    max_violations_per_file: 50
  ]

  @doc false
  @impl true
  def run(source_file, params \\ []) do
    start_time = System.monotonic_time(:millisecond)

    result = cached_check(source_file, params, &check_enum_random_optimized/3)

    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    emit_telemetry(:check_completed, %{duration_ms: duration}, %{
      file: source_file.filename,
      violations: length(result)
    })

    result
  end

  @doc false
  def run_batch(source_files, params \\ []) do
    start_time = System.monotonic_time(:millisecond)

    result = batch_cached_check(source_files, params, &check_enum_random_optimized/3)

    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    emit_telemetry(:batch_completed, %{duration_ms: duration}, %{
      file_count: length(source_files),
      violations: length(result)
    })

    result
  end

  defp check_enum_random_optimized(source_file, params, issue_meta) do
    exclude_test_files = Params.get(params, :exclude_test_files, @default_params)
    exclude_seed_files = Params.get(params, :exclude_seed_files, @default_params)
    max_violations = Params.get(params, :max_violations_per_file, @default_params)

    if should_check?(source_file.filename, exclude_test_files, exclude_seed_files) do
      # Use optimized fast traversal
      violations = fast_traverse(source_file, [:enum_random], max_violations)

      # Convert to Credo issues
      Enum.map(violations, fn violation ->
        format_issue(
          issue_meta,
          message:
            "Enum.random introduces non-determinism. Use hash-based selection or seeded generators.",
          trigger: "Enum.random",
          line_no: violation.line,
          severity: :high
        )
      end)
    else
      []
    end
  end

  defp should_check?(filename, exclude_test_files, exclude_seed_files) do
    # Optimized file filtering with cached patterns
    cond do
      exclude_test_files and is_test_file?(filename) -> false
      exclude_seed_files and is_seed_file?(filename) -> false
      true -> true
    end
  end

  # Pre-compiled regex patterns for better performance
  @test_file_patterns [
    ~r/_test\.exs$/,
    ~r|/test/|
  ]

  @seed_file_patterns [
    ~r/seed/,
    ~r/factory/,
    ~r/fixture/
  ]

  defp is_test_file?(filename) do
    Enum.any?(@test_file_patterns, &Regex.match?(&1, filename))
  end

  defp is_seed_file?(filename) do
    Enum.any?(@seed_file_patterns, &Regex.match?(&1, filename))
  end
end
