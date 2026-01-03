defmodule Mix.Tasks.Benchmark.Osint do
  @shortdoc "Run OSINT adapter benchmarks with 3NL refined approach"

  @moduledoc """
  Run comprehensive OSINT adapter benchmarks.

  ## Usage

      # Run all benchmarks
      mix benchmark.osint

      # Run specific category
      mix benchmark.osint --category threat_intelligence

      # Quick validation run
      mix benchmark.osint --quick

      # Comprehensive benchmarking
      mix benchmark.osint --comprehensive

      # List available categories
      mix benchmark.osint --list

      # Custom timing
      mix benchmark.osint --warmup 3 --time 15

  ## Categories

  - threat_intelligence: VirusTotal, Shodan, Censys, etc. (56 benchmarks)
  - domain_intelligence: Crtsh, DnsDumpster, SecurityTrails, etc. (56 benchmarks)
  - email_intelligence: HIBP, EmailRep, Hunter, etc. (42 benchmarks)
  - ip_intelligence: BGPView, GreyNoise, IPInfo, etc. (48 benchmarks)
  - crypto_intelligence: Etherscan, Chainalysis, CoinGecko, etc. (48 benchmarks)
  - breach_intelligence: HIBP, Dehashed, IntelligenceX, etc. (48 benchmarks)
  - social_intelligence: Twitter, LinkedIn, Reddit, etc. (49 benchmarks)
  - czech_intelligence: ARES, Justice, ISIR, CUZK, etc. (72 benchmarks)

  ## Comprehensive Adapter Coverage (--adapters flag)

  - czech: 28 adapters × 7 suites = 196 benchmarks
  - global: 84 adapters × 7 suites = 588 benchmarks
  - eu: 1 adapter × 7 suites = 7 benchmarks
  - sanctions: 3 adapters × 7 suites = 21 benchmarks
  - uk: 1 adapter × 7 suites = 7 benchmarks
  - us: 1 adapter × 7 suites = 7 benchmarks
  - universal: 2 adapters × 7 suites = 14 benchmarks
  - TOTAL: 120 adapters × 7 suites = 840 benchmarks

  ## Output

  Results are saved to:
  - Console output (real-time)
  - HTML report: benchmarks/osint/<category>_benchmark.html (auto-opens)
  - JSON data: benchmarks/osint/<category>_benchmark.json
  - Markdown report: benchmarks/osint/3nl_benchmark_report.md (with --report)
  - JSON export: benchmarks/osint/3nl_benchmark_report.json (with --report)

  ## 3NL Refined Approach

  L1 (Logic): Systematic benchmark execution with reproducible results
  L2 (Neural): Pattern recognition for performance anomalies
  L3 (Linguistic): Human-readable reports with actionable insights

  """

  use Mix.Task

  alias PrismaticOsintSources.Benchmark.Runner
  alias PrismaticOsintSources.Benchmark.ReportGenerator

  @impl Mix.Task
  @spec run(list()) :: term()
  @doc """
  Executes run.

    iex> Mix.Tasks.Benchmark.Osint.run(arg_1)
    result

    iex> Mix.Tasks.Benchmark.Osint.run(arg_2)
    result

    iex> Mix.Tasks.Benchmark.Osint.run(arg_3)
    result
  """
  def run(args) do
    # Ensure benchmarks directory exists
    File.mkdir_p!("benchmarks/osint")

    # Start required applications
    Mix.Task.run("app.start")

    {opts, _, _} =
      OptionParser.parse(args,
        switches: [
          category: :string,
          quick: :boolean,
          comprehensive: :boolean,
          list: :boolean,
          warmup: :integer,
          time: :integer,
          help: :boolean,
          report: :boolean,
          adapters: :boolean,
          adapter_category: :string
        ],
        aliases: [
          c: :category,
          q: :quick,
          C: :comprehensive,
          l: :list,
          w: :warmup,
          t: :time,
          h: :help,
          r: :report,
          a: :adapters,
          A: :adapter_category
        ]
      )

    cond do
      Keyword.get(opts, :help) ->
        print_help()

      Keyword.get(opts, :list) ->
        list_categories()

      Keyword.get(opts, :adapters) ->
        run_all_adapters(build_opts(opts))

      Keyword.get(opts, :adapter_category) ->
        run_adapter_category(Keyword.get(opts, :adapter_category), build_opts(opts))

      Keyword.get(opts, :category) ->
        run_category(Keyword.get(opts, :category), build_opts(opts))

      Keyword.get(opts, :quick) ->
        run_quick(build_opts(opts))

      Keyword.get(opts, :comprehensive) ->
        run_comprehensive(build_opts(opts))

      true ->
        run_all(build_opts(opts))
    end
  end

  defp run_all(opts) do
    print_header()

    {:ok, summary} = Runner.run_all(opts)
    print_summary(summary)
    maybe_generate_report(summary, opts)

    Mix.shell().info(
      "\n#{IO.ANSI.green()}Benchmark suite completed successfully!#{IO.ANSI.reset()}"
    )
  end

  defp run_quick(opts) do
    Mix.shell().info("#{IO.ANSI.cyan()}Running quick validation...#{IO.ANSI.reset()}")

    {:ok, summary} = Runner.run_quick(opts)
    print_summary(summary)
  end

  defp run_comprehensive(opts) do
    Mix.shell().info(
      "#{IO.ANSI.cyan()}Running comprehensive benchmarks (this may take a while)...#{IO.ANSI.reset()}"
    )

    {:ok, summary} = Runner.run_comprehensive(opts)
    print_summary(summary)
  end

  defp run_all_adapters(opts) do
    Mix.shell().info("""

    #{IO.ANSI.cyan()}
    ╔══════════════════════════════════════════════════════════════════════════╗
    ║   COMPREHENSIVE ADAPTER BENCHMARK SUITE                                  ║
    ║   120 Adapters × 7 Suites = 840 Total Benchmarks                        ║
    ╚══════════════════════════════════════════════════════════════════════════╝
    #{IO.ANSI.reset()}
    """)

    {:ok, coverage} = Runner.run_all_adapters(opts)
    print_adapter_coverage(coverage)
  end

  defp run_adapter_category(category_string, opts) do
    category = String.to_existing_atom(category_string)

    Mix.shell().info(
      "#{IO.ANSI.cyan()}Running #{category} adapter benchmarks (7 suites each)...#{IO.ANSI.reset()}"
    )

    :ok = Runner.run_adapter_category(category, opts)

    Mix.shell().info(
      "\n#{IO.ANSI.green()}Category #{category} adapters completed!#{IO.ANSI.reset()}"
    )
  rescue
    ArgumentError ->
      Mix.shell().error("Invalid adapter category: #{category_string}")
      Mix.shell().info("Available: czech, global, eu, sanctions, uk, us, universal")
  end

  defp print_adapter_coverage(coverage) do
    Mix.shell().info("""

    #{IO.ANSI.green()}
    ╔══════════════════════════════════════════════════════════════════════════╗
    ║   ADAPTER BENCHMARK COVERAGE                                             ║
    ╠══════════════════════════════════════════════════════════════════════════╣
    ║   Total Adapters:     #{String.pad_leading("#{Map.get(Map.get(coverage, :totals), :adapters)}", 10)}                                   ║
    ║   Suites per Adapter: #{String.pad_leading("#{Map.get(Map.get(coverage, :totals), :suites_per_adapter)}", 10)}                                   ║
    ║   Total Benchmarks:   #{String.pad_leading("#{Map.get(Map.get(coverage, :totals), :total_benchmarks)}", 10)}                                   ║
    ╚══════════════════════════════════════════════════════════════════════════╝
    #{IO.ANSI.reset()}
    """)
  end

  defp run_category(category_string, opts) do
    category = String.to_existing_atom(category_string)

    Mix.shell().info("#{IO.ANSI.cyan()}Running #{category} benchmarks...#{IO.ANSI.reset()}")

    case Runner.run_category(category, opts) do
      {:ok, result} ->
        Mix.shell().info("\n#{IO.ANSI.green()}Category #{category} completed!#{IO.ANSI.reset()}")
        Mix.shell().info("Results: #{inspect(result, pretty: true)}")

      {:error, {:unknown_category, cat, available}} ->
        Mix.shell().error("Unknown category: #{cat}")
        Mix.shell().info("Available categories: #{Enum.join(available, ", ")}")

      {:error, reason} ->
        Mix.shell().error("Category benchmark failed: #{inspect(reason)}")
    end
  rescue
    ArgumentError ->
      Mix.shell().error("Invalid category: #{category_string}")
      list_categories()
  end

  defp list_categories do
    Mix.shell().info("""

    #{IO.ANSI.cyan()}Available OSINT Benchmark Categories:#{IO.ANSI.reset()}

    #{IO.ANSI.bright()}Category                Adapters    Suites    Total#{IO.ANSI.reset()}
    ─────────────────────────────────────────────────────
    threat_intelligence         7          8         56
    domain_intelligence         7          8         56
    email_intelligence          6          7         42
    ip_intelligence             6          8         48
    crypto_intelligence         6          8         48
    breach_intelligence         6          8         48
    social_intelligence         7          7         49
    czech_intelligence          8          9         72
    ─────────────────────────────────────────────────────
    #{IO.ANSI.bright()}TOTAL                      53         63        419#{IO.ANSI.reset()}

    Usage: mix benchmark.osint --category <category_name>
    """)
  end

  defp print_help do
    Mix.shell().info("""

    #{IO.ANSI.cyan()}3NL OSINT Benchmark Suite#{IO.ANSI.reset()}

    #{IO.ANSI.bright()}USAGE#{IO.ANSI.reset()}
        mix benchmark.osint [OPTIONS]

    #{IO.ANSI.bright()}OPTIONS#{IO.ANSI.reset()}
        -c, --category NAME    Run specific category only
        -q, --quick            Quick validation (reduced iterations)
        -C, --comprehensive    Full statistical analysis (extended iterations)
        -l, --list             List available categories
        -w, --warmup SECONDS   Warmup duration (default: 2)
        -t, --time SECONDS     Benchmark duration (default: 10)
        -h, --help             Show this help

    #{IO.ANSI.bright()}EXAMPLES#{IO.ANSI.reset()}
        mix benchmark.osint                           # Run all benchmarks
        mix benchmark.osint --quick                   # Quick validation
        mix benchmark.osint -c threat_intelligence    # Single category
        mix benchmark.osint --warmup 5 --time 30      # Custom timing

    #{IO.ANSI.bright()}OUTPUT#{IO.ANSI.reset()}
        HTML reports auto-open in browser
        JSON data saved to benchmarks/osint/

    """)
  end

  defp print_header do
    Mix.shell().info("""

    #{IO.ANSI.cyan()}
    ╔══════════════════════════════════════════════════════════════════════════╗
    ║   3NL OSINT BENCHMARK SUITE                                              ║
    ║   Systematic Performance Analysis for 53 OSINT Adapters                  ║
    ╚══════════════════════════════════════════════════════════════════════════╝
    #{IO.ANSI.reset()}
    """)
  end

  defp print_summary(summary) do
    Mix.shell().info("""

    #{IO.ANSI.green()}
    ╔══════════════════════════════════════════════════════════════════════════╗
    ║   BENCHMARK SUMMARY                                                      ║
    ╠══════════════════════════════════════════════════════════════════════════╣
    ║   Categories Run:     #{String.pad_leading("#{Map.get(summary, :successful_categories)}/#{Map.get(summary, :total_categories)}", 10)}                                   ║
    ║   Total Benchmarks:   #{String.pad_leading("#{Map.get(summary, :total_benchmarks)}", 10)}                                   ║
    ║   Duration:           #{String.pad_leading("#{Map.get(summary, :duration_ms)}ms", 10)}                                   ║
    ║   Report Directory:   #{String.pad_trailing(Map.get(summary, :report_directory), 20)}                        ║
    ╚══════════════════════════════════════════════════════════════════════════╝
    #{IO.ANSI.reset()}
    """)
  end

  defp build_opts(parsed) do
    opts = []

    opts =
      if Keyword.get(parsed, :warmup),
        do: [{:warmup, Keyword.get(parsed, :warmup)} | opts],
        else: opts

    opts =
      if Keyword.get(parsed, :time), do: [{:time, Keyword.get(parsed, :time)} | opts], else: opts

    opts =
      if Keyword.get(parsed, :report),
        do: [{:report, Keyword.get(parsed, :report)} | opts],
        else: opts

    opts
  end

  defp maybe_generate_report(summary, opts) do
    if Keyword.get(opts, :report, false) do
      Mix.shell().info("#{IO.ANSI.cyan()}Generating 3NL benchmark reports...#{IO.ANSI.reset()}")

      # Generate Markdown report
      {:ok, md_report} = ReportGenerator.generate_markdown(summary)
      md_path = "benchmarks/osint/3nl_benchmark_report.md"
      :ok = ReportGenerator.save_report(md_report, md_path, :markdown)
      Mix.shell().info("  Markdown report: #{md_path}")

      # Generate JSON report
      {:ok, json_report} = ReportGenerator.generate_json(summary)
      json_path = "benchmarks/osint/3nl_benchmark_report.json"
      :ok = ReportGenerator.save_report(json_report, json_path, :json)
      Mix.shell().info("  JSON report: #{json_path}")
    end
  end
end
