defmodule AIAD.MCPHordeBlackboard.Config do
  @moduledoc """
  Configuration for MCP-Horde-Blackboard Distributed Coordination System.

  Provides centralized configuration for:
  - MCP server connections
  - Blackboard topic management
  - Fault tolerance parameters
  - Consensus thresholds
  - Failover policies

  ## Usage

      # Get all configuration
      config = AIAD.MCPHordeBlackboard.Config.all()

      # Get specific configuration
      mcp_servers = AIAD.MCPHordeBlackboard.Config.mcp_servers()
      consensus_threshold = AIAD.MCPHordeBlackboard.Config.consensus_threshold()

  ## Environment Variables

  - `MCP_COORDINATOR_CONSENSUS_THRESHOLD` - Override consensus threshold (0.0-1.0)
  - `MCP_COORDINATOR_HEALTH_INTERVAL` - Health check interval in milliseconds
  - `MCP_COORDINATOR_SYNC_INTERVAL` - Topic sync interval in milliseconds

  AUTHORITY: GENERATION 18 | CONFIGURATION LAYER
  """

  @doc """
  Get all configuration as a map.
  """
  @spec all() :: map()
  def all do
    %{
      mcp_servers: mcp_servers(),
      blackboard_topics: blackboard_topics(),
      fault_tolerance: fault_tolerance(),
      consensus: consensus(),
      failover: failover(),
      timing: timing(),
      safety: safety()
    }
  end

  @doc """
  Get configured MCP servers.

  Returns list of MCP server identifiers ordered by priority.
  """
  @spec mcp_servers() :: [String.t()]
  def mcp_servers do
    Application.get_env(:prismatic, :mcp_coordinator_servers, [
      "prismatic-mcp",
      "context7",
      "filesystem",
      "memory"
    ])
  end

  @doc """
  Get MCP server connection configuration.
  """
  @spec mcp_server_config(String.t()) :: map()
  def mcp_server_config(server_id) do
    default_configs = %{
      "prismatic-mcp" => %{
        priority: 1,
        description: "Primary Prismatic MCP server with 27 production tools",
        endpoint: "http://localhost:4000/api/mcp/jsonrpc",
        timeout: 30_000,
        retry_attempts: 3,
        capabilities: [:blackboard, :tools, :resources, :prompts]
      },
      "context7" => %{
        priority: 2,
        description: "Context7 documentation and code context server",
        endpoint: "npx -y @upstash/context7-mcp@latest",
        timeout: 60_000,
        retry_attempts: 2,
        capabilities: [:context, :documentation]
      },
      "filesystem" => %{
        priority: 3,
        description: "Filesystem access for file operations",
        endpoint: "npx -y @anthropic-ai/mcp-server-filesystem",
        timeout: 15_000,
        retry_attempts: 3,
        capabilities: [:read, :write, :list]
      },
      "memory" => %{
        priority: 4,
        description: "In-memory knowledge graph storage",
        endpoint: "npx @anthropic-ai/mcp-server-memory",
        timeout: 10_000,
        retry_attempts: 3,
        capabilities: [:store, :retrieve, :search]
      }
    }

    Map.get(default_configs, server_id, %{
      priority: 99,
      description: "Unknown server",
      timeout: 30_000,
      retry_attempts: 1,
      capabilities: []
    })
  end

  @doc """
  Get configured Blackboard topics for coordination.
  """
  @spec blackboard_topics() :: [String.t()]
  def blackboard_topics do
    Application.get_env(:prismatic, :mcp_coordinator_topics, [
      "mcp:autonomous_evolution",
      "mcp:safety_proofs",
      "mcp:consensus_validation",
      "mcp:distributed_coordination"
    ])
  end

  @doc """
  Get topic configuration.
  """
  @spec topic_config(String.t()) :: map()
  def topic_config(topic) do
    default_configs = %{
      "mcp:autonomous_evolution" => %{
        description: "Autonomous evolution coordination signals",
        persistence: :persistent,
        ttl: :infinity,
        max_entries: 1000,
        sync_priority: :high,
        human_approval_required: true
      },
      "mcp:safety_proofs" => %{
        description: "Safety proof validation and consensus",
        persistence: :persistent,
        ttl: :infinity,
        max_entries: 500,
        sync_priority: :critical,
        human_approval_required: true
      },
      "mcp:consensus_validation" => %{
        description: "Distributed consensus state tracking",
        persistence: :ephemeral,
        ttl: :timer.hours(24),
        max_entries: 10_000,
        sync_priority: :high,
        human_approval_required: false
      },
      "mcp:distributed_coordination" => %{
        description: "Coordination metadata and health signals",
        persistence: :ephemeral,
        ttl: :timer.minutes(30),
        max_entries: 5000,
        sync_priority: :normal,
        human_approval_required: false
      }
    }

    Map.get(default_configs, topic, %{
      description: "Custom topic",
      persistence: :ephemeral,
      ttl: :timer.hours(1),
      max_entries: 1000,
      sync_priority: :normal,
      human_approval_required: false
    })
  end

  @doc """
  Get fault tolerance configuration.
  """
  @spec fault_tolerance() :: map()
  def fault_tolerance do
    %{
      mode: :byzantine,
      # Byzantine: can tolerate f faults with 3f+1 nodes
      # With 4 nodes: f = 1
      max_faults: max_byzantine_faults(),
      quorum_size: quorum_size(),
      detection_interval: :timer.seconds(30),
      recovery_timeout: :timer.minutes(5),
      automatic_recovery: true
    }
  end

  @doc """
  Calculate maximum Byzantine faults tolerable.

  Byzantine fault tolerance requires 3f+1 nodes to tolerate f faults.
  """
  @spec max_byzantine_faults() :: non_neg_integer()
  def max_byzantine_faults do
    total_nodes = length(mcp_servers())
    # f = floor((n-1)/3)
    div(total_nodes - 1, 3)
  end

  @doc """
  Calculate quorum size for consensus.
  """
  @spec quorum_size() :: non_neg_integer()
  def quorum_size do
    total_nodes = length(mcp_servers())
    # Quorum = ceil(2n/3) for Byzantine FT
    ceil(2 * total_nodes / 3)
  end

  @doc """
  Get consensus configuration.
  """
  @spec consensus() :: map()
  def consensus do
    threshold =
      case System.get_env("MCP_COORDINATOR_CONSENSUS_THRESHOLD") do
        nil -> 0.75
        val -> String.to_float(val)
      end

    %{
      threshold: threshold,
      timeout: :timer.seconds(30),
      max_retries: 3,
      retry_delay: :timer.seconds(1),
      pre_prepare_timeout: :timer.seconds(5),
      prepare_timeout: :timer.seconds(10),
      commit_timeout: :timer.seconds(10)
    }
  end

  @doc """
  Get consensus threshold (0.0 to 1.0).
  """
  @spec consensus_threshold() :: float()
  def consensus_threshold do
    consensus().threshold
  end

  @doc """
  Get failover configuration.
  """
  @spec failover() :: map()
  def failover do
    %{
      automatic: true,
      timeout: :timer.seconds(5),
      min_healthy_servers: 2,
      cooldown_period: :timer.minutes(1),
      max_consecutive_failovers: 5,
      notification_enabled: true
    }
  end

  @doc """
  Get timing configuration for scheduled tasks.
  """
  @spec timing() :: map()
  def timing do
    health_interval =
      case System.get_env("MCP_COORDINATOR_HEALTH_INTERVAL") do
        nil -> :timer.seconds(30)
        val -> String.to_integer(val)
      end

    sync_interval =
      case System.get_env("MCP_COORDINATOR_SYNC_INTERVAL") do
        nil -> :timer.seconds(10)
        val -> String.to_integer(val)
      end

    %{
      health_check_interval: health_interval,
      sync_interval: sync_interval,
      heartbeat_interval: :timer.seconds(15),
      stale_threshold: :timer.seconds(90),
      cleanup_interval: :timer.minutes(5)
    }
  end

  @doc """
  Get safety configuration.

  These settings ensure human oversight is maintained.
  """
  @spec safety() :: map()
  def safety do
    %{
      human_override_enabled: true,
      require_approval_for: [
        :autonomous_evolution,
        :safety_proof_update,
        :configuration_change,
        :server_removal
      ],
      emergency_stop_enabled: true,
      audit_logging: true,
      max_autonomous_actions_per_hour: 100,
      cool_down_after_override: :timer.minutes(5)
    }
  end

  @doc """
  Validate configuration completeness.

  Returns :ok if configuration is valid, {:error, reasons} otherwise.
  """
  @spec validate() :: :ok | {:error, [String.t()]}
  def validate do
    errors = []

    errors =
      if length(mcp_servers()) < 2 do
        ["At least 2 MCP servers required for fault tolerance" | errors]
      else
        errors
      end

    threshold = consensus_threshold()

    errors =
      if threshold < 0.5 or threshold > 1.0 do
        ["Consensus threshold must be between 0.5 and 1.0" | errors]
      else
        errors
      end

    errors =
      if Enum.empty?(blackboard_topics()) do
        ["At least one blackboard topic required" | errors]
      else
        errors
      end

    if errors == [] do
      :ok
    else
      {:error, errors}
    end
  end

  @doc """
  Get configuration for runtime adjustment.

  Returns configuration that can be modified at runtime without restart.
  """
  @spec runtime_adjustable() :: map()
  def runtime_adjustable do
    %{
      consensus_threshold: consensus_threshold(),
      health_check_interval: timing().health_check_interval,
      sync_interval: timing().sync_interval,
      automatic_failover: failover().automatic,
      human_override_enabled: safety().human_override_enabled
    }
  end

  @doc """
  Apply runtime configuration changes.

  Only affects values in runtime_adjustable/0.
  """
  @spec apply_runtime_config(map()) :: :ok | {:error, term()}
  def apply_runtime_config(changes) when is_map(changes) do
    adjustable_keys = Map.keys(runtime_adjustable())

    invalid_keys = Map.keys(changes) -- adjustable_keys

    if invalid_keys != [] do
      {:error, {:non_adjustable_keys, invalid_keys}}
    else
      Enum.each(changes, fn {key, value} ->
        apply_single_config(key, value)
      end)

      :ok
    end
  end

  defp apply_single_config(:consensus_threshold, value) when is_float(value) do
    Application.put_env(:prismatic, :mcp_coordinator_consensus_threshold, value)
  end

  defp apply_single_config(:health_check_interval, value) when is_integer(value) do
    Application.put_env(:prismatic, :mcp_coordinator_health_interval, value)
  end

  defp apply_single_config(:sync_interval, value) when is_integer(value) do
    Application.put_env(:prismatic, :mcp_coordinator_sync_interval, value)
  end

  defp apply_single_config(:automatic_failover, value) when is_boolean(value) do
    Application.put_env(:prismatic, :mcp_coordinator_auto_failover, value)
  end

  defp apply_single_config(:human_override_enabled, value) when is_boolean(value) do
    Application.put_env(:prismatic, :mcp_coordinator_human_override, value)
  end

  defp apply_single_config(_key, _value), do: :ok
end
