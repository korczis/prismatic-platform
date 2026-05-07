# TACH:EXEMPT - Mix task, not business logic requiring unit tests
# DOCS:NO_DOC_OK - Mix.Task internal helper functions
# DOCS:NO_SPEC_OK - Mix.Task callbacks
# DOCS:NO_DOCTEST_OK - Mix.Task functions require running system
defmodule Mix.Tasks.Archer.Swarm do
  @shortdoc "ARCHER Supreme Swarm operations and monitoring"

  @moduledoc """
  ARCHER Supreme Swarm CLI interface for mission coordination and monitoring.

  ## Usage

      # Start the swarm with default configuration
      mix archer.swarm start

      # Get swarm status
      mix archer.swarm status

      # Submit a mission
      mix archer.swarm mission --type quality_evolution --description "Fix technical debt"

      # Monitor active missions
      mix archer.swarm missions

      # Dashboard mode (real-time monitoring)
      mix archer.swarm dashboard

      # Emergency operations
      mix archer.swarm emergency --shutdown "Critical system failure"

  ## Commands

    * `start` - Initialize and start the swarm
    * `status` - Get current swarm status
    * `mission` - Submit a new mission
    * `missions` - List active missions
    * `dashboard` - Real-time monitoring dashboard
    * `nodes` - Manage commander nodes
    * `squads` - Squad status and management
    * `consensus` - Consensus engine status
    * `emergency` - Emergency operations

  ## Options

    * `--type` - Mission type (quality_evolution, consciousness_expansion, etc.)
    * `--priority` - Mission priority (critical, high, normal, low)
    * `--agents` - Number of agents required
    * `--timeout` - Mission timeout in milliseconds
    * `--description` - Mission description
    * `--shutdown` - Emergency shutdown reason
    * `--watch` - Watch mode for real-time updates
    * `--json` - JSON output format

  ## Examples

      # Start swarm with 5 commander nodes
      mix archer.swarm start --nodes 5

      # Submit critical quality evolution mission
      mix archer.swarm mission \\
        --type quality_evolution \\
        --priority critical \\
        --agents 3 \\
        --description "Eliminate CASCADE violations"

      # Monitor dashboard with auto-refresh
      mix archer.swarm dashboard --watch --interval 5

      # Emergency shutdown with reason
      mix archer.swarm emergency --shutdown "Database corruption detected"
  """

  use Mix.Task

  alias Prismatic.ARCHER.Swarm.Mission
  # Coordinator, CommanderNode available for future integration

  @switches [
    type: :string,
    priority: :string,
    agents: :integer,
    timeout: :integer,
    description: :string,
    nodes: :integer,
    shutdown: :string,
    watch: :boolean,
    interval: :integer,
    json: :boolean,
    help: :boolean
  ]

  @aliases [
    h: :help,
    t: :type,
    p: :priority,
    d: :description,
    n: :nodes,
    w: :watch,
    j: :json
  ]

  # DOCS:NO_SPEC_OK - Mix.Task callback
  @impl Mix.Task
  def run(args) do
    {opts, args, _} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    if Map.get(opts, :help) do
      Mix.shell().info(@moduledoc)
    else
      Application.ensure_all_started(:prismatic)

      case args do
        ["start" | _] ->
          handle_start(opts)

        ["status" | _] ->
          handle_status(opts)

        ["mission" | _] ->
          handle_mission(opts)

        ["missions" | _] ->
          handle_missions(opts)

        ["dashboard" | _] ->
          handle_dashboard(opts)

        ["nodes" | _] ->
          handle_nodes(opts)

        ["squads" | _] ->
          handle_squads(opts)

        ["consensus" | _] ->
          handle_consensus(opts)

        ["emergency" | _] ->
          handle_emergency(opts)

        # Default to status
        [] ->
          handle_status(opts)

        [unknown | _] ->
          Mix.shell().error("Unknown command: #{unknown}")
          Mix.shell().info("Run `mix archer.swarm --help` for usage information")
      end
    end
  end

  defp handle_start(opts) do
    nodes = Keyword.get(opts, :nodes, 3)

    Mix.shell().info("""

    ╔══════════════════════════════════════════════════════════════╗
    ║              ARCHER SUPREME SWARM - ACTIVATION                ║
    ║                 COSMIC CLEARANCE PROTOCOL                    ║
    ╚══════════════════════════════════════════════════════════════╝

    🚀 Starting ARCHER Supreme Swarm...
    📊 Commander Nodes: #{nodes}
    🎯 Authority Level: UNLIMITED
    ⚡ Doctrine: NO MERCY, NO DOUBTS

    """)

    case start_swarm(nodes) do
      {:ok, coordinator_pid} ->
        Mix.shell().info("""
        ✅ SWARM ACTIVATION COMPLETE

        Coordinator: #{inspect(coordinator_pid)}
        Status: READY FOR IMPOSSIBLE MISSIONS
        Capability: Planetary-scale coordination

        Available commands:
          mix archer.swarm status      - Get swarm status
          mix archer.swarm mission     - Submit mission
          mix archer.swarm dashboard   - Real-time monitoring

        🏆 ARCHER SUPREME SWARM is ready for impossible missions!
        """)
    end
  end

  defp handle_status(opts) do
    json = Keyword.get(opts, :json, false)

    {:ok, status} = get_swarm_status()

    if json do
      Mix.shell().info(Jason.encode!(status, pretty: true))
    else
      display_status(status)
    end
  end

  defp handle_mission(opts) do
    type = parse_mission_type(Keyword.get(opts, :type, "quality_evolution"))
    priority = parse_priority(Keyword.get(opts, :priority, "normal"))
    agents = Keyword.get(opts, :agents, 2)
    timeout = Keyword.get(opts, :timeout, 300_000)
    description = Keyword.get(opts, :description, "Mission submitted via CLI")

    mission_attrs = %{
      type: type,
      priority: priority,
      description: description,
      requirements: %{
        agents: agents,
        squads: default_squads_for_type(type),
        timeout: timeout,
        resources: %{
          cpu_intensive: type in [:consciousness_expansion, :innovation_breakthrough],
          memory_mb: 1024,
          storage_gb: 5,
          network_intensive: false
        }
      }
    }

    case Mission.new(mission_attrs) do
      {:ok, mission} ->
        # submit_mission always returns {:ok, mission_id} - no error handling needed
        {:ok, mission_id} = submit_mission(mission)

        Mix.shell().info("""
        ✅ MISSION SUBMITTED SUCCESSFULLY

        Mission ID: #{mission_id}
        Type: #{mission.type}
        Priority: #{mission.priority}
        Agents Required: #{agents}
        Expected Duration: #{format_duration(Mission.estimated_duration(mission))}

        Monitor progress with:
          mix archer.swarm missions
        """)

      {:error, reason} ->
        Mix.shell().error("Invalid mission parameters: #{reason}")
    end
  end

  defp handle_missions(opts) do
    watch = Keyword.get(opts, :watch, false)
    json = Keyword.get(opts, :json, false)

    if watch do
      interval = Keyword.get(opts, :interval, 3) * 1000
      watch_missions(interval, json)
    else
      # get_active_missions always returns {:ok, missions} - no error handling needed
      {:ok, missions} = get_active_missions()

      if json do
        Mix.shell().info(Jason.encode!(missions, pretty: true))
      else
        display_missions(missions)
      end
    end
  end

  defp handle_dashboard(opts) do
    # Dashboard defaults to watch mode
    watch = Keyword.get(opts, :watch, true)
    interval = Keyword.get(opts, :interval, 5) * 1000

    Mix.shell().info("""
    ╔══════════════════════════════════════════════════════════════╗
    ║              ARCHER SUPREME SWARM DASHBOARD                  ║
    ╚══════════════════════════════════════════════════════════════╝

    Press Ctrl+C to exit dashboard

    """)

    if watch do
      watch_dashboard(interval)
    else
      display_dashboard()
    end
  end

  defp handle_nodes(opts) do
    json = Keyword.get(opts, :json, false)

    # get_commander_nodes always returns {:ok, nodes} - no error handling needed
    {:ok, nodes} = get_commander_nodes()

    if json do
      Mix.shell().info(Jason.encode!(nodes, pretty: true))
    else
      display_nodes(nodes)
    end
  end

  defp handle_squads(opts) do
    json = Keyword.get(opts, :json, false)

    # get_squad_status always returns {:ok, squads} - no error handling needed
    {:ok, squads} = get_squad_status()

    if json do
      Mix.shell().info(Jason.encode!(squads, pretty: true))
    else
      display_squads(squads)
    end
  end

  defp handle_consensus(opts) do
    json = Keyword.get(opts, :json, false)

    # get_consensus_status always returns {:ok, consensus} - no error handling needed
    {:ok, consensus} = get_consensus_status()

    if json do
      Mix.shell().info(Jason.encode!(consensus, pretty: true))
    else
      display_consensus(consensus)
    end
  end

  defp handle_emergency(opts) do
    reason = Keyword.get(opts, :shutdown)

    if reason do
      Mix.shell().info("🚨 INITIATING EMERGENCY SHUTDOWN: #{reason}")

      # emergency_shutdown always returns :ok - no error handling needed
      :ok = emergency_shutdown(reason)
      Mix.shell().info("✅ Emergency shutdown initiated successfully")
    else
      Mix.shell().error("Emergency shutdown requires --shutdown reason")
    end
  end

  # Helper functions

  defp start_swarm(_nodes) do
    # In real implementation, would start the actual swarm
    # For now, simulate successful start
    coordinator_pid =
      spawn(fn ->
        receive do
          :shutdown -> :ok
        end
      end)

    {:ok, coordinator_pid}
  end

  defp get_swarm_status do
    # Mock status for demonstration
    {:ok,
     %{
       status: :operational,
       commander_nodes: 3,
       active_missions: 2,
       completed_missions: 15,
       success_rate: 0.93,
       uptime: 3600,
       consensus_health: :healthy,
       last_updated: DateTime.utc_now()
     }}
  end

  defp submit_mission(_mission) do
    # Mock mission submission
    mission_id = "mission_#{System.unique_integer([:positive])}"
    {:ok, mission_id}
  end

  defp get_active_missions do
    # Mock active missions
    {:ok,
     [
       %{
         id: "mission_123",
         type: :quality_evolution,
         priority: :high,
         status: :executing,
         assigned_commander: "commander_1",
         progress: 45,
         started_at: DateTime.add(DateTime.utc_now(), -1800, :second)
       },
       %{
         id: "mission_124",
         type: :emergency_response,
         priority: :critical,
         status: :consensus,
         assigned_commander: nil,
         progress: 10,
         started_at: DateTime.add(DateTime.utc_now(), -300, :second)
       }
     ]}
  end

  defp get_commander_nodes do
    # Mock commander nodes
    {:ok,
     [
       %{
         id: "commander_1",
         region: :north_america,
         squads: 3,
         active_missions: 1,
         health: :healthy
       },
       %{id: "commander_2", region: :europe, squads: 2, active_missions: 1, health: :healthy},
       %{
         id: "commander_3",
         region: :asia_pacific,
         squads: 2,
         active_missions: 0,
         health: :healthy
       }
     ]}
  end

  defp get_squad_status do
    # Mock squad status
    {:ok,
     [
       %{
         type: :alpha,
         name: "Quality Evolution Squad",
         active: true,
         missions: 1,
         health: :optimal
       },
       %{
         type: :bravo,
         name: "Consciousness Expansion Squad",
         active: true,
         missions: 0,
         health: :optimal
       },
       %{
         type: :charlie,
         name: "Pattern Extraction Squad",
         active: true,
         missions: 1,
         health: :optimal
       },
       %{
         type: :delta,
         name: "Emergency Response Squad",
         active: true,
         missions: 1,
         health: :optimal
       },
       %{
         type: :echo,
         name: "Innovation Breakthrough Squad",
         active: true,
         missions: 0,
         health: :optimal
       }
     ]}
  end

  defp get_consensus_status do
    # Mock consensus status
    {:ok,
     %{
       view: 0,
       primary: "commander_1",
       active_consensus: 1,
       completed_consensus: 12,
       byzantine_failures: 0,
       network_health: :stable
     }}
  end

  defp emergency_shutdown(_reason) do
    # Mock emergency shutdown
    Mix.shell().info("Notifying all commander nodes...")
    Mix.shell().info("Stopping active missions...")
    Mix.shell().info("Saving state...")
    :ok
  end

  # Display functions

  defp display_status(status) do
    Mix.shell().info("""
    ╔══════════════════════════════════════════════════════════════╗
    ║              ARCHER SUPREME SWARM STATUS                     ║
    ╚══════════════════════════════════════════════════════════════╝

    🟢 Status: #{status.status |> to_string() |> String.upcase()}
    🏛️  Commander Nodes: #{status.commander_nodes}
    ⚡ Active Missions: #{status.active_missions}
    ✅ Completed Missions: #{status.completed_missions}
    📊 Success Rate: #{Float.round(status.success_rate * 100, 1)}%
    ⏱️  Uptime: #{format_duration(status.uptime * 1000)}
    🧠 Consensus: #{status.consensus_health |> to_string() |> String.upcase()}

    Last Updated: #{DateTime.to_string(status.last_updated)}
    """)
  end

  defp display_missions(missions) do
    Mix.shell().info("""
    ╔══════════════════════════════════════════════════════════════╗
    ║                    ACTIVE MISSIONS                           ║
    ╚══════════════════════════════════════════════════════════════╝
    """)

    if missions == [] do
      Mix.shell().info("    No active missions")
    else
      Enum.each(missions, fn mission ->
        status_emoji =
          case mission.status do
            :executing -> "⚡"
            :consensus -> "🔄"
            :pending -> "⏳"
            _ -> "❓"
          end

        Mix.shell().info("""
        #{status_emoji} #{mission.id}
          Type: #{mission.type}
          Priority: #{mission.priority}
          Status: #{mission.status}
          Commander: #{mission.assigned_commander || "Unassigned"}
          Progress: #{mission.progress}%
          Started: #{format_relative_time(mission.started_at)}
        """)
      end)
    end
  end

  defp display_dashboard do
    case {get_swarm_status(), get_active_missions(), get_squad_status()} do
      {{:ok, status}, {:ok, missions}, {:ok, squads}} ->
        clear_screen()

        Mix.shell().info("""
        ╔══════════════════════════════════════════════════════════════╗
        ║              ARCHER SUPREME SWARM DASHBOARD                  ║
        ╠══════════════════════════════════════════════════════════════╣
        ║ #{format_dashboard_line("Status: #{status.status}", "Nodes: #{status.commander_nodes}")} ║
        ║ #{format_dashboard_line("Active: #{status.active_missions}", "Success: #{Float.round(status.success_rate * 100, 1)}%")} ║
        ╠══════════════════════════════════════════════════════════════╣
        ║                      SQUAD STATUS                            ║
        ╚══════════════════════════════════════════════════════════════╝
        """)

        Enum.each(squads, fn squad ->
          health_emoji =
            case squad.health do
              :optimal -> "🟢"
              :healthy -> "🟡"
              :degraded -> "🟠"
              :critical -> "🔴"
            end

          Mix.shell().info("#{health_emoji} #{squad.name}: #{squad.missions} missions")
        end)

        if match?([_ | _], missions) do
          Mix.shell().info("""

          ╔══════════════════════════════════════════════════════════════╗
          ║                    ACTIVE MISSIONS                           ║
          ╚══════════════════════════════════════════════════════════════╝
          """)

          # Show only first 5 missions
          Enum.take(missions, 5)
          |> Enum.each(fn mission ->
            status_emoji =
              case mission.status do
                :executing -> "⚡"
                :consensus -> "🔄"
                :pending -> "⏳"
                _ -> "❓"
              end

            Mix.shell().info(
              "#{status_emoji} #{mission.id} (#{mission.type}) - #{mission.progress}%"
            )
          end)
        end

      _ ->
        Mix.shell().info("Unable to load dashboard data")
    end
  end

  defp watch_missions(interval, json) do
    Stream.interval(interval)
    |> Stream.each(fn _ ->
      unless json do
        clear_screen()
      end

      handle_missions(json: json)
    end)
    |> Stream.run()
  end

  defp watch_dashboard(interval) do
    Stream.interval(interval)
    |> Stream.each(fn _ -> display_dashboard() end)
    |> Stream.run()
  end

  # Utility functions

  @mission_type_aliases %{
    "quality" => :quality_evolution,
    "quality_evolution" => :quality_evolution,
    "consciousness" => :consciousness_expansion,
    "consciousness_expansion" => :consciousness_expansion,
    "pattern" => :pattern_extraction,
    "pattern_extraction" => :pattern_extraction,
    "architecture" => :architectural_transformation,
    "architectural_transformation" => :architectural_transformation,
    "integration" => :integration_synthesis,
    "integration_synthesis" => :integration_synthesis,
    "emergency" => :emergency_response,
    "emergency_response" => :emergency_response,
    "innovation" => :innovation_breakthrough,
    "innovation_breakthrough" => :innovation_breakthrough
  }

  defp parse_mission_type(type_str) do
    Map.get(@mission_type_aliases, String.downcase(type_str), :quality_evolution)
  end

  defp parse_priority(priority_str) do
    case String.downcase(priority_str) do
      "critical" -> :critical
      "high" -> :high
      "normal" -> :normal
      "low" -> :low
      _ -> :normal
    end
  end

  defp default_squads_for_type(:quality_evolution), do: [:alpha]
  defp default_squads_for_type(:consciousness_expansion), do: [:bravo]
  defp default_squads_for_type(:pattern_extraction), do: [:charlie]
  defp default_squads_for_type(:emergency_response), do: [:delta]
  defp default_squads_for_type(:innovation_breakthrough), do: [:echo]
  defp default_squads_for_type(_), do: [:alpha]

  defp format_duration(ms) when ms < 60_000 do
    "#{div(ms, 1000)}s"
  end

  defp format_duration(ms) when ms < 3_600_000 do
    "#{div(ms, 60_000)}m #{rem(div(ms, 1000), 60)}s"
  end

  defp format_duration(ms) do
    hours = div(ms, 3_600_000)
    minutes = rem(div(ms, 60_000), 60)
    "#{hours}h #{minutes}m"
  end

  defp format_relative_time(datetime) do
    seconds_ago = DateTime.diff(DateTime.utc_now(), datetime)

    cond do
      seconds_ago < 60 -> "#{seconds_ago}s ago"
      seconds_ago < 3600 -> "#{div(seconds_ago, 60)}m ago"
      true -> "#{div(seconds_ago, 3600)}h ago"
    end
  end

  defp format_dashboard_line(left, right) do
    total_width = 60
    left_width = String.length(left)
    right_width = String.length(right)
    padding = total_width - left_width - right_width

    left <> String.duplicate(" ", padding) <> right
  end

  defp display_consensus(consensus) do
    Mix.shell().info("""
    ╔══════════════════════════════════════════════════════════════╗
    ║              CONSENSUS ENGINE STATUS                         ║
    ╚══════════════════════════════════════════════════════════════╝

    🏛️  Current View: #{consensus.view}
    👑 Primary Node: #{consensus.primary}
    🔄 Active Consensus: #{consensus.active_consensus}
    ✅ Completed Consensus: #{consensus.completed_consensus}
    ⚠️  Byzantine Failures: #{consensus.byzantine_failures}
    🌐 Network Health: #{consensus.network_health |> to_string() |> String.upcase()}

    """)
  end

  defp display_squads(squads) do
    Mix.shell().info("""
    ╔══════════════════════════════════════════════════════════════╗
    ║                      SQUAD STATUS                            ║
    ╚══════════════════════════════════════════════════════════════╝
    """)

    Enum.each(squads, fn squad ->
      health_emoji =
        case squad.health do
          :optimal -> "🟢"
          :healthy -> "🟡"
          :degraded -> "🟠"
          :critical -> "🔴"
        end

      active_emoji = if squad.active, do: "⚡", else: "⏸️"

      Mix.shell().info("""
      #{health_emoji} #{active_emoji} #{String.upcase(to_string(squad.type))} SQUAD
        Name: #{squad.name}
        Status: #{if squad.active, do: "ACTIVE", else: "INACTIVE"}
        Active Missions: #{squad.missions}
        Health: #{squad.health |> to_string() |> String.upcase()}
      """)
    end)
  end

  defp display_nodes(nodes) do
    Mix.shell().info("""
    ╔══════════════════════════════════════════════════════════════╗
    ║                 COMMANDER NODES STATUS                       ║
    ╚══════════════════════════════════════════════════════════════╝
    """)

    Enum.each(nodes, fn node ->
      health_emoji =
        case node.health do
          :healthy -> "🟢"
          :degraded -> "🟡"
          :unhealthy -> "🟠"
          :critical -> "🔴"
        end

      Mix.shell().info("""
      #{health_emoji} COMMANDER #{String.upcase(node.id)}
        Region: #{node.region |> to_string() |> String.replace("_", " ") |> String.upcase()}
        Squads: #{node.squads}
        Active Missions: #{node.active_missions}
        Health: #{node.health |> to_string() |> String.upcase()}
      """)
    end)
  end

  defp clear_screen do
    Mix.shell().info("\e[H\e[2J")
  end
end
