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

      mix prismatic.dd.generate --subject "REDACTED a.s."
      mix prismatic.dd.generate --ico 25725882

  ## Failure messages

  Entity resolution reads the public register (or.justice.cz). The task tells
  two outcomes apart and exits non-zero for both:

    * the register answered and lists no such subject ("not registered"),
    * the register could not be read (network, HTTP error, unexpected page) —
      this says nothing about whether the company exists.

  Sources that fail during collection are listed as NOT CHECKED in the
  console summary and in the report; they are never shown as clean.
  """

  use Mix.Task

  alias Prismatic.MA.Reports.{PDFGenerator, ReportGenerator}
  alias Prismatic.MA.{DataCollector, EntityResolver}

  require Logger

  @shortdoc "Generate M&A due diligence report"

  @switches [subject: :string, ico: :string, out: :string, pdf: :boolean, verbose: :boolean]

  @impl Mix.Task
  @spec run([String.t()]) :: :ok
  def run(args) do
    {subject_input, opts} =
      case parse_args(args) do
        {:ok, subject_input, opts} -> {subject_input, opts}
        {:error, message} -> Mix.raise(message <> "\n\n" <> usage())
      end

    # Start applications
    Mix.Task.run("app.start")

    if opts.verbose do
      Logger.configure(level: :debug)
    end

    output_dir = opts.out
    generate_pdf = opts.pdf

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

          if Map.get(ref, :struck_off, false) do
            Mix.shell().info("   ⚠️  The register marks this subject as struck off (Vymazáno)")
          end

          if Map.get(ref, :candidates_truncated, false) do
            Mix.shell().info(
              "   ⚠️  The register cut its candidate list off; another subject of the same " <>
                "name may exist. Confirm with --ico."
            )
          end

          ref

        {:error, reason} ->
          Mix.raise(resolution_failure(reason, subject_input))
      end

    Mix.shell().info("")

    # Step 2: Data Collection
    Mix.shell().info("📊 Step 2: Collecting data from Czech registries...")
    Mix.shell().info("   Sources: Commercial Register, ISIR, Court Cases, Executors")

    # DataCollector.collect/1 always returns {:ok, data}; a source that failed
    # is carried inside it as `status: :unavailable`.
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
    :ok
  end

  @doc """
  Parses the command line into `{:ok, subject_input, options}` or
  `{:error, message}`.

  An unknown switch, a stray positional argument, or both `--subject` and
  `--ico` is an error: silently dropping `--output` (the switch is `--out`)
  wrote reports to `reports/`, and `--subject` silently won over `--ico`.
  """
  @spec parse_args([String.t()]) :: {:ok, map(), map()} | {:error, String.t()}
  def parse_args(args) do
    {parsed, positional, invalid} = OptionParser.parse(args, strict: @switches)
    subject = Keyword.get(parsed, :subject)
    ico = Keyword.get(parsed, :ico)

    cond do
      invalid != [] ->
        {:error, "Unknown or malformed option: #{Enum.map_join(invalid, ", ", &elem(&1, 0))}"}

      positional != [] ->
        {:error, "Unexpected argument: #{Enum.join(positional, " ")} (quote a name with spaces)"}

      subject && ico ->
        {:error, "Give either --subject or --ico, not both"}

      subject ->
        {:ok, %{name: subject}, options(parsed)}

      ico ->
        {:ok, %{ico: ico}, options(parsed)}

      true ->
        {:error, "Must provide --subject or --ico"}
    end
  end

  defp options(parsed) do
    %{
      out: Keyword.get(parsed, :out, "reports"),
      pdf: Keyword.get(parsed, :pdf, false),
      verbose: Keyword.get(parsed, :verbose, false)
    }
  end

  @doc """
  The message printed when entity resolution fails.

  "Not registered" and "could not read the register" are different findings
  and get different wording.
  """
  @spec resolution_failure(term(), map()) :: String.t()
  def resolution_failure(:not_found, input) do
    "❌ Not registered: the public register (or.justice.cz) answered and lists no subject for " <>
      describe_input(input) <> "."
  end

  def resolution_failure({:registry_unavailable, reason}, input) do
    "❌ Could not read the public register (or.justice.cz) for " <>
      describe_input(input) <>
      ": " <>
      inspect(reason) <>
      "\n   This is NOT a \"not registered\" result — the company may well exist. " <>
      "Retry, or check the register by hand."
  end

  def resolution_failure({:ambiguous, %{candidates: candidates} = info}, _input) do
    listed =
      Enum.map_join(candidates, "\n", fn candidate ->
        state = if candidate.struck_off, do: ", struck off", else: ""
        "     - #{candidate.company_name} (IČO #{candidate.ico || "none"}#{state})"
      end)

    more = Map.get(info, :total, length(candidates)) - length(candidates)

    "❌ No single match: the register returned #{Map.get(info, :total, length(candidates))} candidate(s) and none can be chosen." <>
      if(listed == "", do: "", else: "\n" <> listed) <>
      if(more > 0, do: "\n     … and #{more} more", else: "") <>
      if(Map.get(info, :truncated, false),
        do: "\n   The register cut its list off, so this is not all of them.",
        else: ""
      ) <>
      "\n   Use --ico for a precise lookup."
  end

  def resolution_failure(:invalid_ico, input) do
    "❌ " <> describe_input(input) <> " is not a valid IČO (one to eight digits expected)."
  end

  def resolution_failure(:invalid_name, _input) do
    "❌ The subject name is empty."
  end

  def resolution_failure(reason, input) do
    "❌ Resolution of " <> describe_input(input) <> " failed: " <> inspect(reason)
  end

  defp describe_input(%{ico: ico}), do: "IČO #{ico}"
  defp describe_input(%{name: name}), do: "\"#{name}\""

  defp print_collection_summary(data) do
    Mix.shell().info("")
    Mix.shell().info("   📂 Data Sources:")

    for source <- [:commercial_register, :isir, :court_cases, :executors] do
      Mix.shell().info(
        "      #{DataCollector.source_label(source)}: " <>
          ReportGenerator.source_status(Map.get(data.sources, source))
      )
    end
  end

  defp print_risk_summary(data) do
    risk_emoji =
      case data.risk.risk_level do
        :low -> "🟢"
        :medium -> "🟡"
        :high -> "🔴"
        :incomplete -> "⚪"
      end

    Mix.shell().info("🎯 Risk Assessment:")

    Mix.shell().info(
      "   #{risk_emoji} Overall: #{String.upcase(to_string(data.risk.risk_level))}"
    )

    Mix.shell().info("   Legal risk score: #{ReportGenerator.legal_score_text(data.risk)}")
    Mix.shell().info("   Corporate: not scored (the register is read for facts only)")

    for {label, sources} <- [
          {"not checked", data.risk.unavailable_sources},
          {"partly read", data.risk.partial_sources}
        ],
        sources != [] do
      Mix.shell().info(
        "   ⚠️  Incomplete — #{label}: #{Enum.map_join(sources, ", ", &DataCollector.source_label/1)}"
      )
    end

    if data.red_flags != [] do
      Mix.shell().info("")
      Mix.shell().info("   🚩 Red Flags:")

      Enum.each(data.red_flags, fn flag ->
        Mix.shell().info("      - #{flag}")
      end)
    end
  end

  defp usage do
    """
    Usage: mix prismatic.dd.generate --subject "Company Name"
       or: mix prismatic.dd.generate --ico 12345678
    """
  end
end
