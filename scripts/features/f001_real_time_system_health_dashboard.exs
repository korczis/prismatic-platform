#!/usr/bin/env elixir

defmodule RealtimeSystemHealthDashboardCLI do
  @moduledoc """
  Real-time System Health Dashboard (F001) - CLI Tool

  Category: System_health

  Usage:
    ./real_time_system_health_dashboard.exs [options]

  Options:
    --help, -h              Show this help message
    --api-url URL           Prismatic API URL (default: http://localhost:4000)
    --format FORMAT         Output format: json, table, csv (default: table)
    --limit N               Limit results to N items (default: 10)
  """

  def main(args) do
    {opts, _, _} = OptionParser.parse(args,
      strict: [help: :boolean, api_url: :string, format: :string, limit: :integer],
      aliases: [h: :help]
    )

    if opts[:help] do
      IO.puts(@moduledoc)
      System.halt(0)
    end

    config = %{
      api_url: opts[:api_url] || System.get_env("PRISMATIC_API_URL") || "http://localhost:4000",
      format: opts[:format] || "table",
      limit: opts[:limit] || 10
    }

    run(config)
  end

  defp run(config) do
    IO.puts("\n📊 Real-time System Health Dashboard CLI Tool")
    IO.puts("Category: System_health")
    IO.puts("API URL: #{config.api_url}")
    IO.puts("")

    data = generate_sample_data(config.limit)
    display_data(data, config.format)

    IO.puts("\n✅ Complete")
  rescue
    e ->
      IO.puts("\n❌ Error: #{Exception.message(e)}")
      System.halt(1)
  end

  defp generate_sample_data(limit) do
    Enum.map(1..limit, fn i ->
      %{
        id: i,
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
        value: :rand.uniform(100),
        status: Enum.random(["active", "idle", "processing"]),
        category: "system_health"
      }
    end)
  end

  defp display_data(data, "json") do
    IO.puts(Jason.encode!(data, pretty: true))
  end

  defp display_data(data, "csv") do
    IO.puts("id,timestamp,value,status,category")
    Enum.each(data, fn row ->
      IO.puts("#{row.id},#{row.timestamp},#{row.value},#{row.status},#{row.category}")
    end)
  end

  defp display_data(data, "table") do
    IO.puts(String.duplicate("-", 80))
    IO.puts(String.pad_trailing("ID", 5) <>
            String.pad_trailing("Timestamp", 30) <>
            String.pad_trailing("Value", 10) <>
            String.pad_trailing("Status", 15) <>
            "Category")
    IO.puts(String.duplicate("-", 80))

    Enum.each(data, fn row ->
      IO.puts(String.pad_trailing(to_string(row.id), 5) <>
              String.pad_trailing(row.timestamp, 30) <>
              String.pad_trailing(to_string(row.value), 10) <>
              String.pad_trailing(row.status, 15) <>
              row.category)
    end)

    IO.puts(String.duplicate("-", 80))
    IO.puts("Total: #{length(data)} items")
  end

  defp display_data(_, format) do
    IO.puts("❌ Unknown format: #{format}")
    IO.puts("Valid formats: json, table, csv")
    System.halt(1)
  end
end

RealtimeSystemHealthDashboardCLI.main(System.argv())
