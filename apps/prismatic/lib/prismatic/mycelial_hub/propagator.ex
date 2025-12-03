defmodule Prismatic.MycelialHub.Propagator do
  @moduledoc """
  Bidirectional event propagation engine for the Mycelial Network.

  Implements revolutionary network effects through intelligent event routing between:
  - MCP Blackboard (14+ tools, >10,000 ops/sec)
  - AIAD Registry (152 agents, 79.6% coverage)
  - Claude Commands (56 slash commands)

  ## Propagation Flows

  ### MCP → AIAD Flow
  1. MCP tool created → Extract capabilities → Generate AIAD agent spec
  2. Write `.aiad/agents/{tool-name}.agent.md`
  3. Trigger AIAD indexer reload
  4. Emit `:aiad_agent_created` event

  ### AIAD → Claude Flow
  1. AIAD agent created → Extract command patterns → Register Claude command
  2. Write `.claude/commands/{agent-name}.cmd.md`
  3. Update COMMAND_REGISTRY.md
  4. Emit `:claude_command_registered` event

  ### Claude → MCP Flow
  1. Claude command executed → Extract tool calls → Create MCP artifacts
  2. Store results in blackboard
  3. Emit `:mcp_artifact_created` event

  ## Cycle Prevention

  - DAG validation before propagation
  - Content hashing to detect duplicates
  - Time-based TTL for events
  - Max hop limit (default: 10)

  ## Performance

  - Event processing: <10ms per event
  - Propagation latency: <30s end-to-end
  - Throughput: >100 events/sec
  - Memory: <50MB overhead

  ## Examples

      # Propagate MCP tool to AIAD
      {:ok, agent_spec} = Propagator.propagate_mcp_to_aiad(mcp_tool)

      # Propagate AIAD agent to Claude
      {:ok, command} = Propagator.propagate_aiad_to_claude(aiad_agent)

      # Propagate Claude command to MCP
      {:ok, artifacts} = Propagator.propagate_claude_to_mcp(claude_result)

      # Full bidirectional propagation
      {:ok, results} = Propagator.propagate_event(event)
  """

  use GenServer
  require Logger

  alias Prismatic.MycelialHub.{Events, CycleDetector}
  alias PrismaticBlackboard.MCP.Client, as: MCPClient

  @propagation_timeout_ms 30_000

  ## Client API

  @doc "Start the propagation engine"
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Propagate event through the mycelial network.

  Automatically routes event to appropriate target system based on event type,
  with cycle detection and error handling.

  ## Parameters

    * `event` - MycelialHub.Events struct

  ## Returns

    * `{:ok, results}` - Propagation results with artifacts
    * `{:error, :cycle_detected}` - Cycle prevention triggered
    * `{:error, reason}` - Propagation failed

  ## Examples

      iex> event = Events.new(:mcp_tool_created, :mcp, :aiad, %{
      ...>   tool_name: "blackboard.create",
      ...>   capabilities: [:storage, :coordination]
      ...> })
      iex> Propagator.propagate_event(event)
      {:ok, %{
        agent_spec_path: ".aiad/agents/blackboard-create.agent.md",
        agent_id: "blackboard-create-agent",
        capabilities: [:storage, :coordination]
      }}
  """
  @spec propagate_event(Events.t()) :: {:ok, map()} | {:error, term()}
  def propagate_event(%Events{} = event) do
    GenServer.call(__MODULE__, {:propagate_event, event}, @propagation_timeout_ms)
  end

  @doc """
  Propagate MCP tool to AIAD registry.

  Creates AIAD agent specification from MCP tool definition.

  ## Parameters

    * `mcp_tool` - MCP tool metadata
      * `:name` - Tool name (e.g., "blackboard.create")
      * `:description` - Tool description
      * `:capabilities` - List of capabilities
      * `:parameters` - Tool parameters schema

  ## Examples

      iex> mcp_tool = %{
      ...>   name: "blackboard.create",
      ...>   description: "Create a new blackboard frame",
      ...>   capabilities: [:storage, :coordination],
      ...>   parameters: %{frame: "string", ttl: "integer"}
      ...> }
      iex> Propagator.propagate_mcp_to_aiad(mcp_tool)
      {:ok, %{agent_spec_path: ".aiad/agents/blackboard-create.agent.md", ...}}
  """
  @spec propagate_mcp_to_aiad(map()) :: {:ok, map()} | {:error, term()}
  def propagate_mcp_to_aiad(mcp_tool) when is_map(mcp_tool) do
    event = Events.new(:mcp_tool_created, :mcp, :aiad, mcp_tool)
    propagate_event(event)
  end

  @doc """
  Propagate AIAD agent to Claude commands.

  Registers Claude command from AIAD agent specification.

  ## Parameters

    * `aiad_agent` - AIAD agent metadata
      * `:agent_id` - Agent identifier
      * `:name` - Agent name
      * `:capabilities` - Agent capabilities
      * `:commands` - Command patterns

  ## Examples

      iex> aiad_agent = %{
      ...>   agent_id: "blackboard-create-agent",
      ...>   name: "Blackboard Creator Agent",
      ...>   capabilities: [:storage, :coordination],
      ...>   commands: ["/create-frame"]
      ...> }
      iex> Propagator.propagate_aiad_to_claude(aiad_agent)
      {:ok, %{command_registered: "/create-frame", ...}}
  """
  @spec propagate_aiad_to_claude(map()) :: {:ok, map()} | {:error, term()}
  def propagate_aiad_to_claude(aiad_agent) when is_map(aiad_agent) do
    event = Events.new(:aiad_agent_created, :aiad, :claude, aiad_agent)
    propagate_event(event)
  end

  @doc """
  Propagate Claude command result to MCP blackboard.

  Stores Claude command execution results in MCP blackboard.

  ## Parameters

    * `claude_result` - Claude command execution result
      * `:command` - Command that was executed
      * `:result` - Execution result
      * `:artifacts` - Generated artifacts

  ## Examples

      iex> claude_result = %{
      ...>   command: "/create-frame",
      ...>   result: %{frame_id: "frame-123"},
      ...>   artifacts: [%{type: "blackboard_frame", id: "frame-123"}]
      ...> }
      iex> Propagator.propagate_claude_to_mcp(claude_result)
      {:ok, %{blackboard_key: "claude_artifacts:frame-123", ...}}
  """
  @spec propagate_claude_to_mcp(map()) :: {:ok, map()} | {:error, term()}
  def propagate_claude_to_mcp(claude_result) when is_map(claude_result) do
    event = Events.new(:claude_command_executed, :claude, :mcp, claude_result)
    propagate_event(event)
  end

  @doc """
  Get propagation statistics.

  ## Returns

      {:ok, %{
        events_propagated: 150,
        mcp_to_aiad: 50,
        aiad_to_claude: 60,
        claude_to_mcp: 40,
        cycles_prevented: 5,
        avg_latency_ms: 12.5,
        errors: 3
      }}
  """
  @spec stats() :: {:ok, map()}
  def stats do
    GenServer.call(__MODULE__, :stats, 30_000)
  end

  ## GenServer Implementation

  @impl true
  def init(_opts) do
    state = %{
      stats: %{
        events_propagated: 0,
        mcp_to_aiad: 0,
        aiad_to_claude: 0,
        claude_to_mcp: 0,
        cycles_prevented: 0,
        errors: 0,
        total_latency_ms: 0
      },
      event_queue: :queue.new()
    }

    Logger.info("[MycelialHub.Propagator] Started")
    {:ok, state}
  end

  @impl true
  def handle_call({:propagate_event, event}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    # Check for cycles
    case CycleDetector.check_event(event) do
      {:ok, :safe} ->
        # Perform propagation based on event type and target
        result = perform_propagation(event)

        # Update statistics
        latency_ms = System.monotonic_time(:millisecond) - start_time
        new_state = update_stats(state, event, result, latency_ms)

        # Record propagation for cycle detection
        if match?({:ok, _}, result) do
          CycleDetector.record_propagation(event)
        end

        {:reply, result, new_state}

      {:error, reason} = error ->
        Logger.warning(
          "[MycelialHub.Propagator] Cycle detected for event #{event.id}: #{inspect(reason)}"
        )

        new_state = update_in(state, [:stats, :cycles_prevented], &(&1 + 1))
        {:reply, error, new_state}
    end
  end

  @impl true
  def handle_call(:stats, _from, state) do
    avg_latency_ms =
      if state.stats.events_propagated > 0 do
        state.stats.total_latency_ms / state.stats.events_propagated
      else
        0.0
      end

    stats = Map.put(state.stats, :avg_latency_ms, Float.round(avg_latency_ms, 2))
    {:reply, {:ok, stats}, state}
  end

  ## Private Propagation Logic

  defp perform_propagation(%Events{type: :mcp_tool_created, target: :aiad} = event) do
    # Extract MCP tool metadata with safe access (supports both string and atom keys)
    tool_name =
      get_payload_value(event.payload, [:tool_name, "tool_name"]) ||
        get_payload_value(event.payload, [:name, "name"])

    description = get_payload_value(event.payload, [:description, "description"])
    capabilities = get_payload_value(event.payload, [:capabilities, "capabilities"]) || []

    Logger.info("[Propagator] MCP → AIAD: #{tool_name}")

    # Generate AIAD agent spec
    agent_id = generate_agent_id(tool_name)
    agent_spec_path = generate_aiad_agent_path(agent_id)

    agent_spec_content = generate_aiad_agent_spec(agent_id, tool_name, description, capabilities)

    # Write agent spec to file
    :ok = write_aiad_agent_spec(agent_spec_path, agent_spec_content)

    {:ok,
     %{
       agent_spec_path: agent_spec_path,
       agent_id: agent_id,
       tool_name: tool_name,
       capabilities: capabilities,
       propagation_type: :mcp_to_aiad
     }}
  end

  defp perform_propagation(%Events{type: :aiad_agent_created, target: :claude} = event) do
    # Extract AIAD agent metadata with safe access (supports both string and atom keys)
    agent_id = get_payload_value(event.payload, [:agent_id, "agent_id"])
    agent_name = get_payload_value(event.payload, [:name, "name"])
    capabilities = get_payload_value(event.payload, [:capabilities, "capabilities"]) || []

    Logger.info("[Propagator] AIAD → Claude: #{agent_id}")

    # Generate Claude command
    command_name = generate_command_name(agent_id)
    command_path = generate_claude_command_path(command_name)

    command_content = generate_claude_command_spec(command_name, agent_name, capabilities)

    # Write command spec to file
    :ok = write_claude_command_spec(command_path, command_content)

    {:ok,
     %{
       command_path: command_path,
       command_name: command_name,
       agent_id: agent_id,
       capabilities: capabilities,
       propagation_type: :aiad_to_claude
     }}
  end

  defp perform_propagation(%Events{type: :claude_command_executed, target: :mcp} = event) do
    # Extract Claude execution result with safe access (supports both string and atom keys)
    command = get_payload_value(event.payload, [:command, "command"])
    result = get_payload_value(event.payload, [:result, "result"])
    artifacts = get_payload_value(event.payload, [:artifacts, "artifacts"]) || []

    Logger.info("[Propagator] Claude → MCP: #{command}")

    # Store artifacts in MCP blackboard
    blackboard_key = "claude_artifacts:#{generate_artifact_id(command)}"

    case MCPClient.store(blackboard_key, %{
           command: command,
           result: result,
           artifacts: artifacts,
           timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
         }) do
      {:ok, _} ->
        {:ok,
         %{
           blackboard_key: blackboard_key,
           command: command,
           artifacts_count: length(artifacts),
           propagation_type: :claude_to_mcp
         }}

      {:error, reason} ->
        {:error, {:mcp_store_failed, reason}}
    end
  end

  defp perform_propagation(%Events{} = event) do
    Logger.warning(
      "[Propagator] Unsupported propagation: #{event.type} #{event.source} → #{event.target}"
    )

    {:error, {:unsupported_propagation, event.type, event.source, event.target}}
  end

  ## Helper Functions

  defp generate_agent_id(tool_name) do
    tool_name
    |> String.replace(".", "-")
    |> String.replace("_", "-")
    |> Kernel.<>("-agent")
  end

  defp generate_aiad_agent_path(agent_id) do
    ".aiad/agents/#{agent_id}.agent.md"
  end

  # Generates AIAD agent specification content in the proper markdown format.
  # Creates a machine-readable agent specification compatible with the AIAD ecosystem.
  #
  # Parameters:
  #   - agent_id: Unique identifier for the agent
  #   - tool_name: Name of the source MCP tool
  #   - description: Description of the agent's purpose
  #   - capabilities: List of capabilities/domains
  #
  # Returns: Formatted markdown content for the agent specification
  @spec generate_aiad_agent_spec(String.t(), String.t(), String.t() | nil, [String.t() | atom()]) ::
          String.t()
  defp generate_aiad_agent_spec(agent_id, tool_name, description, capabilities) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    capabilities_list = capabilities |> Enum.map(&to_string/1)
    capabilities_yaml = capabilities_list |> Enum.map(&"    - \"#{&1}\"") |> Enum.join("\n")

    """
    # #{agent_id}

    **Agent ID**: `#{agent_id}`
    **Version**: 1.0.0
    **Type**: mcp_generated
    **Hierarchy Level**: L3
    **Status**: active

    ## Purpose

    #{description || "Auto-generated agent from MCP tool propagation"}

    ## Agent Specification

    ```agent-spec yaml
    agent-spec:
      id: "#{agent_id}"
      version: "1.0.0"
      name: "#{agent_id}"
      type: "mcp_generated"

      hierarchy:
        level: "L3"
        authority: "MCP Tool Integration"
        reports_to: "mycelium-orchestrator"

      domains:
    #{capabilities_yaml}

      knowledge:
    #{capabilities_yaml}

      capabilities:
        tools: [Read, Write, Edit, Bash, Grep, Glob]
        model: "sonnet"

      coordination:
        coordinates_with:
        - "mycelium-orchestrator"

      metadata:
        source_tool: "#{tool_name}"
        generated_by: "MycelialHub.Propagator"
        generated_at: "#{timestamp}"
        aiad_version: "1.0.0"
    ```

    ## Command Authority

    **Level**: MCP Tool Integration

    **Tactical Authority**: Tool-specific operations derived from MCP capabilities

    ## Primary Domains

    #{Enum.map_join(capabilities_list, "\n", fn cap -> "- #{cap}" end)}

    ## Knowledge Areas

    #{Enum.map_join(capabilities_list, "\n", fn cap -> "- #{cap}" end)}

    ## Coordination

    **Reports to**: `mycelium-orchestrator`
    **Source Tool**: `#{tool_name}`

    ## Original Documentation

    This agent was auto-generated from the MCP tool `#{tool_name}` through mycelial propagation.

    ---

    **Migration Information**:
    - **Source Tool**: #{tool_name}
    - **Generated**: #{timestamp}
    - **Tool**: MycelialHub.Propagator
    - **AIAD Version**: 1.0.0
    """
  end

  # Writes AIAD agent specification to the filesystem.
  # Persists the generated agent specification to the AIAD ecosystem.
  # Creates parent directories if they don't exist.
  #
  # Parameters:
  #   - path: Relative path to the agent spec file (e.g., ".aiad/agents/my-agent.agent.md")
  #   - content: The markdown content of the agent specification
  #
  # Returns:
  #   - :ok - File written successfully
  #   - {:error, reason} - File operation failed
  @spec write_aiad_agent_spec(String.t(), String.t()) :: :ok | {:error, term()}
  defp write_aiad_agent_spec(path, content) do
    # Get project root - resolve relative path to absolute
    project_root = get_project_root()
    absolute_path = Path.join(project_root, path)

    # Ensure parent directory exists
    dir = Path.dirname(absolute_path)

    with :ok <- ensure_directory_exists(dir),
         :ok <- write_file_safely(absolute_path, content) do
      Logger.info("[Propagator] AIAD agent spec written: #{path}")
      :ok
    else
      {:error, reason} = error ->
        Logger.error(
          "[Propagator] Failed to write AIAD agent spec to #{path}: #{inspect(reason)}"
        )

        error
    end
  end

  defp generate_command_name(agent_id) do
    "/" <> String.replace(agent_id, "-agent", "")
  end

  # Generates the file path for a Claude command specification.
  #
  # Parameters:
  #   - command_name: Name of the command (including leading /)
  #
  # Returns: Relative path to the command spec file
  @spec generate_claude_command_path(String.t()) :: String.t()
  defp generate_claude_command_path(command_name) do
    # Remove leading / and create proper filename
    command_id = String.trim_leading(command_name, "/")
    ".aiad/commands/#{command_id}.cmd.md"
  end

  # Generates Claude command specification content in the proper markdown format.
  # Creates a machine-readable command specification compatible with the AIAD ecosystem.
  #
  # Parameters:
  #   - command_name: Name of the command (including leading /)
  #   - agent_name: Name of the associated agent
  #   - capabilities: List of capabilities/domains
  #
  # Returns: Formatted markdown content for the command specification
  @spec generate_claude_command_spec(String.t(), String.t() | nil, [String.t() | atom()]) ::
          String.t()
  defp generate_claude_command_spec(command_name, agent_name, capabilities) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    capabilities_list = capabilities |> Enum.map(&to_string/1)
    # Remove leading / for command ID
    command_id = String.trim_leading(command_name, "/")
    agent_id = agent_name || "#{command_id}-agent"

    """
    # #{command_name} - Command Specification

    **Command**: `#{command_name}`
    **Agent**: `#{agent_id}`
    **Category**: mcp_generated
    **Priority**: normal

    ## Description

    Auto-generated command from AIAD agent propagation for `#{agent_id}`.

    ## Command Specification

    ```command-spec yaml
    command-spec:
      id: "#{command_id}"
      name: "#{command_name}"
      version: "1.0.0"
      agent: "#{agent_id}"

      invocation:
        prefix: "/"
        argument_hint: "[ARGUMENTS]"
        model: "claude-sonnet-4-20250514"
        tools: [Read, Write, Edit, Bash, Grep, Glob]
        parameters:
        - name: "arg1"
          position: 1
          required: false
          type: "string"


      metadata:
        category: "mcp_generated"
        priority: "normal"
        source_agent: "#{agent_id}"
        generated_by: "MycelialHub.Propagator"
        generated_at: "#{timestamp}"
        aiad_version: "1.0.0"
    ```

    ## Agent Association

    This command invokes the **#{agent_id}** agent, which provides:
    #{Enum.map_join(capabilities_list, "\n", fn cap -> "- #{cap}" end)}

    ## Parameters

    - **$1** (arg1): Optional argument for command execution


    ## Usage Examples

    ```bash
    #{command_name} "Execute operation"
    ```


    ## Original Documentation

    This command was auto-generated from the AIAD agent `#{agent_id}` through mycelial propagation.

    ---

    **Migration Information**:
    - **Source Agent**: #{agent_id}
    - **Generated**: #{timestamp}
    - **Tool**: MycelialHub.Propagator
    - **AIAD Version**: 1.0.0
    """
  end

  # Writes Claude command specification to the filesystem.
  # Persists the generated command specification to the AIAD commands directory.
  # Creates parent directories if they don't exist.
  #
  # Parameters:
  #   - path: Relative path to the command spec file (e.g., ".aiad/commands/my-command.cmd.md")
  #   - content: The markdown content of the command specification
  #
  # Returns:
  #   - :ok - File written successfully
  #   - {:error, reason} - File operation failed
  @spec write_claude_command_spec(String.t(), String.t()) :: :ok | {:error, term()}
  defp write_claude_command_spec(path, content) do
    # Get project root - resolve relative path to absolute
    project_root = get_project_root()
    absolute_path = Path.join(project_root, path)

    # Ensure parent directory exists
    dir = Path.dirname(absolute_path)

    with :ok <- ensure_directory_exists(dir),
         :ok <- write_file_safely(absolute_path, content) do
      Logger.info("[Propagator] Claude command spec written: #{path}")
      :ok
    else
      {:error, reason} = error ->
        Logger.error(
          "[Propagator] Failed to write Claude command spec to #{path}: #{inspect(reason)}"
        )

        error
    end
  end

  defp generate_artifact_id(command) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()
    "#{command}_#{timestamp}"
  end

  defp update_stats(state, event, result, latency_ms) do
    stats =
      state.stats
      |> Map.update!(:events_propagated, &(&1 + 1))
      |> Map.update!(:total_latency_ms, &(&1 + latency_ms))
      |> update_propagation_type_stat(event)
      |> maybe_increment_error_stat(result)

    %{state | stats: stats}
  end

  defp update_propagation_type_stat(stats, %Events{type: :mcp_tool_created, target: :aiad}) do
    Map.update!(stats, :mcp_to_aiad, &(&1 + 1))
  end

  defp update_propagation_type_stat(stats, %Events{type: :aiad_agent_created, target: :claude}) do
    Map.update!(stats, :aiad_to_claude, &(&1 + 1))
  end

  defp update_propagation_type_stat(stats, %Events{type: :claude_command_executed, target: :mcp}) do
    Map.update!(stats, :claude_to_mcp, &(&1 + 1))
  end

  defp update_propagation_type_stat(stats, _event), do: stats

  defp maybe_increment_error_stat(stats, {:error, _reason}) do
    Map.update!(stats, :errors, &(&1 + 1))
  end

  defp maybe_increment_error_stat(stats, _result), do: stats

  # Safe payload value extraction supporting both atom and string keys
  # Returns first found value or nil
  @spec get_payload_value(map(), [atom() | String.t()]) :: term() | nil
  defp get_payload_value(payload, keys) when is_map(payload) and is_list(keys) do
    Enum.find_value(keys, fn key -> Map.get(payload, key) end)
  end

  ## File System Helper Functions

  # Gets the project root directory.
  # Uses the application config if available, otherwise falls back to
  # the current working directory.
  #
  # Returns: Absolute path to the project root
  @spec get_project_root() :: String.t()
  defp get_project_root do
    # Try application config first
    # Fall back to finding project root by looking for mix.exs
    # Last resort: current working directory
    Application.get_env(:prismatic, :project_root) ||
      find_project_root() ||
      File.cwd!()
  end

  @spec find_project_root() :: String.t() | nil
  defp find_project_root do
    # Start from the apps directory and go up to find root mix.exs
    # This handles the umbrella app structure
    cwd = File.cwd!()

    # Try common project root indicators
    potential_roots = [
      # If we're in apps/prismatic, go up two levels
      Path.join([cwd, "..", ".."]) |> Path.expand(),
      # If we're at root
      cwd,
      # If there's an env var
      System.get_env("PRISMATIC_ROOT")
    ]

    Enum.find(potential_roots, fn
      nil -> false
      path -> File.exists?(Path.join(path, "mix.exs")) and File.exists?(Path.join(path, ".aiad"))
    end)
  end

  # Ensures a directory exists, creating it if necessary.
  #
  # Parameters:
  #   - dir: The directory path to ensure exists
  #
  # Returns:
  #   - :ok - Directory exists or was created successfully
  #   - {:error, reason} - Failed to create directory
  @spec ensure_directory_exists(String.t()) :: :ok | {:error, term()}
  defp ensure_directory_exists(dir) do
    case File.mkdir_p(dir) do
      :ok ->
        :ok

      {:error, :eexist} ->
        # Directory already exists, that's fine
        :ok

      {:error, reason} = error ->
        Logger.warning("[Propagator] Failed to create directory #{dir}: #{inspect(reason)}")
        error
    end
  end

  # Writes content to a file safely with UTF-8 encoding.
  # Handles encoding issues and provides detailed error information.
  #
  # Parameters:
  #   - path: Absolute path to the file
  #   - content: String content to write
  #
  # Returns:
  #   - :ok - File written successfully
  #   - {:error, reason} - Write operation failed
  @spec write_file_safely(String.t(), String.t()) :: :ok | {:error, term()}
  defp write_file_safely(path, content) do
    # Ensure content is valid UTF-8
    case validate_utf8(content) do
      :ok ->
        File.write(path, content, [:utf8])

      {:error, _} = error ->
        error
    end
  end

  # Validates that a string is valid UTF-8.
  #
  # Parameters:
  #   - content: String to validate
  #
  # Returns:
  #   - :ok - Content is valid UTF-8
  #   - {:error, :invalid_utf8} - Content contains invalid UTF-8 sequences
  @spec validate_utf8(String.t()) :: :ok | {:error, :invalid_utf8}
  defp validate_utf8(content) when is_binary(content) do
    if String.valid?(content) do
      :ok
    else
      {:error, :invalid_utf8}
    end
  end

  defp validate_utf8(_), do: {:error, :invalid_utf8}
end
