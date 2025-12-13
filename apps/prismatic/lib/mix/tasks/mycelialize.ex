defmodule Mix.Tasks.Mycelialize do
  @moduledoc """
  Mycelial pattern propagation and network management.

  The mycelialize command enables biological-inspired pattern propagation,
  emergent behavior detection, network healing, and cross-domain coordination
  across the Prismatic ecosystem.

  ## Actions

    * `propagate` - Spread successful patterns across domains
    * `analyze` - Discover emergent patterns in the ecosystem
    * `connect` - Establish mycelial network connections
    * `heal` - Repair broken pattern connections
    * `evolve` - Trigger evolutionary pattern improvements
    * `status` - Show mycelial network health

  ## Usage

      mix mycelialize propagate quality-patterns --scope platform
      mix mycelialize analyze --discover-emergence
      mix mycelialize connect storage web --bidirectional
      mix mycelialize heal broken-links
      mix mycelialize evolve --generation 3
      mix mycelialize status --detailed

  ## Options

    * `--scope` - Scope of operation (platform, domain-specific)
    * `--bidirectional` - Enable bidirectional pattern flow
    * `--discover-emergence` - Activate emergence detection
    * `--generation` - Evolutionary generation number
    * `--detailed` - Show detailed output
    * `--async` - Use async event streaming (default: true)
    * `--dry-run` - Preview without executing

  """

  use Mix.Task

  require Logger

  @shortdoc "Mycelial pattern propagation and network management"

  @valid_actions ~w(propagate analyze connect heal evolve status)
  @default_scope "platform"

  # Valid domains for mycelial connections - defined at compile time for safe atom conversion
  @valid_domains ~w(osint nabla catch societies storage web agents platform)a

  @impl Mix.Task
  @spec run([String.t()]) :: :ok
  def run(args) do
    # Start essential dependencies only
    with :ok <- Application.start(:logger),
         :ok <- Application.start(:jason),
         {:ok, _} <- Application.ensure_all_started(:telemetry) do
      :ok
    else
      {:error, {:already_started, _}} -> :ok
      # Continue without full application stack
      {:error, _reason} -> :ok
    end

    # ARCHER SUPREME Six Sigma Bootstrap - ensures 99.99966% reliability
    # This bootstraps EventWriter and telemetry handlers for standalone operation
    case Prismatic.Mycelium.Bootstrap.ensure_started() do
      :ok ->
        :ok

      {:error, reason} ->
        Mix.shell().info(
          "#{IO.ANSI.yellow()}Warning: Bootstrap partial - #{inspect(reason)}#{IO.ANSI.reset()}"
        )
    end

    {opts, positional, _invalid} =
      OptionParser.parse(args,
        switches: [
          scope: :string,
          bidirectional: :boolean,
          discover_emergence: :boolean,
          generation: :integer,
          detailed: :boolean,
          async: :boolean,
          dry_run: :boolean
        ],
        aliases: [
          s: :scope,
          b: :bidirectional,
          d: :detailed,
          g: :generation,
          n: :dry_run
        ]
      )

    action = List.first(positional) || "status"
    scope_args = Enum.drop(positional, 1)

    if action not in @valid_actions do
      Mix.shell().error("Invalid action: #{action}")
      Mix.shell().info("Valid actions: #{Enum.join(@valid_actions, ", ")}")
      exit({:shutdown, 1})
    end

    result = execute_action(action, scope_args, opts)

    # Graceful shutdown of bootstrapped processes
    Prismatic.Mycelium.Bootstrap.shutdown()

    result
  end

  @spec execute_action(String.t(), [String.t()], keyword()) :: :ok
  defp execute_action("propagate", scope_args, opts) do
    # Verify MCP servers are healthy before propagation
    case verify_mcp_health() do
      :ok -> :ok
      {:error, reason} ->
        Mix.shell().error("#{IO.ANSI.red()}❌ MCP Health Check Failed: #{reason}#{IO.ANSI.reset()}")
        Mix.shell().info("#{IO.ANSI.yellow()}Continuing with degraded functionality...#{IO.ANSI.reset()}")
    end

    scope = parse_scope(scope_args, opts)
    dry_run = Keyword.get(opts, :dry_run, false)
    bidirectional = Keyword.get(opts, :bidirectional, false)
    async = Keyword.get(opts, :async, true)

    print_header("MYCELIAL PROPAGATION")

    if dry_run do
      Mix.shell().info(
        "#{IO.ANSI.yellow()}DRY RUN MODE - No changes will be made#{IO.ANSI.reset()}"
      )
    end

    Mix.shell().info("Scope: #{inspect(scope)}")
    Mix.shell().info("Bidirectional: #{bidirectional}")
    Mix.shell().info("Async Mode: #{async}")
    Mix.shell().info("")

    # Broadcast propagation start event
    broadcast_mycelial_event("propagate", "start", %{
      scope: scope,
      bidirectional: bidirectional,
      async: async,
      dry_run: dry_run
    })

    case ensure_commander_running() do
      {:ok, _pid} ->
        propagation_opts = [
          bidirectional: bidirectional,
          async: async,
          dry_run: dry_run
        ]

        Mix.shell().info("#{IO.ANSI.cyan()}Discovering patterns...#{IO.ANSI.reset()}")

        case Prismatic.Mycelium.Commander.propagate(scope, propagation_opts) do
          {:ok, result} ->
            print_propagation_result(result)

            # Broadcast propagation success event
            broadcast_mycelial_event("propagate", "success", %{
              scope: scope,
              pattern_count: Map.get(result, :pattern_count, 0),
              success_rate: Map.get(result, :success_rate, 0.0)
            })

          {:error, reason} ->
            Mix.shell().error("Propagation failed: #{inspect(reason)}")

            # Broadcast propagation failure event
            broadcast_mycelial_event("propagate", "failure", %{
              scope: scope,
              error: inspect(reason)
            })
        end

      {:error, reason} ->
        Mix.shell().error("Failed to start Mycelium Commander: #{inspect(reason)}")
    end

    :ok
  end

  defp execute_action("analyze", _scope_args, opts) do
    # Verify MCP servers are healthy before analysis
    case verify_mcp_health() do
      :ok -> :ok
      {:error, reason} ->
        Mix.shell().error("#{IO.ANSI.red()}❌ MCP Health Check Failed: #{reason}#{IO.ANSI.reset()}")
        Mix.shell().info("#{IO.ANSI.yellow()}Continuing with degraded functionality...#{IO.ANSI.reset()}")
    end

    discover_emergence = Keyword.get(opts, :discover_emergence, false)
    detailed = Keyword.get(opts, :detailed, false)

    print_header("MYCELIAL ANALYSIS")

    case ensure_commander_running() do
      {:ok, _pid} ->
        Mix.shell().info("#{IO.ANSI.cyan()}Analyzing network patterns...#{IO.ANSI.reset()}")

        analysis_opts = [
          discover_emergence: discover_emergence,
          detailed: detailed
        ]

        case Prismatic.Mycelium.Commander.analyze(analysis_opts) do
          {:ok, result} ->
            print_analysis_result(result, detailed)

          {:error, reason} ->
            Mix.shell().error("Analysis failed: #{inspect(reason)}")
        end

      {:error, reason} ->
        Mix.shell().error("Failed to start Mycelium Commander: #{inspect(reason)}")
    end

    :ok
  end

  defp execute_action("connect", scope_args, opts) do
    # Verify MCP servers are healthy before connection
    case verify_mcp_health() do
      :ok -> :ok
      {:error, reason} ->
        Mix.shell().error("#{IO.ANSI.red()}❌ MCP Health Check Failed: #{reason}#{IO.ANSI.reset()}")
        Mix.shell().info("#{IO.ANSI.yellow()}Continuing with degraded functionality...#{IO.ANSI.reset()}")
    end

    bidirectional = Keyword.get(opts, :bidirectional, false)
    dry_run = Keyword.get(opts, :dry_run, false)

    domains =
      scope_args
      |> Enum.map(&safe_domain_atom/1)
      |> Enum.reject(&is_nil/1)

    if length(domains) < 2 do
      Mix.shell().error("At least 2 domains required for connection")
      Mix.shell().info("Usage: mix mycelialize connect domain1 domain2 [--bidirectional]")
      exit({:shutdown, 1})
    end

    print_header("MYCELIAL CONNECTION")

    if dry_run do
      Mix.shell().info("#{IO.ANSI.yellow()}DRY RUN MODE#{IO.ANSI.reset()}")
    end

    Mix.shell().info("Domains: #{inspect(domains)}")
    Mix.shell().info("Bidirectional: #{bidirectional}")
    Mix.shell().info("")

    # Broadcast connection start event
    broadcast_mycelial_event("connect", "start", %{
      domains: domains,
      bidirectional: bidirectional,
      dry_run: dry_run
    })

    case ensure_commander_running() do
      {:ok, _pid} ->
        connection_opts = [bidirectional: bidirectional, dry_run: dry_run]

        case Prismatic.Mycelium.Commander.connect_domains(domains, connection_opts) do
          :ok ->
            Mix.shell().info(
              "#{IO.ANSI.green()}Connection established successfully#{IO.ANSI.reset()}"
            )

            # Broadcast simple connection success event
            broadcast_mycelial_event("connect", "success", %{
              domains: domains,
              bidirectional: bidirectional
            })

          {:ok, result} ->
            print_connection_result(result)

            # Broadcast detailed connection success event
            broadcast_mycelial_event("connect", "success", %{
              domains: domains,
              bidirectional: bidirectional,
              connections_created: Map.get(result, :connections_created, 0),
              network_strength: Map.get(result, :network_strength, 0.0)
            })

          {:error, reason} ->
            Mix.shell().error("Connection failed: #{inspect(reason)}")

            # Broadcast connection failure event
            broadcast_mycelial_event("connect", "failure", %{
              domains: domains,
              bidirectional: bidirectional,
              error: inspect(reason)
            })
        end

      {:error, reason} ->
        Mix.shell().error("Failed to start Mycelium Commander: #{inspect(reason)}")
    end

    :ok
  end

  defp execute_action("heal", scope_args, opts) do
    # Verify MCP servers are healthy before healing
    case verify_mcp_health() do
      :ok -> :ok
      {:error, reason} ->
        Mix.shell().error("#{IO.ANSI.red()}❌ MCP Health Check Failed: #{reason}#{IO.ANSI.reset()}")
        Mix.shell().info("#{IO.ANSI.yellow()}Continuing with degraded functionality...#{IO.ANSI.reset()}")
    end

    dry_run = Keyword.get(opts, :dry_run, false)
    detailed = Keyword.get(opts, :detailed, false)

    target = List.first(scope_args) || "all"

    print_header("MYCELIAL HEALING")

    if dry_run do
      Mix.shell().info("#{IO.ANSI.yellow()}DRY RUN MODE - Preview only#{IO.ANSI.reset()}")
    end

    Mix.shell().info("Target: #{target}")
    Mix.shell().info("")

    # Broadcast healing start event
    broadcast_mycelial_event("heal", "start", %{
      target: target,
      dry_run: dry_run,
      detailed: detailed
    })

    case ensure_commander_running() do
      {:ok, _pid} ->
        healing_opts = [target: target, dry_run: dry_run, detailed: detailed]

        Mix.shell().info("#{IO.ANSI.cyan()}Scanning for network issues...#{IO.ANSI.reset()}")

        case Prismatic.Mycelium.Commander.heal_network(healing_opts) do
          {:ok, result} ->
            print_healing_result(result, detailed)

            # Broadcast healing success event
            broadcast_mycelial_event("heal", "success", %{
              target: target,
              issues_found: Map.get(result, :issues_found, 0),
              issues_fixed: Map.get(result, :issues_fixed, 0),
              health_improvement: Map.get(result, :health_improvement, 0.0)
            })

          {:error, reason} ->
            Mix.shell().error("Healing failed: #{inspect(reason)}")

            # Broadcast healing failure event
            broadcast_mycelial_event("heal", "failure", %{
              target: target,
              error: inspect(reason)
            })
        end

      {:error, reason} ->
        Mix.shell().error("Failed to start Mycelium Commander: #{inspect(reason)}")
    end

    :ok
  end

  defp execute_action("evolve", scope_args, opts) do
    # Verify MCP servers are healthy before evolution
    case verify_mcp_health() do
      :ok -> :ok
      {:error, reason} ->
        Mix.shell().error("#{IO.ANSI.red()}❌ MCP Health Check Failed: #{reason}#{IO.ANSI.reset()}")
        Mix.shell().info("#{IO.ANSI.yellow()}Continuing with degraded functionality...#{IO.ANSI.reset()}")
    end

    generation = Keyword.get(opts, :generation, 1)
    dry_run = Keyword.get(opts, :dry_run, false)
    scope = parse_scope(scope_args, opts)

    print_header("MYCELIAL EVOLUTION")

    if dry_run do
      Mix.shell().info("#{IO.ANSI.yellow()}DRY RUN MODE#{IO.ANSI.reset()}")
    end

    Mix.shell().info("Generation: #{generation}")
    Mix.shell().info("Scope: #{inspect(scope)}")
    Mix.shell().info("")

    # Broadcast evolution start event
    broadcast_mycelial_event("evolve", "start", %{
      generation: generation,
      scope: scope,
      dry_run: dry_run
    })

    case ensure_commander_running() do
      {:ok, _pid} ->
        evolution_opts = [
          generation: generation,
          scope: scope,
          dry_run: dry_run
        ]

        Mix.shell().info(
          "#{IO.ANSI.cyan()}Triggering evolutionary improvements...#{IO.ANSI.reset()}"
        )

        case Prismatic.Mycelium.Commander.evolve(evolution_opts) do
          {:ok, result} ->
            print_evolution_result(result)

            # Broadcast evolution success event
            broadcast_mycelial_event("evolve", "success", %{
              generation: generation,
              scope: scope,
              patterns_evolved: Map.get(result, :patterns_evolved, 0),
              fitness_improvement: Map.get(result, :fitness_improvement, 0.0),
              health_score: Map.get(result, :health, 0.0)
            })

          {:error, reason} ->
            Mix.shell().error("Evolution failed: #{inspect(reason)}")

            # Broadcast evolution failure event
            broadcast_mycelial_event("evolve", "failure", %{
              generation: generation,
              scope: scope,
              error: inspect(reason)
            })
        end

      {:error, reason} ->
        Mix.shell().error("Failed to start Mycelium Commander: #{inspect(reason)}")
    end

    :ok
  end

  defp execute_action("status", _scope_args, opts) do
    # Verify MCP servers are healthy before status check
    case verify_mcp_health() do
      :ok -> :ok
      {:error, reason} ->
        Mix.shell().error("#{IO.ANSI.red()}❌ MCP Health Check Failed: #{reason}#{IO.ANSI.reset()}")
        Mix.shell().info("#{IO.ANSI.yellow()}Continuing with degraded functionality...#{IO.ANSI.reset()}")
    end

    detailed = Keyword.get(opts, :detailed, false)

    print_header("MYCELIAL NETWORK STATUS")

    case ensure_commander_running() do
      {:ok, _pid} ->
        case Prismatic.Mycelium.Commander.get_network_health() do
          {:ok, health} ->
            print_status(health, detailed)

          {:error, reason} ->
            Mix.shell().error("Status check failed: #{inspect(reason)}")
        end

      {:error, reason} ->
        # Even if Commander is not running, show basic status
        Mix.shell().info("#{IO.ANSI.yellow()}Mycelium Commander not running#{IO.ANSI.reset()}")
        Mix.shell().info("Run 'mix mycelialize status' after starting the server")
        Mix.shell().info("")
        Mix.shell().info("Error: #{inspect(reason)}")
    end

    :ok
  end

  # Helper functions

  # ARCHER SUPREME: Safe scope atom conversion using whitelist (memory safety)
  @valid_scopes ~w(osint nabla catch societies storage web agents platform all)a

  @spec parse_scope([String.t()], keyword()) :: atom() | [atom()] | String.t()
  defp parse_scope([], opts) do
    scope_string = Keyword.get(opts, :scope, @default_scope)
    safe_scope_atom(scope_string)
  end

  defp parse_scope([single], _opts) when is_binary(single) do
    if String.contains?(single, ",") do
      single
      |> String.split(",")
      |> Enum.map(&String.trim/1)
      |> Enum.map(&safe_scope_atom/1)
    else
      safe_scope_atom(single)
    end
  end

  defp parse_scope(multiple, _opts) when is_list(multiple) do
    Enum.map(multiple, &safe_scope_atom/1)
  end

  # Convert string to scope atom using whitelist
  defp safe_scope_atom(scope) when is_atom(scope), do: scope

  defp safe_scope_atom(scope) when is_binary(scope) do
    case Enum.find(@valid_scopes, fn s -> Atom.to_string(s) == scope end) do
      nil -> raise "Invalid scope: #{scope}. Valid scopes: #{inspect(@valid_scopes)}"
      atom -> atom
    end
  end

  # Safe domain atom conversion - uses String.to_existing_atom with whitelist validation
  @spec safe_domain_atom(String.t()) :: atom() | nil
  defp safe_domain_atom(domain_str) when is_binary(domain_str) do
    try do
      atom = String.to_existing_atom(domain_str)
      if atom in @valid_domains, do: atom, else: nil
    rescue
      ArgumentError -> nil
    end
  end

  @spec ensure_commander_running() :: {:ok, pid()} | {:error, term()}
  defp ensure_commander_running do
    case Process.whereis(Prismatic.Mycelium.Commander) do
      nil ->
        # Try to start the Commander
        case Prismatic.Mycelium.Commander.start_link([]) do
          {:ok, pid} -> {:ok, pid}
          {:error, {:already_started, pid}} -> {:ok, pid}
          error -> error
        end

      pid ->
        {:ok, pid}
    end
  end

  @spec print_header(String.t()) :: :ok
  defp print_header(title) do
    Mix.shell().info("""
    #{IO.ANSI.cyan()}================================================================#{IO.ANSI.reset()}
    #{IO.ANSI.magenta()}#{title}#{IO.ANSI.reset()}
    #{IO.ANSI.cyan()}================================================================#{IO.ANSI.reset()}
    """)
  end

  @spec print_propagation_result(map()) :: :ok
  defp print_propagation_result(result) do
    Mix.shell().info("""

    #{IO.ANSI.green()}PROPAGATION COMPLETE#{IO.ANSI.reset()}

    #{IO.ANSI.blue()}Pattern Flow:#{IO.ANSI.reset()}
    """)

    flows = Map.get(result, :pattern_flows, [])

    Enum.each(flows, fn flow ->
      Mix.shell().info(
        "  #{flow.source} -> #{flow.target}: #{flow.count} patterns (#{Float.round(flow.avg_confidence, 2)} avg confidence)"
      )
    end)

    Mix.shell().info("""

    #{IO.ANSI.blue()}Metrics:#{IO.ANSI.reset()}
      Patterns Discovered: #{Map.get(result, :patterns_discovered, 0)}
      Propagation Events: #{Map.get(result, :events_emitted, 0)}
      Success Rate: #{Float.round(Map.get(result, :success_rate, 0.0) * 100, 1)}%
      Duration: #{Map.get(result, :duration_ms, 0)}ms

    #{IO.ANSI.blue()}Network Health:#{IO.ANSI.reset()} #{format_health_score(Map.get(result, :network_health, 0.0))}
    #{IO.ANSI.blue()}Emergence Detected:#{IO.ANSI.reset()} #{Map.get(result, :emergence_count, 0)} behaviors
    """)

    :ok
  end

  @spec print_analysis_result(map(), boolean()) :: :ok
  defp print_analysis_result(result, detailed) do
    Mix.shell().info("""

    #{IO.ANSI.green()}ANALYSIS COMPLETE#{IO.ANSI.reset()}

    #{IO.ANSI.blue()}Emergent Patterns:#{IO.ANSI.reset()}
    """)

    patterns = Map.get(result, :emergent_patterns, [])

    Enum.with_index(patterns, 1)
    |> Enum.each(fn {pattern, idx} ->
      Mix.shell().info("""
        #{idx}. #{format_pattern_type(pattern.type)}
           Confidence: #{Float.round(pattern.confidence, 2)}
           Participants: #{Map.get(pattern, :participants, "N/A")}
      """)
    end)

    if detailed do
      topology = Map.get(result, :network_topology, %{})

      Mix.shell().info("""

      #{IO.ANSI.blue()}Network Topology:#{IO.ANSI.reset()}
        Nodes: #{Map.get(topology, :nodes, 0)} agents
        Connections: #{Map.get(topology, :connections, 0)}
        Clustering Coefficient: #{Float.round(Map.get(topology, :clustering, 0.0), 2)}
        Average Path Length: #{Float.round(Map.get(topology, :avg_path, 0.0), 1)}
      """)
    end

    :ok
  end

  @spec print_connection_result(map()) :: :ok
  defp print_connection_result(result) do
    Mix.shell().info("""

    #{IO.ANSI.green()}CONNECTION ESTABLISHED#{IO.ANSI.reset()}

    Domains Connected: #{inspect(Map.get(result, :domains, []))}
    Connections Created: #{Map.get(result, :connections_created, 0)}
    Bidirectional: #{Map.get(result, :bidirectional, false)}
    """)

    :ok
  end

  @spec print_healing_result(map(), boolean()) :: :ok
  defp print_healing_result(result, detailed) do
    issues = Map.get(result, :issues_detected, [])
    healed = Map.get(result, :issues_healed, 0)
    health_before = Map.get(result, :health_before, 0.0)
    health_after = Map.get(result, :health_after, 0.0)

    Mix.shell().info("""

    #{IO.ANSI.green()}HEALING COMPLETE#{IO.ANSI.reset()}

    #{IO.ANSI.blue()}Issues Detected:#{IO.ANSI.reset()} #{length(issues)}
    #{IO.ANSI.blue()}Issues Healed:#{IO.ANSI.reset()} #{healed}

    #{IO.ANSI.blue()}Network Health:#{IO.ANSI.reset()}
      Before: #{format_health_score(health_before)}
      After: #{format_health_score(health_after)}
      Improvement: #{IO.ANSI.green()}+#{Float.round((health_after - health_before) * 100, 1)}%#{IO.ANSI.reset()}
    """)

    if detailed and issues != [] do
      Mix.shell().info("#{IO.ANSI.blue()}Issue Details:#{IO.ANSI.reset()}")

      Enum.with_index(issues, 1)
      |> Enum.each(fn {issue, idx} ->
        status = if issue.healed, do: "HEALED", else: "PENDING"
        color = if issue.healed, do: IO.ANSI.green(), else: IO.ANSI.yellow()
        Mix.shell().info("  #{idx}. #{issue.description} [#{color}#{status}#{IO.ANSI.reset()}]")
      end)
    end

    :ok
  end

  @spec print_evolution_result(map()) :: :ok
  defp print_evolution_result(result) do
    Mix.shell().info("""

    #{IO.ANSI.green()}EVOLUTION COMPLETE#{IO.ANSI.reset()}

    #{IO.ANSI.blue()}Generation:#{IO.ANSI.reset()} #{Map.get(result, :generation, 1)}
    #{IO.ANSI.blue()}Patterns Evolved:#{IO.ANSI.reset()} #{Map.get(result, :patterns_evolved, 0)}
    #{IO.ANSI.blue()}Fitness Improvement:#{IO.ANSI.reset()} +#{Float.round(Map.get(result, :fitness_improvement, 0.0) * 100, 1)}%
    #{IO.ANSI.blue()}Duration:#{IO.ANSI.reset()} #{Map.get(result, :duration_ms, 0)}ms

    #{IO.ANSI.blue()}Network State:#{IO.ANSI.reset()}
      Health: #{format_health_score(Map.get(result, :network_health, 0.0))}
      Adaptability: #{Float.round(Map.get(result, :adaptability, 0.0), 2)}
    """)

    :ok
  end

  @spec print_status(map(), boolean()) :: :ok
  defp print_status(health, detailed) do
    overall = Map.get(health, :overall_health, 0.0)
    component_health = Map.get(health, :component_health, %{})
    recommendations = Map.get(health, :recommendations, [])

    Mix.shell().info("""
    #{IO.ANSI.blue()}Overall Health:#{IO.ANSI.reset()} #{format_health_score(overall)}

    #{IO.ANSI.blue()}Component Health:#{IO.ANSI.reset()}
      MCP Servers: #{format_component_status(Map.get(component_health, :mcp_servers, :unknown))}
      Blackboard: #{format_component_status(Map.get(component_health, :blackboard_substrate, :unknown))}
      Agents: #{format_component_status(Map.get(component_health, :agent_organisms, :unknown))}
      Signals: #{format_component_status(Map.get(component_health, :signal_propagation, :unknown))}
      Resources: #{format_component_status(Map.get(component_health, :resource_flows, :unknown))}
    """)

    if detailed do
      healing_status = Map.get(health, :healing_status, %{})

      Mix.shell().info("""
      #{IO.ANSI.blue()}Healing Status:#{IO.ANSI.reset()}
        Active Healings: #{Map.get(healing_status, :active_healings, 0)}
        Last Healing: #{Map.get(healing_status, :last_healing, "Never")}
      """)

      if recommendations != [] do
        Mix.shell().info("#{IO.ANSI.blue()}Recommendations:#{IO.ANSI.reset()}")

        Enum.each(recommendations, fn rec ->
          Mix.shell().info("  - #{rec}")
        end)
      end
    end

    :ok
  end

  @spec format_health_score(float()) :: String.t()
  defp format_health_score(score) when is_float(score) do
    percentage = Float.round(score * 100, 1)

    color =
      cond do
        percentage >= 90 -> IO.ANSI.green()
        percentage >= 70 -> IO.ANSI.yellow()
        true -> IO.ANSI.red()
      end

    "#{color}#{percentage}%#{IO.ANSI.reset()}"
  end

  defp format_health_score(_), do: "#{IO.ANSI.yellow()}N/A#{IO.ANSI.reset()}"

  @spec format_component_status(atom()) :: String.t()
  defp format_component_status(:healthy), do: "#{IO.ANSI.green()}HEALTHY#{IO.ANSI.reset()}"
  defp format_component_status(:degraded), do: "#{IO.ANSI.yellow()}DEGRADED#{IO.ANSI.reset()}"
  defp format_component_status(:unhealthy), do: "#{IO.ANSI.red()}UNHEALTHY#{IO.ANSI.reset()}"
  defp format_component_status(_), do: "#{IO.ANSI.cyan()}UNKNOWN#{IO.ANSI.reset()}"

  @spec format_pattern_type(atom()) :: String.t()
  defp format_pattern_type(:collective_decision_making), do: "Collective Decision Making"
  defp format_pattern_type(:swarm_coordination), do: "Swarm Coordination"
  defp format_pattern_type(:self_organization), do: "Self-Organization"

  defp format_pattern_type(type),
    do: type |> Atom.to_string() |> String.replace("_", " ") |> String.capitalize()

  @spec broadcast_mycelial_event(String.t(), String.t(), map()) :: :ok | {:error, String.t()}
  defp broadcast_mycelial_event(action, scope, metadata \\ %{}) do
    topic = "mycelium:#{action}:#{scope}"

    event = %{
      action: action,
      scope: scope,
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      metadata: metadata,
      source: "mix_mycelialize"
    }

    case :httpc.request(
      :post,
      {~c"http://localhost:4000/api/mcp/exec",
       [{~c"Content-Type", ~c"application/json"}],
       ~c"application/json",
       Jason.encode!(%{
         tool: "blackboard.broadcast",
         args: %{
           topic: topic,
           message: event
         }
       })},
      [{:timeout, 5000}],
      []
    ) do
      {:ok, {{_, 200, _}, _headers, _body}} ->
        Mix.shell().info("#{IO.ANSI.green()}📡 Event broadcast: #{topic}#{IO.ANSI.reset()}")
        :ok
      {:ok, {{_, status, _}, _, _}} ->
        {:error, "MCP broadcast failed with status #{status}"}
      {:error, reason} ->
        {:error, "Failed to broadcast to MCP: #{reason}"}
    end
  end

  @spec verify_mcp_health() :: :ok | {:error, String.t()}
  defp verify_mcp_health() do
    case :httpc.request(:get, {~c"http://localhost:4000/api/mcp/health", []}, [{:timeout, 5000}], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        case Jason.decode(body) do
          {:ok, %{"status" => "healthy"}} ->
            Mix.shell().info("#{IO.ANSI.green()}✅ MCP servers healthy#{IO.ANSI.reset()}")
            :ok
          {:ok, response} ->
            {:error, "MCP servers unhealthy: #{inspect(response)}"}
          {:error, reason} ->
            {:error, "Failed to parse MCP health response: #{reason}"}
        end
      {:ok, {{_, status, _}, _, _}} ->
        {:error, "MCP health endpoint returned status #{status}"}
      {:error, reason} ->
        {:error, "Failed to reach MCP health endpoint: #{reason}"}
    end
  end
end
