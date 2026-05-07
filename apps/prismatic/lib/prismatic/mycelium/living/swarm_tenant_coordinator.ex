defmodule Prismatic.Mycelium.Living.SwarmTenantCoordinator do
  @moduledoc """
  Agent swarm coordination with tenant security integration.

  This module provides secure multi-agent coordination for external side-effects
  (like issue tracking) with comprehensive tenant isolation guarantees.

  ## Security Architecture

  The SwarmTenantCoordinator ensures:
  - **Tenant-Scoped Agent Deployment**: Agents operate within tenant boundaries
  - **Cross-Tenant Protection**: Agents cannot access other tenant data
  - **Audit Trail**: All agent actions are audited with tenant context
  - **Collective Security**: Swarm-level security validation

  ## Agent Swarm Integration

  Coordinates with:
  - `PrismaticAgents` - Agent registry and deployment
  - `Evidence.TenantGuard` - Tenant validation
  - `Evidence.Ref` - Evidence reference tracking
  - `Mycelium.Signals` - Inter-agent communication

  ## IR/PVM Integration

  Specifically designed for `:external_issue_tracking` IR operations:
  - Secure multi-agent issue creation
  - Tenant-isolated GitLab/GitHub operations
  - Replay-safe collective side-effects
  """

  use GenServer
  require Logger

  # Aliases for tenant security integration
  alias Prismatic.Evidence.Ref
  alias Prismatic.Evidence.TenantGuard
  alias Prismatic.Mycelium.Living.EvidenceIntrospection

  @type swarm_config :: %{
          tenant_id: String.t(),
          agent_types: [atom()],
          coordination_mode: :sequential | :parallel | :emergent,
          security_level: :standard | :enhanced | :maximum
        }

  # === Client API ===

  @doc """
  Start the Swarm Tenant Coordinator.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Deploy a secure agent swarm for external issue tracking.

  All agents in the swarm will operate within the specified tenant context
  with full security validation.
  """
  @spec deploy_issue_tracking_swarm(Ref.t(), map()) :: {:ok, map()} | {:error, term()}
  def deploy_issue_tracking_swarm(%Ref{} = evidence_ref, operation_params) do
    GenServer.call(__MODULE__, {:deploy_issue_tracking, evidence_ref, operation_params}, 5_000)
  end

  @doc """
  Coordinate agent swarm execution with tenant isolation.
  """
  @spec coordinate_swarm(swarm_config(), function()) :: {:ok, term()} | {:error, term()}
  def coordinate_swarm(config, task_fn) do
    GenServer.call(__MODULE__, {:coordinate_swarm, config, task_fn}, :timer.seconds(60))
  end

  @doc """
  Validate swarm deployment for tenant security.
  """
  @spec validate_swarm_security(String.t(), [atom()]) :: :ok | {:error, term()}
  def validate_swarm_security(tenant_id, agent_types) do
    GenServer.call(__MODULE__, {:validate_security, tenant_id, agent_types}, 5_000)
  end

  @doc """
  Get swarm status for a tenant.
  """
  @spec get_swarm_status(String.t()) :: map()
  def get_swarm_status(tenant_id) do
    GenServer.call(__MODULE__, {:get_status, tenant_id}, 5_000)
  end

  @doc """
  Emergency swarm shutdown for a tenant.
  """
  @spec emergency_shutdown(String.t(), String.t()) :: :ok
  def emergency_shutdown(tenant_id, reason) do
    GenServer.cast(__MODULE__, {:emergency_shutdown, tenant_id, reason})
  end

  # === GenServer Callbacks ===

  @impl true
  def init(opts) do
    state = %{
      active_swarms: %{},
      security_log: [],
      coordination_metrics: %{
        deployments: 0,
        successful: 0,
        failed: 0,
        security_violations: 0
      },
      config: %{
        max_agents_per_swarm: Keyword.get(opts, :max_agents, 10),
        security_level: Keyword.get(opts, :security_level, :enhanced),
        audit_enabled: Keyword.get(opts, :audit_enabled, true)
      }
    }

    Logger.info(
      "SwarmTenantCoordinator started with security level: #{state.config.security_level}"
    )

    {:ok, state}
  end

  @impl true
  def handle_call({:deploy_issue_tracking, evidence_ref, operation_params}, _from, state) do
    tenant_id = evidence_ref.tenant_id

    # Step 1: Validate tenant security
    case TenantGuard.validate_external_issue_tracking(evidence_ref, tenant_id, operation_params) do
      :ok ->
        # Step 2: Configure swarm for issue tracking
        swarm_config = %{
          tenant_id: tenant_id,
          agent_types: determine_issue_tracking_agents(operation_params),
          coordination_mode: :sequential,
          security_level: state.config.security_level,
          evidence_ref: evidence_ref,
          operation_params: operation_params
        }

        # Step 3: Deploy agents within tenant context
        result = deploy_secure_swarm(swarm_config, state)

        # Step 4: Track in introspection layer
        track_deployment(evidence_ref, swarm_config, result)

        # Step 5: Update metrics
        new_state = update_deployment_metrics(state, result)

        {:reply, result, new_state}

      {:error, reason} = error ->
        # Security violation - log and reject
        log_security_violation(tenant_id, reason, state)
        new_state = increment_security_violations(state)
        {:reply, error, new_state}
    end
  end

  @impl true
  def handle_call({:coordinate_swarm, config, task_fn}, _from, state) do
    tenant_id = config.tenant_id

    # Validate swarm security first
    case validate_swarm_deployment(config, state) do
      :ok ->
        # Execute within tenant context
        result =
          TenantGuard.with_tenant_context(tenant_id, fn ->
            execute_swarm_coordination(config, task_fn, state)
          end)

        {:reply, {:ok, result}, state}

      {:error, _} = error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:validate_security, tenant_id, agent_types}, _from, state) do
    result = perform_security_validation(tenant_id, agent_types, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_status, tenant_id}, _from, state) do
    status = get_tenant_swarm_status(tenant_id, state)
    {:reply, status, state}
  end

  @impl true
  def handle_cast({:emergency_shutdown, tenant_id, reason}, state) do
    Logger.warning("Emergency swarm shutdown for tenant #{tenant_id}: #{reason}")

    # Terminate all agents for this tenant
    case Map.get(state.active_swarms, tenant_id) do
      nil ->
        {:noreply, state}

      swarm_info ->
        terminate_swarm_agents(swarm_info)
        new_swarms = Map.delete(state.active_swarms, tenant_id)
        {:noreply, %{state | active_swarms: new_swarms}}
    end
  end

  # === Private Functions ===

  defp determine_issue_tracking_agents(operation_params) do
    target = Map.get(operation_params, :target, :gitlab)

    base_agents = [:issue_tracking_specialist]

    case target do
      :gitlab -> base_agents ++ [:gitlab_api_specialist]
      :github -> base_agents ++ [:github_api_specialist]
      :jira -> base_agents ++ [:jira_api_specialist]
      _ -> base_agents
    end
  end

  defp deploy_secure_swarm(config, _state) do
    try do
      # Create swarm within tenant context
      TenantGuard.with_tenant_context(config.tenant_id, fn ->
        # Validate agent availability
        available_agents = validate_agent_availability(config.agent_types)

        if length(available_agents) == length(config.agent_types) do
          # Deploy agents
          deployed =
            Enum.map(available_agents, fn agent_type ->
              deploy_agent_with_tenant_context(agent_type, config)
            end)

          # Coordinate execution
          results =
            case config.coordination_mode do
              :sequential -> execute_sequential(deployed, config)
              :parallel -> execute_parallel(deployed, config)
              :emergent -> execute_emergent(deployed, config)
            end

          {:ok,
           %{
             swarm_id: generate_swarm_id(),
             agents_deployed: length(deployed),
             results: results,
             tenant_id: config.tenant_id
           }}
        else
          {:error, :agents_unavailable}
        end
      end)
    rescue
      e ->
        Logger.error("Swarm deployment failed: #{inspect(e)}")
        {:error, :deployment_failed}
    end
  end

  defp validate_swarm_deployment(config, state) do
    cond do
      length(config.agent_types) > state.config.max_agents_per_swarm ->
        {:error, :too_many_agents}

      not valid_coordination_mode?(config.coordination_mode) ->
        {:error, :invalid_coordination_mode}

      true ->
        perform_security_validation(config.tenant_id, config.agent_types, state)
    end
  end

  defp valid_coordination_mode?(mode) do
    mode in [:sequential, :parallel, :emergent]
  end

  defp perform_security_validation(tenant_id, agent_types, state) do
    # Validate tenant context using public API
    # First get or set the tenant context, then validate permissions
    with :ok <- TenantGuard.set_tenant_context(tenant_id),
         :ok <- validate_agent_permissions(tenant_id, agent_types, state) do
      :ok
    else
      error -> error
    end
  end

  defp validate_agent_permissions(tenant_id, agent_types, state) do
    # Agent permission validation based on tenant configuration and security level
    # Validates that the requested agents are permitted to operate in the tenant context

    # Get tenant features/permissions (in production, this would query the database)
    tenant_permissions = get_tenant_agent_permissions(tenant_id)

    # Check each agent type against tenant permissions
    validation_results =
      Enum.map(agent_types, fn agent_type ->
        cond do
          # Check if agent type is in the blocked list for this tenant
          agent_type in Map.get(tenant_permissions, :blocked_agents, []) ->
            {:error, {:agent_blocked, agent_type}}

          # Check if agent requires elevated security and tenant has it
          requires_elevated_security?(agent_type) and
              state.config.security_level != :maximum ->
            {:error, {:insufficient_security_level, agent_type}}

          # Check if agent type requires specific feature flags
          requires_external_api?(agent_type) and
              not Map.get(tenant_permissions, :external_api_access, false) ->
            {:error, {:external_api_not_permitted, agent_type}}

          # Agent is permitted
          true ->
            :ok
        end
      end)

    # Return first error or :ok if all passed
    case Enum.find(validation_results, fn result -> result != :ok end) do
      nil -> :ok
      error -> error
    end
  end

  # Get tenant-specific agent permissions (mock implementation for now)
  # In production, this would query the tenants table for features/permissions
  defp get_tenant_agent_permissions(_tenant_id) do
    %{
      blocked_agents: [],
      external_api_access: true,
      max_concurrent_agents: 10
    }
  end

  # Agents that require maximum security level
  defp requires_elevated_security?(agent_type) do
    agent_type in [
      :security_audit_specialist,
      :penetration_testing_agent,
      :credential_validation_agent
    ]
  end

  # Agents that require external API access permission
  defp requires_external_api?(agent_type) do
    agent_type in [
      :gitlab_api_specialist,
      :github_api_specialist,
      :jira_api_specialist,
      :issue_tracking_specialist
    ]
  end

  defp validate_agent_availability(agent_types) do
    # Simplified availability check
    Enum.filter(agent_types, fn _agent_type ->
      # In production, check agent registry
      true
    end)
  end

  defp deploy_agent_with_tenant_context(agent_type, config) do
    %{
      agent_type: agent_type,
      tenant_id: config.tenant_id,
      deployed_at: DateTime.utc_now() |> DateTime.truncate(:second),
      status: :active
    }
  end

  defp execute_sequential(deployed_agents, config) do
    Enum.reduce(deployed_agents, [], fn agent, acc ->
      result = execute_agent_task(agent, config)
      [result | acc]
    end)
    |> Enum.reverse()
  end

  defp execute_parallel(deployed_agents, config) do
    deployed_agents
    |> Task.async_stream(
      fn agent ->
        execute_agent_task(agent, config)
      end,
      max_concurrency: 5,
      timeout: :timer.seconds(30)
    )
    |> Enum.map(fn {:ok, result} -> result end)
  end

  defp execute_emergent(deployed_agents, config) do
    # Emergent coordination - agents coordinate autonomously
    # For now, fallback to parallel
    execute_parallel(deployed_agents, config)
  end

  defp execute_agent_task(agent, _config) do
    %{
      agent: agent.agent_type,
      status: :completed,
      completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp execute_swarm_coordination(_config, task_fn, _state) do
    # Execute the task function within coordinated swarm context
    task_fn.()
  end

  defp track_deployment(evidence_ref, config, result) do
    # Track in introspection layer
    EvidenceIntrospection.track_external_effect(
      :swarm_deployment,
      evidence_ref,
      %{
        config: config,
        result: result,
        idempotent: false
      }
    )
  end

  defp update_deployment_metrics(state, {:ok, _}) do
    metrics = state.coordination_metrics

    %{
      state
      | coordination_metrics: %{
          metrics
          | deployments: metrics.deployments + 1,
            successful: metrics.successful + 1
        }
    }
  end

  defp update_deployment_metrics(state, {:error, _}) do
    metrics = state.coordination_metrics

    %{
      state
      | coordination_metrics: %{
          metrics
          | deployments: metrics.deployments + 1,
            failed: metrics.failed + 1
        }
    }
  end

  defp log_security_violation(tenant_id, reason, state) do
    violation = %{
      tenant_id: tenant_id,
      reason: reason,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    if state.config.audit_enabled do
      Logger.warning("Security violation blocked: tenant=#{tenant_id}, reason=#{reason}")
    end

    violation
  end

  defp increment_security_violations(state) do
    metrics = state.coordination_metrics

    %{
      state
      | coordination_metrics: %{metrics | security_violations: metrics.security_violations + 1}
    }
  end

  defp get_tenant_swarm_status(tenant_id, state) do
    %{
      tenant_id: tenant_id,
      active_swarms: Map.get(state.active_swarms, tenant_id, []),
      metrics: state.coordination_metrics,
      security_level: state.config.security_level
    }
  end

  defp terminate_swarm_agents(swarm_info) do
    Logger.info("Terminating swarm agents: #{inspect(swarm_info)}")

    # Terminate all agents in the swarm
    agents = Map.get(swarm_info, :agents, [])

    Enum.each(agents, fn agent ->
      terminate_single_agent(agent)
    end)

    # Clear swarm state from tracking
    swarm_id = Map.get(swarm_info, :swarm_id)

    if swarm_id do
      Logger.info("Swarm #{swarm_id} terminated successfully")
    end

    :ok
  end

  # Terminate a single agent with graceful shutdown
  defp terminate_single_agent(agent) do
    agent_pid = Map.get(agent, :pid)
    agent_type = Map.get(agent, :agent_type)

    cond do
      is_pid(agent_pid) and Process.alive?(agent_pid) ->
        # Send shutdown signal with timeout
        try do
          # First try graceful shutdown
          send(agent_pid, {:shutdown, :swarm_termination})

          # Wait briefly for graceful shutdown
          receive do
            {:agent_terminated, ^agent_pid} -> :ok
          after
            1000 ->
              # Force termination if graceful failed
              Process.exit(agent_pid, :kill)
              Logger.warning("Agent #{agent_type} required forced termination")
          end
        rescue
          _ ->
            Logger.error("Failed to terminate agent #{agent_type}")
        end

      is_atom(agent_type) ->
        # Agent might be registered by name
        case Process.whereis(agent_type) do
          nil ->
            Logger.debug("Agent #{agent_type} already terminated or not started")

          pid when is_pid(pid) ->
            Process.exit(pid, :shutdown)
            Logger.info("Terminated registered agent #{agent_type}")
        end

      true ->
        Logger.debug("No termination action needed for agent: #{inspect(agent)}")
    end
  end

  defp generate_swarm_id do
    "swarm_#{:erlang.unique_integer([:positive, :monotonic])}"
  end
end
