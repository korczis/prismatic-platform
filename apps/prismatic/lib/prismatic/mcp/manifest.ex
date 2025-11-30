defmodule Prismatic.MCP.Manifest do
  @moduledoc """
  MCP Manifest service for system introspection and capability description.

  Generates comprehensive system manifests including:
  - System information (version, environment, capabilities)
  - Available agents and their capabilities
  - Communication channels (PubSub topics, blackboard)
  - Tool registry with schemas
  - Runtime features and configuration

  This module provides Claude Code with complete visibility into the
  running Prismatic instance, enabling intelligent introspection and
  operation planning.

  ## Examples

      iex> Prismatic.MCP.Manifest.generate()
      %{
        system: %{
          name: "Prismatic Platform",
          version: "1.0.0",
          environment: "development",
          uptime_seconds: 3600,
          capabilities: [...]
        },
        agents: [...],
        tools: [...],
        capabilities: %{
          blackboard: true,
          pubsub: true,
          llm_providers: ["openai", "anthropic", "ollama"],
          storage_adapters: ["ets", "ecto", "meilisearch"]
        }
      }
  """

  require Logger

  # System information modules
  alias Prismatic.Repo

  @doc """
  Generate complete system manifest with all available information.

  Returns a comprehensive manifest including system info, agents,
  tools, capabilities, and communication channels.
  """
  @spec generate() :: map()
  def generate do
    start_time = System.monotonic_time()

    manifest = %{
      system: generate_system_info(),
      agents: generate_agents_info(),
      tools: generate_tools_info(),
      capabilities: generate_capabilities_info(),
      communication: generate_communication_info(),
      storage: generate_storage_info(),
      llm: generate_llm_info(),
      versions: generate_versions_info(),
      claude: generate_claude_info()
    }

    duration = System.monotonic_time() - start_time

    Logger.debug(
      "Generated MCP manifest in #{duration |> System.convert_time_unit(:native, :microsecond)}µs"
    )

    manifest
  end

  @doc """
  Generate basic system information.
  """
  @spec generate_system_info() :: map()
  def generate_system_info do
    uptime_ms = :erlang.statistics(:wall_clock) |> elem(0)

    %{
      name: "Prismatic Platform",
      description: "Advanced multi-agent OSINT and intelligence platform",
      version: get_application_version(),
      environment: get_environment(),
      uptime_seconds: div(uptime_ms, 1000),
      node_name: Node.self(),
      otp_release: :erlang.system_info(:otp_release) |> to_string(),
      elixir_version: System.version(),
      started_at: get_application_start_time(),
      capabilities: [
        "multi_agent_coordination",
        "blackboard_pattern",
        "pubsub_messaging",
        "llm_integration",
        "osint_operations",
        "storage_abstraction",
        "real_time_streaming"
      ]
    }
  end

  @doc """
  Generate information about available agents and their capabilities.
  """
  @spec generate_agents_info() :: list(map())
  def generate_agents_info do
    try do
      # Get agent registry if available
      agents = get_agent_registry()

      Enum.map(agents, fn agent ->
        %{
          id: agent.id,
          name: agent.name,
          type: agent.type,
          status: agent.status,
          capabilities: agent.capabilities || [],
          description: agent.description,
          classification: agent.classification,
          authority_level: agent.authority_level,
          coordination_type: agent.coordination_type,
          last_activity: agent.last_activity
        }
      end)
    rescue
      error ->
        Logger.warning("Failed to get agent registry: #{inspect(error)}")
        []
    end
  end

  @doc """
  Generate available tools registry with schemas.
  """
  @spec generate_tools_info() :: list(map())
  def generate_tools_info do
    [
      %{
        name: "blackboard.list",
        description: "List blackboard topics and messages",
        input_schema: %{
          type: "object",
          properties: %{
            topic: %{type: "string", description: "Optional topic filter"},
            limit: %{type: "integer", description: "Maximum number of messages"}
          }
        },
        output_schema: %{
          type: "object",
          properties: %{
            topics: %{type: "array", items: %{type: "string"}},
            messages: %{type: "array"}
          }
        }
      },
      %{
        name: "blackboard.get",
        description: "Get specific blackboard message or topic",
        input_schema: %{
          type: "object",
          properties: %{
            topic: %{type: "string", required: true},
            message_id: %{type: "string", description: "Specific message ID"}
          },
          required: ["topic"]
        },
        output_schema: %{
          type: "object",
          properties: %{
            topic: %{type: "string"},
            messages: %{type: "array"}
          }
        }
      },
      %{
        name: "agent.list",
        description: "List all available agents",
        input_schema: %{
          type: "object",
          properties: %{
            status: %{type: "string", enum: ["active", "idle", "error"]},
            type: %{type: "string", description: "Agent type filter"}
          }
        },
        output_schema: %{
          type: "object",
          properties: %{
            agents: %{type: "array"},
            count: %{type: "integer"}
          }
        }
      },
      %{
        name: "agent.ping",
        description: "Health check specific agent",
        input_schema: %{
          type: "object",
          properties: %{
            agent_id: %{type: "string", required: true}
          },
          required: ["agent_id"]
        },
        output_schema: %{
          type: "object",
          properties: %{
            agent_id: %{type: "string"},
            status: %{type: "string"},
            response_time_ms: %{type: "number"}
          }
        }
      },
      %{
        name: "system.health",
        description: "Get comprehensive system health status",
        input_schema: %{
          type: "object",
          properties: %{
            include_metrics: %{type: "boolean", default: false}
          }
        },
        output_schema: %{
          type: "object",
          properties: %{
            status: %{type: "string", enum: ["healthy", "degraded", "unhealthy"]},
            components: %{type: "object"},
            metrics: %{type: "object"}
          }
        }
      },
      %{
        name: "exec.run",
        description: "Execute slash commands and orchestrations",
        input_schema: %{
          type: "object",
          properties: %{
            command: %{type: "string", required: true, description: "Slash command to execute"},
            args: %{type: "object", description: "Command arguments"},
            timeout_ms: %{type: "integer", default: 30000}
          },
          required: ["command"]
        },
        output_schema: %{
          type: "object",
          properties: %{
            command: %{type: "string"},
            result: %{type: "object"},
            execution_time_ms: %{type: "number"}
          }
        }
      }
    ]
  end

  @doc """
  Generate platform capabilities information.
  """
  @spec generate_capabilities_info() :: map()
  def generate_capabilities_info do
    %{
      blackboard: blackboard_available?(),
      pubsub: pubsub_available?(),
      llm_providers: get_available_llm_providers(),
      storage_adapters: get_available_storage_adapters(),
      osint_sources: count_osint_sources(),
      agent_coordination: agent_coordination_available?(),
      real_time_streaming: true,
      api_endpoints: get_api_endpoints(),
      authentication: get_auth_capabilities()
    }
  end

  @doc """
  Generate communication channels information.
  """
  @spec generate_communication_info() :: map()
  def generate_communication_info do
    %{
      pubsub: %{
        available: pubsub_available?(),
        topics: get_pubsub_topics(),
        subscribers: count_pubsub_subscribers()
      },
      blackboard: %{
        available: blackboard_available?(),
        topics: get_blackboard_topics(),
        message_count: count_blackboard_messages()
      },
      websockets: %{
        available: true,
        live_view_enabled: true,
        sse_support: true
      }
    }
  end

  @doc """
  Generate storage information.
  """
  @spec generate_storage_info() :: map()
  def generate_storage_info do
    adapters = get_available_storage_adapters()

    %{
      adapters:
        Enum.map(adapters, fn adapter ->
          %{
            name: adapter,
            type: get_adapter_type(adapter),
            status: get_adapter_status(adapter),
            capabilities: get_adapter_capabilities(adapter)
          }
        end),
      default_adapter: get_default_storage_adapter()
    }
  end

  @doc """
  Generate LLM provider information.
  """
  @spec generate_llm_info() :: map()
  def generate_llm_info do
    providers = get_available_llm_providers()

    %{
      providers:
        Enum.map(providers, fn provider ->
          %{
            name: provider,
            status: get_llm_provider_status(provider),
            models: get_llm_provider_models(provider),
            capabilities: get_llm_provider_capabilities(provider)
          }
        end),
      orchestrator_active: llm_orchestrator_active?(),
      memory_manager_active: llm_memory_manager_active?()
    }
  end

  @doc """
  Generate version information for all components.
  """
  @spec generate_versions_info() :: map()
  def generate_versions_info do
    %{
      elixir: System.version(),
      otp: :erlang.system_info(:otp_release) |> to_string(),
      phoenix: get_dependency_version(:phoenix),
      ecto: get_dependency_version(:ecto),
      postgrex: get_dependency_version(:postgrex),
      jason: get_dependency_version(:jason),
      telemetry: get_dependency_version(:telemetry),
      broadway: get_dependency_version(:broadway),
      flow: get_dependency_version(:flow),
      req: get_dependency_version(:req)
    }
  end

  # Private helper functions

  defp get_application_version do
    case Application.spec(:prismatic, :vsn) do
      vsn when is_list(vsn) -> to_string(vsn)
      _ -> "unknown"
    end
  end

  defp get_environment do
    Application.get_env(:prismatic, :environment, :development) |> to_string()
  end

  defp get_application_start_time do
    case :application.get_key(:prismatic, :started_at) do
      {:ok, time} -> time
      _ -> :erlang.system_time(:second)
    end
  end

  defp get_agent_registry do
    # Try to get agents from agent registry
    try do
      case Code.ensure_loaded(Prismatic.Agents.Registry) do
        {:module, _} ->
          # Call list_agents/0 and convert to simple list of agent names
          Prismatic.Agents.Registry.list_agents()
          |> Enum.map(& &1.name)

        _ ->
          []
      end
    rescue
      _ -> []
    end
  end

  defp blackboard_available? do
    Code.ensure_loaded?(Prismatic.Blackboard)
  end

  defp pubsub_available? do
    Process.whereis(Prismatic.PubSub) != nil
  end

  defp get_available_llm_providers do
    try do
      config = Application.get_env(:prismatic, :llm_providers, [])
      Enum.map(config, fn {provider, _config} -> to_string(provider) end)
    rescue
      _ -> ["openai", "anthropic", "ollama", "mock"]
    end
  end

  defp get_available_storage_adapters do
    try do
      config = Application.get_env(:prismatic_storage, :adapters, [])
      Enum.map(config, fn {adapter, _config} -> to_string(adapter) end)
    rescue
      _ -> ["ets_cache", "database", "search", "graph"]
    end
  end

  defp count_osint_sources do
    # Count OSINT sources if available
    try do
      case File.dir?(Path.join([File.cwd!(), ".claude", "knowledge", "06-osint", "27k-sources"])) do
        true ->
          Path.join([File.cwd!(), ".claude", "knowledge", "06-osint", "27k-sources", "*.md"])
          |> Path.wildcard()
          |> length()

        false ->
          0
      end
    rescue
      _ -> 0
    end
  end

  defp agent_coordination_available? do
    Code.ensure_loaded?(Prismatic.AgentCoordination.Orchestrator)
  end

  defp get_api_endpoints do
    [
      "/api/health",
      "/api/metrics",
      "/api/adapters",
      "/api/mcp/describe",
      "/api/mcp/state",
      "/api/mcp/tools",
      "/api/mcp/exec",
      "/api/mcp/events"
    ]
  end

  defp get_auth_capabilities do
    %{
      required: Application.get_env(:prismatic, :mcp)[:require_auth] || false,
      methods: ["bearer_token"],
      roles: ["mcp.read", "mcp.exec"]
    }
  end

  defp get_pubsub_topics do
    # Get active PubSub topics if possible
    try do
      # This is a simplified implementation
      ["system_events", "agent_events", "blackboard_updates", "metrics"]
    rescue
      _ -> []
    end
  end

  defp count_pubsub_subscribers do
    # Count PubSub subscribers if possible
    try do
      case Process.whereis(Prismatic.PubSub) do
        nil -> 0
        # Placeholder count
        _pid -> 5
      end
    rescue
      _ -> 0
    end
  end

  defp get_blackboard_topics do
    try do
      case blackboard_available?() do
        true ->
          # Get all frames from blackboard and extract unique types as topics
          frames = Prismatic.Blackboard.get_all_frames()

          frames
          |> Enum.map(&Map.get(&1, :type))
          |> Enum.uniq()
          |> Enum.filter(&is_binary/1)
          |> Enum.sort()

        false ->
          []
      end
    rescue
      _ -> []
    end
  end

  defp count_blackboard_messages do
    try do
      case blackboard_available?() do
        true ->
          # Count all frames in the blackboard as messages
          frames = Prismatic.Blackboard.get_all_frames()
          length(frames)

        false ->
          0
      end
    rescue
      _ -> 0
    end
  end

  defp get_adapter_type(adapter) do
    case adapter do
      "ets_cache" -> "in_memory"
      "database" -> "relational"
      "search" -> "full_text_search"
      "graph" -> "graph_database"
      _ -> "unknown"
    end
  end

  defp get_adapter_status(adapter) do
    # Simplified status check
    try do
      case adapter do
        "ets_cache" ->
          "active"

        "database" ->
          case Repo.query("SELECT 1", []) do
            {:ok, _} -> "active"
            _ -> "error"
          end

        _ ->
          "unknown"
      end
    rescue
      _ -> "error"
    end
  end

  defp get_adapter_capabilities(adapter) do
    case adapter do
      "ets_cache" -> ["fast_read", "fast_write", "volatile"]
      "database" -> ["persistent", "transactions", "queries", "relationships"]
      "search" -> ["full_text_search", "faceted_search", "indexing"]
      "graph" -> ["graph_traversal", "relationships", "pattern_matching"]
      _ -> []
    end
  end

  defp get_default_storage_adapter do
    Application.get_env(:prismatic_storage, :default_adapter, :ets_cache) |> to_string()
  end

  defp get_llm_provider_status(provider) do
    # Simplified status check
    case provider do
      "mock" -> "active"
      _ -> "unknown"
    end
  end

  defp get_llm_provider_models(provider) do
    case provider do
      "openai" -> ["gpt-4", "gpt-3.5-turbo"]
      "anthropic" -> ["claude-3-opus", "claude-3-sonnet", "claude-3-haiku"]
      "ollama" -> ["llama2", "mistral", "codellama"]
      "mock" -> ["mock-model"]
      _ -> []
    end
  end

  defp get_llm_provider_capabilities(provider) do
    case provider do
      "openai" -> ["chat", "completions", "embeddings"]
      "anthropic" -> ["chat", "completions"]
      "ollama" -> ["chat", "completions", "local"]
      "mock" -> ["chat", "testing"]
      _ -> []
    end
  end

  defp llm_orchestrator_active? do
    Process.whereis(Prismatic.LLM.Orchestrator) != nil
  end

  defp llm_memory_manager_active? do
    Process.whereis(Prismatic.LLM.MemoryManager) != nil
  end

  defp get_dependency_version(dep) do
    try do
      case Application.spec(dep, :vsn) do
        vsn when is_list(vsn) -> to_string(vsn)
        _ -> "unknown"
      end
    rescue
      _ -> "unknown"
    end
  end

  @doc """
  Generate .claude infrastructure information.

  Provides comprehensive metadata about .claude directory resources including:
  - Commands registry (slash commands)
  - Agents registry (180+ specialized agents)
  - Knowledge base (835+ documents)
  - OSINT sources (27K+ sources)
  """
  @spec generate_claude_info() :: map()
  def generate_claude_info do
    %{
      commands: generate_claude_commands_info(),
      agents: generate_claude_agents_info(),
      knowledge: generate_claude_knowledge_info(),
      osint_sources: generate_claude_osint_info()
    }
  end

  defp generate_claude_commands_info do
    try do
      stats = Prismatic.MCP.Claude.Commands.get_categories()

      %{
        total: Enum.sum(Map.values(stats)),
        categories: Map.keys(stats),
        by_category: stats,
        available: true,
        path: ".claude/commands"
      }
    rescue
      _ ->
        %{
          total: 0,
          categories: [],
          by_category: %{},
          available: false,
          path: ".claude/commands"
        }
    end
  end

  defp generate_claude_agents_info do
    try do
      stats = Prismatic.MCP.Claude.Agents.get_stats()

      %{
        total: stats.total_agents,
        classifications: Map.keys(stats.by_classification),
        domains: Map.keys(stats.by_domain),
        by_classification: stats.by_classification,
        by_domain: stats.by_domain,
        by_authority: stats.by_authority,
        active_count: stats.active_count,
        discovery_enabled: true,
        path: ".claude/agents"
      }
    rescue
      _ ->
        %{
          total: 0,
          classifications: [],
          domains: [],
          by_classification: %{},
          by_domain: %{},
          by_authority: %{},
          active_count: 0,
          discovery_enabled: false,
          path: ".claude/agents"
        }
    end
  end

  defp generate_claude_knowledge_info do
    knowledge_path = Path.join([File.cwd!(), ".claude", "knowledge"])

    doc_count =
      case File.dir?(knowledge_path) do
        true ->
          Path.join(knowledge_path, "**/*.md")
          |> Path.wildcard()
          |> length()

        false ->
          0
      end

    # Get domain folders
    domains =
      case File.dir?(knowledge_path) do
        true ->
          File.ls!(knowledge_path)
          |> Enum.filter(fn name ->
            File.dir?(Path.join(knowledge_path, name))
          end)

        false ->
          []
      end

    %{
      documents: doc_count,
      domains: domains,
      search_enabled: doc_count > 0,
      path: ".claude/knowledge"
    }
  end

  defp generate_claude_osint_info do
    osint_path = Path.join([File.cwd!(), ".claude", "knowledge", "06-osint", "27k-sources"])

    source_count =
      case File.dir?(osint_path) do
        true ->
          Path.join(osint_path, "**/*.md")
          |> Path.wildcard()
          |> length()

        false ->
          0
      end

    # Extract categories from file structure
    categories =
      case File.dir?(osint_path) do
        true ->
          File.ls!(osint_path)
          |> Enum.filter(fn name ->
            File.dir?(Path.join(osint_path, name))
          end)

        false ->
          []
      end

    %{
      total: source_count,
      categories: categories,
      available: source_count > 0,
      path: ".claude/knowledge/06-osint/27k-sources"
    }
  end
end
