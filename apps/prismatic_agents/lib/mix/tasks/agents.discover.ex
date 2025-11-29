defmodule Mix.Tasks.Agents.Discover do
  @moduledoc """
  Discovers and analyzes agents in the Prismatic Platform.

  Provides intelligent agent discovery with multi-dimensional scoring,
  capability-based search, and coordination relationship mapping.

  ## Usage

      # Discover all agents
      mix agents.discover

      # Discover agents by capability
      mix agents.discover --capability osint
      mix agents.discover --capability legal-intelligence --capability czech-courts

      # Discover agents by domain
      mix agents.discover --domain financial-analysis

      # Discover agents by hierarchy level
      mix agents.discover --hierarchy L2

      # Find best agent for task
      mix agents.discover --best --capability osint --domain financial

      # Show coordination graph
      mix agents.discover --graph supreme-coordinator

      # Show capability matrix
      mix agents.discover --matrix

      # Advanced filtering
      mix agents.discover --capability osint --min-score 0.7 --limit 5

  ## Options

      --capability   Filter by capability (can be specified multiple times)
      --domain       Filter by domain expertise
      --hierarchy    Filter by hierarchy level (L0, L1, L2, L3, L4)
      --min-score    Minimum fitness score (0.0 - 1.0)
      --limit        Maximum number of results
      --best         Select single best agent
      --graph        Show coordination graph for agent
      --matrix       Show capability matrix
      --verbose      Show detailed agent information
      --json         Output as JSON

  ## Examples

      # Find top 5 OSINT specialists
      mix agents.discover --capability osint --limit 5

      # Find best legal intelligence agent
      mix agents.discover --best --capability legal-intelligence

      # Show coordination relationships
      mix agents.discover --graph supreme-coordinator

      # Export capability matrix as JSON
      mix agents.discover --matrix --json > capabilities.json

  """

  use Mix.Task
  alias PrismaticAgents.Tooling.AgentDiscovery

  @shortdoc "Discovers and analyzes agents intelligently"

  @switches [
    capability: :keep,
    domain: :keep,
    hierarchy: :string,
    min_score: :float,
    limit: :integer,
    best: :boolean,
    graph: :string,
    matrix: :boolean,
    verbose: :boolean,
    json: :boolean,
    help: :boolean
  ]

  @aliases [
    c: :capability,
    d: :domain,
    h: :hierarchy,
    l: :limit,
    b: :best,
    g: :graph,
    m: :matrix,
    v: :verbose,
    j: :json
  ]

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    if Map.get(opts, :help) do
      print_help()
    else
      execute_discovery(opts)
    end
  end

  defp execute_discovery(opts) do
    cond do
      Map.get(opts, :graph) ->
        show_coordination_graph(Map.get(opts, :graph), opts)

      Map.get(opts, :matrix) ->
        show_capability_matrix(opts)

      Map.get(opts, :best) ->
        find_best_agent(opts)

      true ->
        discover_agents(opts)
    end
  end

  defp discover_agents(opts) do
    discovery_opts = build_discovery_opts(opts)

    case AgentDiscovery.discover(discovery_opts) do
      {:ok, agents} ->
        if Map.get(opts, :json) do
          print_json(agents)
        else
          print_agents(agents, Map.get(opts, :verbose))
        end

        Mix.shell().info("\n✅ Found #{length(agents)} matching agents")

      {:error, reason} ->
        Mix.shell().error("❌ Discovery failed: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp find_best_agent(opts) do
    discovery_opts = build_discovery_opts(opts)

    case AgentDiscovery.select_best_agent(discovery_opts) do
      {:ok, agent} ->
        Mix.shell().info("🎯 Best Match:\n")

        if Map.get(opts, :json) do
          print_json(agent)
        else
          print_agent_detailed(agent)
        end

      {:error, :no_matching_agents} ->
        Mix.shell().error("❌ No agents match the specified criteria")
        exit({:shutdown, 1})

      {:error, reason} ->
        Mix.shell().error("❌ Selection failed: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp show_coordination_graph(agent_id, opts) do
    case AgentDiscovery.coordination_graph(agent_id) do
      {:ok, graph} ->
        if Map.get(opts, :json) do
          print_json(graph)
        else
          print_coordination_graph(graph)
        end

      {:error, :agent_not_found} ->
        Mix.shell().error("❌ Agent not found: #{agent_id}")
        exit({:shutdown, 1})

      {:error, reason} ->
        Mix.shell().error("❌ Graph generation failed: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp show_capability_matrix(opts) do
    case AgentDiscovery.capability_matrix() do
      {:ok, matrix} ->
        if Map.get(opts, :json) do
          print_json(matrix)
        else
          print_capability_matrix(matrix)
        end

      {:error, reason} ->
        Mix.shell().error("❌ Matrix generation failed: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp build_discovery_opts(opts) do
    discovery_opts = %{}

    discovery_opts =
      if Map.get(opts, :capability) do
        Map.put(discovery_opts, :capabilities, Map.get(opts, :capability))
      else
        discovery_opts
      end

    discovery_opts =
      if Map.get(opts, :domain) do
        Map.put(discovery_opts, :domains, Map.get(opts, :domain))
      else
        discovery_opts
      end

    discovery_opts =
      if Map.get(opts, :hierarchy) do
        Map.put(discovery_opts, :hierarchy_level, Map.get(opts, :hierarchy))
      else
        discovery_opts
      end

    discovery_opts =
      if Map.get(opts, :min_score) do
        Map.put(discovery_opts, :min_score, Map.get(opts, :min_score))
      else
        discovery_opts
      end

    discovery_opts =
      if Map.get(opts, :limit) do
        Map.put(discovery_opts, :limit, Map.get(opts, :limit))
      else
        discovery_opts
      end

    discovery_opts
  end

  defp print_agents(agents, verbose) do
    Mix.shell().info("\n" <> IO.ANSI.cyan() <> "📋 Agent Discovery Results" <> IO.ANSI.reset())
    Mix.shell().info(String.duplicate("═", 80))

    Enum.each(agents, fn agent ->
      if verbose do
        print_agent_detailed(agent)
      else
        print_agent_summary(agent)
      end
    end)
  end

  defp print_agent_summary(agent) do
    score_color = score_color(Map.get(agent, :score))

    Mix.shell().info([
      "\n",
      IO.ANSI.bright(),
      Map.get(agent, :name) || Map.get(agent, :agent_id),
      IO.ANSI.reset(),
      " ",
      IO.ANSI.faint(),
      "(#{Map.get(agent, :agent_id)})",
      IO.ANSI.reset()
    ])

    Mix.shell().info([
      "  Type: ",
      Map.get(agent, :type),
      "  |  Level: ",
      Map.get(agent, :hierarchy_level),
      "  |  Score: ",
      score_color,
      format_score(Map.get(agent, :score)),
      IO.ANSI.reset()
    ])

    if Map.get(agent, :capabilities) && !Enum.empty?(Map.get(agent, :capabilities)) do
      caps = Enum.take(Map.get(agent, :capabilities), 5)
      remaining = length(Map.get(agent, :capabilities)) - 5

      Mix.shell().info([
        "  Capabilities: ",
        IO.ANSI.yellow(),
        Enum.join(caps, ", "),
        if(remaining > 0, do: " +#{remaining} more", else: ""),
        IO.ANSI.reset()
      ])
    end
  end

  defp print_agent_detailed(agent) do
    print_agent_summary(agent)

    if Map.get(agent, :primary_domains) && !Enum.empty?(Map.get(agent, :primary_domains)) do
      Mix.shell().info([
        "  Domains: ",
        IO.ANSI.cyan(),
        Enum.join(Map.get(agent, :primary_domains), ", "),
        IO.ANSI.reset()
      ])
    end

    if Map.get(agent, :score_breakdown) do
      Mix.shell().info("  Score Breakdown:")

      Enum.each(Map.get(agent, :score_breakdown), fn {key, value} ->
        Mix.shell().info([
          "    ",
          String.pad_trailing("#{key}:", 15),
          format_score(value)
        ])
      end)
    end

    if Map.get(agent, :command_authority) do
      Mix.shell().info([
        "  Reports To: ",
        IO.ANSI.magenta(),
        Map.get(agent, :command_authority),
        IO.ANSI.reset()
      ])
    end

    Mix.shell().info(String.duplicate("─", 80))
  end

  defp print_coordination_graph(graph) do
    Mix.shell().info("\n" <> IO.ANSI.cyan() <> "🔗 Coordination Graph" <> IO.ANSI.reset())
    Mix.shell().info(String.duplicate("═", 80))
    Mix.shell().info("Agent: #{IO.ANSI.bright()}#{Map.get(graph, :agent_id)}#{IO.ANSI.reset()}\n")

    if Map.get(graph, :coordinates_with) && !Enum.empty?(Map.get(graph, :coordinates_with)) do
      Mix.shell().info(IO.ANSI.yellow() <> "Coordinates With:" <> IO.ANSI.reset())

      Enum.each(Map.get(graph, :coordinates_with), fn partner ->
        Mix.shell().info("  • #{partner}")
      end)

      Mix.shell().info("")
    end

    if Map.get(graph, :dependencies) && !Enum.empty?(Map.get(graph, :dependencies)) do
      Mix.shell().info(IO.ANSI.red() <> "Dependencies:" <> IO.ANSI.reset())

      Enum.each(Map.get(graph, :dependencies), fn dep ->
        Mix.shell().info("  • #{dep}")
      end)

      Mix.shell().info("")
    end

    if Map.get(graph, :coordination_patterns) && !Enum.empty?(Map.get(graph, :coordination_patterns)) do
      Mix.shell().info(IO.ANSI.green() <> "Coordination Patterns:" <> IO.ANSI.reset())

      Enum.each(Map.get(graph, :coordination_patterns), fn pattern ->
        Mix.shell().info("  • #{pattern}")
      end)

      Mix.shell().info("")
    end

    if Map.get(graph, :reports_to) do
      Mix.shell().info(IO.ANSI.magenta() <> "Reports To:" <> IO.ANSI.reset())
      Mix.shell().info("  #{Map.get(graph, :reports_to)}\n")
    end
  end

  defp print_capability_matrix(matrix) do
    Mix.shell().info("\n" <> IO.ANSI.cyan() <> "📊 Capability Matrix" <> IO.ANSI.reset())
    Mix.shell().info(String.duplicate("═", 80))
    Mix.shell().info("Agents: #{length(Map.get(matrix, :agents))}")
    Mix.shell().info("Capabilities: #{length(Map.get(matrix, :capabilities))}\n")

    Mix.shell().info(IO.ANSI.yellow() <> "Top Capabilities:" <> IO.ANSI.reset())

    # Calculate capability counts
    capability_counts =
      Map.get(matrix, :capabilities)
      |> Enum.with_index()
      |> Enum.map(fn {cap, idx} ->
        count = Enum.count(Map.get(matrix, :matrix), fn row -> Enum.at(row, idx) end)
        {cap, count}
      end)
      |> Enum.sort_by(&elem(&1, 1), :desc)
      |> Enum.take(20)

    Enum.each(capability_counts, fn {cap, count} ->
      percentage = count / length(Map.get(matrix, :agents)) * 100
      bar = String.duplicate("█", round(percentage / 5))

      Mix.shell().info([
        "  ",
        String.pad_trailing(cap, 30),
        " ",
        IO.ANSI.green(),
        bar,
        IO.ANSI.reset(),
        " ",
        IO.ANSI.faint(),
        "#{count} agents (#{Float.round(percentage, 1)}%)",
        IO.ANSI.reset()
      ])
    end)
  end

  defp print_json(data) do
    case Jason.encode(data, pretty: true) do
      {:ok, json} -> Mix.shell().info(json)
      {:error, _} -> Mix.shell().error("❌ Failed to encode JSON")
    end
  end

  defp format_score(score) when is_float(score) do
    "#{Float.round(score * 100, 1)}%"
  end

  defp format_score(_), do: "N/A"

  defp score_color(score) when is_float(score) do
    cond do
      score >= 0.8 -> IO.ANSI.green()
      score >= 0.6 -> IO.ANSI.yellow()
      true -> IO.ANSI.red()
    end
  end

  defp score_color(_), do: IO.ANSI.reset()

  defp print_help do
    Mix.shell().info("""
    #{IO.ANSI.cyan()}Agent Discovery System#{IO.ANSI.reset()}

    Intelligent agent discovery with multi-dimensional scoring and coordination mapping.

    #{IO.ANSI.yellow()}USAGE#{IO.ANSI.reset()}

        mix agents.discover [OPTIONS]

    #{IO.ANSI.yellow()}OPTIONS#{IO.ANSI.reset()}

        -c, --capability CAPABILITY    Filter by capability (repeatable)
        -d, --domain DOMAIN            Filter by domain expertise
        -h, --hierarchy LEVEL          Filter by hierarchy level (L0-L4)
            --min-score SCORE          Minimum fitness score (0.0-1.0)
        -l, --limit N                  Maximum results
        -b, --best                     Select single best agent
        -g, --graph AGENT_ID           Show coordination graph
        -m, --matrix                   Show capability matrix
        -v, --verbose                  Detailed information
        -j, --json                     JSON output
            --help                     Show this help

    #{IO.ANSI.yellow()}EXAMPLES#{IO.ANSI.reset()}

        # Find all OSINT specialists
        mix agents.discover --capability osint

        # Find best legal intelligence agent
        mix agents.discover --best --capability legal-intelligence

        # Show coordination relationships
        mix agents.discover --graph supreme-coordinator

        # Export capability matrix
        mix agents.discover --matrix --json > capabilities.json

    #{IO.ANSI.yellow()}SCORING ALGORITHM#{IO.ANSI.reset()}

        Score = 0.40 × Domain_Match +
                0.30 × Capability_Match +
                0.15 × Authority_Level +
                0.10 × Coordination_Fit +
                0.05 × Availability

    #{IO.ANSI.cyan()}For more information, see: .claude/reports/2025-10-31-PHASE-0-*#{IO.ANSI.reset()}
    """)
  end
end
