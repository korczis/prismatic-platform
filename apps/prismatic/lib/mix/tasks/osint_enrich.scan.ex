defmodule Mix.Tasks.OsintEnrich.Scan do
  use Mix.Task

  @shortdoc "Scans OSINT source directory and creates inventory for enrichment"

  @moduledoc """
  Scans the OSINT source directory tree and creates an inventory report for enrichment.

  ## Usage

      mix osint_enrich.scan
      mix osint_enrich.scan --format json
      mix osint_enrich.scan --export report.json

  ## Options

      --format FORMAT    Output format: table, json, or detailed (default: table)
      --export FILE      Export inventory to JSON file
      --quality LEVEL    Filter by quality: stub, incomplete, complete, high_quality
      --country CODE     Filter by country code
  """

  alias Prismatic.OSINT.Enrichment.Orchestrator

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    Mix.Task.run("app.start")

    {opts, _, _} =
      OptionParser.parse(args,
        switches: [format: :string, export: :string, quality: :string, country: :string],
        aliases: [f: :format, e: :export, q: :quality, c: :country]
      )

    format = Keyword.get(opts, :format, "table")
    export_file = Keyword.get(opts, :export)
    quality_filter = Keyword.get(opts, :quality)
    country_filter = Keyword.get(opts, :country)

    Mix.shell().info("Scanning OSINT source directory...")

    inventory = Orchestrator.scan()

    # Apply filters
    files =
      inventory.files
      |> apply_quality_filter(quality_filter)
      |> apply_country_filter(country_filter)

    filtered_inventory = %{inventory | files: files, total_count: length(files)}

    # Display results
    case format do
      "json" -> display_json(filtered_inventory)
      "detailed" -> display_detailed(filtered_inventory)
      _ -> display_table(filtered_inventory)
    end

    # Export if requested
    if export_file do
      export_inventory(filtered_inventory, export_file)
    end
  end

  defp apply_quality_filter(files, nil), do: files

  defp apply_quality_filter(files, quality) do
    quality_atom = String.to_existing_atom(quality)
    Enum.filter(files, &(&1.quality == quality_atom))
  end

  defp apply_country_filter(files, nil), do: files

  defp apply_country_filter(files, country) do
    Enum.filter(files, &(&1.country == country))
  end

  defp display_table(inventory) do
    Mix.shell().info("""

    ╔════════════════════════════════════════════════════════════════╗
    ║           OSINT Source Directory Inventory Report              ║
    ╚════════════════════════════════════════════════════════════════╝

    Total Files:        #{inventory.total_count}
    Total Size:         #{inventory.total_size_mb} MB

    Quality Distribution:
      • Stubs:          #{inventory.stub_count} (#{percentage(inventory.stub_count, inventory.total_count)}%)
      • Incomplete:     #{inventory.incomplete_count} (#{percentage(inventory.incomplete_count, inventory.total_count)}%)
      • Complete:       #{inventory.complete_count} (#{percentage(inventory.complete_count, inventory.total_count)}%)
      • High Quality:   #{inventory.high_quality_count} (#{percentage(inventory.high_quality_count, inventory.total_count)}%)

    Countries (#{length(inventory.countries)}):
      #{Enum.join(inventory.countries, ", ")}

    Categories (#{length(inventory.categories)}):
      #{Enum.join(inventory.categories, ", ")}

    Scan Duration:      #{inventory.scan_duration_ms}ms
    Scanned At:         #{inventory.scanned_at}
    """)
  end

  defp display_json(inventory) do
    Mix.shell().info(Jason.encode!(inventory, pretty: true))
  end

  defp display_detailed(inventory) do
    display_table(inventory)

    Mix.shell().info("\n═══ Quality Breakdown by Country ═══\n")

    inventory.files
    |> Enum.group_by(& &1.country)
    |> Enum.sort()
    |> Enum.each(fn {country, files} ->
      quality_dist =
        files
        |> Enum.group_by(& &1.quality)
        |> Enum.map(fn {quality, files} -> {quality, length(files)} end)
        |> Map.new()

      Mix.shell().info("""
      #{country}: #{length(files)} files
        Stubs: #{Map.get(quality_dist, :stub, 0)}, Incomplete: #{Map.get(quality_dist, :incomplete, 0)}, Complete: #{Map.get(quality_dist, :complete, 0)}, High Quality: #{Map.get(quality_dist, :high_quality, 0)}
      """)
    end)
  end

  defp export_inventory(inventory, file_path) do
    case Jason.encode(inventory, pretty: true) do
      {:ok, json} ->
        File.write!(file_path, json)
        Mix.shell().info("\n✓ Inventory exported to: #{file_path}")

      {:error, reason} ->
        Mix.shell().error("Failed to export inventory: #{inspect(reason)}")
    end
  end

  defp percentage(count, total) when total > 0, do: Float.round(count / total * 100, 1)
  defp percentage(_count, _total), do: 0.0
end
