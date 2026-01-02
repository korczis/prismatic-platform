defmodule Mix.Tasks.Test.Adapters.All do
  @shortdoc "Run complete OSINT adapter test suite"
  @moduledoc """
  Run the complete OSINT adapter test suite including all test types.

  ## Usage

      mix test.adapters.all
      mix test.adapters.all --exclude integration
      mix test.adapters.all --parallel

  ## Test Types Included

  1. **Contract Tests** - Verify behaviour implementation
  2. **Unit Tests** - Core functionality with mocks
  3. **Performance Tests** - Response time validation
  4. **E2E Tests** - Full pipeline verification
  5. **Integration Tests** - Live API calls (optional)

  ## Adapter Categories

  | Category | Count | Description |
  |----------|-------|-------------|
  | Czech | 28 | Government registries |
  | Global | 84 | Commercial APIs |
  | EU | 1 | European Business Register |
  | UK | 1 | Companies House |
  | US | 1 | SEC EDGAR |
  | Sanctions | 3 | International sanctions |
  | Universal | 2 | Email intelligence |
  | **Total** | **120** | |

  ## Options

      --exclude TYPE        Exclude test type (integration, e2e, performance)
      --parallel            Run tests in parallel
      --timeout MS          Test timeout in milliseconds
      --verbose             Verbose output
      --coverage            Generate coverage report
      --report              Generate HTML report

  ## Examples

      # Run all tests (excluding integration)
      mix test.adapters.all --exclude integration

      # Run with coverage
      mix test.adapters.all --coverage

      # Run in parallel with extended timeout
      mix test.adapters.all --parallel --timeout 120000

  ## Reports

  After running with --report, view results at:
    _build/test/adapter_test_report.html
  """

  use Mix.Task

  @impl Mix.Task
  @spec run(list()) :: term()
  @doc """
  Executes run.

    iex> Mix.Tasks.Test.Adapters.All.run(arg_1)
    result

    iex> Mix.Tasks.Test.Adapters.All.run(arg_2)
    result

    iex> Mix.Tasks.Test.Adapters.All.run(arg_3)
    result
  """
  def run(args) do
    {opts, remaining, _} =
      OptionParser.parse(args,
        switches: [
          parallel: :boolean,
          verbose: :boolean,
          timeout: :integer,
          coverage: :boolean,
          report: :boolean,
          exclude: :keep
        ]
      )

    start_time = System.monotonic_time(:millisecond)

    Mix.shell().info("""

    ================================================================
       ____  _____ ___ _   _ _____   _    ____    _    ____ _____ _____ ____
      / _ \\/ ___|_ _| \\ | |_   _| / \\  |  _ \\  / \\  |  _ \\_   _| ____|  _ \\
     | | | \\___ \\| ||  \\| | | |  / _ \\ | | | |/ _ \\ | |_) || | |  _| | |_) |
     | |_| |___) | || |\\  | | | / ___ \\| |_| / ___ \\|  __/ | | | |___|  _ <
      \\___/|____/___|_| \\_| |_|/_/   \\_\\____/_/   \\_\\_|    |_| |_____|_| \\_\\

         _____ _____ ____ _____   ____  _   _ ___ _____ _____
        |_   _| ____/ ___|_   _| / ___|| | | |_ _|_   _| ____|
          | | |  _| \\___ \\ | |   \\___ \\| | | || |  | | |  _|
          | | | |___ ___) || |    ___) | |_| || |  | | | |___
          |_| |_____|____/ |_|   |____/ \\___/|___|_|_| |_____|
    ================================================================
    COMPREHENSIVE OSINT ADAPTER TEST SUITE
    ================================================================
    Total Adapters: 120
    Categories: Czech (28), Global (84), EU (1), UK (1), US (1),
                Sanctions (3), Universal (2)
    ================================================================

    """)

    # Build test arguments
    test_args = build_test_args(opts, remaining)

    # Run tests
    Mix.Task.run("test", test_args)

    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    # Generate report if requested
    if opts[:report] do
      generate_report(duration)
    end

    Mix.shell().info("""

    ================================================================
    TEST SUITE COMPLETE
    Duration: #{format_duration(duration)}
    ================================================================
    """)
  end

  defp build_test_args(opts, remaining) do
    base = [
      "apps/prismatic_osint_sources/test/",
      "--trace"
    ]

    base
    |> add_excludes(opts)
    |> maybe_add_parallel(opts)
    |> maybe_add_timeout(opts)
    |> maybe_add_coverage(opts)
    |> Kernel.++(remaining)
  end

  defp add_excludes(args, opts) do
    excludes = Keyword.get_values(opts, :exclude)

    # Always exclude integration by default unless explicitly included
    default_excludes =
      if "integration" in excludes or opts[:include_integration] do
        excludes
      else
        ["integration" | excludes]
      end

    Enum.reduce(default_excludes, args, fn exclude, acc ->
      acc ++ ["--exclude", exclude]
    end)
  end

  defp maybe_add_parallel(args, opts) do
    if opts[:parallel] do
      args ++ ["--max-cases", "8"]
    else
      args
    end
  end

  defp maybe_add_timeout(args, opts) do
    case opts[:timeout] do
      nil -> args ++ ["--timeout", "60000"]
      timeout -> args ++ ["--timeout", to_string(timeout)]
    end
  end

  defp maybe_add_coverage(args, opts) do
    if opts[:coverage] do
      args ++ ["--cover"]
    else
      args
    end
  end

  defp generate_report(duration) do
    report_path = "_build/test/adapter_test_report.html"

    html = """
    <!DOCTYPE html>
    <html>
    <head>
      <title>OSINT Adapter Test Report</title>
      <style>
        body { font-family: -apple-system, BlinkMacSystemFont, sans-serif; margin: 40px; }
        h1 { color: #2563eb; }
        .summary { background: #f3f4f6; padding: 20px; border-radius: 8px; }
        .metric { display: inline-block; margin-right: 30px; }
        .metric-value { font-size: 24px; font-weight: bold; color: #1f2937; }
        .metric-label { color: #6b7280; }
      </style>
    </head>
    <body>
      <h1>OSINT Adapter Test Report</h1>
      <div class="summary">
        <div class="metric">
          <div class="metric-value">120</div>
          <div class="metric-label">Total Adapters</div>
        </div>
        <div class="metric">
          <div class="metric-value">#{format_duration(duration)}</div>
          <div class="metric-label">Duration</div>
        </div>
        <div class="metric">
          <div class="metric-value">#{DateTime.utc_now() |> DateTime.to_iso8601()}</div>
          <div class="metric-label">Generated At</div>
        </div>
      </div>
    </body>
    </html>
    """

    File.mkdir_p!(Path.dirname(report_path))
    File.write!(report_path, html)

    Mix.shell().info("\nReport generated: #{report_path}")
  end

  defp format_duration(ms) when ms < 1000, do: "#{ms}ms"
  defp format_duration(ms) when ms < 60_000, do: "#{Float.round(ms / 1000, 1)}s"
  defp format_duration(ms), do: "#{Float.round(ms / 60_000, 1)}m"
end
