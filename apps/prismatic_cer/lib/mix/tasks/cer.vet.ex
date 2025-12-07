NimbleCSV.define(CerVetCSV, separator: ",", escape: "\"")

defmodule Mix.Tasks.Cer.Vet do
  @shortdoc "Vet supplier for CER compliance"

  @moduledoc """
  Mix task for CER supplier vetting from command line.

  ## Usage

      # Basic vetting by ICO
      mix cer.vet 12345678

      # Comprehensive vetting with subsidiaries
      mix cer.vet 12345678 --depth comprehensive --include-subsidiaries

      # Quick vetting (basic checks only)
      mix cer.vet 12345678 --depth basic

      # Output as JSON
      mix cer.vet 12345678 --output json

      # Batch vetting from file
      mix cer.vet --file suppliers.csv --output report.json

  ## Options

      --depth, -d              [DEPRECATED] Vetting depth (ignored - always comprehensive)
      --include-subsidiaries   Include subsidiary companies in analysis
      --output, -o             Output format: text, json, csv (default: text)
      --file, -f               CSV file for batch vetting
      --verbose, -v            Show detailed output
      --quiet, -q              Minimal output

  ## Vetting Depths

  ### Standard (default)
  - ARES registry check
  - Insolvency check (ISIR)
  - Court case search
  - Beneficial owner analysis
  - Execution proceedings
  - Basic financial health

  ### Comprehensive
  - All standard checks
  - Deep financial analysis
  - Subsidiary analysis
  - Media monitoring
  - Extended OSINT checks

  ## Exit Codes

      0 - Vetting completed, supplier is compliant
      1 - Vetting completed, supplier is NOT compliant
      2 - Vetting failed due to invalid input
      3 - Vetting failed due to system error

  ## Examples

      $ mix cer.vet 12345678
      CER Supplier Vetting v2.0
      =========================
      Company: Example s.r.o.
      ICO: 12345678
      Risk Score: 25/100
      Risk Level: LOW
      Compliant: YES

      $ mix cer.vet 12345678 --depth comprehensive --output json
      {"ico":"12345678","company_name":"Example s.r.o.",...}
  """

  use Mix.Task

  @switches [
    depth: :string,
    include_subsidiaries: :boolean,
    output: :string,
    file: :string,
    verbose: :boolean,
    quiet: :boolean,
    help: :boolean
  ]

  @aliases [
    d: :depth,
    o: :output,
    f: :file,
    v: :verbose,
    q: :quiet,
    h: :help
  ]

  @impl Mix.Task
  def run(args) do
    Application.ensure_all_started(:prismatic_cer)

    {opts, args, _invalid} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    cond do
      Keyword.get(opts, :help) ->
        print_help()

      Keyword.get(opts, :file) ->
        run_batch_vetting(Keyword.get(opts, :file), opts)

      length(args) >= 1 ->
        ico = List.first(args)
        run_single_vetting(ico, opts)

      true ->
        Mix.shell().error("Error: ICO is required")
        Mix.shell().error("Usage: mix cer.vet ICO [options]")
        Mix.shell().error("Run 'mix cer.vet --help' for more information")
        exit({:shutdown, 2})
    end
  end

  defp run_single_vetting(ico, opts) do
    vetting_opts = build_vetting_opts(opts)

    case PrismaticCer.vet_supplier(ico, vetting_opts) do
      {:ok, result} ->
        output_result(result, opts)

        if result.compliant do
          exit({:shutdown, 0})
        else
          exit({:shutdown, 1})
        end

      {:error, :invalid_ico} ->
        Mix.shell().error("Error: Invalid ICO format. Must be 8 digits.")
        exit({:shutdown, 2})

      {:error, reason} ->
        Mix.shell().error("Vetting failed: #{inspect(reason)}")
        exit({:shutdown, 3})
    end
  end

  defp run_batch_vetting(file_path, opts) do
    if !File.exists?(file_path) do
      Mix.shell().error("Error: File not found: #{file_path}")
      exit({:shutdown, 2})
    end

    # Parse CSV with headers
    [headers | rows] =
      file_path
      |> File.stream!()
      |> CerVetCSV.parse_stream(skip_headers: false)
      |> Enum.to_list()

    ico_index = Enum.find_index(headers, &(&1 in ["ico", "ICO"]))

    icos =
      if ico_index do
        rows
        |> Enum.map(fn row -> Enum.at(row, ico_index) end)
        |> Enum.filter(& &1)
      else
        Mix.shell().error("Error: CSV must have 'ico' or 'ICO' column")
        exit({:shutdown, 2})
      end

    Mix.shell().info("Vetting #{length(icos)} suppliers...")

    vetting_opts = build_vetting_opts(opts)

    results =
      icos
      |> Task.async_stream(
        fn ico ->
          case PrismaticCer.vet_supplier(ico, vetting_opts) do
            {:ok, result} -> result
            {:error, reason} -> %{ico: ico, error: reason, compliant: false}
          end
        end,
        max_concurrency: 5,
        timeout: 60_000
      )
      |> Enum.map(fn {:ok, result} -> result end)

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

  defp build_vetting_opts(opts) do
    vetting_opts = []

    vetting_opts =
      case Keyword.get(opts, :depth) do
        nil -> vetting_opts
        depth_str ->
          depth = parse_depth(depth_str)
          Keyword.put(vetting_opts, :depth, depth)
      end

    vetting_opts =
      if Keyword.get(opts, :include_subsidiaries) do
        Keyword.put(vetting_opts, :include_subsidiaries, true)
      else
        vetting_opts
      end

    vetting_opts
  end

  defp parse_depth(depth) do
    case String.downcase(depth) do
      "standard" ->
        :standard

      "comprehensive" ->
        :comprehensive

      _ ->
        Mix.shell().error("Invalid depth: #{depth}. Use: standard, comprehensive")
        exit({:shutdown, 2})
    end
  end

  defp output_result(result, opts) do
    format = Keyword.get(opts, :output, "text")

    case format do
      "json" -> output_json(result)
      "csv" -> output_csv([result])
      _ -> output_text(result, opts)
    end
  end

  defp output_batch_results(results, opts) do
    format = Keyword.get(opts, :output, "text")

    case format do
      "json" -> output_json(results)
      "csv" -> output_csv(results)
      _ -> Enum.each(results, &output_text(&1, opts))
    end
  end

  defp output_text(result, opts) do
    quiet = Keyword.get(opts, :quiet)
    verbose = Keyword.get(opts, :verbose)

    if Map.has_key?(result, :error) do
      Mix.shell().error("[ERROR] #{result.ico}: #{inspect(result.error)}")
    else
      if quiet do
        risk_indicator = if result.compliant, do: "[OK]", else: "[!!]"
        Mix.shell().info("#{risk_indicator} #{result.ico} (#{result.company_name}): #{result.risk_level}")
      else
        Mix.shell().info("""

        CER Supplier Vetting v2.0
        =========================
        ICO: #{result.ico}
        Company: #{result.company_name}
        Vetted: #{format_datetime(result.vetted_at)}

        RISK ASSESSMENT
        ---------------
        Risk Score: #{Float.round(result.risk_score * 100, 1)}/100
        Risk Level: #{format_risk_level(result.risk_level)}
        Compliant: #{if result.compliant, do: "YES", else: "NO"}

        COMPANY INFO
        ------------
        Legal Form: #{get_in(result.company_info, [:legal_form, :name]) || "N/A"}
        Status: #{result.company_info.status || "N/A"}
        Founded: #{result.company_info.registration_date || "N/A"}
        Address: #{get_in(result.company_info, [:address, :full_address]) || "N/A"}

        BENEFICIAL OWNERS (#{length(result.beneficial_owners || [])})
        #{format_beneficial_owners(result.beneficial_owners)}

        LEGAL ISSUES (#{length(result.legal_issues || [])})
        #{format_legal_issues(result.legal_issues)}

        FINANCIAL HEALTH
        ----------------
        #{format_financial_health(result.financial_health)}
        """)

        if verbose do
          Mix.shell().info("""

          SOURCES CHECKED
          ---------------
          #{format_sources(result.sources_checked)}

          RECOMMENDATIONS
          ---------------
          #{format_recommendations(result.recommendations)}
          """)
        end
      end
    end
  end

  defp output_json(data) do
    json = Jason.encode!(data, pretty: true)
    Mix.shell().info(json)
  end

  defp output_csv(results) do
    headers = ["ico", "company_name", "risk_score", "risk_level", "compliant", "legal_issues_count", "vetted_at"]
    Mix.shell().info(Enum.join(headers, ","))

    for result <- results do
      if Map.has_key?(result, :error) do
        Mix.shell().info("#{result.ico},ERROR,,,false,0,")
      else
        row = [
          result.ico,
          "\"#{result.company_name}\"",
          Float.round(result.risk_score * 100, 1),
          result.risk_level,
          result.compliant,
          length(result.legal_issues || []),
          format_datetime(result.vetted_at)
        ]

        Mix.shell().info(Enum.join(row, ","))
      end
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

  defp format_beneficial_owners(nil), do: "  No data available"
  defp format_beneficial_owners([]), do: "  No beneficial owners found"

  defp format_beneficial_owners(owners) do
    owners
    |> Enum.with_index(1)
    |> Enum.map_join("\n", fn {owner, idx} ->
      # Support multiple field names for ownership percentage
      share = Map.get(owner, :ownership_percentage) ||
              Map.get(owner, :share) ||
              Map.get(owner, :ownership_share) ||
              "N/A"

      # Format the share value
      formatted_share = case share do
        "N/A" -> "N/A"
        nil -> "N/A"
        val when is_number(val) -> Float.round(val * 1.0, 2)
        val -> val
      end

      "  #{idx}. #{owner.name} (#{formatted_share}%)"
    end)
  end

  defp format_legal_issues(nil), do: "  No legal issues found"
  defp format_legal_issues([]), do: "  No legal issues found"

  defp format_legal_issues(issues) do
    issues
    |> Enum.with_index(1)
    |> Enum.map_join("\n", fn {issue, idx} ->
      severity_icon =
        case Map.get(issue, :severity) do
          :critical -> "[!!]"
          :warning -> "[!]"
          _ -> "[i]"
        end

      "  #{idx}. #{severity_icon} #{issue.type}: #{Map.get(issue, :description) || "No description"}"
    end)
  end

  defp format_financial_health(nil), do: "  No financial data available"

  defp format_financial_health(health) when is_map(health) do
    """
      Status: #{Map.get(health, :status) || "Unknown"}
      Revenue Trend: #{Map.get(health, :revenue_trend) || "N/A"}
      Debt Ratio: #{Map.get(health, :debt_ratio) || "N/A"}
    """
  end

  defp format_financial_health(_), do: "  No financial data available"

  defp format_sources(sources) when is_list(sources) do
    sources
    |> Enum.map(&to_string/1)
    |> Enum.map(&String.replace(&1, "_", " "))
    |> Enum.map_join(", ", &String.capitalize/1)
  end

  defp format_sources(_), do: "N/A"

  defp format_recommendations(nil), do: "  No recommendations"
  defp format_recommendations([]), do: "  No recommendations"

  defp format_recommendations(recs) do
    recs
    |> Enum.with_index(1)
    |> Enum.map_join("\n", fn {rec, idx} -> "  #{idx}. #{rec}" end)
  end

  defp print_help do
    Mix.shell().info(@moduledoc)
  end
end
