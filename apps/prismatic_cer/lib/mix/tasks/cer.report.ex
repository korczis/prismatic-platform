defmodule Mix.Tasks.Cer.Report do
  @moduledoc """
  Mix task for generating CER compliance reports.

  ## Usage

      # Generate annual CER report
      mix cer.report 12345678 --type cer_annual

      # Generate due diligence report
      mix cer.report 12345678 --type due_diligence

      # Generate employee screening report
      mix cer.report --type employee_screening --period 2025-01-01:2025-12-31

      # Specify output format and path
      mix cer.report 12345678 --type cer_annual --format pdf --output ./reports/

  ## Report Types

      cer_annual          Annual CER compliance report (Law 266/2025)
      nis2_incident       NIS2 incident report (Law 264/2025)
      due_diligence       Supplier due diligence report
      employee_screening  Employee screening summary report
      risk_assessment     Risk assessment report
      monitoring_summary  Monitoring activity summary

  ## Options

      --type, -t       Report type (required)
      --format, -f     Output format: html, pdf, json (default: html)
      --output, -o     Output directory (default: ./priv/reports/)
      --period, -p     Report period: YYYY-MM-DD:YYYY-MM-DD
      --verbose, -v    Include detailed data
      --help, -h       Show this help

  ## Examples

      $ mix cer.report 12345678 --type cer_annual --format pdf
      Generating CER Annual Report for 12345678...
      Report saved: ./priv/reports/12345678/cer_annual_RPT-xxx.pdf

      $ mix cer.report --type employee_screening --period 2025-01-01:2025-06-30
      Generating Employee Screening Report...
      Report saved: ./priv/reports/employee_screening_RPT-xxx.html
  """

  use Mix.Task

  @shortdoc "Generate CER compliance reports"

  @switches [
    type: :string,
    format: :string,
    output: :string,
    period: :string,
    verbose: :boolean,
    help: :boolean
  ]

  @aliases [
    t: :type,
    f: :format,
    o: :output,
    p: :period,
    v: :verbose,
    h: :help
  ]

  @valid_types ~w(cer_annual nis2_incident due_diligence employee_screening risk_assessment monitoring_summary)
  @valid_formats ~w(html pdf json)

  @impl Mix.Task
  def run(args) do
    Application.ensure_all_started(:prismatic_cer)

    {opts, args, _invalid} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    if Keyword.get(opts, :help) do
      print_help()
    else
      run_report(args, opts)
    end
  end

  defp run_report(args, opts) do
    # Validate type
    type = Keyword.get(opts, :type)

    unless type do
      Mix.shell().error("Error: --type is required")
      Mix.shell().error("Valid types: #{Enum.join(@valid_types, ", ")}")
      exit({:shutdown, 2})
    end

    unless type in @valid_types do
      Mix.shell().error("Error: Invalid report type '#{type}'")
      Mix.shell().error("Valid types: #{Enum.join(@valid_types, ", ")}")
      exit({:shutdown, 2})
    end

    # Validate format
    format = Keyword.get(opts, :format, "html")

    unless format in @valid_formats do
      Mix.shell().error("Error: Invalid format '#{format}'")
      Mix.shell().error("Valid formats: #{Enum.join(@valid_formats, ", ")}")
      exit({:shutdown, 2})
    end

    # Parse period
    period = parse_period(Keyword.get(opts, :period))

    # Get ICO if provided
    ico = List.first(args)

    # Validate ICO requirement for certain report types
    if type in ~w(cer_annual due_diligence risk_assessment) and is_nil(ico) do
      Mix.shell().error("Error: ICO is required for #{type} reports")
      exit({:shutdown, 2})
    end

    report_opts = [
      format: String.to_existing_atom(format),
      period: period,
      verbose: Keyword.get(opts, :verbose, false)
    ]

    Mix.shell().info("Generating #{format_type(type)} Report...")

    case generate_report(ico, String.to_existing_atom(type), report_opts) do
      {:ok, report} ->
        output_dir = Keyword.get(opts, :output, "./priv/reports")
        save_report(report, output_dir, opts)

      {:error, reason} ->
        Mix.shell().error("Report generation failed: #{inspect(reason)}")
        exit({:shutdown, 3})
    end
  end

  defp generate_report(nil, type, opts) do
    # Reports that don't require ICO
    PrismaticCer.generate_report(nil, type, opts)
  end

  defp generate_report(ico, type, opts) do
    PrismaticCer.generate_report(ico, type, opts)
  end

  defp save_report(report, output_dir, opts) do
    # Ensure directory exists
    File.mkdir_p!(output_dir)

    format = Keyword.get(opts, :format, "html")
    extension = format_extension(format)

    filename = "#{report.type}_#{report.id}.#{extension}"
    filepath = Path.join(output_dir, filename)

    content = case format do
      "json" -> Jason.encode!(report, pretty: true)
      "html" -> report.content
      "pdf" -> report.content
    end

    File.write!(filepath, content)

    Mix.shell().info("Report saved: #{filepath}")
    Mix.shell().info("")
    Mix.shell().info("Report Summary:")
    Mix.shell().info("  ID: #{report.id}")
    Mix.shell().info("  Type: #{format_type(report.type)}")
    Mix.shell().info("  Generated: #{format_datetime(report.generated_at)}")

    if Map.get(report, :entity_count) do
      Mix.shell().info("  Entities: #{report.entity_count}")
    end

    exit({:shutdown, 0})
  end

  defp parse_period(nil), do: nil

  defp parse_period(period_str) do
    case String.split(period_str, ":") do
      [start_str, end_str] ->
        with {:ok, start_date} <- Date.from_iso8601(start_str),
             {:ok, end_date} <- Date.from_iso8601(end_str) do
          {start_date, end_date}
        else
          _ ->
            Mix.shell().error("Invalid period format. Use: YYYY-MM-DD:YYYY-MM-DD")
            exit({:shutdown, 2})
        end

      _ ->
        Mix.shell().error("Invalid period format. Use: YYYY-MM-DD:YYYY-MM-DD")
        exit({:shutdown, 2})
    end
  end

  defp format_type(type) when is_atom(type), do: format_type(to_string(type))

  defp format_type(type) do
    type
    |> String.replace("_", " ")
    |> String.split()
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end

  defp format_extension("json"), do: "json"
  defp format_extension("html"), do: "html"
  defp format_extension("pdf"), do: "pdf"
  defp format_extension(_), do: "html"

  defp format_datetime(%DateTime{} = dt) do
    Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S")
  end

  defp format_datetime(_), do: "N/A"

  defp print_help do
    Mix.shell().info(@moduledoc)
  end
end
