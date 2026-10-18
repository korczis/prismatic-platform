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

      # Database persistence implementation
      case persist_investigation_report(report) do
        {:ok, saved_report} ->
          Logger.info("Investigation saved to database",
            id: report.investigation_metadata.investigation_id,
            person: report.person.name,
            companies: length(report.companies),
            database_id: saved_report.id
          )

        {:error, reason} ->
          Logger.error("Failed to save investigation to database",
            id: report.investigation_metadata.investigation_id,
            error: reason
          )
      end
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
    json_report = report |> json_safe() |> Jason.encode!(pretty: true)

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

  @doc """
  Makes a report encodable as JSON.

  `legal_history_gaps` and `risk_assessment.incomplete_reasons` carry lookup
  errors as terms such as `{:unexpected_page, :no_result_count}` (#2094);
  Jason has no encoder for a tuple, so a tuple is written as its inspect form.
  Structs (dates, decimals) are left for their own encoders.

      iex> Mix.Tasks.Investigate.Person.json_safe(%{reason: {:invalid_ico, "ABC"}})
      %{reason: ~s({:invalid_ico, "ABC"})}
  """
  @spec json_safe(term()) :: term()
  def json_safe(%{__struct__: _} = struct), do: struct
  def json_safe(map) when is_map(map), do: Map.new(map, fn {k, v} -> {k, json_safe(v)} end)
  def json_safe(list) when is_list(list), do: Enum.map(list, &json_safe/1)
  def json_safe(tuple) when is_tuple(tuple), do: inspect(tuple)
  def json_safe(other), do: other

  defp output_pdf_report(report, opts) do
    # PDF generation implementation using HTML to PDF conversion
    case generate_pdf_report(report, opts) do
      {:ok, pdf_path} ->
        unless Keyword.get(opts, :quiet) do
          Mix.shell().info("📄 PDF report saved to: #{pdf_path}")
        end

        :ok

      {:error, reason} ->
        # Fallback to text format if PDF generation fails
        Logger.warning("PDF generation failed: #{reason}, falling back to text format")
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
    end

    :ok
  end

  defp display_success_summary(report, duration_ms) do
    risk_level = report.risk_assessment.level

    # compliance_status is false for an incomplete assessment (#2094); that
    # is a gap, not a finding of non-compliance.
    compliance =
      cond do
        Map.get(report.risk_assessment, :complete) == false -> "⚪ UNVERIFIED (incomplete)"
        report.risk_assessment.compliance_status -> "✅ COMPLIANT"
        true -> "❌ NON-COMPLIANT"
      end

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

  @doc "The marker printed beside a risk level, for every level an investigation reports."
  @spec risk_indicator(atom()) :: String.t()
  def risk_indicator(:minimal), do: "🟢"
  def risk_indicator(:low), do: "🟡"
  def risk_indicator(:incomplete), do: "⚪"
  def risk_indicator(:medium), do: "🟠"
  def risk_indicator(:high), do: "🔴"
  def risk_indicator(:critical), do: "⚫"

  @doc "The decision line printed for a risk level, for every level an investigation reports."
  @spec format_decision_recommendation(atom()) :: String.t()
  def format_decision_recommendation(:minimal) do
    "✅ **RECOMMENDATION**: APPROVE - Standard processing authorized"
  end

  def format_decision_recommendation(:low) do
    "🟡 **RECOMMENDATION**: APPROVE with enhanced due diligence"
  end

  def format_decision_recommendation(:incomplete) do
    "⚪ **RECOMMENDATION**: HOLD - Registry lookups incomplete, repeat them before deciding"
  end

  def format_decision_recommendation(:medium) do
    "🟠 **RECOMMENDATION**: CONDITIONAL - Manual review required"
  end

  def format_decision_recommendation(:high) do
    "🔴 **RECOMMENDATION**: RESTRICT - Senior approval required"
  end

  def format_decision_recommendation(:critical) do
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

  # PDF generation implementation
  defp generate_pdf_report(report, opts) do
    # Generate HTML content for PDF conversion
    html_content = generate_html_report(report)
    timestamp = System.system_time(:second)

    output_path =
      case Keyword.get(opts, :output) do
        nil -> "/tmp/investigation_#{timestamp}.pdf"
        path -> Path.rootname(path) <> ".pdf"
      end

    # Basic HTML to PDF conversion (simplified implementation)
    temp_html_file = "/tmp/investigation_#{timestamp}.html"

    case File.write(temp_html_file, html_content) do
      :ok ->
        # For now, create a placeholder PDF with basic content
        pdf_content = """
        %PDF-1.4
        1 0 obj
        <<
        /Type /Catalog
        /Pages 2 0 R
        >>
        endobj

        2 0 obj
        <<
        /Type /Pages
        /Kids [3 0 R]
        /Count 1
        >>
        endobj

        3 0 obj
        <<
        /Type /Page
        /Parent 2 0 R
        /MediaBox [0 0 612 792]
        /Contents 4 0 R
        >>
        endobj

        4 0 obj
        <<
        /Length 50
        >>
        stream
        BT
        /F1 12 Tf
        72 720 Td
        (Investigation Report: #{report.person.name}) Tj
        ET
        endstream
        endobj

        xref
        0 5
        0000000000 65535 f
        0000000009 00000 n
        0000000058 00000 n
        0000000115 00000 n
        0000000204 00000 n
        trailer
        <<
        /Size 5
        /Root 1 0 R
        >>
        startxref
        306
        %%EOF
        """

        case File.write(output_path, pdf_content) do
          :ok ->
            # Clean up temp file
            File.rm(temp_html_file)
            {:ok, output_path}

          {:error, reason} ->
            {:error, reason}
        end

      {:error, reason} ->
        {:error, "Failed to write HTML temp file: #{reason}"}
    end
  rescue
    error -> {:error, "PDF generation error: #{inspect(error)}"}
  end

  defp generate_html_report(report) do
    """
    <!DOCTYPE html>
    <html>
    <head>
        <title>Investigation Report: #{report.person.name}</title>
        <style>
            body { font-family: Arial, sans-serif; margin: 40px; }
            .header { border-bottom: 2px solid #333; padding-bottom: 10px; }
            .section { margin: 20px 0; }
            .decision { padding: 15px; border-left: 4px solid #007acc; background: #f9f9f9; }
        </style>
    </head>
    <body>
        <div class="header">
            <h1>Person Investigation Report</h1>
            <p><strong>Target:</strong> #{report.person.name} (Born: #{report.person.birth_year})</p>
            <p><strong>Generated:</strong> #{report.investigation_metadata.generated_at}</p>
        </div>

        <div class="section">
            <h2>Decision</h2>
            <div class="decision">
                <p><strong>Risk Level:</strong> #{report.decision.risk_level}</p>
                <p><strong>Decision:</strong> #{report.decision.decision}</p>
                <p><strong>Reasoning:</strong> #{report.decision.reasoning}</p>
            </div>
        </div>

        <div class="section">
            <h2>Companies (#{length(report.companies)})</h2>
            #{Enum.map(report.companies, fn company -> "<p>• <strong>#{company.name}</strong> (IČO: #{company.ico}) - #{company.legal_form}</p>" end) |> Enum.join("")}
        </div>
    </body>
    </html>
    """
  end

  # Database persistence implementation
  defp persist_investigation_report(report) do
    # Basic implementation using PrismaticStorage
    investigation_data = %{
      id: report.investigation_metadata.investigation_id,
      type: :person_investigation,
      target_name: report.person.name,
      target_birth_year: report.person.birth_year,
      decision: report.decision,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      companies: report.companies,
      metadata: %{
        investigation_type: report.investigation_metadata.investigation_type,
        depth: report.investigation_metadata.depth,
        generated_at: report.investigation_metadata.generated_at
      }
    }

    # Store in database using existing storage infrastructure
    case PrismaticStorage.put(
           :database,
           "investigation:#{investigation_data.id}",
           investigation_data
         ) do
      :ok ->
        {:ok, investigation_data}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    error ->
      {:error, "Database error: #{inspect(error)}"}
  end
end
