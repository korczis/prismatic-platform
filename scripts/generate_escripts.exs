#!/usr/bin/env elixir

defmodule EscriptGenerator do
  @moduledoc """
  Generates executable escript (.exs) files for all 100 UI features.
  """

  # Reuse the same feature metadata as Livebook generator
  @features %{
    1 => %{name: "Real-time System Health Dashboard", category: "system_health"},
    2 => %{name: "Business Intelligence Analytics", category: "analytics"},
    3 => %{name: "CPU Health Monitoring", category: "system_health"},
    4 => %{name: "Performance Analytics Dashboard", category: "analytics"},
    5 => %{name: "Real-time Operations Metrics", category: "metrics"},
    6 => %{name: "System Health Indicators", category: "system_health"},
    7 => %{name: "Real-time Chart Integration", category: "visualization"},
    8 => %{name: "Memory Health Monitoring", category: "system_health"},
    9 => %{name: "Storage Health Monitoring", category: "system_health"},
    10 => %{name: "Network Health Monitoring", category: "system_health"},
    11 => %{name: "Operations Per Second Analytics", category: "analytics"},
    12 => %{name: "Latency Distribution Analytics", category: "analytics"},
    13 => %{name: "Throughput Analytics", category: "analytics"},
    14 => %{name: "Active Adapters Display", category: "adapters"},
    15 => %{name: "Error Rate Analytics", category: "analytics"},
    16 => %{name: "Process Health Monitoring", category: "system_health"},
    17 => %{name: "Database Health Monitoring", category: "system_health"},
    18 => %{name: "Cache Performance Analytics", category: "analytics"},
    19 => %{name: "Top Performers Display", category: "metrics"},
    20 => %{name: "Historical Trends Analytics", category: "analytics"},
    21 => %{name: "ETS Cache Dashboard", category: "storage"},
    22 => %{name: "PostgreSQL Adapter Dashboard", category: "storage"},
    23 => %{name: "Meilisearch Adapter Dashboard", category: "storage"},
    24 => %{name: "KuzuDB Adapter Dashboard", category: "storage"},
    25 => %{name: "Redis Adapter Dashboard", category: "storage"},
    26 => %{name: "Storage Adapter Health Monitoring", category: "storage"},
    27 => %{name: "Adapter Performance Metrics", category: "storage"},
    28 => %{name: "Storage Configuration Manager", category: "storage"},
    29 => %{name: "Data Migration Dashboard", category: "storage"},
    30 => %{name: "Storage Capacity Planning", category: "storage"},
    31 => %{name: "Backup Management", category: "storage"},
    32 => %{name: "Replication Monitor", category: "storage"},
    33 => %{name: "Storage Analytics", category: "storage"},
    34 => %{name: "Query Performance Analyzer", category: "storage"},
    35 => %{name: "Storage Optimization Tools", category: "storage"},
    36 => %{name: "OSINT Investigation Dashboard", category: "osint"},
    37 => %{name: "Email Investigation", category: "osint"},
    38 => %{name: "Person Profile OSINT", category: "osint"},
    39 => %{name: "Relationship Graph", category: "osint"},
    40 => %{name: "Investigation Timeline", category: "osint"},
    41 => %{name: "OSINT Reports Dashboard", category: "osint"},
    42 => %{name: "Google Dorking Interface", category: "osint"},
    43 => %{name: "Dark Web Intelligence", category: "osint"},
    44 => %{name: "Social Intelligence", category: "osint"},
    45 => %{name: "Facebook Intelligence", category: "osint"},
    46 => %{name: "Financial Intelligence", category: "osint"},
    47 => %{name: "Link Analysis", category: "osint"},
    48 => %{name: "OSINT Graph Visualization", category: "osint"},
    49 => %{name: "OSINT Investigation Dashboard Extended", category: "osint"},
    50 => %{name: "Czech Legal OSINT", category: "osint"},
    51 => %{name: "EU OSINT Providers", category: "osint"},
    52 => %{name: "OSINT Analysis Tools", category: "osint"},
    53 => %{name: "Due Diligence Dashboard", category: "osint"},
    54 => %{name: "Browser Integration", category: "osint"},
    55 => %{name: "OSINT Search Platform", category: "osint"},
    56 => %{name: "LLM Hub", category: "llm"},
    57 => %{name: "Prompt Library", category: "llm"},
    58 => %{name: "Prompt IDE", category: "llm"},
    59 => %{name: "LLM IDE", category: "llm"},
    60 => %{name: "Transcript Viewer", category: "llm"},
    61 => %{name: "Agent Coordination", category: "agent"},
    62 => %{name: "Agent Management", category: "agent"},
    63 => %{name: "Agent Monitoring", category: "agent"},
    64 => %{name: "Agent Registry", category: "agent"},
    65 => %{name: "Agent Performance Analytics", category: "agent"},
    66 => %{name: "Enterprise Intelligence", category: "enterprise"},
    67 => %{name: "Enterprise Financial", category: "enterprise"},
    68 => %{name: "Enterprise Market Analysis", category: "enterprise"},
    69 => %{name: "Enterprise Risk", category: "enterprise"},
    70 => %{name: "Enterprise Consolidation", category: "enterprise"},
    71 => %{name: "Enterprise Dependencies", category: "enterprise"},
    72 => %{name: "Revenue Analytics", category: "revenue"},
    73 => %{name: "Revenue Channels", category: "revenue"},
    74 => %{name: "Revenue Cohorts", category: "revenue"},
    75 => %{name: "Revenue Forecasting", category: "revenue"},
    76 => %{name: "Legal Cases", category: "legal"},
    77 => %{name: "Legal Documents", category: "legal"},
    78 => %{name: "Legal Compliance", category: "legal"},
    79 => %{name: "Legal Performance Analytics", category: "legal"},
    80 => %{name: "Revenue Metrics", category: "revenue"},
    81 => %{name: "Revenue Streams", category: "revenue"},
    82 => %{name: "Operations Dashboard", category: "operations"},
    83 => %{name: "Inspector Tool", category: "tools"},
    84 => %{name: "Blackboard System", category: "knowledge"},
    85 => %{name: "Blackboard Frames", category: "knowledge"},
    86 => %{name: "Security Settings", category: "settings"},
    87 => %{name: "System Settings", category: "settings"},
    88 => %{name: "User Management", category: "settings"},
    89 => %{name: "Flowbite Components", category: "ui"},
    90 => %{name: "Blackboard Documentation", category: "knowledge"},
    91 => %{name: "Landing Page", category: "ui"},
    92 => %{name: "Migration Management", category: "operations"},
    93 => %{name: "Analytics Operations", category: "analytics"},
    94 => %{name: "Multiple Dashboard Views", category: "ui"},
    95 => %{name: "Real-time Collaboration", category: "collaboration"},
    96 => %{name: "Data Export", category: "tools"},
    97 => %{name: "Search Functionality", category: "tools"},
    98 => %{name: "Notifications System", category: "system"},
    99 => %{name: "Audit Logging", category: "system"},
    100 => %{name: "API Documentation", category: "documentation"}
  }

  def generate_all do
    output_dir = "scripts/features"
    File.mkdir_p!(output_dir)

    @features
    |> Enum.each(fn {num, meta} ->
      feature_id = String.pad_leading(Integer.to_string(num), 3, "0")
      filename = "f#{feature_id}_#{slugify(meta.name)}.exs"
      filepath = Path.join(output_dir, filename)

      unless File.exists?(filepath) do
        content = generate_escript(num, meta)
        File.write!(filepath, content)
        File.chmod!(filepath, 0o755)  # Make executable
        IO.puts("✅ Created: #{filename}")
      else
        IO.puts("⏭️  Skipped: #{filename} (already exists)")
      end
    end)

    IO.puts("\n✨ Escript generation complete!")
  end

  defp generate_escript(num, meta) do
    feature_id = "F#{String.pad_leading(Integer.to_string(num), 3, "0")}"
    module_name = meta.name
      |> String.replace(~r/[^a-zA-Z0-9\s]/, "")
      |> String.split()
      |> Enum.map(&String.capitalize/1)
      |> Enum.join()

    """
    #!/usr/bin/env elixir

    defmodule #{module_name}CLI do
      @moduledoc \"\"\"
      #{meta.name} (#{feature_id}) - CLI Tool

      Category: #{String.capitalize(meta.category)}

      Usage:
        ./#{slugify(meta.name)}.exs [options]

      Options:
        --help, -h              Show this help message
        --api-url URL           Prismatic API URL (default: http://localhost:4000)
        --format FORMAT         Output format: json, table, csv (default: table)
        --limit N               Limit results to N items (default: 10)
      \"\"\"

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
        IO.puts("\\n📊 #{meta.name} CLI Tool")
        IO.puts("Category: #{String.capitalize(meta.category)}")
        IO.puts("API URL: \#{config.api_url}")
        IO.puts("")

        data = generate_sample_data(config.limit)
        display_data(data, config.format)

        IO.puts("\\n✅ Complete")
      rescue
        e ->
          IO.puts("\\n❌ Error: \#{Exception.message(e)}")
          System.halt(1)
      end

      defp generate_sample_data(limit) do
        Enum.map(1..limit, fn i ->
          %{
            id: i,
            timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
            value: :rand.uniform(100),
            status: Enum.random(["active", "idle", "processing"]),
            category: "#{meta.category}"
          }
        end)
      end

      defp display_data(data, "json") do
        IO.puts(Jason.encode!(data, pretty: true))
      end

      defp display_data(data, "csv") do
        IO.puts("id,timestamp,value,status,category")
        Enum.each(data, fn row ->
          IO.puts("\#{row.id},\#{row.timestamp},\#{row.value},\#{row.status},\#{row.category}")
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
        IO.puts("Total: \#{length(data)} items")
      end

      defp display_data(_, format) do
        IO.puts("❌ Unknown format: \#{format}")
        IO.puts("Valid formats: json, table, csv")
        System.halt(1)
      end
    end

    #{module_name}CLI.main(System.argv())
    """
  end

  defp slugify(text) do
    text
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9]+/, "_")
    |> String.trim("_")
  end
end

# Run the generator
EscriptGenerator.generate_all()
