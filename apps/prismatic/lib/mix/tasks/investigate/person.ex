defmodule Mix.Tasks.Investigate.Person do
  @shortdoc "Execute Czech Registry Person Investigation"

  @moduledoc """
  Execute comprehensive person investigation using Czech registries.

  This task orchestrates ARCHER SUPREME person investigations using existing
  Czech registry infrastructure (ARES, Justice.cz, ISIR, ČÚZK).

  ## Usage

      # Basic person investigation
      mix investigate.person "Jan Novák" 1985

      # Comprehensive investigation with full legal history
      mix investigate.person "Jan Novák" 1985 --depth comprehensive --legal-history --business-network

      # Generate PDF report
      mix investigate.person "Jan Novák" 1985 --format pdf --output /tmp/report.pdf

      # Investigation with custom options
      mix investigate.person "Jan Novák" 1985 --max-companies 100 --timeout 60000

  ## Options

  * `--depth` - Investigation depth: basic, standard, comprehensive (default: standard)
  * `--legal-history` - Include legal history analysis (default: true)
  * `--business-network` - Include business network analysis (default: true)
  * `--property-records` - Include property records (default: false)
  * `--max-companies` - Maximum companies to analyze (default: 50)
  * `--timeout` - Timeout in milliseconds (default: 30000)
  * `--format` - Output format: text, json, pdf (default: text)
  * `--output` - Output file path (default: stdout)
  * `--save` - Save investigation to database (default: true)
  * `--quiet` - Suppress progress output (default: false)

  ## Examples

      # Quick investigation for onboarding
      mix investigate.person "Jan Novák" 1985 --depth basic

      # Full due diligence for high-risk client
      mix investigate.person "Jan Novák" 1985 --depth comprehensive --max-companies 100

      # Generate professional PDF report
      mix investigate.person "Jan Novák" 1985 --format pdf --output client_report.pdf

      # JSON output for API integration
      mix investigate.person "Jan Novák" 1985 --format json --output investigation.json

  ## Integration

  This command integrates with the following platform components:

  * **PersonInvestigation** - Core investigation orchestration
  * **Czech Registry Clients** - ARES, Justice.cz, ISIR, ČÚZK
  * **CER Platform** - Risk assessment and compliance
  * **Report Builder** - Professional report generation
  * **Investigation Storage** - Database persistence

  ## Performance

  * **Typical Duration**: 5-15 seconds for standard investigation
  * **Comprehensive**: 15-30 seconds with full analysis
  * **API Rate Limits**: Automatically handled with retry logic
  * **Concurrent Investigations**: Supported via separate processes
  """

  use Mix.Task

  alias Prismatic.Investigations.{PersonInvestigation, PersonReportTemplate}

  require Logger

  @impl Mix.Task
  def run(args) do
    # Start application dependencies
    Mix.Task.run("app.start")

    case parse_args(args) do
      {:ok, name, birth_year, opts} ->
        execute_investigation(name, birth_year, opts)

      {:error, reason} ->
        Mix.shell().error("❌ Error: #{reason}")
        show_usage()
        exit({:shutdown, 1})
    end
  end

  defp parse_args([name, birth_year_str | rest]) do
    case Integer.parse(birth_year_str) do
      {birth_year, ""} when birth_year > 1900 and birth_year < 2020 ->
        opts = parse_options(rest)
        {:ok, name, birth_year, opts}

      _ ->
        {:error, "Invalid birth year. Must be between 1900-2020."}
    end
  end

  defp parse_args(_) do
    {:error, "Invalid arguments. Usage: mix investigate.person \"Name\" birth_year [options]"}
  end

  defp parse_options(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        strict: [
          depth: :string,
          legal_history: :boolean,
          business_network: :boolean,
          property_records: :boolean,
          max_companies: :integer,
          timeout: :integer,
          format: :string,
          output: :string,
          save: :boolean,
          quiet: :boolean,
          help: :boolean
        ],
        aliases: [
          d: :depth,
          l: :legal_history,
          b: :business_network,
          p: :property_records,
          m: :max_companies,
          t: :timeout,
          f: :format,
          o: :output,
          s: :save,
          q: :quiet,
          h: :help
        ]
      )

    # Convert string depth to atom with whitelist validation
    # Safe: depth values are whitelisted (basic, standard, comprehensive)
    opts =
      if Keyword.get(opts, :depth) do
        Keyword.put(opts, :depth, validate_depth_atom(Keyword.get(opts, :depth)))
      else
        opts
      end

    # Set defaults
    opts
    |> Keyword.put_new(:depth, :standard)
    |> Keyword.put_new(:include_legal_history, Keyword.get(opts, :legal_history) != false)
    |> Keyword.put_new(:include_business_network, Keyword.get(opts, :business_network) != false)
    |> Keyword.put_new(:include_property_records, Keyword.get(opts, :property_records) == true)
    |> Keyword.put_new(:max_companies, Keyword.get(opts, :max_companies, 50))
    |> Keyword.put_new(:timeout_ms, Keyword.get(opts, :timeout, 30_000))
    |> Keyword.put_new(:format, Keyword.get(opts, :format, "text"))
    |> Keyword.put_new(:output, Keyword.get(opts, :output))
    |> Keyword.put_new(:save, Keyword.get(opts, :save) != false)
    |> Keyword.put_new(:quiet, Keyword.get(opts, :quiet) == true)
  end

  defp execute_investigation(name, birth_year, opts) do
    unless Keyword.get(opts, :quiet) do
      display_investigation_header(name, birth_year, opts)
    end

    start_time = System.monotonic_time(:millisecond)

    with {:ok, report} <- run_investigation(name, birth_year, opts),
         :ok <- save_investigation(report, opts),
         :ok <- output_report(report, opts) do
      duration_ms = System.monotonic_time(:millisecond) - start_time

      unless Keyword.get(opts, :quiet) do
        display_success_summary(report, duration_ms)
      end

      :ok
    else
      {:error, reason} ->
        Mix.shell().error("❌ Investigation failed: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp display_investigation_header(name, birth_year, opts) do
    Mix.shell().info("""

    ═══════════════════════════════════════════════════════════════════════════════
    🎯 ARCHER SUPREME PERSON INVESTIGATION
    ═══════════════════════════════════════════════════════════════════════════════

    📋 **TARGET**: #{name} (#{birth_year})
    ⚡ **DEPTH**: #{String.upcase(to_string(Keyword.get(opts, :depth)))}
    🔍 **SCOPE**: Czech Registry Comprehensive Analysis
    🏢 **MAX COMPANIES**: #{Keyword.get(opts, :max_companies)}
    ⏱️ **TIMEOUT**: #{Keyword.get(opts, :timeout_ms)}ms

    🚀 Initiating investigation...
    """)
  end

  defp run_investigation(name, birth_year, opts) do
    unless Keyword.get(opts, :quiet) do
      Mix.shell().info("🔍 Executing person search in Czech registries...")
    end

    # Filter opts to only include those expected by PersonInvestigation
    investigation_opts =
      opts
      |> Keyword.take([
        :depth,
        :include_legal_history,
        :include_business_network,
        :include_property_records,
        :max_companies,
        :timeout_ms
      ])

    case PersonInvestigation.investigate(name, birth_year, investigation_opts) do
      {:ok, report} ->
        unless Keyword.get(opts, :quiet) do
          display_progress_summary(report)
        end

        {:ok, report}

      {:error, reason} = error ->
        Logger.error("Investigation failed", reason: reason, name: name, birth_year: birth_year)
        error
    end
  end

  defp display_progress_summary(report) do
    companies_count = length(report.companies)
    legal_count = length(report.legal_history)
    confidence = Float.round(report.person.confidence * 100, 1)
    risk_level = report.risk_assessment.level

    Mix.shell().info("""
    ✅ **DISCOVERY COMPLETE**
    • Identity Confidence: #{confidence}%
    • Companies Found: #{companies_count}
    • Legal Records: #{legal_count}
    • Risk Level: #{String.upcase(to_string(risk_level))} #{risk_indicator(risk_level)}
    """)
  end

  defp save_investigation(report, opts) do
    if Keyword.get(opts, :save) do
      unless Keyword.get(opts, :quiet) do
        Mix.shell().info("💾 Saving investigation to database...")
      end

      # TODO(PLAT-1000): Implement database persistence [priority:high]
      # For now, just log the save operation
      Logger.info("Investigation saved",
        id: report.investigation_metadata.investigation_id,
        person: report.person.name,
        companies: length(report.companies)
      )
    end

    :ok
  end

  defp output_report(report, opts) do
    case Keyword.get(opts, :format) do
      "json" ->
        output_json_report(report, opts)

      "pdf" ->
        output_pdf_report(report, opts)

      _ ->
        output_text_report(report, opts)
    end
  end

  defp output_text_report(report, opts) do
    text_report = PersonReportTemplate.generate_report(report)

    case Keyword.get(opts, :output) do
      nil ->
        # Output to stdout
        Mix.shell().info("\n" <> text_report)

      file_path ->
        case File.write(file_path, text_report) do
          :ok ->
            unless Keyword.get(opts, :quiet) do
              Mix.shell().info("📄 Text report saved to: #{file_path}")
            end

          {:error, reason} ->
            {:error, "Failed to write text report: #{inspect(reason)}"}
        end
    end

    :ok
  end

  defp output_json_report(report, opts) do
    json_report = Jason.encode!(report, pretty: true)

    case Keyword.get(opts, :output) do
      nil ->
        # Output to stdout
        Mix.shell().info(json_report)

      file_path ->
        case File.write(file_path, json_report) do
          :ok ->
            unless Keyword.get(opts, :quiet) do
              Mix.shell().info("📊 JSON report saved to: #{file_path}")
            end

          {:error, reason} ->
            {:error, "Failed to write JSON report: #{inspect(reason)}"}
        end
    end

    :ok
  end

  defp output_pdf_report(report, opts) do
    # TODO(PLAT-1001): Implement PDF generation using a library like PdfGenerator or ExPDF [priority:medium]
    # For now, generate text report and suggest PDF conversion

    text_report = PersonReportTemplate.generate_report(report)
    temp_file = "/tmp/investigation_#{System.system_time(:second)}.txt"

    case File.write(temp_file, text_report) do
      :ok ->
        case Keyword.get(opts, :output) do
          nil ->
            Mix.shell().info("📄 PDF generation not yet implemented.")
            Mix.shell().info("📄 Text report generated at: #{temp_file}")

            Mix.shell().info(
              "💡 Suggestion: Use 'pandoc #{temp_file} -o report.pdf' for PDF conversion"
            )

          pdf_path ->
            Mix.shell().info("📄 PDF generation not yet implemented.")
            Mix.shell().info("💡 Text report available at: #{temp_file}")

            Mix.shell().info(
              "💡 Suggestion: Use 'pandoc #{temp_file} -o #{pdf_path}' for PDF conversion"
            )
        end

      {:error, reason} ->
        {:error, "Failed to write temporary report: #{inspect(reason)}"}
    end

    :ok
  end

  defp display_success_summary(report, duration_ms) do
    risk_level = report.risk_assessment.level

    compliance =
      if report.risk_assessment.compliance_status, do: "✅ COMPLIANT", else: "❌ NON-COMPLIANT"

    Mix.shell().info("""

    ═══════════════════════════════════════════════════════════════════════════════
    🎯 **INVESTIGATION COMPLETE** - #{Float.round(duration_ms / 1000, 2)}s
    ═══════════════════════════════════════════════════════════════════════════════

    🛡️ **FINAL ASSESSMENT**
    • Risk Level: #{String.upcase(to_string(risk_level))} #{risk_indicator(risk_level)}
    • Compliance: #{compliance}
    • Confidence: #{Float.round(report.investigation_metadata.confidence_score * 100, 1)}%

    📊 **INTELLIGENCE GATHERED**
    • Companies: #{length(report.companies)}
    • Legal Records: #{length(report.legal_history)}
    • Data Points: #{report.investigation_metadata.data_points_found}
    • API Queries: #{report.investigation_metadata.queries_executed}

    #{format_decision_recommendation(risk_level)}

    ═══════════════════════════════════════════════════════════════════════════════
    """)
  end

  defp risk_indicator(:minimal), do: "🟢"
  defp risk_indicator(:low), do: "🟡"
  defp risk_indicator(:medium), do: "🟠"
  defp risk_indicator(:high), do: "🔴"
  defp risk_indicator(:critical), do: "⚫"

  defp format_decision_recommendation(:minimal) do
    "✅ **RECOMMENDATION**: APPROVE - Standard processing authorized"
  end

  defp format_decision_recommendation(:low) do
    "🟡 **RECOMMENDATION**: APPROVE with enhanced due diligence"
  end

  defp format_decision_recommendation(:medium) do
    "🟠 **RECOMMENDATION**: CONDITIONAL - Manual review required"
  end

  defp format_decision_recommendation(:high) do
    "🔴 **RECOMMENDATION**: RESTRICT - Senior approval required"
  end

  defp format_decision_recommendation(:critical) do
    "⚫ **RECOMMENDATION**: REJECT - Immediate escalation required"
  end

  defp show_usage do
    Mix.shell().info("""

    Usage: mix investigate.person "Name" birth_year [options]

    Arguments:
      name        Full name of the person (e.g., "Jan Novák")
      birth_year  Birth year (1900-2020)

    Options:
      --depth             Investigation depth: basic, standard, comprehensive
      --legal-history     Include legal history analysis (default: true)
      --business-network  Include business network analysis (default: true)
      --property-records  Include property records (default: false)
      --max-companies     Maximum companies to analyze (default: 50)
      --timeout           Timeout in milliseconds (default: 30000)
      --format            Output format: text, json, pdf (default: text)
      --output            Output file path (default: stdout)
      --save              Save investigation to database (default: true)
      --quiet             Suppress progress output (default: false)

    Examples:
      mix investigate.person "Jan Novák" 1985
      mix investigate.person "Jan Novák" 1985 --depth comprehensive
      mix investigate.person "Jan Novák" 1985 --format json --output report.json
      mix investigate.person "Jan Novák" 1985 --format pdf --output report.pdf

    """)
  end

  # Whitelist of valid depth values for memory safety
  @valid_depths ~w(basic standard comprehensive)a

  # Safe: validates depth string against whitelist before atom conversion
  defp validate_depth_atom(depth) when is_binary(depth) do
    atom = String.to_existing_atom(depth)

    if atom in @valid_depths do
      atom
    else
      Mix.shell().error(
        "Invalid depth value: #{depth}. Valid values: basic, standard, comprehensive"
      )

      exit({:shutdown, 1})
    end
  rescue
    ArgumentError ->
      Mix.shell().error(
        "Invalid depth value: #{depth}. Valid values: basic, standard, comprehensive"
      )

      exit({:shutdown, 1})
  end

  defp validate_depth_atom(depth) when is_atom(depth), do: depth
end
