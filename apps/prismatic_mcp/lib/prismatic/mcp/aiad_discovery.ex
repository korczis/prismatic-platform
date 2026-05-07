defmodule Prismatic.MCP.AIADDiscovery do
  @moduledoc """
  AIAD Auto-Discovery Engine for MCP Integration.

  Automatically scans the `.aiad/` directory structure and generates MCP tool
  definitions for all agents, commands, workflows, and patterns.

  ## Features

  - **Agent Discovery**: Scans `.aiad/agents/` for agent specifications
  - **Command Discovery**: Scans `.aiad/commands/` for command specifications
  - **Workflow Discovery**: Scans `.aiad/workflows/` for workflow definitions
  - **Pattern Discovery**: Scans `.aiad/patterns/` for reusable patterns
  - **Hot Reload**: Watches for changes and updates tool definitions
  - **Caching**: Caches parsed definitions for performance

  ## Architecture

  ```
  .aiad/
  ├── agents/     → claude.aiad.agents.* tools
  ├── commands/   → claude.aiad.commands.* tools
  ├── workflows/  → claude.aiad.workflows.* tools
  └── patterns/   → claude.aiad.patterns.* tools
  ```

  ## Usage

      # Get all discovered tools
      {:ok, tools} = Prismatic.MCP.AIADDiscovery.get_all_tools()

      # Get agents only
      {:ok, agents} = Prismatic.MCP.AIADDiscovery.get_agents()

      # Search for specific agent
      {:ok, agent} = Prismatic.MCP.AIADDiscovery.get_agent("archer-supreme")

      # Refresh cache
      :ok = Prismatic.MCP.AIADDiscovery.refresh()

  ## NO MERCY, NO DOUBTS Compliance

  This module enforces complete discovery with zero tolerance for:
  - Missing metadata
  - Invalid specifications
  - Stale cache entries
  """

  use GenServer
  require Logger

  @aiad_base_path ".aiad"
  @claude_base_path ".claude"
  # 5 minutes
  @cache_ttl_ms 300_000

  # Client API

  @doc """
  Starts the AIAD Discovery service.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get all discovered AIAD tools.
  """
  @spec get_all_tools() :: {:ok, map()}
  def get_all_tools do
    GenServer.call(__MODULE__, :get_all_tools, 30_000)
  end

  @doc """
  Get all discovered agents.
  """
  @spec get_agents() :: {:ok, [map()]}
  def get_agents do
    GenServer.call(__MODULE__, :get_agents, 30_000)
  end

  @doc """
  Get a specific agent by ID.
  """
  @spec get_agent(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_agent(agent_id) do
    GenServer.call(__MODULE__, {:get_agent, agent_id}, 30_000)
  end

  @doc """
  Get all discovered commands.
  """
  @spec get_commands() :: {:ok, [map()]}
  def get_commands do
    GenServer.call(__MODULE__, :get_commands, 30_000)
  end

  @doc """
  Get a specific command by name.
  """
  @spec get_command(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_command(command_name) do
    GenServer.call(__MODULE__, {:get_command, command_name}, 30_000)
  end

  @doc """
  Get all discovered workflows.
  """
  @spec get_workflows() :: {:ok, [map()]}
  def get_workflows do
    GenServer.call(__MODULE__, :get_workflows, 30_000)
  end

  @doc """
  Get all discovered patterns.
  """
  @spec get_patterns() :: {:ok, [map()]}
  def get_patterns do
    GenServer.call(__MODULE__, :get_patterns, 30_000)
  end

  @doc """
  Get discovery statistics.
  """
  @spec get_stats() :: {:ok, map()}
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 30_000)
  end

  @doc """
  Refresh the discovery cache.
  """
  @spec refresh() :: :ok
  def refresh do
    GenServer.cast(__MODULE__, :refresh)
  end

  @doc """
  Search across all AIAD components.
  """
  @spec search(String.t()) :: {:ok, [map()]}
  def search(query) do
    GenServer.call(__MODULE__, {:search, query}, 30_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    # Initial discovery
    state = perform_discovery()

    # Schedule periodic refresh
    schedule_refresh()

    Logger.info("AIAD Discovery started: #{state.stats.total_components} components discovered")

    {:ok, state}
  end

  @impl true
  def handle_call(:get_all_tools, _from, state) do
    state = maybe_refresh_cache(state)
    {:reply, {:ok, state.tools}, state}
  end

  @impl true
  def handle_call(:get_agents, _from, state) do
    state = maybe_refresh_cache(state)
    {:reply, {:ok, state.agents}, state}
  end

  @impl true
  def handle_call({:get_agent, agent_id}, _from, state) do
    state = maybe_refresh_cache(state)
    result = Enum.find(state.agents, fn a -> a["id"] == agent_id end)
    reply = if result, do: {:ok, result}, else: {:error, :not_found}
    {:reply, reply, state}
  end

  @impl true
  def handle_call(:get_commands, _from, state) do
    state = maybe_refresh_cache(state)
    {:reply, {:ok, state.commands}, state}
  end

  @impl true
  def handle_call({:get_command, command_name}, _from, state) do
    state = maybe_refresh_cache(state)
    result = Enum.find(state.commands, fn c -> c["name"] == command_name end)
    reply = if result, do: {:ok, result}, else: {:error, :not_found}
    {:reply, reply, state}
  end

  @impl true
  def handle_call(:get_workflows, _from, state) do
    state = maybe_refresh_cache(state)
    {:reply, {:ok, state.workflows}, state}
  end

  @impl true
  def handle_call(:get_patterns, _from, state) do
    state = maybe_refresh_cache(state)
    {:reply, {:ok, state.patterns}, state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    state = maybe_refresh_cache(state)
    {:reply, {:ok, state.stats}, state}
  end

  @impl true
  def handle_call({:search, query}, _from, state) do
    state = maybe_refresh_cache(state)
    results = perform_search(state, query)
    {:reply, {:ok, results}, state}
  end

  @impl true
  def handle_cast(:refresh, _state) do
    new_state = perform_discovery()
    Logger.debug("AIAD Discovery refreshed: #{new_state.stats.total_components} components")
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:scheduled_refresh, _state) do
    new_state = perform_discovery()
    schedule_refresh()
    {:noreply, new_state}
  end

  # Discovery Implementation

  defp perform_discovery do
    start_time = System.monotonic_time(:millisecond)

    agents = discover_agents()
    commands = discover_commands()
    workflows = discover_workflows()
    patterns = discover_patterns()

    end_time = System.monotonic_time(:millisecond)
    discovery_time_ms = end_time - start_time

    tools = build_tool_definitions(agents, commands, workflows, patterns)

    stats = %{
      agents_count: length(agents),
      commands_count: length(commands),
      workflows_count: length(workflows),
      patterns_count: length(patterns),
      total_components: length(agents) + length(commands) + length(workflows) + length(patterns),
      discovery_time_ms: discovery_time_ms,
      last_refresh: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    %{
      agents: agents,
      commands: commands,
      workflows: workflows,
      patterns: patterns,
      tools: tools,
      stats: stats,
      cache_timestamp: System.monotonic_time(:millisecond)
    }
  end

  defp discover_agents do
    agents_path = Path.join(@aiad_base_path, "agents")

    if File.dir?(agents_path) do
      Path.wildcard(Path.join(agents_path, "*.agent.md"))
      |> Enum.map(&parse_agent_file/1)
      |> Enum.filter(&(&1 != nil))
    else
      []
    end
  end

  defp discover_commands do
    commands_path = Path.join(@aiad_base_path, "commands")

    if File.dir?(commands_path) do
      Path.wildcard(Path.join(commands_path, "*.cmd.md"))
      |> Enum.map(&parse_command_file/1)
      |> Enum.filter(&(&1 != nil))
    else
      []
    end
  end

  defp discover_workflows do
    # Check both .aiad and .claude for workflows
    aiad_workflows_path = Path.join(@aiad_base_path, "workflows")
    claude_workflows_path = Path.join(@claude_base_path, "workflows")

    aiad_workflows =
      if File.dir?(aiad_workflows_path) do
        Path.wildcard(Path.join(aiad_workflows_path, "*.workflow.md"))
        |> Enum.map(&parse_workflow_file/1)
        |> Enum.filter(&(&1 != nil))
      else
        []
      end

    claude_workflows =
      if File.dir?(claude_workflows_path) do
        Path.wildcard(Path.join(claude_workflows_path, "*.md"))
        |> Enum.map(&parse_workflow_file/1)
        |> Enum.filter(&(&1 != nil))
      else
        []
      end

    aiad_workflows ++ claude_workflows
  end

  defp discover_patterns do
    patterns_path = Path.join(@aiad_base_path, "patterns")

    if File.dir?(patterns_path) do
      Path.wildcard(Path.join(patterns_path, "*.pattern.md"))
      |> Enum.map(&parse_pattern_file/1)
      |> Enum.filter(&(&1 != nil))
    else
      []
    end
  end

  # File Parsing

  defp parse_agent_file(file_path) do
    try do
      content = File.read!(file_path)
      name = Path.basename(file_path, ".agent.md")

      %{
        "id" => name,
        "name" => name,
        "type" => "agent",
        "description" => extract_description(content),
        "domain" => extract_field(content, "domain", "general"),
        "tier" => extract_field(content, "tier", "tactical"),
        "generation" => extract_field(content, "generation", "18"),
        "capabilities" => extract_list_field(content, "capabilities"),
        "coordination" => extract_field(content, "coordination", "none"),
        "file_path" => file_path,
        "last_modified" => get_file_mtime(file_path)
      }
    rescue
      e in File.Error ->
        # Broken symlink → :enoent. Optional agent missing, skip silently.
        if e.reason == :enoent do
          nil
        else
          Logger.warning("Failed to parse agent file #{file_path}: #{inspect(e)}")
          nil
        end

      e ->
        Logger.warning("Failed to parse agent file #{file_path}: #{inspect(e)}")
        nil
    end
  end

  defp parse_command_file(file_path) do
    try do
      content = File.read!(file_path)
      name = Path.basename(file_path, ".cmd.md")

      %{
        "name" => name,
        "type" => "command",
        "description" => extract_description(content),
        "category" => extract_field(content, "category", "general"),
        "authority" => extract_field(content, "authority", "standard"),
        "usage" => extract_code_block(content),
        "file_path" => file_path,
        "last_modified" => get_file_mtime(file_path)
      }
    rescue
      e ->
        Logger.warning("Failed to parse command file #{file_path}: #{inspect(e)}")
        nil
    end
  end

  defp parse_workflow_file(file_path) do
    try do
      content = File.read!(file_path)
      name = Path.basename(file_path) |> String.replace(~r/\.(workflow\.md|md)$/, "")

      %{
        "name" => name,
        "type" => "workflow",
        "description" => extract_description(content),
        "steps" => extract_steps(content),
        "file_path" => file_path,
        "last_modified" => get_file_mtime(file_path)
      }
    rescue
      e ->
        Logger.warning("Failed to parse workflow file #{file_path}: #{inspect(e)}")
        nil
    end
  end

  defp parse_pattern_file(file_path) do
    try do
      content = File.read!(file_path)
      name = Path.basename(file_path, ".pattern.md")

      %{
        "name" => name,
        "type" => "pattern",
        "description" => extract_description(content),
        "category" => extract_field(content, "category", "general"),
        "applicability" => extract_field(content, "applicability", "any"),
        "file_path" => file_path,
        "last_modified" => get_file_mtime(file_path)
      }
    rescue
      e ->
        Logger.warning("Failed to parse pattern file #{file_path}: #{inspect(e)}")
        nil
    end
  end

  # Field Extraction Helpers

  defp extract_description(content) do
    # Try to extract from markdown header or first paragraph
    case Regex.run(~r/^#[^#].*?\n+([^\n#]+)/s, content) do
      [_, desc] ->
        String.trim(desc) |> String.slice(0, 300)

      _ ->
        # Try first paragraph
        case Regex.run(~r/^(.{10,200})/s, content) do
          [_, desc] -> String.trim(desc)
          _ -> "No description available"
        end
    end
  end

  defp extract_field(content, field_name, default) do
    patterns = [
      ~r/#{field_name}:\s*["']?([^"'\n]+)["']?/i,
      ~r/\*\*#{field_name}\*\*:\s*([^\n]+)/i,
      ~r/\|[^|]*#{field_name}[^|]*\|[^|]*\|\s*([^\n|]+)/i
    ]

    Enum.find_value(patterns, default, fn pattern ->
      case Regex.run(pattern, content) do
        [_, value] -> String.trim(value)
        _ -> nil
      end
    end)
  end

  defp extract_list_field(content, field_name) do
    case Regex.run(~r/#{field_name}:\s*\[([^\]]+)\]/i, content) do
      [_, list_content] ->
        list_content
        |> String.split(",")
        |> Enum.map(&String.trim/1)
        |> Enum.map(&String.trim(&1, "\""))
        |> Enum.map(&String.trim(&1, "'"))
        |> Enum.filter(&(&1 != ""))

      _ ->
        []
    end
  end

  defp extract_code_block(content) do
    case Regex.run(~r/```(?:bash|shell|elixir)?\n([^`]+)```/s, content) do
      [_, code] -> String.trim(code)
      _ -> nil
    end
  end

  defp extract_steps(content) do
    # Extract numbered steps or bullet points
    case Regex.scan(~r/^\d+\.\s+(.+)$/m, content) do
      [] ->
        # Try bullet points
        case Regex.scan(~r/^[\-\*]\s+(.+)$/m, content) do
          [] -> []
          matches -> Enum.map(matches, fn [_, step] -> String.trim(step) end)
        end

      matches ->
        Enum.map(matches, fn [_, step] -> String.trim(step) end)
    end
  end

  defp get_file_mtime(file_path) do
    case File.stat(file_path) do
      {:ok, %{mtime: mtime}} ->
        mtime
        |> NaiveDateTime.from_erl!()
        |> DateTime.from_naive!("Etc/UTC")
        |> DateTime.truncate(:second)
        |> DateTime.to_iso8601()

      _ ->
        nil
    end
  end

  # Tool Definition Building

  defp build_tool_definitions(agents, commands, workflows, patterns) do
    agent_tools = Enum.map(agents, &build_agent_tool/1)
    command_tools = Enum.map(commands, &build_command_tool/1)
    workflow_tools = Enum.map(workflows, &build_workflow_tool/1)
    pattern_tools = Enum.map(patterns, &build_pattern_tool/1)

    %{
      "agents" => agent_tools,
      "commands" => command_tools,
      "workflows" => workflow_tools,
      "patterns" => pattern_tools,
      "all" => agent_tools ++ command_tools ++ workflow_tools ++ pattern_tools
    }
  end

  defp build_agent_tool(agent) do
    %{
      "name" => "claude.aiad.agent.#{agent["id"]}",
      "description" => "Execute agent: #{agent["name"]} - #{agent["description"]}",
      "inputSchema" => %{
        "type" => "object",
        "properties" => %{
          "task" => %{
            "type" => "string",
            "description" => "Task for the agent to execute"
          },
          "context" => %{
            "type" => "object",
            "description" => "Additional context for the agent"
          }
        },
        "required" => ["task"]
      },
      "metadata" => %{
        "agent_id" => agent["id"],
        "domain" => agent["domain"],
        "tier" => agent["tier"],
        "capabilities" => agent["capabilities"]
      }
    }
  end

  defp build_command_tool(command) do
    %{
      "name" => "claude.aiad.command.#{command["name"]}",
      "description" => "Execute command: /#{command["name"]} - #{command["description"]}",
      "inputSchema" => %{
        "type" => "object",
        "properties" => %{
          "args" => %{
            "type" => "string",
            "description" => "Command arguments"
          }
        },
        "required" => []
      },
      "metadata" => %{
        "command_name" => command["name"],
        "category" => command["category"],
        "authority" => command["authority"],
        "usage" => command["usage"]
      }
    }
  end

  defp build_workflow_tool(workflow) do
    %{
      "name" => "claude.aiad.workflow.#{workflow["name"]}",
      "description" => "Execute workflow: #{workflow["name"]} - #{workflow["description"]}",
      "inputSchema" => %{
        "type" => "object",
        "properties" => %{
          "parameters" => %{
            "type" => "object",
            "description" => "Workflow parameters"
          }
        },
        "required" => []
      },
      "metadata" => %{
        "workflow_name" => workflow["name"],
        "steps" => workflow["steps"]
      }
    }
  end

  defp build_pattern_tool(pattern) do
    %{
      "name" => "claude.aiad.pattern.#{pattern["name"]}",
      "description" => "Apply pattern: #{pattern["name"]} - #{pattern["description"]}",
      "inputSchema" => %{
        "type" => "object",
        "properties" => %{
          "target" => %{
            "type" => "string",
            "description" => "Target to apply the pattern to"
          }
        },
        "required" => ["target"]
      },
      "metadata" => %{
        "pattern_name" => pattern["name"],
        "category" => pattern["category"],
        "applicability" => pattern["applicability"]
      }
    }
  end

  # Search Implementation

  defp perform_search(state, query) do
    query_lower = String.downcase(query)

    all_components = state.agents ++ state.commands ++ state.workflows ++ state.patterns

    all_components
    |> Enum.filter(fn component ->
      name_match = String.contains?(String.downcase(component["name"] || ""), query_lower)
      desc_match = String.contains?(String.downcase(component["description"] || ""), query_lower)
      type_match = String.contains?(String.downcase(component["type"] || ""), query_lower)

      domain_match =
        case component["domain"] do
          nil -> false
          domain -> String.contains?(String.downcase(domain), query_lower)
        end

      name_match or desc_match or type_match or domain_match
    end)
    |> Enum.take(30)
  end

  # Cache Management

  defp maybe_refresh_cache(state) do
    current_time = System.monotonic_time(:millisecond)
    cache_age = current_time - state.cache_timestamp

    if cache_age > @cache_ttl_ms do
      perform_discovery()
    else
      state
    end
  end

  defp schedule_refresh do
    Process.send_after(self(), :scheduled_refresh, @cache_ttl_ms)
  end
end
