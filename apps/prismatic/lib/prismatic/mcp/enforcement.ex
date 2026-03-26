defmodule Prismatic.MCP.Enforcement do
  @moduledoc """
  MCP Enforcement - Mandatory MCP integration for ALL agent operations.

  This module provides critical infrastructure ensuring that ALL agent deployments,
  slash command executions, and multi-agent coordination MUST use MCP for
  registration, broadcasting, and artifact sharing.

  ## Enforcement Rules

  1. **100% Coverage** - NO agent can execute without MCP registration
  2. **Fail Fast** - Operations fail immediately if MCP unavailable
  3. **Automatic Broadcasting** - All operations broadcast to appropriate PubSub topics
  4. **Audit Trail** - All agent operations logged for transparency
  5. **Health Gates** - Pre-execution health checks prevent unsafe operations

  ## Architecture

  ```
  Agent Operation Request
    ↓
  Enforcement.require_mcp_registration/1
    ↓
  [MCP Health Check] → PASS/FAIL
    ↓ PASS
  POST /api/mcp/exec (register deployment)
    ↓
  Broadcast to mcp:agents topic
    ↓
  Execute Agent Operation
    ↓
  Broadcast progress updates
    ↓
  Broadcast completion to mcp:artifacts
  ```

  ## Examples

      # Enforce MCP for agent deployment
      {:ok, session} = Enforcement.require_mcp_registration(%{
        agent: "phoenix-liveview-specialist",
        task: "Implement dashboard",
        coordinator: "claude-1"
      })

      # Check MCP health before operation
      :ok = Enforcement.check_mcp_health!()

      # Register agent deployment
      {:ok, deployment} = Enforcement.register_agent_deployment(%{
        agent_name: "storage-core-architect",
        task: "Optimize ETS adapter",
        estimated_duration: "30m"
      })

      # Broadcast agent progress
      :ok = Enforcement.broadcast_agent_progress(deployment_id, %{
        progress: 50,
        status: "implementing",
        current_step: "Writing code"
      })

      # Broadcast completion
      :ok = Enforcement.broadcast_agent_completion(deployment_id, %{
        status: "success",
        artifacts: ["adapter.ex", "adapter_test.exs"],
        metrics: %{duration: "28m", test_coverage: "95%"}
      })
  """

  require Logger

  @mcp_health_timeout 5_000
  @pubsub_topics %{
    agents: "mcp:agents",
    coordination: "mcp:coordination",
    artifacts: "mcp:artifacts",
    system: "mcp:system"
  }

  # Client API

  @doc """
  Require MCP registration for agent operation.

  This is the PRIMARY enforcement point. All agent deployments MUST call this
  function before execution. Fails fast if MCP unavailable.

  ## Parameters

  - `opts` - Agent deployment options:
    - `:agent` - Agent name (required)
    - `:task` - Task description (required)
    - `:coordinator` - Coordinator instance ID (optional)
    - `:estimated_duration` - Estimated duration string (optional)
    - `:dependencies` - List of dependent agents (optional)
    - `:priority` - Priority level (:critical, :high, :normal, :low)

  ## Returns

  - `{:ok, deployment}` - Deployment session created
  - `{:error, :mcp_unavailable}` - MCP health check failed
  - `{:error, reason}` - Registration failed

  ## Examples

      {:ok, deployment} = require_mcp_registration(%{
        agent: "elixir-core-specialist",
        task: "Implement GenServer pattern",
        coordinator: "claude-1",
        estimated_duration: "15m",
        priority: :high
      })
  """
  @spec require_mcp_registration(map()) :: {:ok, map()} | {:error, term()}
  def require_mcp_registration(opts) do
    with :ok <- check_mcp_health!(),
         {:ok, deployment} <- register_agent_deployment(opts),
         :ok <- broadcast_agent_start(deployment) do
      Logger.info("[MCP Enforcement] Agent deployment registered: #{deployment.id}")
      {:ok, deployment}
    else
      {:error, :mcp_unavailable} = error ->
        Logger.error("[MCP Enforcement] MCP unavailable - operation blocked")
        error

      {:error, reason} = error ->
        Logger.error("[MCP Enforcement] Registration failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Check MCP health and fail fast if unavailable.

  This function performs a lightweight health check against the MCP /health endpoint.
  Used as a pre-flight check before any agent operation.

  ## Returns

  - `:ok` - MCP healthy and available
  - `{:error, :mcp_unavailable}` - MCP not responding or unhealthy

  ## Examples

      case check_mcp_health!() do
        :ok -> proceed_with_operation()
        {:error, :mcp_unavailable} -> abort_operation()
      end
  """
  @spec check_mcp_health!() :: :ok | {:error, :mcp_unavailable}
  def check_mcp_health! do
    health_url = "#{get_mcp_base_url()}/health"

    case Finch.build(:get, health_url)
         |> Finch.request(Prismatic.Finch, receive_timeout: @mcp_health_timeout) do
      {:ok, %{status: 200}} ->
        :ok

      {:ok, %{status: status}} ->
        Logger.error("[MCP Enforcement] MCP unhealthy (status: #{status})")
        {:error, :mcp_unavailable}

      {:error, reason} ->
        Logger.error("[MCP Enforcement] MCP connection failed: #{inspect(reason)}")
        {:error, :mcp_unavailable}
    end
  rescue
    e ->
      Logger.error("[MCP Enforcement] Health check exception: #{inspect(e)}")
      {:error, :mcp_unavailable}
  end

  @doc """
  Register agent deployment with MCP server.

  Posts deployment metadata to MCP /exec endpoint, creating a tracked deployment
  session for coordination, progress monitoring, and artifact sharing.

  ## Parameters

  - `opts` - Deployment options (see `require_mcp_registration/1`)

  ## Returns

  - `{:ok, deployment}` - Deployment created with ID
  - `{:error, reason}` - Registration failed
  """
  @spec register_agent_deployment(map()) :: {:ok, map()} | {:error, term()}
  def register_agent_deployment(opts) do
    deployment = %{
      id: generate_deployment_id(opts.agent),
      agent_name: opts.agent,
      task: opts.task,
      coordinator: Map.get(opts, :coordinator),
      estimated_duration: Map.get(opts, :estimated_duration),
      dependencies: Map.get(opts, :dependencies, []),
      priority: Map.get(opts, :priority, :normal),
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      status: :starting
    }

    payload = %{
      tool: "agent.deploy",
      args: deployment,
      dry_run: false
    }

    exec_url = "#{get_mcp_base_url()}/exec"

    case Finch.build(
           :post,
           exec_url,
           [{"content-type", "application/json"}],
           Jason.encode!(payload)
         )
         |> Finch.request(Prismatic.Finch, receive_timeout: 10_000) do
      {:ok, %{status: code}} when code in 200..299 ->
        {:ok, deployment}

      {:ok, %{status: status, body: response_body}} ->
        Logger.error("[MCP Enforcement] Registration failed (#{status}): #{response_body}")
        {:error, {:registration_failed, status}}

      {:error, reason} ->
        Logger.error("[MCP Enforcement] Registration error: #{inspect(reason)}")
        {:error, {:registration_error, reason}}
    end
  end

  @doc """
  Broadcast agent start event to mcp:agents topic.

  Notifies all MCP listeners (including UI, other Claude instances) that an
  agent deployment has started.

  ## Parameters

  - `deployment` - Deployment metadata from registration

  ## Examples

      broadcast_agent_start(%{
        id: "phoenix-liveview-specialist-abc123",
        agent_name: "phoenix-liveview-specialist",
        task: "Implement dashboard"
      })
  """
  @spec broadcast_agent_start(map()) :: :ok
  def broadcast_agent_start(deployment) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      @pubsub_topics.agents,
      {:agent_started, deployment}
    )

    Logger.debug("[MCP Enforcement] Broadcasted agent start: #{deployment.id}")
    :ok
  end

  @doc """
  Broadcast agent progress update to mcp:agents topic.

  Used during agent execution to provide real-time progress updates. Should be
  called periodically (e.g., every 10-30 seconds) during long-running operations.

  ## Parameters

  - `deployment_id` - Deployment ID from registration
  - `progress_data` - Progress metadata:
    - `:progress` - Progress percentage (0-100)
    - `:status` - Current status (:implementing, :testing, :reviewing)
    - `:current_step` - Human-readable current step
    - `:artifacts` - List of files created/modified

  ## Examples

      broadcast_agent_progress("deployment-123", %{
        progress: 75,
        status: :testing,
        current_step: "Running integration tests",
        artifacts: ["feature.ex", "feature_test.exs"]
      })
  """
  @spec broadcast_agent_progress(String.t(), map()) :: :ok
  def broadcast_agent_progress(deployment_id, progress_data) do
    event =
      Map.merge(progress_data, %{
        deployment_id: deployment_id,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      })

    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      @pubsub_topics.agents,
      {:agent_progress, event}
    )

    Logger.debug(
      "[MCP Enforcement] Broadcasted progress: #{deployment_id} (#{progress_data.progress}%)"
    )

    :ok
  end

  @doc """
  Broadcast agent completion to mcp:artifacts topic.

  Final broadcast when agent completes (success or failure). Shares all artifacts,
  metrics, and final status with the MCP ecosystem.

  ## Parameters

  - `deployment_id` - Deployment ID from registration
  - `completion_data` - Completion metadata:
    - `:status` - Final status (:success, :failure, :cancelled)
    - `:artifacts` - List of all generated artifacts
    - `:metrics` - Performance metrics (duration, test coverage, quality score)
    - `:error` - Error details if status is :failure

  ## Examples

      broadcast_agent_completion("deployment-123", %{
        status: :success,
        artifacts: ["dashboard_live.ex", "dashboard_live_test.exs"],
        metrics: %{
          duration: "28m",
          test_coverage: "95%",
          quality_score: "9.2/10"
        }
      })
  """
  @spec broadcast_agent_completion(String.t(), map()) :: :ok
  def broadcast_agent_completion(deployment_id, completion_data) do
    event =
      Map.merge(completion_data, %{
        deployment_id: deployment_id,
        completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
      })

    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      @pubsub_topics.artifacts,
      {:agent_completed, event}
    )

    Logger.info(
      "[MCP Enforcement] Broadcasted completion: #{deployment_id} (#{completion_data.status})"
    )

    :ok
  end

  @doc """
  Request coordination with another agent.

  Used when an agent needs input, validation, or assistance from another agent
  during execution. Broadcasts to mcp:coordination topic.

  ## Parameters

  - `from_agent` - Requesting agent deployment ID
  - `to_agent` - Target agent name
  - `request_type` - Type of coordination request
  - `payload` - Request-specific data

  ## Examples

      request_coordination(
        "liveview-deployment-123",
        "database-core-specialist",
        :schema_verification,
        %{tables: ["users", "sessions"]}
      )
  """
  @spec request_coordination(String.t(), String.t(), atom(), map()) :: :ok
  def request_coordination(from_agent, to_agent, request_type, payload) do
    event = %{
      request_id: generate_request_id(from_agent, to_agent),
      from_agent: from_agent,
      to_agent: to_agent,
      request_type: request_type,
      payload: payload,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      @pubsub_topics.coordination,
      {:coordination_request, event}
    )

    Logger.debug("[MCP Enforcement] Coordination request: #{from_agent} → #{to_agent}")
    :ok
  end

  @doc """
  Share artifact with MCP ecosystem.

  Publishes generated artifacts (code, docs, configs) to mcp:artifacts topic
  for visibility and reuse by other agents and UI.

  ## Parameters

  - `artifact_data` - Artifact metadata:
    - `:agent` - Agent that created the artifact
    - `:artifact_type` - Type (e.g., :module, :test, :config, :doc)
    - `:path` - File path relative to project root
    - `:dependencies` - List of dependent files
    - `:test_coverage` - Test coverage percentage (if applicable)

  ## Examples

      share_artifact(%{
        agent: "elixir-core-specialist",
        artifact_type: :module,
        path: "lib/feature/feature.ex",
        dependencies: ["lib/feature/behaviour.ex"],
        test_coverage: "92%"
      })
  """
  @spec share_artifact(map()) :: :ok
  def share_artifact(artifact_data) do
    event =
      Map.merge(artifact_data, %{
        shared_at: DateTime.utc_now() |> DateTime.truncate(:second)
      })

    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      @pubsub_topics.artifacts,
      {:artifact_shared, event}
    )

    Logger.debug("[MCP Enforcement] Artifact shared: #{artifact_data.path}")
    :ok
  end

  # Private Functions

  @spec get_mcp_base_url() :: String.t()
  defp get_mcp_base_url do
    Application.get_env(:prismatic, :mcp_base_url) ||
      System.get_env("MCP_BASE_URL") ||
      default_mcp_url()
  end

  defp default_mcp_url do
    if System.get_env("FLY_APP_NAME") do
      # Production on Fly.io - use internal service discovery
      "http://#{System.get_env("FLY_APP_NAME")}.internal:4000/api/mcp"
    else
      "http://localhost:4000/api/mcp"
    end
  end

  defp generate_deployment_id(agent_name) do
    timestamp = System.system_time(:microsecond)
    random = :crypto.strong_rand_bytes(4) |> Base.url_encode64(padding: false)
    "#{agent_name}-#{timestamp}-#{random}"
  end

  defp generate_request_id(from_agent, to_agent) do
    timestamp = System.system_time(:microsecond)
    random = :crypto.strong_rand_bytes(4) |> Base.url_encode64(padding: false)
    "coord-#{from_agent}-#{to_agent}-#{timestamp}-#{random}"
  end
end
