#!/usr/bin/env elixir

defmodule LivebookGenerator do
  @moduledoc """
  Generates Livebook (.livemd) files for all 100 UI features.
  """

  @features %{
    # F001-F020: Dashboard & Analytics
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

    # F021-F040: Storage & OSINT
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

    # F041-F060: Extended OSINT & LLM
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

    # F061-F080: Agent, Enterprise & Legal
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

    # F081-F100: Settings & Additional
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
    output_dir = "livebooks/features"
    File.mkdir_p!(output_dir)

    # Skip F001 and F002 as they already exist
    @features
    |> Enum.each(fn {num, meta} ->
      feature_id = String.pad_leading(Integer.to_string(num), 3, "0")
      filename = "f#{feature_id}_#{slugify(meta.name)}.livemd"
      filepath = Path.join(output_dir, filename)

      unless File.exists?(filepath) do
        content = generate_livebook(num, meta)
        File.write!(filepath, content)
        IO.puts("✅ Created: #{filename}")
      else
        IO.puts("⏭️  Skipped: #{filename} (already exists)")
      end
    end)

    IO.puts("\n✨ Livebook generation complete!")
  end

  defp generate_livebook(num, meta) do
    feature_id = "F#{String.pad_leading(Integer.to_string(num), 3, "0")}"
    module_name = Macro.camelize(meta.name)

    """
    # #{feature_id}: #{meta.name}

    ```elixir
    Mix.install([
      {:kino, "~> 0.12"},
      {:vega_lite, "~> 0.1"},
      {:kino_vega_lite, "~> 0.1"}
    ])
    ```

    ## Overview

    This Livebook demonstrates **#{meta.name}** (#{feature_id}) for the Prismatic Platform.

    **Category**: #{String.capitalize(meta.category)}

    **Key Capabilities**:
    * Interactive data visualization
    * Real-time monitoring and updates
    * #{meta.category |> String.capitalize()}-specific analytics
    * Integration with Prismatic Platform features

    ## Setup

    ```elixir
    # Configuration
    config = %{
      api_url: System.get_env("PRISMATIC_API_URL") || "http://localhost:4000",
      feature_id: "#{feature_id}",
      category: "#{meta.category}"
    }

    IO.puts("📊 #{meta.name} - Ready")
    ```

    ## #{module_name} Module

    ```elixir
    defmodule #{module_name} do
      @moduledoc \"\"\"
      #{meta.name} implementation for Livebook.
      \"\"\"

      def generate_sample_data(count \\\\ 50) do
        Enum.map(1..count, fn i ->
          %{
            id: i,
            timestamp: DateTime.add(DateTime.utc_now(), -i * 60, :second),
            value: 50 + :rand.uniform(50),
            status: Enum.random([:active, :idle, :processing])
          }
        end)
      end

      def calculate_metrics(data) do
        %{
          total_count: length(data),
          avg_value: Enum.sum(Enum.map(data, & &1.value)) / max(length(data), 1),
          active_count: Enum.count(data, &(&1.status == :active))
        }
      end
    end
    ```

    ## Data Visualization

    ```elixir
    alias VegaLite, as: Vl

    data = #{module_name}.generate_sample_data(50)

    chart =
      Vl.new(width: 700, height: 400, title: "#{meta.name} - Time Series")
      |> Vl.data_from_values(data)
      |> Vl.mark(:line, point: true)
      |> Vl.encode_field(:x, "timestamp", type: :temporal, title: "Time")
      |> Vl.encode_field(:y, "value", type: :quantitative, title: "Value")
      |> Vl.encode_field(:color, "status", type: :nominal, title: "Status")

    Kino.render(chart)
    ```

    ## Metrics Dashboard

    ```elixir
    metrics = #{module_name}.calculate_metrics(data)

    Kino.Markdown.new(\"\"\"
    ## 📊 #{meta.name} Metrics

    | Metric | Value |
    |--------|-------|
    | **Total Count** | #{"\#{metrics.total_count}"} |
    | **Average Value** | #{"\#{Float.round(metrics.avg_value, 2)}"} |
    | **Active Count** | #{"\#{metrics.active_count}"} |

    ### Status
    ✅ **#{String.upcase(meta.category)} ACTIVE**
    \"\"\")
    ```

    ## Interactive Controls

    ```elixir
    # Create refresh button
    refresh_button = Kino.Control.button("Refresh Data")
    Kino.render(refresh_button)

    Kino.listen(refresh_button, fn _event ->
      new_data = #{module_name}.generate_sample_data(50)
      new_metrics = #{module_name}.calculate_metrics(new_data)
      IO.puts("🔄 Refreshed: Total=#{"\#{new_metrics.total_count}"}, Active=#{"\#{new_metrics.active_count}"}")
    end)

    :listening
    ```

    ## Summary

    This Livebook demonstrates #{meta.name} including:

    * Real-time data visualization
    * Metrics calculation and display
    * Interactive controls
    * #{String.capitalize(meta.category)}-specific functionality

    ## Next Steps

    #{generate_next_steps(num)}

    ## Resources

    * [Prismatic Platform Documentation](../../CLAUDE.md)
    * [#{meta.name} Web Interface](#{generate_route_path(num, meta)})
    * [Kino Documentation](https://hexdocs.pm/kino)
    """
  end

  defp generate_next_steps(num) when num < 100 do
    next_num = num + 1
    next_feature = String.pad_leading(Integer.to_string(next_num), 3, "0")
    next_name = Map.get(@features, next_num, %{name: "Next Feature"}).name |> slugify()

    """
    * Explore [F#{next_feature}: #{@features[next_num].name}](f#{next_feature}_#{next_name}.livemd)
    * View related features in the web interface
    * Customize this Livebook for your use case
    """
  end

  defp generate_next_steps(100) do
    """
    * Review [F001: Real-time System Health Dashboard](f001_system_health_dashboard.livemd)
    * Explore all 100 features in the Prismatic Platform
    * Create custom Livebooks for your workflows
    """
  end

  defp generate_route_path(num, meta) do
    case meta.category do
      "system_health" -> "/system/#{slugify(meta.name)}"
      "analytics" -> "/analytics/#{slugify(meta.name)}"
      "storage" -> "/adapters/#{slugify(meta.name)}"
      "osint" -> "/osint/#{slugify(meta.name)}"
      "llm" -> "/llm/#{slugify(meta.name)}"
      "agent" -> "/agents/#{slugify(meta.name)}"
      "enterprise" -> "/enterprise/#{slugify(meta.name)}"
      "revenue" -> "/enterprise/revenue/#{slugify(meta.name)}"
      "legal" -> "/legal/#{slugify(meta.name)}"
      _ -> "/#{slugify(meta.name)}"
    end
  end

  defp slugify(text) do
    text
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9]+/, "_")
    |> String.trim("_")
  end
end

# Run the generator
LivebookGenerator.generate_all()
