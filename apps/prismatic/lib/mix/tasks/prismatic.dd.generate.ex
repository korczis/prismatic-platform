defmodule Mix.Tasks.Prismatic.Dd.Generate do
  @moduledoc """
  Generate M&A Due Diligence report for a Czech company.

  ## Usage

      # By company name (entity resolution)
      mix prismatic.dd.generate --subject "ORLEN Česká republika a.s."

      # By IČO (direct lookup)
      mix prismatic.dd.generate --ico 12345678

      # Custom output directory
      mix prismatic.dd.generate --subject "ORLEN Česká republika a.s." --out ./my_reports

  ## Output

  Creates directory: reports/YYYY-MM-DD-company-name/
    - report.md          # Markdown report
    - report.json        # Structured data
    - report.pdf         # PDF (if pandoc installed)
    - sources/*.json     # Raw source data
    - run.log            # Execution log

  ## Examples

      mix prismatic.dd.generate --subject "Google LLC"
      mix prismatic.dd.generate --ico 27082440
  """

  use Mix.Task

  alias Prismatic.MA.{EntityResolver, DataCollector}
  alias Prismatic.MA.Reports.{ReportGenerator, PDFGenerator}

  require Logger

  @shortdoc "Generate M&A due diligence report"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    # Start applications
    Mix.Task.run("app.start")

    # Parse arguments
    {opts, _, _} =
      OptionParser.parse(args,
        strict: [
          subject: :string,
          ico: :string,
          out: :string,
          pdf: :boolean,
          verbose: :boolean
        ]
      )

    if Keyword.get(opts, :verbose, false) do
      Logger.configure(level: :debug)
    end

    # Validate input
    subject_input =
      cond do
        Keyword.get(opts, :subject) -> %{name: Keyword.get(opts, :subject)}
        Keyword.get(opts, :ico) -> %{ico: Keyword.get(opts, :ico)}
        true -> error_exit("Must provide --subject or --ico")
      end

    output_dir = Keyword.get(opts, :out, "reports")
    generate_pdf = Keyword.get(opts, :pdf, false)

    Mix.shell().info("🔍 Prismatic Due Diligence Generator")
    Mix.shell().info("=" |> String.duplicate(50))
    Mix.shell().info("")

    # Step 1: Entity Resolution
    Mix.shell().info("📋 Step 1: Entity Resolution")

    subject_ref =
      case EntityResolver.resolve(subject_input) do
        {:ok, ref} ->
          Mix.shell().info("✅ Resolved: #{ref.name} (#{ref.ico})")
          Mix.shell().info("   Confidence: #{Float.round(ref.confidence * 100, 1)}%")
          ref

        {:error, :not_found} ->
          error_exit("❌ Company not found in Czech registries")

        {:error, :ambiguous} ->
          error_exit("❌ Multiple matches found. Please use --ico for precise lookup")

        {:error, reason} ->
          error_exit("❌ Resolution failed: #{inspect(reason)}")
      end

    Mix.shell().info("")

    # Step 2: Data Collection
    Mix.shell().info("📊 Step 2: Collecting data from Czech registries...")
    Mix.shell().info("   Sources: Commercial Register, ISIR, Court Cases, Executors")

    # DataCollector.collect/1 always returns {:ok, data} - normalize_results ensures this
    {:ok, report_data} = DataCollector.collect(subject_ref)
    Mix.shell().info("✅ Data collection complete")
    print_collection_summary(report_data)

    Mix.shell().info("")

    # Step 3: Report Generation
    Mix.shell().info("📝 Step 3: Generating report...")

    {:ok, %{markdown_path: md_path, report_dir: report_dir}} =
      ReportGenerator.save(report_data, output_dir)

    Mix.shell().info("✅ Markdown report: #{md_path}")
    Mix.shell().info("✅ JSON data: #{Path.join(report_dir, "report.json")}")
    Mix.shell().info("✅ Sources: #{Path.join(report_dir, "sources/")}")

    # Step 4: PDF Generation (optional)
    if generate_pdf do
      Mix.shell().info("")
      Mix.shell().info("📄 Step 4: Generating PDF...")

      case PDFGenerator.check_pandoc() do
        :ok ->
          pdf_path = Path.join(report_dir, "report.pdf")

          case PDFGenerator.convert(md_path, pdf_path) do
            {:ok, _path} ->
              Mix.shell().info("✅ PDF report: #{pdf_path}")

            {:error, _} ->
              Mix.shell().error("⚠️  PDF generation failed (Markdown is still available)")
          end

        {:error, :pandoc_not_installed} ->
          Mix.shell().error("⚠️  Pandoc not installed - skipping PDF generation")
          Mix.shell().info("   Install: brew install pandoc")
      end
    end

    Mix.shell().info("")
    print_risk_summary(report_data)

    Mix.shell().info("")
    Mix.shell().info("=" |> String.duplicate(50))
    Mix.shell().info("✅ Report generation complete!")
    Mix.shell().info("📁 Output: #{report_dir}")
    Mix.shell().info("")
  end

  defp print_collection_summary(data) do
    Mix.shell().info("")
    Mix.shell().info("   📂 Data Sources:")

    Mix.shell().info(
      "      Commercial Register: #{source_emoji(data.sources.commercial_register)}"
    )

    Mix.shell().info(
      "      ISIR (Insolvencies): #{source_emoji(data.sources.isir)} (#{length(data.legal.insolvencies)} records)"
    )

    Mix.shell().info(
      "      Court Cases: #{source_emoji(data.sources.court_cases)} (#{length(data.legal.cases)} cases)"
    )

    Mix.shell().info(
      "      Enforcement: #{source_emoji(data.sources.executors)} (#{length(data.legal.enforcement)} proceedings)"
    )
  end

  defp print_risk_summary(data) do
    risk_emoji =
      case data.risk.risk_level do
        :low -> "🟢"
        :medium -> "🟡"
        :high -> "🔴"
      end

    Mix.shell().info("🎯 Risk Assessment:")

    Mix.shell().info(
      "   #{risk_emoji} Composite Score: #{data.risk.composite}/100 (#{String.upcase(to_string(data.risk.risk_level))})"
    )

    Mix.shell().info("   Legal Risk: #{data.risk.legal}/100")
    Mix.shell().info("   Corporate Risk: #{data.risk.corporate}/100")

    if length(data.red_flags) > 0 do
      Mix.shell().info("")
      Mix.shell().info("   🚩 Red Flags:")

      Enum.each(data.red_flags, fn flag ->
        Mix.shell().info("      - #{flag}")
      end)
    end
  end

  defp source_emoji({:ok, _}), do: "✅"
  defp source_emoji({:error, _}), do: "❌"
  defp source_emoji(_), do: "⚠️"

  defp error_exit(message) do
    Mix.shell().error(message)
    Mix.shell().error("")
    Mix.shell().error("Usage: mix prismatic.dd.generate --subject \"Company Name\"")
    Mix.shell().error("   or: mix prismatic.dd.generate --ico 12345678")
    System.halt(1)
  end
end
