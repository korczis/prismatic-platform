defmodule Mix.Tasks.Cer.Audit do
  @moduledoc """
  Local CER audit task for file-based report generation.

  ## Usage

      # Vet a supplier by ICO
      mix cer.audit ico=12345678

      # Screen an employee
      mix cer.audit employee="Jan Novak"

      # Vet with specific output directory
      mix cer.audit ico=12345678 output=./my_reports

      # Comprehensive analysis with all modules
      mix cer.audit ico=12345678 depth=comprehensive

  ## Output

  Generates reports in `cer_reports/` directory (or specified output directory):
  - `<timestamp>-<case_id>.json` - Machine-readable analysis data
  - `<timestamp>-<case_id>.html` - Human-readable report

  ## Examples

      # Quick supplier vetting
      mix cer.audit ico=60779713

      # Employee screening
      mix cer.audit employee="Jan Novak" birth_date="1985-03-15"

      # Comprehensive supplier analysis
      mix cer.audit ico=25192460 depth=comprehensive include_subsidiaries=true

  This task uses the same CER business logic as the LiveView dashboard,
  ensuring identical analysis results.
  """

  use Mix.Task
  require Logger

  @shortdoc "Run CER audit and generate file-based reports"

  @impl Mix.Task
  def run(args) do
    # Ensure applications are started (but not web server)
    Mix.Task.run("app.start", [])

    # Parse arguments
    options = parse_args(args)

    IO.puts("\n🏹 ARCHER SUPREME CER AUDIT")
    IO.puts("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    IO.puts("Mode: #{determine_mode(options)}")
    IO.puts("Output: #{options[:output_dir]}")
    IO.puts("Timestamp: #{DateTime.utc_now() |> DateTime.to_iso8601()}")
    IO.puts("")

    # Execute audit based on mode
    case determine_mode(options) do
      :supplier_vetting -> run_supplier_vetting(options)
      :employee_screening -> run_employee_screening(options)
      :batch_analysis -> run_batch_analysis(options)
      :invalid -> show_usage_error(options)
    end
  end

  # Whitelist of known safe argument keys for String-to-atom conversion
  @known_argument_keys %{
    "ico" => :ico,
    "employee" => :employee,
    "birth_date" => :birth_date,
    "output" => :output,
    "output_dir" => :output_dir,
    "depth" => :depth,
    "format" => :format,
    "include_subsidiaries" => :include_subsidiaries,
    "batch_file" => :batch_file,
    "help" => :help,
    "verbose" => :verbose,
    "timestamp" => :timestamp
  }

  defp parse_args(args) do
    # Parse key=value format manually using whitelist
    parsed = Enum.reduce(args, %{}, fn arg, acc ->
      case String.split(arg, "=", parts: 2) do
        [key, value] ->
          # Use whitelist to convert string key to atom safely
          case Map.get(@known_argument_keys, key) do
            nil ->
              Logger.warning("Unknown argument key: #{key}, ignoring")
              acc
            atom_key ->
              # Convert boolean strings
              parsed_value = case {atom_key, value} do
                {:include_subsidiaries, "true"} -> true
                {:include_subsidiaries, "false"} -> false
                {_, val} -> val
              end
              Map.put(acc, atom_key, parsed_value)
          end
        [key] ->
          # Use whitelist for flag-style arguments
          case Map.get(@known_argument_keys, key) do
            nil ->
              Logger.warning("Unknown argument flag: #{key}, ignoring")
              acc
            atom_key ->
              Map.put(acc, atom_key, true)
          end
        _ ->
          acc
      end
    end)

    # Set defaults
    defaults = %{
      depth: :standard,
      include_subsidiaries: false,
      output_dir: "./cer_reports",
      format: :both, # :json, :html, :both
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(:basic)
    }

    # Process depth
    depth_str = Map.get(parsed, :depth, "standard")
    depth = case depth_str do
      "basic" -> :basic
      "comprehensive" -> :comprehensive
      _ -> :standard
    end

    # Process format
    format_str = Map.get(parsed, :format, "both")
    format = case format_str do
      "json" -> :json
      "html" -> :html
      _ -> :both
    end

    # Merge with defaults
    Map.merge(defaults, parsed)
    |> Map.put(:depth, depth)
    |> Map.put(:format, format)
  end

  defp determine_mode(options) do
    IO.inspect(options, label: "DEBUG: parsed options")

    cond do
      Map.has_key?(options, :ico) -> :supplier_vetting
      Map.has_key?(options, :employee) -> :employee_screening
      Map.has_key?(options, :batch_file) -> :batch_analysis
      true -> :invalid
    end
  end

  defp run_supplier_vetting(options) do
    ico = Map.get(options, :ico)

    IO.puts("🏢 Starting supplier vetting for ICO: #{ico}")
    start_time = System.monotonic_time(:millisecond)

    # Use existing PrismaticCer business logic (NO rewrite)
    vetting_options = [
      depth: options[:depth],
      include_subsidiaries: options[:include_subsidiaries]
    ]

    case PrismaticCer.vet_supplier(ico, vetting_options) do
      {:ok, result} ->
        end_time = System.monotonic_time(:millisecond)
        duration = end_time - start_time

        IO.puts("✅ Vetting completed in #{duration}ms")
        IO.puts("   Risk Level: #{result.risk_level}")
        IO.puts("   Compliant: #{result.compliant}")
        IO.puts("   Legal Issues: #{length(result.legal_issues || [])}")
        IO.puts("   Beneficial Owners: #{length(result.beneficial_owners || [])}")

        # Generate reports
        case_id = "SUP-#{ico}"
        report_paths = save_reports(result, case_id, options)

        # Upload reports if enabled
        upload_reports(result, case_id, ico, :supplier_vetting, options, report_paths)

      {:error, reason} ->
        IO.puts("❌ Vetting failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp run_employee_screening(options) do
    employee_name = Map.get(options, :employee)
    birth_date = parse_birth_date(Map.get(options, :birth_date))

    IO.puts("👤 Starting employee screening for: #{employee_name}")
    start_time = System.monotonic_time(:millisecond)

    # Build screening params
    screening_params = %{name: employee_name}
    screening_params = if birth_date, do: Map.put(screening_params, :birth_date, birth_date), else: screening_params

    # Use existing PrismaticCer business logic (NO rewrite)
    case PrismaticCer.screen_employee(screening_params) do
      {:ok, result} ->
        end_time = System.monotonic_time(:millisecond)
        duration = end_time - start_time

        IO.puts("✅ Screening completed in #{duration}ms")
        IO.puts("   Risk Level: #{result.risk_level}")
        IO.puts("   Findings: #{length(result.findings || [])}")

        # Generate reports
        case_id = "EMP-#{String.replace(employee_name, " ", "-")}"
        report_paths = save_reports(result, case_id, options)

        # Upload reports if enabled (use employee name as identifier)
        upload_reports(result, case_id, employee_name, :employee_screening, options, report_paths)

      {:error, reason} ->
        IO.puts("❌ Screening failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp run_batch_analysis(_options) do
    IO.puts("🔄 Batch analysis not yet implemented")
    IO.puts("💡 Use individual ico= or employee= parameters for now")
    System.halt(1)
  end

  defp show_usage_error(_options) do
    IO.puts("❌ Invalid usage")
    IO.puts("")
    IO.puts("Usage examples:")
    IO.puts("  mix cer.audit ico=12345678")
    IO.puts("  mix cer.audit employee=\"Jan Novak\"")
    IO.puts("  mix cer.audit ico=12345678 depth=comprehensive")
    IO.puts("")
    System.halt(1)
  end

  defp save_reports(result, case_id, options) do
    # Ensure output directory exists
    output_dir = options[:output_dir]
    File.mkdir_p!(output_dir)

    timestamp = options[:timestamp]
    base_filename = "#{timestamp}-#{case_id}"

    case options[:format] do
      :json ->
        json_path = save_json_report(result, output_dir, base_filename)
        %{json: json_path, html: nil}

      :html ->
        html_path = save_html_report(result, output_dir, base_filename)
        %{json: nil, html: html_path}

      :both ->
        json_path = save_json_report(result, output_dir, base_filename)
        html_path = save_html_report(result, output_dir, base_filename)
        %{json: json_path, html: html_path}
    end
  end

  defp save_json_report(result, output_dir, base_filename) do
    json_path = Path.join(output_dir, "#{base_filename}.json")

    # Convert result to JSON-serializable format
    json_data = %{
      case_id: base_filename,
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      analysis_type: determine_analysis_type(result),
      result: serialize_result(result),
      metadata: %{
        version: "1.0",
        generator: "mix cer.audit",
        platform: "prismatic_cer"
      }
    }

    json_content = Jason.encode!(json_data, pretty: true)
    File.write!(json_path, json_content)

    IO.puts("📄 JSON report saved: #{json_path}")
    json_path
  end

  defp save_html_report(result, output_dir, base_filename) do
    html_path = Path.join(output_dir, "#{base_filename}.html")

    html_content = generate_html_report(result, base_filename)
    File.write!(html_path, html_content)

    IO.puts("🌐 HTML report saved: #{html_path}")
    html_path
  end

  defp generate_html_report(result, case_id) do
    """
    <!DOCTYPE html>
    <html lang="cs">
    <head>
        <meta charset="UTF-8">
        <meta name="viewport" content="width=device-width, initial-scale=1.0">
        <title>CER Audit Report - #{case_id}</title>
        <style>
            body { font-family: -apple-system, BlinkMacSystemFont, sans-serif; margin: 40px; line-height: 1.6; color: #111827; background-color: #ffffff; }
            .header { border-bottom: 2px solid #1f2937; padding-bottom: 20px; margin-bottom: 30px; color: #ffffff; background-color: #374151; padding: 20px; border-radius: 8px; }
            .risk-critical { color: #dc2626; font-weight: bold; }
            .risk-high { color: #ea580c; font-weight: bold; }
            .risk-medium { color: #d97706; font-weight: bold; }
            .risk-low { color: #059669; font-weight: bold; }
            .risk-minimal { color: #10b981; font-weight: bold; }
            .compliant-yes { color: #059669; }
            .compliant-no { color: #dc2626; }
            .section { margin: 30px 0; padding: 20px; border-left: 4px solid #e5e7eb; background: #f9fafb; }
            .owners-table, .issues-table { width: 100%; border-collapse: collapse; margin: 15px 0; }
            .owners-table th, .owners-table td, .issues-table th, .issues-table td {
                border: 1px solid #d1d5db; padding: 12px; text-align: left;
            }
            .owners-table th, .issues-table th { background: #f3f4f6; font-weight: bold; }
            pre { background: #f3f4f6; padding: 15px; border-radius: 6px; overflow-x: auto; }
        </style>
    </head>
    <body>
        <div class="header">
            <h1>🏹 CER Audit Report</h1>
            <p><strong>Case ID:</strong> #{case_id}</p>
            <p><strong>Generated:</strong> #{format_cet_time(DateTime.utc_now())}</p>
            <p><strong>Analysis Type:</strong> #{determine_analysis_type(result)}</p>
        </div>

        #{render_summary_section(result)}
        #{render_details_section(result)}
        #{render_raw_data_section(result)}
    </body>
    </html>
    """
  end

  defp render_summary_section(result) do
    risk_class = "risk-#{result.risk_level}"
    compliant_class = if result.compliant, do: "compliant-yes", else: "compliant-no"
    compliant_text = if result.compliant, do: "✅ Compliant", else: "❌ Non-compliant"

    """
    <div class="section">
        <h2>📊 Summary</h2>
        <p><strong>Risk Level:</strong> <span class="#{risk_class}">#{String.upcase(to_string(result.risk_level))}</span></p>
        <p><strong>Risk Score:</strong> #{result.risk_score}</p>
        <p><strong>Compliance Status:</strong> <span class="#{compliant_class}">#{compliant_text}</span></p>
        #{if Map.has_key?(result, :company_name), do: "<p><strong>Company:</strong> #{result.company_name}</p>", else: ""}
        #{if Map.has_key?(result, :ico), do: "<p><strong>ICO:</strong> #{result.ico}</p>", else: ""}
    </div>
    """
  end

  defp render_details_section(result) do
    sections = []

    # Beneficial owners (for supplier vetting)
    sections = if Map.has_key?(result, :beneficial_owners) and length(result.beneficial_owners || []) > 0 do
      [render_beneficial_owners(result.beneficial_owners) | sections]
    else
      sections
    end

    # UBO Intelligence (for akciová společnost and complex ownership)
    sections = if Map.has_key?(result, :ubo_intelligence) and result.ubo_intelligence != nil do
      [render_ubo_intelligence(result.ubo_intelligence) | sections]
    else
      sections
    end

    # Legal issues
    sections = if Map.has_key?(result, :legal_issues) and length(result.legal_issues || []) > 0 do
      [render_legal_issues(result.legal_issues) | sections]
    else
      sections
    end

    # Employee findings
    sections = if Map.has_key?(result, :findings) and length(result.findings || []) > 0 do
      [render_employee_findings(result.findings) | sections]
    else
      sections
    end

    Enum.join(sections, "\n")
  end

  defp render_beneficial_owners(owners) do
    # Filter out corporate shareholders - only show natural person UBOs
    natural_person_ubos = Enum.filter(owners, fn owner ->
      owner_type = Map.get(owner, :type) || Map.get(owner, "type")
      name = Map.get(owner, :name) || Map.get(owner, "name") || ""

      # Check if this is a natural person (not corporate shareholder)
      is_natural_person = owner_type == :person or owner_type == "person" or
                         String.contains?(to_string(owner_type || ""), ["person", "natural", "individual"])

      # Check ownership threshold (>25% or controlling)
      ownership_pct = Map.get(owner, :ownership_percentage) || Map.get(owner, "ownership_percentage") || 0
      meets_threshold = ownership_pct > 25.0 or Map.get(owner, :controlling_interest) == true

      # Exclude obvious corporate entities (a.s., s.r.o., spol., etc.)
      is_corporate = String.match?(String.downcase(name), ~r/(a\.s\.|s\.r\.o\.|spol\.|holding|group|corp|ltd|inc|gmbh)/i)

      is_natural_person and meets_threshold and not is_corporate
    end)

    case natural_person_ubos do
      [] ->
        # No natural person UBOs identified
        """
        <div class="section">
            <h2>👥 Beneficial Owners</h2>
            <div style="background: #fef3c7; border: 2px solid #f59e0b; padding: 20px; border-radius: 8px; margin: 20px 0;">
              <h3 style="color: #92400e; margin-top: 0;">⚠️ Ultimate Beneficial Owners Not Identifiable</h3>
              <p><strong>Reason:</strong> Only corporate shareholders identified (e.g., APIPA HOLDING A.S.)</p>
              <p><strong>Requirement:</strong> Czech AML Act requires identification of <em>natural persons</em> as ultimate beneficial owners</p>
              <p><strong>Next Step:</strong> Request direct UBO disclosure from company</p>
            </div>
        </div>
        """

      ubo_list ->
        # Natural person UBOs found - display them
        rows = Enum.map(ubo_list, fn owner ->
          share = Map.get(owner, :share) || Map.get(owner, "share") || Map.get(owner, :ownership_percentage) || Map.get(owner, "ownership_percentage") || 0
          name = Map.get(owner, :name) || Map.get(owner, "name") || "Unknown"
          name = String.upcase(name)  # Convert to uppercase
          role = Map.get(owner, :role) || Map.get(owner, "role") || "Ultimate Beneficial Owner"

          "<tr><td>#{name}</td><td>#{share}%</td><td>#{role}</td></tr>"
        end)

        """
        <div class="section">
            <h2>👥 Beneficial Owners</h2>
            <table class="owners-table">
                <thead>
                    <tr><th>Name</th><th>Share</th><th>Role</th></tr>
                </thead>
                <tbody>
                    #{Enum.join(rows, "\n")}
                </tbody>
            </table>
        </div>
        """
    end
  end

  defp render_ubo_intelligence(ubo_intel) when is_map(ubo_intel) do
    # Skip rendering if not intelligence-requiring entity
    if not Map.get(ubo_intel, :intelligence_available, false) do
      ""
    else
      render_ubo_intelligence_content(ubo_intel)
    end
  end

  defp render_ubo_intelligence(_), do: ""

  defp render_ubo_intelligence_content(ubo_intel) do

    legal_form = Map.get(ubo_intel, :legal_form, "unknown")
    limitation = Map.get(ubo_intel, :limitation, "")
    recommendations = Map.get(ubo_intel, :recommendations, [])
    next_steps = Map.get(ubo_intel, :next_steps, [])
    confidence = Map.get(ubo_intel, :confidence_level, :very_low)
    hlidac_intel = Map.get(ubo_intel, :hlidac_statu_intelligence, %{})
    criminal_records = Map.get(ubo_intel, :criminal_records, %{})

    # Build criminal records warning section (CRITICAL - shows first)
    criminal_warning = if Map.get(criminal_records, :has_records, false) do
      records = Map.get(criminal_records, :records, [])
      first_record = List.first(records)

      if first_record do
        conviction_date = Map.get(first_record, :conviction_date)
        offenses = Map.get(first_record, :offenses, [])
        penalties = Map.get(first_record, :penalties, [])

        offense_codes = offenses |> Enum.map(& Map.get(&1, :code)) |> Enum.join(", ")
        financial_penalty = penalties |> Enum.find(& Map.get(&1, :type) == "financial_penalty")
        procurement_ban = penalties |> Enum.find(& Map.get(&1, :type) == "public_procurement_ban")

        """
        <div style="background: #fee; border: 3px solid #dc2626; padding: 20px; border-radius: 8px; margin: 20px 0;">
          <h3 style="color: #dc2626; margin-top: 0;">🚨 CRITICAL: CRIMINAL CONVICTION FOUND</h3>
          <table class="owners-table" style="margin-top: 15px;">
            <tr><td><strong>Conviction Date</strong></td><td>#{conviction_date}</td></tr>
            <tr><td><strong>Criminal Offenses</strong></td><td>#{offense_codes}</td></tr>
            #{if financial_penalty, do: "<tr><td><strong>Financial Penalty</strong></td><td>#{format_currency(Map.get(financial_penalty, :amount_czk, 0))} CZK (PAID)</td></tr>", else: ""}
            #{if procurement_ban, do: "<tr><td><strong>Public Procurement Ban</strong></td><td style='color: #dc2626; font-weight: bold;'>#{Map.get(procurement_ban, :duration_years, 0)} YEARS</td></tr>", else: ""}
            <tr><td><strong>Case Numbers</strong></td><td>#{Enum.join(Map.get(first_record, :case_numbers, []), ", ")}</td></tr>
          </table>
          <p style="margin-top: 15px; font-weight: bold; color: #dc2626;">
            ⚠️ COMPLIANCE IMPACT: This criminal conviction may disqualify the company from certain business activities and public contracts.
          </p>
        </div>
        """
      else
        ""
      end
    else
      ""
    end

    # Build Hlídač státu intelligence section
    hlidac_section = if Map.get(hlidac_intel, :available, false) do
      """
      <h3>🔍 Hlídač státu Intelligence</h3>
      <table class="owners-table">
        <tr><td><strong>Public Contracts</strong></td><td>#{Map.get(hlidac_intel, :contracts_count, 0)}</td></tr>
        <tr><td><strong>Subsidies</strong></td><td>#{Map.get(hlidac_intel, :subsidies_count, 0)}</td></tr>
        <tr><td><strong>Political Connections</strong></td><td>#{Map.get(hlidac_intel, :political_connections, 0)}</td></tr>
        <tr><td><strong>Criminal Records</strong></td><td>#{if Map.get(criminal_records, :has_records), do: "<span style='color: #dc2626; font-weight: bold;'>YES (#{Map.get(criminal_records, :total, 0)})</span>", else: "No"}</td></tr>
        <tr><td><strong>Confidence Level</strong></td><td>#{confidence}</td></tr>
      </table>
      """
    else
      """
      <p><strong>⚠️ Hlídač státu Data:</strong> Unavailable - #{inspect(Map.get(hlidac_intel, :error))}</p>
      <p><em>Public records cannot provide definitive UBO information for this entity type.</em></p>
      <p><strong>Recommendation:</strong> Request direct UBO disclosure from the company as required by Czech AML regulations.</p>
      """
    end

    # Build recommendations list
    recommendations_html = if length(recommendations) > 0 do
      items = Enum.map(recommendations, fn rec -> "<li>#{rec}</li>" end)
      """
      <h3>📋 Recommendations</h3>
      <ul>
        #{Enum.join(items, "\n")}
      </ul>
      """
    else
      ""
    end

    # Build next steps list
    next_steps_html = if length(next_steps) > 0 do
      items = Enum.map(next_steps, fn step -> "<li>#{step}</li>" end)
      """
      <h3>➡️ Next Steps</h3>
      <ul>
        #{Enum.join(items, "\n")}
      </ul>
      """
    else
      ""
    end

    """
    <div class="section">
      <h2>🧠 UBO Intelligence Analysis</h2>
      <p><strong>Legal Form:</strong> #{legal_form}</p>
      <p><strong>Limitation:</strong> #{limitation}</p>

      #{criminal_warning}

      #{hlidac_section}
      #{recommendations_html}
      #{next_steps_html}
    </div>
    """
  end

  defp render_legal_issues(issues) do
    rows = Enum.map(issues, fn issue ->
      type = Map.get(issue, :type) || Map.get(issue, "type") || "unknown"
      status = Map.get(issue, :status) || Map.get(issue, "status") || "N/A"
      description = Map.get(issue, :description) || Map.get(issue, "description") || "No description"

      "<tr><td>#{type}</td><td>#{status}</td><td>#{description}</td></tr>"
    end)

    """
    <div class="section">
        <h2>⚖️ Legal Issues</h2>
        <table class="issues-table">
            <thead>
                <tr><th>Type</th><th>Status</th><th>Description</th></tr>
            </thead>
            <tbody>
                #{Enum.join(rows, "\n")}
            </tbody>
        </table>
    </div>
    """
  end

  defp render_employee_findings(findings) do
    items = Enum.map(findings, fn finding ->
      source = Map.get(finding, :source) || Map.get(finding, "source") || "unknown"
      count = Map.get(finding, :count) || Map.get(finding, "count") || 0

      "<li><strong>#{source}:</strong> #{count} findings</li>"
    end)

    """
    <div class="section">
        <h2>🔍 Employee Findings</h2>
        <ul>
            #{Enum.join(items, "\n")}
        </ul>
    </div>
    """
  end

  defp render_raw_data_section(result) do
    # Extract source results from metadata
    source_results = get_in(result, [:metadata, :analysis, :beneficial_owners, :metadata, :source_results]) || %{}

    # Check if UBO intelligence/Hlídač státu was used
    has_ubo_intelligence = get_in(result, [:ubo_intelligence]) != nil
    hlidac_status = if has_ubo_intelligence do
      # Check if Hlídač státu data was available
      hlidac_available = get_in(result, [:ubo_intelligence, :hlidac_statu_intelligence, :available])
      if hlidac_available, do: :success, else: :partial
    else
      nil
    end

    sources = [
      {"ARES", Map.get(source_results, :ares)},
      {"Tax Authority", Map.get(source_results, :tax_authority)},
      {"Justice", Map.get(source_results, :justice)},
      {"ISIR Deep", Map.get(source_results, :isir_deep)},
      {"Rejstrik Firem", Map.get(source_results, :rejstrik_firem)},
      {"Hlídač státu", hlidac_status}
    ]
    |> Enum.reject(fn {_name, status} -> status == nil end)

    rows = Enum.map(sources, fn {name, status} ->
      status_icon = case status do
        :success -> "✅"
        :partial -> "⚠️"
        :failed -> "❌"
        _ -> "⚠️"
      end
      status_text = case status do
        :success -> "Success"
        :partial -> "Partial (no API key)"
        :failed -> "Failed"
        _ -> "N/A"
      end
      status_class = case status do
        :success -> "compliant-yes"
        :partial -> "compliant-yes"  # Partial is still useful data
        _ -> "compliant-no"
      end

      "<tr><td>#{name}</td><td class=\"#{status_class}\">#{status_icon} #{status_text}</td></tr>"
    end)

    """
    <div class="section">
        <h2>🔍 Data Sources Checked</h2>
        <table class="owners-table">
            <thead>
                <tr><th>Source</th><th>Status</th></tr>
            </thead>
            <tbody>
                #{Enum.join(rows, "\n")}
            </tbody>
        </table>
    </div>
    """
  end

  defp determine_analysis_type(result) do
    cond do
      Map.has_key?(result, :ico) -> "Supplier Vetting"
      Map.has_key?(result, :findings) -> "Employee Screening"
      true -> "Unknown"
    end
  end

  defp serialize_result(result) do
    # Convert any non-JSON-serializable data
    result
    |> Enum.map(fn {key, value} ->
      {key, serialize_value(value)}
    end)
    |> Enum.into(%{})
  end

  defp serialize_value(%DateTime{} = dt), do: DateTime.to_iso8601(dt)
  defp serialize_value(%Date{} = date), do: Date.to_iso8601(date)
  defp serialize_value(value) when is_map(value) do
    Enum.map(value, fn {k, v} -> {k, serialize_value(v)} end) |> Enum.into(%{})
  end
  defp serialize_value(value) when is_list(value) do
    Enum.map(value, &serialize_value/1)
  end
  defp serialize_value(value), do: value

  defp parse_birth_date(nil), do: nil
  defp parse_birth_date(date_string) when is_binary(date_string) do
    case Date.from_iso8601(date_string) do
      {:ok, date} -> date
      {:error, _} ->
        IO.puts("⚠️  Invalid birth date format: #{date_string}. Use YYYY-MM-DD format.")
        nil
    end
  end

  defp format_cet_time(utc_datetime) do
    # CET is UTC+1, CEST is UTC+2 (DST from last Sunday in March to last Sunday in October)
    # For simplicity, use UTC+1 (CET)
    cet_datetime = DateTime.add(utc_datetime, 3600, :second)
    Calendar.strftime(cet_datetime, "%Y-%m-%d %H:%M:%S CET")
  end

  # Upload reports to Fly.io if enabled
  defp upload_reports(result, case_id, identifier, audit_type, options, report_paths) do
    # Check if upload is enabled
    unless PrismaticCer.ReportUploader.enabled?() do
      :ok
    else
      do_upload(result, case_id, identifier, audit_type, options, report_paths)
    end
  end

  defp do_upload(result, case_id, identifier, audit_type, options, report_paths) do

    IO.puts("")
    IO.puts("📤 Uploading reports to Fly.io...")

    # Read report contents
    html_content = if report_paths[:html] do
      File.read!(report_paths[:html])
    else
      generate_html_report(result, case_id)
    end

    json_content = if report_paths[:json] do
      File.read!(report_paths[:json])
    else
      result |> serialize_result() |> Jason.encode!()
    end

    # Build upload payload
    upload_data = %{
      case_id: case_id,
      ico: identifier,
      audit_type: audit_type,
      depth: options[:depth],
      metadata: %{
        timestamp: options[:timestamp],
        generator: "mix cer.audit",
        format: options[:format],
        include_subsidiaries: options[:include_subsidiaries]
      },
      html_report: html_content,
      json_report: json_content
    }

    # Attempt upload
    case PrismaticCer.ReportUploader.upload(upload_data) do
      {:ok, response} ->
        IO.puts("✅ Report uploaded successfully!")
        IO.puts("   Upload URL: #{PrismaticCer.ReportUploader.get_url()}")
        IO.puts("   Case ID: #{case_id}")
        if Map.has_key?(response, :body) && is_map(response.body) && Map.has_key?(response.body, "id") do
          IO.puts("   Report ID: #{response.body["id"]}")
        end
        IO.puts("")

      {:error, :missing_api_key} ->
        IO.puts("⚠️  [WARN] Upload failed: CER_UPLOAD_API_KEY not configured")
        IO.puts("   Set CER_UPLOAD_API_KEY environment variable to enable upload")
        IO.puts("")

      {:error, {:missing_fields, fields}} ->
        IO.puts("⚠️  [WARN] Upload failed: Missing required fields: #{inspect(fields)}")
        IO.puts("")

      {:error, {:http_error, status, body}} ->
        IO.puts("⚠️  [WARN] Upload failed with HTTP #{status}")
        IO.puts("   Response: #{inspect(body)}")
        IO.puts("   Audit completed successfully, but upload failed")
        IO.puts("")

      {:error, {:request_failed, reason}} ->
        IO.puts("⚠️  [WARN] Upload failed: Network error")
        IO.puts("   Reason: #{inspect(reason)}")
        IO.puts("   Audit completed successfully, but upload failed")
        IO.puts("")

      {:error, reason} ->
        IO.puts("⚠️  [WARN] Upload failed: #{inspect(reason)}")
        IO.puts("   Audit completed successfully, but upload failed")
        IO.puts("")

      :skipped ->
        # This shouldn't happen since we check enabled?() above, but handle it anyway
        :ok
    end

    # Always return :ok - upload failure doesn't affect audit success
    :ok
  end

  # Helper: Format currency with thousand separators
  defp format_currency(amount) when is_number(amount) do
    amount
    |> to_string()
    |> String.reverse()
    |> String.graphemes()
    |> Enum.chunk_every(3)
    |> Enum.map(&Enum.join/1)
    |> Enum.join(" ")
    |> String.reverse()
  end

  defp format_currency(_), do: "0"
end