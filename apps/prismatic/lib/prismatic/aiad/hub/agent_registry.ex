defmodule Prismatic.AIAD.Hub.AgentRegistry do
  @moduledoc """
  Universal Agent Registry - Cross-Platform Agent Specification Hub

  This module implements a universal registry for AI agent specifications,
  enabling cross-platform discovery, sharing, and coordination of agents
  across Claude, Gemini, GPT, Zed, and other AI platforms.

  ## Architecture

  ```
  +------------------------------------------------------------------+
  |                   AGENT REGISTRY HUB                              |
  +------------------------------------------------------------------+
  |                                                                   |
  |  +-------------------+    +-------------------+                   |
  |  | Spec Repository   |    | Discovery Engine  |                   |
  |  | (Agent Storage)   |    | (Search/Match)    |                   |
  |  +--------+----------+    +--------+----------+                   |
  |           |                        |                              |
  |           v                        v                              |
  |  +-------------------------------------------+                    |
  |  |          Universal Spec Format             |                   |
  |  |   (Vendor-Neutral Agent Definitions)      |                    |
  |  +---------------------+---------------------+                    |
  |                        |                                          |
  |            +-----------+-----------+                              |
  |            v                       v                              |
  |  +-------------------+    +-------------------+                   |
  |  | Version Control   |    | Community Hub     |                   |
  |  | (Spec Evolution)  |    | (Sharing/Rating)  |                   |
  |  +-------------------+    +-------------------+                   |
  +------------------------------------------------------------------+
  ```

  ## Features

  1. **Universal Spec Format** - Vendor-neutral agent definitions
  2. **Cross-Platform Discovery** - Find agents across all platforms
  3. **Version Control** - Track agent specification evolution
  4. **Community Sharing** - Publish and discover community agents
  5. **Rating & Reviews** - Quality scoring for agents

  ## Usage

  ```elixir
  # Register a new agent
  {:ok, agent} = AgentRegistry.register(%{
    id: "osint-commander",
    name: "OSINT Intelligence Commander",
    capabilities: [:email_analysis, :domain_lookup],
    platforms: [:claude, :gemini, :gpt]
  })

  # Discover agents by capability
  {:ok, agents} = AgentRegistry.discover(capability: :email_analysis)

  # Get agent specification
  {:ok, spec} = AgentRegistry.get_spec("osint-commander", platform: :claude)
  ```
  """

  use GenServer
  require Logger

  # Configuration
  @ets_table :universal_agent_registry
  @spec_version "1.0.0"

  # Supported platforms
  @platforms [:claude, :gemini, :gpt, :zed, :aide, :cursor, :copilot, :generic]

  defstruct [
    :registry_id,
    :started_at,
    :config,
    :agents,
    :platform_adapters,
    :version_history,
    :metrics
  ]

  @type platform :: :claude | :gemini | :gpt | :zed | :aide | :cursor | :copilot | :generic

  @type agent_spec :: %{
          id: String.t(),
          name: String.t(),
          description: String.t(),
          version: String.t(),
          capabilities: [atom()],
          platforms: [platform()],
          classification: atom(),
          authority: atom(),
          triggers: [map()],
          outputs: [map()],
          dependencies: [String.t()],
          metadata: map()
        }

  @type discovery_result :: %{
          agents: [agent_spec()],
          total_count: non_neg_integer(),
          query: map(),
          discovered_at: DateTime.t()
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the Agent Registry.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Register a new agent specification.

  ## Parameters

  - `spec` - Agent specification map
  - `opts` - Options including :validate, :publish

  ## Returns

  - `{:ok, agent_spec}` - Registered agent
  """
  @spec register(map(), keyword()) :: {:ok, agent_spec()} | {:error, term()}
  def register(spec, opts \\ []) do
    GenServer.call(__MODULE__, {:register, spec, opts}, 10_000)
  end

  @doc """
  Update an existing agent specification.

  ## Parameters

  - `agent_id` - Agent identifier
  - `updates` - Map of updates
  - `opts` - Options

  ## Returns

  - `{:ok, agent_spec}` - Updated agent
  """
  @spec update(String.t(), map(), keyword()) :: {:ok, agent_spec()} | {:error, term()}
  def update(agent_id, updates, opts \\ []) do
    GenServer.call(__MODULE__, {:update, agent_id, updates, opts}, 10_000)
  end

  @doc """
  Discover agents matching criteria.

  ## Parameters

  - `opts` - Search criteria including :capability, :platform, :classification

  ## Returns

  - `{:ok, discovery_result}` - Matching agents
  """
  @spec discover(keyword()) :: {:ok, discovery_result()}
  def discover(opts \\ []) do
    GenServer.call(__MODULE__, {:discover, opts}, 10_000)
  end

  @doc """
  Get agent specification, optionally adapted for a specific platform.

  ## Parameters

  - `agent_id` - Agent identifier
  - `opts` - Options including :platform

  ## Returns

  - `{:ok, agent_spec}` - Agent specification
  """
  @spec get_spec(String.t(), keyword()) :: {:ok, agent_spec()} | {:error, :not_found}
  def get_spec(agent_id, opts \\ []) do
    GenServer.call(__MODULE__, {:get_spec, agent_id, opts}, 5_000)
  end

  @doc """
  List all registered agents.

  ## Parameters

  - `opts` - Filter options

  ## Returns

  - `{:ok, [agent_spec]}` - List of agents
  """
  @spec list_agents(keyword()) :: {:ok, [agent_spec()]}
  def list_agents(opts \\ []) do
    GenServer.call(__MODULE__, {:list_agents, opts}, 5_000)
  end

  @doc """
  Export agent specification in platform-specific format.

  ## Parameters

  - `agent_id` - Agent identifier
  - `platform` - Target platform
  - `opts` - Export options

  ## Returns

  - `{:ok, exported_spec}` - Platform-specific specification
  """
  @spec export(String.t(), platform(), keyword()) :: {:ok, map()} | {:error, term()}
  def export(agent_id, platform, opts \\ []) do
    GenServer.call(__MODULE__, {:export, agent_id, platform, opts}, 10_000)
  end

  @doc """
  Import agent specification from platform-specific format.

  ## Parameters

  - `platform_spec` - Platform-specific specification
  - `platform` - Source platform
  - `opts` - Import options

  ## Returns

  - `{:ok, agent_spec}` - Imported and registered agent
  """
  @spec import_spec(map(), platform(), keyword()) :: {:ok, agent_spec()} | {:error, term()}
  def import_spec(platform_spec, platform, opts \\ []) do
    GenServer.call(__MODULE__, {:import, platform_spec, platform, opts}, 10_000)
  end

  @doc """
  Publish agent to community hub.

  ## Parameters

  - `agent_id` - Agent identifier
  - `opts` - Publishing options

  ## Returns

  - `{:ok, publication_info}` - Publication details
  """
  @spec publish(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def publish(agent_id, opts \\ []) do
    GenServer.call(__MODULE__, {:publish, agent_id, opts}, 10_000)
  end

  @doc """
  Get registry statistics.
  """
  @spec get_stats() :: {:ok, map()}
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 5_000)
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  def init(opts) do
    registry_id = "agent-registry-#{:rand.uniform(100_000)}"

    # Initialize ETS table
    :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])

    # Load existing agents from AIAD directory
    initial_agents = load_aiad_agents()

    state = %__MODULE__{
      registry_id: registry_id,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      config: %{
        spec_version: @spec_version,
        platforms: @platforms,
        auto_sync: Keyword.get(opts, :auto_sync, true),
        validation_level: Keyword.get(opts, :validation, :strict)
      },
      agents: initial_agents,
      platform_adapters: initialize_platform_adapters(),
      version_history: %{},
      metrics: %{
        agents_registered: map_size(initial_agents),
        discoveries_performed: 0,
        exports_performed: 0,
        imports_performed: 0,
        publications: 0
      }
    }

    # Store agents in ETS
    Enum.each(initial_agents, fn {id, agent} ->
      :ets.insert(@ets_table, {id, agent})
    end)

    Logger.info("[AgentRegistry] Initialized with #{map_size(initial_agents)} agents")

    {:ok, state}
  end

  @impl true
  def handle_call({:register, spec, opts}, _from, state) do
    case do_register(spec, opts, state) do
      {:ok, agent, new_state} ->
        {:reply, {:ok, agent}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:update, agent_id, updates, opts}, _from, state) do
    case do_update(agent_id, updates, opts, state) do
      {:ok, agent, new_state} ->
        {:reply, {:ok, agent}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:discover, opts}, _from, state) do
    result = do_discover(opts, state)

    new_metrics = %{
      state.metrics
      | discoveries_performed: state.metrics.discoveries_performed + 1
    }

    {:reply, {:ok, result}, %{state | metrics: new_metrics}}
  end

  @impl true
  def handle_call({:get_spec, agent_id, opts}, _from, state) do
    case Map.get(state.agents, agent_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      agent ->
        adapted = maybe_adapt_for_platform(agent, opts, state)
        {:reply, {:ok, adapted}, state}
    end
  end

  @impl true
  def handle_call({:list_agents, opts}, _from, state) do
    agents = filter_agents(Map.values(state.agents), opts)
    {:reply, {:ok, agents}, state}
  end

  @impl true
  def handle_call({:export, agent_id, platform, opts}, _from, state) do
    case Map.get(state.agents, agent_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      agent ->
        exported = export_for_platform(agent, platform, opts, state)
        new_metrics = %{state.metrics | exports_performed: state.metrics.exports_performed + 1}
        {:reply, {:ok, exported}, %{state | metrics: new_metrics}}
    end
  end

  @impl true
  def handle_call({:import, platform_spec, platform, opts}, _from, state) do
    case do_import(platform_spec, platform, opts, state) do
      {:ok, agent, new_state} ->
        {:reply, {:ok, agent}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:publish, agent_id, opts}, _from, state) do
    case do_publish(agent_id, opts, state) do
      {:ok, publication, new_state} ->
        {:reply, {:ok, publication}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      registry_id: state.registry_id,
      started_at: state.started_at,
      uptime_seconds:
        DateTime.diff(
          DateTime.utc_now() |> DateTime.truncate(:second),
          state.started_at,
          :second
        ),
      config: state.config,
      agent_count: map_size(state.agents),
      agents_by_platform: count_by_platform(state.agents),
      agents_by_classification: count_by_classification(state.agents),
      metrics: state.metrics
    }

    {:reply, {:ok, stats}, state}
  end

  # ============================================================================
  # Private Implementation - Registration
  # ============================================================================

  defp do_register(spec, opts, state) do
    try do
      # Validate spec
      case validate_spec(spec, state.config.validation_level) do
        :ok -> :ok
        {:error, reason} -> throw({:validation_error, reason})
      end

      # Generate ID if not provided
      agent_id = Map.get(spec, :id) || generate_agent_id(spec)

      # Check for duplicates
      if Map.has_key?(state.agents, agent_id) and not Keyword.get(opts, :force, false) do
        throw({:duplicate, agent_id})
      end

      # Build full agent spec
      agent = build_agent_spec(spec, agent_id)

      # Store in agents map and ETS
      new_agents = Map.put(state.agents, agent_id, agent)
      :ets.insert(@ets_table, {agent_id, agent})

      # Update version history
      new_history =
        Map.put(state.version_history, agent_id, [
          %{version: agent.version, timestamp: DateTime.utc_now(), action: :created}
        ])

      # Update metrics
      new_metrics = %{state.metrics | agents_registered: state.metrics.agents_registered + 1}

      Logger.info("[AgentRegistry] Registered agent: #{agent_id}")

      {:ok, agent,
       %{state | agents: new_agents, version_history: new_history, metrics: new_metrics}}
    catch
      {:validation_error, reason} ->
        {:error, {:validation_failed, reason}}

      {:duplicate, id} ->
        {:error, {:duplicate_agent, id}}
    end
  end

  defp validate_spec(spec, :strict) do
    required_fields = [:name, :capabilities]

    missing = Enum.filter(required_fields, &(not Map.has_key?(spec, &1)))

    if Enum.empty?(missing) do
      :ok
    else
      {:error, {:missing_fields, missing}}
    end
  end

  defp validate_spec(spec, :relaxed) do
    if Map.has_key?(spec, :name) do
      :ok
    else
      {:error, :missing_name}
    end
  end

  defp validate_spec(_spec, _), do: :ok

  defp build_agent_spec(spec, agent_id) do
    %{
      id: agent_id,
      name: Map.get(spec, :name, "Unnamed Agent"),
      description: Map.get(spec, :description, ""),
      version: Map.get(spec, :version, "1.0.0"),
      capabilities: Map.get(spec, :capabilities, []),
      platforms: Map.get(spec, :platforms, @platforms),
      classification: Map.get(spec, :classification, :general),
      authority: Map.get(spec, :authority, :standard),
      triggers: Map.get(spec, :triggers, []),
      outputs: Map.get(spec, :outputs, []),
      dependencies: Map.get(spec, :dependencies, []),
      metadata:
        Map.merge(
          Map.get(spec, :metadata, %{}),
          %{
            registered_at: DateTime.utc_now() |> DateTime.truncate(:second),
            spec_version: @spec_version
          }
        )
    }
  end

  defp generate_agent_id(spec) do
    name = Map.get(spec, :name, "unnamed")

    slug =
      name
      |> String.downcase()
      |> String.replace(~r/[^a-z0-9]+/, "-")
      |> String.trim("-")

    timestamp = DateTime.utc_now() |> DateTime.to_unix()
    "#{slug}-#{timestamp}"
  end

  # ============================================================================
  # Private Implementation - Update
  # ============================================================================

  defp do_update(agent_id, updates, _opts, state) do
    case Map.get(state.agents, agent_id) do
      nil ->
        {:error, :not_found}

      agent ->
        # Increment version if not specified
        new_version =
          Map.get(updates, :version) ||
            increment_version(agent.version)

        updated_agent =
          agent
          |> Map.merge(updates)
          |> Map.put(:version, new_version)
          |> Map.update(:metadata, %{}, fn meta ->
            Map.put(meta, :updated_at, DateTime.utc_now() |> DateTime.truncate(:second))
          end)

        # Update stores
        new_agents = Map.put(state.agents, agent_id, updated_agent)
        :ets.insert(@ets_table, {agent_id, updated_agent})

        # Update version history
        history_entry = %{
          version: new_version,
          timestamp: DateTime.utc_now(),
          action: :updated,
          changes: Map.keys(updates)
        }

        new_history =
          Map.update(state.version_history, agent_id, [history_entry], fn h ->
            [history_entry | Enum.take(h, 99)]
          end)

        {:ok, updated_agent, %{state | agents: new_agents, version_history: new_history}}
    end
  end

  defp increment_version(version) do
    case String.split(version, ".") do
      [major, minor, patch] ->
        new_patch = String.to_integer(patch) + 1
        "#{major}.#{minor}.#{new_patch}"

      _ ->
        "1.0.1"
    end
  end

  # ============================================================================
  # Private Implementation - Discovery
  # ============================================================================

  defp do_discover(opts, state) do
    agents = Map.values(state.agents)

    filtered =
      agents
      |> filter_by_capability(Keyword.get(opts, :capability))
      |> filter_by_platform(Keyword.get(opts, :platform))
      |> filter_by_classification(Keyword.get(opts, :classification))
      |> filter_by_authority(Keyword.get(opts, :authority))
      |> filter_by_search(Keyword.get(opts, :search))

    %{
      agents: filtered,
      total_count: length(filtered),
      query: Enum.into(opts, %{}),
      discovered_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp filter_by_capability(agents, nil), do: agents

  defp filter_by_capability(agents, capability) when is_atom(capability) do
    Enum.filter(agents, &(capability in &1.capabilities))
  end

  defp filter_by_capability(agents, capabilities) when is_list(capabilities) do
    Enum.filter(agents, fn agent ->
      Enum.any?(capabilities, &(&1 in agent.capabilities))
    end)
  end

  defp filter_by_platform(agents, nil), do: agents

  defp filter_by_platform(agents, platform) when is_atom(platform) do
    Enum.filter(agents, &(platform in &1.platforms))
  end

  defp filter_by_classification(agents, nil), do: agents

  defp filter_by_classification(agents, classification) do
    Enum.filter(agents, &(&1.classification == classification))
  end

  defp filter_by_authority(agents, nil), do: agents

  defp filter_by_authority(agents, authority) do
    Enum.filter(agents, &(&1.authority == authority))
  end

  defp filter_by_search(agents, nil), do: agents

  defp filter_by_search(agents, search_term) when is_binary(search_term) do
    search_lower = String.downcase(search_term)

    Enum.filter(agents, fn agent ->
      String.contains?(String.downcase(agent.name), search_lower) or
        String.contains?(String.downcase(agent.description), search_lower)
    end)
  end

  defp filter_agents(agents, opts) do
    agents
    |> filter_by_capability(Keyword.get(opts, :capability))
    |> filter_by_platform(Keyword.get(opts, :platform))
    |> filter_by_classification(Keyword.get(opts, :classification))
  end

  # ============================================================================
  # Private Implementation - Platform Adaptation
  # ============================================================================

  defp maybe_adapt_for_platform(agent, opts, state) do
    case Keyword.get(opts, :platform) do
      nil -> agent
      platform -> adapt_for_platform(agent, platform, state)
    end
  end

  defp adapt_for_platform(agent, platform, state) do
    adapter = Map.get(state.platform_adapters, platform, state.platform_adapters.generic)
    adapter.adapt(agent)
  end

  defp export_for_platform(agent, platform, _opts, state) do
    adapter = Map.get(state.platform_adapters, platform, state.platform_adapters.generic)
    adapter.export(agent)
  end

  defp initialize_platform_adapters do
    %{
      claude: %{
        adapt: &adapt_for_claude/1,
        export: &export_for_claude/1,
        import: &import_from_claude/1
      },
      gemini: %{
        adapt: &adapt_for_gemini/1,
        export: &export_for_gemini/1,
        import: &import_from_gemini/1
      },
      gpt: %{
        adapt: &adapt_for_gpt/1,
        export: &export_for_gpt/1,
        import: &import_from_gpt/1
      },
      zed: %{
        adapt: &adapt_for_zed/1,
        export: &export_for_zed/1,
        import: &import_from_zed/1
      },
      generic: %{
        adapt: &identity/1,
        export: &identity/1,
        import: &identity/1
      }
    }
  end

  # Claude adaptations
  defp adapt_for_claude(agent) do
    Map.merge(agent, %{
      platform_specific: %{
        slash_command: "/#{String.replace(agent.id, "-", "_")}",
        tool_use: true,
        parallel_tools: true
      }
    })
  end

  defp export_for_claude(agent) do
    %{
      "agent-spec" => %{
        "id" => agent.id,
        "name" => agent.name,
        "version" => agent.version,
        "classification" => Atom.to_string(agent.classification),
        "capabilities" => Enum.map(agent.capabilities, &Atom.to_string/1),
        "triggers" => agent.triggers,
        "outputs" => agent.outputs
      },
      "claude_specific" => %{
        "supports_mcp" => true,
        "supports_artifacts" => true,
        "model_preference" => "claude-3-opus-20240229"
      }
    }
  end

  defp import_from_claude(spec) do
    agent_spec = Map.get(spec, "agent-spec", %{})

    %{
      id: Map.get(agent_spec, "id"),
      name: Map.get(agent_spec, "name"),
      version: Map.get(agent_spec, "version", "1.0.0"),
      capabilities:
        (Map.get(agent_spec, "capabilities", []) || [])
        |> Enum.map(&safe_to_atom/1),
      classification: safe_to_atom(Map.get(agent_spec, "classification", "general")),
      platforms: [:claude]
    }
  end

  # Gemini adaptations
  defp adapt_for_gemini(agent) do
    Map.merge(agent, %{
      platform_specific: %{
        function_calling: true,
        grounding: Map.get(agent.metadata, :grounding, false),
        code_execution: :analysis in agent.capabilities
      }
    })
  end

  defp export_for_gemini(agent) do
    %{
      "name" => agent.id,
      "displayName" => agent.name,
      "description" => agent.description,
      "functions" =>
        Enum.map(agent.capabilities, fn cap ->
          %{
            "name" => Atom.to_string(cap),
            "description" => "Capability: #{cap}"
          }
        end)
    }
  end

  defp import_from_gemini(spec) do
    %{
      id: Map.get(spec, "name"),
      name: Map.get(spec, "displayName", Map.get(spec, "name")),
      description: Map.get(spec, "description", ""),
      capabilities:
        (Map.get(spec, "functions", []) || [])
        |> Enum.map(&safe_to_atom(Map.get(&1, "name", ""))),
      platforms: [:gemini]
    }
  end

  # GPT adaptations
  defp adapt_for_gpt(agent) do
    Map.merge(agent, %{
      platform_specific: %{
        gpt_name: "gpt-#{agent.id}",
        tools: Enum.map(agent.capabilities, &build_gpt_tool/1)
      }
    })
  end

  defp export_for_gpt(agent) do
    %{
      "name" => agent.name,
      "description" => agent.description,
      "instructions" => build_gpt_instructions(agent),
      "tools" =>
        Enum.map(agent.capabilities, fn cap ->
          %{
            "type" => "function",
            "function" => %{
              "name" => Atom.to_string(cap),
              "description" => "Execute #{cap} capability"
            }
          }
        end)
    }
  end

  defp import_from_gpt(spec) do
    %{
      id: Map.get(spec, "name") |> String.downcase() |> String.replace(" ", "-"),
      name: Map.get(spec, "name"),
      description: Map.get(spec, "description", ""),
      capabilities:
        (Map.get(spec, "tools", []) || [])
        |> Enum.filter(&(&1["type"] == "function"))
        |> Enum.map(&safe_to_atom(get_in(&1, ["function", "name"]) || "")),
      platforms: [:gpt]
    }
  end

  defp build_gpt_tool(capability) do
    %{
      "type" => "function",
      "function" => %{
        "name" => Atom.to_string(capability),
        "description" => "Execute #{capability}",
        "parameters" => %{"type" => "object", "properties" => %{}}
      }
    }
  end

  defp build_gpt_instructions(agent) do
    """
    You are #{agent.name}.

    #{agent.description}

    Your capabilities include: #{Enum.join(Enum.map(agent.capabilities, &Atom.to_string/1), ", ")}
    """
  end

  # Zed adaptations
  defp adapt_for_zed(agent) do
    Map.merge(agent, %{
      platform_specific: %{
        workspace_integration: true,
        terminal_commands: Enum.map(agent.capabilities, &build_zed_command/1)
      }
    })
  end

  defp export_for_zed(agent) do
    %{
      "id" => agent.id,
      "name" => agent.name,
      "commands" =>
        Enum.map(agent.capabilities, fn cap ->
          %{
            "name" => Atom.to_string(cap),
            "command" => "zed-#{agent.id}-#{cap}"
          }
        end)
    }
  end

  defp import_from_zed(spec) do
    %{
      id: Map.get(spec, "id"),
      name: Map.get(spec, "name"),
      capabilities:
        (Map.get(spec, "commands", []) || [])
        |> Enum.map(&safe_to_atom(Map.get(&1, "name", ""))),
      platforms: [:zed]
    }
  end

  defp build_zed_command(capability) do
    %{
      "name" => Atom.to_string(capability),
      "type" => "terminal.execute"
    }
  end

  defp identity(x), do: x

  # ============================================================================
  # Private Implementation - Import
  # ============================================================================

  defp do_import(platform_spec, platform, opts, state) do
    adapter = Map.get(state.platform_adapters, platform, state.platform_adapters.generic)

    imported = adapter.import.(platform_spec)

    # Merge with platform information
    imported =
      Map.update(imported, :platforms, [platform], fn platforms ->
        Enum.uniq([platform | platforms])
      end)

    # Register the imported agent
    case do_register(imported, opts, state) do
      {:ok, agent, new_state} ->
        new_metrics = %{
          new_state.metrics
          | imports_performed: new_state.metrics.imports_performed + 1
        }

        {:ok, agent, %{new_state | metrics: new_metrics}}

      error ->
        error
    end
  end

  # ============================================================================
  # Private Implementation - Publishing
  # ============================================================================

  defp do_publish(agent_id, _opts, state) do
    case Map.get(state.agents, agent_id) do
      nil ->
        {:error, :not_found}

      agent ->
        # Mark as published
        published_agent =
          Map.update(agent, :metadata, %{}, fn meta ->
            Map.merge(meta, %{
              published: true,
              published_at: DateTime.utc_now() |> DateTime.truncate(:second),
              publication_id: generate_publication_id()
            })
          end)

        # Update stores
        new_agents = Map.put(state.agents, agent_id, published_agent)
        :ets.insert(@ets_table, {agent_id, published_agent})

        publication = %{
          agent_id: agent_id,
          publication_id: published_agent.metadata.publication_id,
          published_at: published_agent.metadata.published_at,
          platforms: published_agent.platforms
        }

        new_metrics = %{state.metrics | publications: state.metrics.publications + 1}

        {:ok, publication, %{state | agents: new_agents, metrics: new_metrics}}
    end
  end

  # ============================================================================
  # Private Implementation - AIAD Loading
  # ============================================================================

  defp load_aiad_agents do
    # Use GitTrees for O(1) indexed lookup instead of O(n) filesystem traversal
    # GitTrees.list_files always returns {:ok, files} with fallback to empty list
    aiad_path = ".aiad/agents"
    {:ok, files} = PrismaticCore.GitTrees.list_files(aiad_path, extension: ".agent.md")

    files
    |> Enum.map(&load_agent_from_file/1)
    |> Enum.reject(&is_nil/1)
    |> Map.new(fn agent -> {agent.id, agent} end)
  rescue
    _ -> %{}
  end

  defp load_agent_from_file(path) do
    case File.read(path) do
      {:ok, content} ->
        parse_agent_markdown(content, path)

      {:error, _} ->
        nil
    end
  end

  defp parse_agent_markdown(content, path) do
    # Extract agent ID from filename
    filename = Path.basename(path, ".agent.md")

    # Try to extract name from first heading
    name =
      case Regex.run(~r/^#\s+(.+)$/m, content) do
        [_, name] -> String.trim(name)
        _ -> filename
      end

    # Try to extract capabilities from content
    capabilities =
      case Regex.scan(~r/capabilities?:?\s*\[([^\]]+)\]/i, content) do
        [[_, caps]] ->
          caps
          |> String.split(",")
          |> Enum.map(&String.trim/1)
          |> Enum.map(&safe_to_atom/1)

        _ ->
          []
      end

    %{
      id: filename,
      name: name,
      description: extract_description(content),
      version: "1.0.0",
      capabilities: capabilities,
      platforms: @platforms,
      classification: :aiad,
      authority: :standard,
      triggers: [],
      outputs: [],
      dependencies: [],
      metadata: %{
        source: :aiad_file,
        source_path: path,
        loaded_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    }
  end

  defp extract_description(content) do
    # Get first paragraph after heading
    case Regex.run(~r/^#.+\n\n(.+?)(?:\n\n|$)/ms, content) do
      [_, desc] -> String.trim(desc) |> String.slice(0, 500)
      _ -> ""
    end
  end

  # ============================================================================
  # Private Implementation - Utilities
  # ============================================================================

  defp count_by_platform(agents) do
    agents
    |> Map.values()
    |> Enum.flat_map(& &1.platforms)
    |> Enum.frequencies()
  end

  defp count_by_classification(agents) do
    agents
    |> Map.values()
    |> Enum.group_by(& &1.classification)
    |> Enum.map(fn {class, list} -> {class, length(list)} end)
    |> Map.new()
  end

  defp safe_to_atom(str) when is_binary(str) do
    str
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9_]/, "_")
    |> String.to_existing_atom()
  rescue
    _ -> :unknown
  end

  defp safe_to_atom(atom) when is_atom(atom), do: atom
  defp safe_to_atom(_), do: :unknown

  defp generate_publication_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "pub-#{timestamp}-#{random}"
  end
end
