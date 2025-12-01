NimbleCSV.define(CerCSV, separator: ",", escape: "\"")

defmodule Mix.Tasks.Cer.Screen do
  @shortdoc "Screen employee for CER compliance"

  @moduledoc """
  Mix task for CER employee screening from command line.

  ## Usage

      # Basic screening
      mix cer.screen "Jan Novak"

      # With birth date
      mix cer.screen "Jan Novak" --birth-date 1985-03-15

      # With position and access level
      mix cer.screen "Jan Novak" --position "IT Administrator" --access-level critical

      # With email for OSINT checks
      mix cer.screen "Jan Novak" --email jan.novak@company.cz

      # Full screening with all options
      mix cer.screen "Jan Novak" \\
        --birth-date 1985-03-15 \\
        --position "IT Administrator" \\
        --access-level critical \\
        --email jan.novak@company.cz \\
        --ico 12345678 \\
        --output json

      # Batch screening from CSV file
      mix cer.screen --file employees.csv --output report.json

  ## Options

      --birth-date, -b    Birth date in ISO format (YYYY-MM-DD)
      --position, -p      Job position/title
      --access-level, -a  Access level: basic, elevated, critical (default: basic)
      --email, -e         Email address for OSINT checks
      --ico, -i           Employer company ICO
      --output, -o        Output format: text, json, csv (default: text)
      --file, -f          CSV file for batch screening
      --verbose, -v       Show detailed output including reasoning path
      --quiet, -q         Minimal output (just risk level)

  ## Output Formats

  ### Text (default)
  Human-readable format with risk assessment and findings summary.

  ### JSON
  Machine-readable JSON with full assessment details.

  ### CSV
  Tabular format suitable for spreadsheets.

  ## Exit Codes

      0 - Screening completed successfully, employee is compliant
      1 - Screening completed, employee is NOT compliant (high/critical risk)
      2 - Screening failed due to invalid input
      3 - Screening failed due to system error

  ## Examples

      $ mix cer.screen "Jan Novak"
      CER Employee Screening v2.0
      ===========================
      Name: Jan Novak
      Risk Score: 15/100
      Risk Level: LOW
      Compliant: YES
      Confidence: 87%

      Sources Checked: ISIR, ARES, InfoSoud, SupplierRisk
      Findings: 0

      $ mix cer.screen "Jan Novak" --output json
      {"id":"SCR-xxx","name":"Jan Novak","risk_score":15,...}
  """

  use Mix.Task

  @switches [
    birth_date: :string,
    position: :string,
    access_level: :string,
    email: :string,
    ico: :string,
    output: :string,
    file: :string,
    verbose: :boolean,
    quiet: :boolean,
    help: :boolean
  ]

  @aliases [
    b: :birth_date,
    p: :position,
    a: :access_level,
    e: :email,
    i: :ico,
    o: :output,
    f: :file,
    v: :verbose,
    q: :quiet,
    h: :help
  ]

  @impl Mix.Task
  def run(args) do
    # Start required applications
    Application.ensure_all_started(:prismatic_cer)

    {opts, args, _invalid} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    cond do
      Keyword.get(opts, :help) ->
        print_help()

      Keyword.get(opts, :file) ->
        run_batch_screening(Keyword.get(opts, :file), opts)

      length(args) >= 1 ->
        name = Enum.join(args, " ")
        run_single_screening(name, opts)

      true ->
        Mix.shell().error("Error: Name is required")
        Mix.shell().error("Usage: mix cer.screen \"Employee Name\" [options]")
        Mix.shell().error("Run 'mix cer.screen --help' for more information")
        exit({:shutdown, 2})
    end
  end

  defp run_single_screening(name, opts) do
    params = build_params(name, opts)

    case PrismaticCer.screen_employee(params) do
      {:ok, result} ->
        output_result(result, opts)

        if result.compliant do
          exit({:shutdown, 0})
        else
          exit({:shutdown, 1})
        end

      {:error, reason} ->
        Mix.shell().error("Screening failed: #{inspect(reason)}")
        exit({:shutdown, 2})
    end
  end

  defp run_batch_screening(file_path, opts) do
    if !File.exists?(file_path) do
      Mix.shell().error("Error: File not found: #{file_path}")
      exit({:shutdown, 2})
    end

    # Parse CSV with headers
    [headers | rows] =
      file_path
      |> File.stream!()
      |> CerCSV.parse_stream(skip_headers: false)
      |> Enum.to_list()

    employees =
      Enum.map(rows, fn row ->
        headers |> Enum.zip(row) |> Map.new() |> csv_row_to_params()
      end)

    Mix.shell().info("Screening #{length(employees)} employees...")

    # batch_screen always returns {:ok, results} so we pattern match directly
    {:ok, results} = PrismaticCer.Screening.batch_screen(employees)

    output_batch_results(results, opts)

    compliant_count = Enum.count(results, & &1.compliant)
    non_compliant_count = length(results) - compliant_count

    Mix.shell().info("\nSummary: #{compliant_count} compliant, #{non_compliant_count} non-compliant")

    if non_compliant_count > 0 do
      exit({:shutdown, 1})
    else
      exit({:shutdown, 0})
    end
  end

  defp build_params(name, opts) do
    params = %{name: name}

    params =
      case Keyword.get(opts, :birth_date) do
        nil ->
          params

        birth_date_str ->
          case Date.from_iso8601(birth_date_str) do
            {:ok, date} ->
              Map.put(params, :birth_date, date)

            {:error, _} ->
              Mix.shell().error("Invalid birth date format. Use YYYY-MM-DD")
              exit({:shutdown, 2})
          end
      end

    params =
      case Keyword.get(opts, :position) do
        nil -> params
        position -> Map.put(params, :position, position)
      end

    params =
      case Keyword.get(opts, :access_level) do
        nil -> params
        access_level ->
          level = parse_access_level(access_level)
          Map.put(params, :access_level, level)
      end

    params =
      case Keyword.get(opts, :email) do
        nil -> params
        email -> Map.put(params, :email, email)
      end

    params =
      case Keyword.get(opts, :ico) do
        nil -> params
        ico -> Map.put(params, :ico, ico)
      end

    params
  end

  defp parse_access_level(level) do
    case String.downcase(level) do
      "basic" ->
        :basic

      "elevated" ->
        :elevated

      "critical" ->
        :critical

      _ ->
        Mix.shell().error("Invalid access level: #{level}. Use: basic, elevated, critical")
        exit({:shutdown, 2})
    end
  end

  defp csv_row_to_params(row) do
    params = %{name: row["name"] || row["Name"]}

    params =
      if birth_date = row["birth_date"] || row["Birth Date"] do
        case Date.from_iso8601(birth_date) do
          {:ok, date} -> Map.put(params, :birth_date, date)
          {:error, _} -> params
        end
      else
        params
      end

    params =
      if position = row["position"] || row["Position"] do
        Map.put(params, :position, position)
      else
        params
      end

    params =
      if email = row["email"] || row["Email"] do
        Map.put(params, :email, email)
      else
        params
      end

    params =
      if ico = row["ico"] || row["ICO"] do
        Map.put(params, :ico, ico)
      else
        params
      end

    params =
      if access_level = row["access_level"] || row["Access Level"] do
        level = String.to_existing_atom(String.downcase(access_level))
        Map.put(params, :access_level, level)
      else
        params
      end

    params
  end

  defp output_result(result, opts) do
    format = Keyword.get(opts, :output, "text")

    case format do
      "json" -> output_json(result, opts)
      "csv" -> output_csv([result], opts)
      _ -> output_text(result, opts)
    end
  end

  defp output_batch_results(results, opts) do
    format = Keyword.get(opts, :output, "text")

    case format do
      "json" -> output_json(results, opts)
      "csv" -> output_csv(results, opts)
      _ -> Enum.each(results, &output_text(&1, opts))
    end
  end

  defp output_text(result, opts) do
    quiet = Keyword.get(opts, :quiet)
    verbose = Keyword.get(opts, :verbose)

    if quiet do
      risk_indicator = if result.compliant, do: "[OK]", else: "[!!]"
      Mix.shell().info("#{risk_indicator} #{result.name}: #{result.risk_level}")
    else
      Mix.shell().info("""

      CER Employee Screening v2.0
      ===========================
      ID: #{result.id}
      Name: #{result.name}
      Screened: #{format_datetime(result.screened_at)}

      RISK ASSESSMENT
      ---------------
      Epistemic Score: #{result.epistemic_score}/100
      Risk Level: #{format_risk_level(result.risk_level)}
      Compliant: #{if result.compliant, do: "YES", else: "NO"}
      Confidence: #{format_confidence(result.confidence_level)}

      SOURCES CHECKED
      ---------------
      #{format_sources(result.sources_checked)}

      FINDINGS (#{length(result.findings)})
      #{format_findings_header()}
      #{format_findings(result.findings)}
      """)

      if verbose and result.epistemic_assessment do
        Mix.shell().info("""

        EPISTEMIC REASONING PATH
        ------------------------
        #{format_reasoning_path(result.epistemic_assessment.reasoning_path)}

        EVIDENCE NODES
        --------------
        #{format_evidence_nodes(result.epistemic_assessment.evidence_nodes)}
        """)
      end
    end
  end

  defp output_json(result, _opts) when is_map(result) do
    json = Jason.encode!(result, pretty: true)
    Mix.shell().info(json)
  end

  defp output_json(results, _opts) when is_list(results) do
    json = Jason.encode!(results, pretty: true)
    Mix.shell().info(json)
  end

  defp output_csv(results, _opts) do
    headers = ["id", "name", "risk_score", "risk_level", "compliant", "confidence", "findings_count", "screened_at"]

    Mix.shell().info(Enum.join(headers, ","))

    for result <- results do
      row = [
        result.id,
        "\"#{result.name}\"",
        result.epistemic_score || result.risk_score,
        result.risk_level,
        result.compliant,
        Float.round((result.confidence_level || 0.0) * 100, 1),
        length(result.findings),
        format_datetime(result.screened_at)
      ]

      Mix.shell().info(Enum.join(row, ","))
    end
  end

  defp format_datetime(%DateTime{} = dt) do
    Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S")
  end

  defp format_datetime(_), do: "N/A"

  defp format_risk_level(level) do
    case level do
      :minimal -> "MINIMAL"
      :low -> "LOW"
      :medium -> "MEDIUM"
      :high -> "HIGH [!]"
      :critical -> "CRITICAL [!!]"
      _ -> level |> to_string() |> String.upcase()
    end
  end

  defp format_confidence(nil), do: "N/A"
  defp format_confidence(conf) when is_float(conf), do: "#{Float.round(conf * 100, 1)}%"
  defp format_confidence(conf), do: "#{conf}%"

  defp format_sources(sources) when is_list(sources) do
    Enum.map_join(sources, ", ", &format_source/1)
  end

  defp format_sources(_), do: "N/A"

  defp format_source(source) when is_atom(source) do
    source
    |> to_string()
    |> String.replace("_", " ")
    |> String.split()
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp format_source(source), do: to_string(source)

  defp format_findings_header do
    if Mix.shell().info("") do
      ""
    else
      ""
    end
  end

  defp format_findings([]), do: "  No findings"

  defp format_findings(findings) do
    findings
    |> Enum.with_index(1)
    |> Enum.map_join("\n", fn {finding, idx} ->
      severity_icon =
        case finding.severity do
          :critical -> "[!!]"
          :warning -> "[!]"
          :info -> "[i]"
          _ -> "[-]"
        end

      "  #{idx}. #{severity_icon} [#{finding.source}] #{finding.type}: #{Map.get(finding, :description) || "No description"}"
    end)
  end

  defp format_reasoning_path(nil), do: "  No reasoning path available"
  defp format_reasoning_path([]), do: "  No reasoning steps"

  defp format_reasoning_path(steps) do
    Enum.map_join(steps, "\n\n", fn step ->
      "  Step #{step.step_number}: #{step.action}\n    -> #{step.conclusion}"
    end)
  end

  defp format_evidence_nodes(nil), do: "  No evidence nodes"
  defp format_evidence_nodes([]), do: "  No evidence nodes"

  defp format_evidence_nodes(nodes) do
    Enum.map_join(nodes, "\n", fn node ->
      """
        Source: #{node.source}
        Type: #{node.evidence_type}
        Confidence: #{Float.round(node.confidence * 100, 1)}%
        Weight: #{Float.round(node.weight * 100, 1)}%
        Reasoning: #{node.reasoning}
      """
    end)
  end

  defp print_help do
    Mix.shell().info(@moduledoc)
  end
end
