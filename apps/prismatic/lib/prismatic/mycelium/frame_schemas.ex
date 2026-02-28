defmodule Prismatic.Mycelium.FrameSchemas do
  @moduledoc """
  MYCELIALIZE Phase 2: Frame Schema Definitions for Cross-Domain Integration

  This module defines the schema structures for Blackboard frames that enable
  cross-domain data flow between AIAD, Blackboard, and MCP systems.

  ## Frame Families

  1. **Agent Frames** (`blackboard:agents:*`) - AIAD agent state
  2. **Command Frames** (`blackboard:commands:*`) - Command routing
  3. **MCP Frames** (`blackboard:mcp:*`) - MCP server state
  4. **Pipeline Frames** (`blackboard:pipelines:*`) - Pipeline coordination
  5. **Signal Frames** (`blackboard:mycelial:signals:*`) - Chemical signal state

  ## Schema Versioning

  All frames include a `schema_version` field for evolution support.
  Current version: 1.0.0

  ## TTL Configuration

  Each frame type has configurable TTL for lifecycle management:
  - Agent frames: 24 hours (refreshed on activity)
  - Command frames: 1 hour (short-lived routing cache)
  - MCP frames: 5 minutes (health check frequency)
  - Pipeline frames: 12 hours (workflow duration)
  - Signal frames: 1 minute (ephemeral signals)
  """

  @schema_version "1.0.0"

  # TTL configurations in seconds
  @ttl_config %{
    # 24 hours
    agent: 86_400,
    # 1 hour
    command: 3_600,
    # 5 minutes
    mcp: 300,
    # 12 hours
    pipeline: 43_200,
    # 1 minute
    signal: 60
  }

  # AgentFrame - Represents AIAD agent state in Blackboard
  defmodule AgentFrame do
    @moduledoc """
    Agent Frame Schema - Represents AIAD agent state in Blackboard.

    ## Fields

    - `id` - Agent identifier (e.g., "archer-supreme")
    - `category` - Agent category (e.g., :supreme_command, :development)
    - `capabilities` - List of agent capabilities
    - `status` - Current status (:available, :busy, :offline, :degraded)
    - `health` - Health metrics map
    - `last_activity` - Last activity timestamp
    - `execution_count` - Total executions
    - `avg_latency_ms` - Average execution latency
    - `success_rate` - Success rate (0.0-1.0)
    - `metadata` - Additional metadata map

    ## Example

        %Prismatic.Mycelium.FrameSchemas.AgentFrame{
          id: "archer-supreme",
          category: :supreme_command,
          capabilities: [:orchestration, :crisis_management],
          status: :available,
          health: %{cpu: 0.3, memory: 0.5},
          last_activity: ~U[2025-12-09 10:00:00Z],
          execution_count: 1500,
          avg_latency_ms: 250,
          success_rate: 0.98,
          metadata: %{}
        }
    """
    @enforce_keys [:id]
    defstruct [
      :id,
      :category,
      :capabilities,
      :status,
      :health,
      :last_activity,
      :execution_count,
      :avg_latency_ms,
      :success_rate,
      :metadata,
      :ttl,
      :schema_version,
      :created_at,
      :updated_at
    ]

    @type t :: %__MODULE__{
            id: String.t(),
            category: atom(),
            capabilities: [atom()],
            status: :available | :busy | :offline | :degraded,
            health: map(),
            last_activity: DateTime.t() | nil,
            execution_count: non_neg_integer(),
            avg_latency_ms: non_neg_integer(),
            success_rate: float(),
            metadata: map(),
            ttl: DateTime.t(),
            schema_version: String.t(),
            created_at: DateTime.t(),
            updated_at: DateTime.t()
          }

    @doc """
    Create a new agent frame with defaults.
    """
    @spec new(String.t(), keyword()) :: t()
    def new(id, opts \\ []) do
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      %__MODULE__{
        id: id,
        category: Keyword.get(opts, :category, :unknown),
        capabilities: Keyword.get(opts, :capabilities, []),
        status: Keyword.get(opts, :status, :available),
        health: Keyword.get(opts, :health, %{}),
        last_activity: now,
        execution_count: Keyword.get(opts, :execution_count, 0),
        avg_latency_ms: Keyword.get(opts, :avg_latency_ms, 0),
        success_rate: Keyword.get(opts, :success_rate, 1.0),
        metadata: Keyword.get(opts, :metadata, %{}),
        ttl: DateTime.add(now, 86_400, :second),
        schema_version: "1.0.0",
        created_at: now,
        updated_at: now
      }
    end

    @doc """
    Generate the Blackboard frame key for an agent.
    """
    @spec frame_key(String.t()) :: String.t()
    def frame_key(agent_id) do
      "blackboard:agents:#{agent_id}"
    end
  end

  # CommandFrame - Represents AIAD command routing in Blackboard
  defmodule CommandFrame do
    @moduledoc """
    Command Frame Schema - Represents AIAD command routing in Blackboard.

    ## Fields

    - `id` - Command identifier (e.g., "orchestrate")
    - `mcp_tool` - Mapped MCP tool for execution
    - `parameters` - Command parameter definitions
    - `routing_strategy` - Routing strategy identifier
    - `agent_id` - Associated agent identifier
    - `invocation_count` - Total invocations
    - `avg_latency_ms` - Average execution latency
    - `last_invocation` - Last invocation timestamp
    """
    @enforce_keys [:id]
    defstruct [
      :id,
      :mcp_tool,
      :parameters,
      :routing_strategy,
      :agent_id,
      :invocation_count,
      :avg_latency_ms,
      :last_invocation,
      :metadata,
      :ttl,
      :schema_version,
      :created_at,
      :updated_at
    ]

    @type t :: %__MODULE__{
            id: String.t(),
            mcp_tool: String.t(),
            parameters: [map()],
            routing_strategy: atom(),
            agent_id: String.t() | nil,
            invocation_count: non_neg_integer(),
            avg_latency_ms: non_neg_integer(),
            last_invocation: DateTime.t() | nil,
            metadata: map(),
            ttl: DateTime.t(),
            schema_version: String.t(),
            created_at: DateTime.t(),
            updated_at: DateTime.t()
          }

    @doc """
    Create a new command frame with defaults.
    """
    @spec new(String.t(), keyword()) :: t()
    def new(id, opts \\ []) do
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      %__MODULE__{
        id: id,
        mcp_tool: Keyword.get(opts, :mcp_tool, "prismatic-mcp:#{id}"),
        parameters: Keyword.get(opts, :parameters, []),
        routing_strategy: Keyword.get(opts, :routing_strategy, :default),
        agent_id: Keyword.get(opts, :agent_id),
        invocation_count: Keyword.get(opts, :invocation_count, 0),
        avg_latency_ms: Keyword.get(opts, :avg_latency_ms, 0),
        last_invocation: nil,
        metadata: Keyword.get(opts, :metadata, %{}),
        ttl: DateTime.add(now, 3_600, :second),
        schema_version: "1.0.0",
        created_at: now,
        updated_at: now
      }
    end

    @doc """
    Generate the Blackboard frame key for a command.
    """
    @spec frame_key(String.t()) :: String.t()
    def frame_key(command_id) do
      "blackboard:commands:#{command_id}"
    end
  end

  # MCPServerFrame - Represents MCP server state in Blackboard
  defmodule MCPServerFrame do
    @moduledoc """
    MCP Server Frame Schema - Represents MCP server state in Blackboard.

    ## Fields

    - `id` - Server identifier (e.g., "prismatic-mcp")
    - `status` - Server status (:healthy, :degraded, :offline)
    - `priority` - Server priority (1 = highest)
    - `tools` - Available tools list
    - `last_health_check` - Last health check timestamp
    - `response_time_ms` - Last response time
    - `error_count` - Recent error count
    - `request_count` - Total request count
    """
    @enforce_keys [:id]
    defstruct [
      :id,
      :status,
      :priority,
      :tools,
      :last_health_check,
      :response_time_ms,
      :error_count,
      :request_count,
      :metadata,
      :ttl,
      :schema_version,
      :created_at,
      :updated_at
    ]

    @type t :: %__MODULE__{
            id: String.t(),
            status: :healthy | :degraded | :offline,
            priority: non_neg_integer(),
            tools: [String.t()],
            last_health_check: DateTime.t(),
            response_time_ms: non_neg_integer(),
            error_count: non_neg_integer(),
            request_count: non_neg_integer(),
            metadata: map(),
            ttl: DateTime.t(),
            schema_version: String.t(),
            created_at: DateTime.t(),
            updated_at: DateTime.t()
          }

    @doc """
    Create a new MCP server frame with defaults.
    """
    @spec new(String.t(), keyword()) :: t()
    def new(id, opts \\ []) do
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      %__MODULE__{
        id: id,
        status: Keyword.get(opts, :status, :healthy),
        priority: Keyword.get(opts, :priority, 10),
        tools: Keyword.get(opts, :tools, []),
        last_health_check: now,
        response_time_ms: Keyword.get(opts, :response_time_ms, 0),
        error_count: Keyword.get(opts, :error_count, 0),
        request_count: Keyword.get(opts, :request_count, 0),
        metadata: Keyword.get(opts, :metadata, %{}),
        ttl: DateTime.add(now, 300, :second),
        schema_version: "1.0.0",
        created_at: now,
        updated_at: now
      }
    end

    @doc """
    Generate the Blackboard frame key for an MCP server.
    """
    @spec frame_key(String.t()) :: String.t()
    def frame_key(server_id) do
      "blackboard:mcp:#{server_id}"
    end
  end

  # PipelineFrame - Represents AIAD pipeline coordination state
  defmodule PipelineFrame do
    @moduledoc """
    Pipeline Frame Schema - Represents AIAD pipeline coordination state.

    ## Fields

    - `id` - Pipeline identifier
    - `status` - Pipeline status (:pending, :running, :completed, :failed)
    - `current_step` - Current step index
    - `total_steps` - Total step count
    - `agents_involved` - List of involved agent IDs
    - `started_at` - Pipeline start timestamp
    - `completed_at` - Pipeline completion timestamp
    - `progress_pct` - Progress percentage
    - `artifacts` - Output artifacts map
    """
    @enforce_keys [:id]
    defstruct [
      :id,
      :status,
      :current_step,
      :total_steps,
      :agents_involved,
      :started_at,
      :completed_at,
      :progress_pct,
      :artifacts,
      :error_message,
      :metadata,
      :ttl,
      :schema_version,
      :created_at,
      :updated_at
    ]

    @type t :: %__MODULE__{
            id: String.t(),
            status: :pending | :running | :completed | :failed | :cancelled,
            current_step: non_neg_integer(),
            total_steps: non_neg_integer(),
            agents_involved: [String.t()],
            started_at: DateTime.t() | nil,
            completed_at: DateTime.t() | nil,
            progress_pct: float(),
            artifacts: map(),
            error_message: String.t() | nil,
            metadata: map(),
            ttl: DateTime.t(),
            schema_version: String.t(),
            created_at: DateTime.t(),
            updated_at: DateTime.t()
          }

    @doc """
    Create a new pipeline frame with defaults.
    """
    @spec new(String.t(), keyword()) :: t()
    def new(id, opts \\ []) do
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      %__MODULE__{
        id: id,
        status: Keyword.get(opts, :status, :pending),
        current_step: Keyword.get(opts, :current_step, 0),
        total_steps: Keyword.get(opts, :total_steps, 1),
        agents_involved: Keyword.get(opts, :agents_involved, []),
        started_at: nil,
        completed_at: nil,
        progress_pct: 0.0,
        artifacts: Keyword.get(opts, :artifacts, %{}),
        error_message: nil,
        metadata: Keyword.get(opts, :metadata, %{}),
        ttl: DateTime.add(now, 43_200, :second),
        schema_version: "1.0.0",
        created_at: now,
        updated_at: now
      }
    end

    @doc """
    Generate the Blackboard frame key for a pipeline.
    """
    @spec frame_key(String.t()) :: String.t()
    def frame_key(pipeline_id) do
      "blackboard:pipelines:#{pipeline_id}"
    end
  end

  # SignalFrame - Represents mycelial chemical signals
  defmodule SignalFrame do
    @moduledoc """
    Signal Frame Schema - Represents mycelial chemical signals.

    ## Fields

    - `id` - Signal unique identifier
    - `signal_type` - Type of signal (e.g., :agent_indexed, :network_synced)
    - `strength` - Signal strength (:weak, :moderate, :strong)
    - `source` - Signal source identifier
    - `target` - Signal target (nil for broadcast)
    - `payload` - Signal payload data
    - `propagation_count` - How many times propagated
    - `decay_rate` - Decay rate per second
    """
    @enforce_keys [:id, :signal_type]
    defstruct [
      :id,
      :signal_type,
      :strength,
      :source,
      :target,
      :payload,
      :propagation_count,
      :decay_rate,
      :emitted_at,
      :expires_at,
      :ttl,
      :schema_version,
      :created_at
    ]

    @type t :: %__MODULE__{
            id: String.t(),
            signal_type: atom(),
            strength: :weak | :moderate | :strong,
            source: String.t() | nil,
            target: String.t() | nil,
            payload: map(),
            propagation_count: non_neg_integer(),
            decay_rate: float(),
            emitted_at: DateTime.t(),
            expires_at: DateTime.t(),
            ttl: DateTime.t(),
            schema_version: String.t(),
            created_at: DateTime.t()
          }

    @doc """
    Create a new signal frame with defaults.
    """
    @spec new(atom(), keyword()) :: t()
    def new(signal_type, opts \\ []) do
      now = DateTime.utc_now() |> DateTime.truncate(:second)
      signal_id = "signal_#{:rand.uniform(1_000_000)}_#{DateTime.to_unix(now, :millisecond)}"

      strength = Keyword.get(opts, :strength, :moderate)

      decay_rate =
        case strength do
          :weak -> 0.5
          :moderate -> 0.2
          :strong -> 0.1
        end

      %__MODULE__{
        id: signal_id,
        signal_type: signal_type,
        strength: strength,
        source: Keyword.get(opts, :source),
        target: Keyword.get(opts, :target),
        payload: Keyword.get(opts, :payload, %{}),
        propagation_count: 0,
        decay_rate: decay_rate,
        emitted_at: now,
        expires_at: DateTime.add(now, 60, :second),
        ttl: DateTime.add(now, 60, :second),
        schema_version: "1.0.0",
        created_at: now
      }
    end

    @doc """
    Generate the Blackboard frame key for a signal.
    """
    @spec frame_key(String.t()) :: String.t()
    def frame_key(signal_id) do
      "blackboard:mycelial:signals:#{signal_id}"
    end
  end

  # ===== Schema Utilities =====

  @doc """
  Get the TTL configuration for a frame type.
  """
  @spec get_ttl(atom()) :: non_neg_integer()
  def get_ttl(frame_type) do
    Map.get(@ttl_config, frame_type, 3600)
  end

  @doc """
  Get the current schema version.
  """
  @spec schema_version() :: String.t()
  def schema_version, do: @schema_version

  @doc """
  Validate a frame against its schema.
  """
  @spec validate_frame(struct()) :: :ok | {:error, [String.t()]}
  def validate_frame(%AgentFrame{} = frame) do
    errors = []
    errors = if is_nil(frame.id), do: ["id is required" | errors], else: errors

    errors =
      if is_nil(frame.schema_version), do: ["schema_version is required" | errors], else: errors

    if errors == [], do: :ok, else: {:error, errors}
  end

  def validate_frame(%CommandFrame{} = frame) do
    errors = []
    errors = if is_nil(frame.id), do: ["id is required" | errors], else: errors
    errors = if is_nil(frame.mcp_tool), do: ["mcp_tool is required" | errors], else: errors

    if errors == [], do: :ok, else: {:error, errors}
  end

  def validate_frame(%MCPServerFrame{} = frame) do
    errors = []
    errors = if is_nil(frame.id), do: ["id is required" | errors], else: errors
    errors = if frame.priority < 1, do: ["priority must be >= 1" | errors], else: errors

    if errors == [], do: :ok, else: {:error, errors}
  end

  def validate_frame(%PipelineFrame{} = frame) do
    errors = []
    errors = if is_nil(frame.id), do: ["id is required" | errors], else: errors

    errors =
      if frame.current_step > frame.total_steps,
        do: ["current_step cannot exceed total_steps" | errors],
        else: errors

    if errors == [], do: :ok, else: {:error, errors}
  end

  def validate_frame(%SignalFrame{} = frame) do
    errors = []
    errors = if is_nil(frame.id), do: ["id is required" | errors], else: errors
    errors = if is_nil(frame.signal_type), do: ["signal_type is required" | errors], else: errors

    if errors == [], do: :ok, else: {:error, errors}
  end

  def validate_frame(_), do: {:error, ["Unknown frame type"]}

  @doc """
  Convert a frame to a map for storage.
  """
  @spec to_map(struct()) :: map()
  def to_map(frame) when is_struct(frame) do
    Map.from_struct(frame)
  end

  @doc """
  Generate a unique frame ID.
  """
  @spec generate_frame_id(atom()) :: String.t()
  def generate_frame_id(frame_type) do
    prefix = Atom.to_string(frame_type)
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix(:millisecond)
    random = :rand.uniform(1_000_000)
    "#{prefix}_#{timestamp}_#{random}"
  end
end
