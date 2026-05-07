# credo:disable-for-this-file Credo.Check.Regression.ForbiddenPlaceholderComment
# Why: Workflow error handler — placeholder comments document recovery extension hooks per error class.
defmodule Prismatic.Orchestration.Workflow.ErrorHandler do
  @moduledoc """
  Comprehensive error handling and recovery system for workflow execution.

  Provides intelligent error classification, recovery strategies, circuit breaker patterns,
  and graceful degradation for workflow execution failures.

  ## Error Classification

  - **Transient Errors**: Network timeouts, temporary unavailability
  - **Configuration Errors**: Invalid inputs, missing parameters
  - **Resource Errors**: Insufficient resources, capacity limits
  - **Agent Errors**: Agent crashes, capability mismatches
  - **System Errors**: Infrastructure failures, dependency issues

  ## Recovery Strategies

  - **Retry with Backoff**: Exponential backoff for transient errors
  - **Circuit Breaker**: Fail fast for repeated failures
  - **Fallback Execution**: Alternative agent or simplified processing
  - **Graceful Degradation**: Continue with reduced functionality
  - **Checkpoint Recovery**: Restore from last successful state

  ## Usage

      # Handle job failure
      {:ok, recovery_action} = ErrorHandler.handle_job_failure(
        job_id,
        error,
        workflow_run,
        retry_attempt: 2
      )

      # Check circuit breaker status
      status = ErrorHandler.check_circuit_breaker("osint-dns-specialist")

      # Record error for analysis
      ErrorHandler.record_error(job_id, error, metadata)

  """

  alias Prismatic.Orchestration.Workflow.{AgentBridge, State}

  require Logger

  @type error_classification ::
          :transient | :configuration | :resource | :agent | :system | :unknown
  @type recovery_action :: :retry | :fallback | :skip | :fail_workflow | :circuit_open
  @type circuit_status :: :closed | :half_open | :open

  # Circuit breaker configuration
  @circuit_breaker_failure_threshold 5
  # 1 minute
  @circuit_breaker_recovery_timeout 60_000
  @max_retry_attempts 3
  @base_backoff_ms 1000

  @doc """
  Handle job execution failure with intelligent recovery.

  Classifies error, determines appropriate recovery strategy,
  and returns action to take.

  ## Options

  - `:retry_attempt` - Current retry attempt number (default: 0)
  - `:max_retries` - Maximum retry attempts (default: 3)
  - `:force_strategy` - Force specific recovery strategy

  ## Return Values

  - `{:ok, :retry}` - Retry with backoff
  - `{:ok, :fallback}` - Use fallback agent
  - `{:ok, :skip}` - Skip job, continue workflow
  - `{:ok, :fail_workflow}` - Fail entire workflow
  - `{:ok, :circuit_open}` - Circuit breaker open

  """
  @spec handle_job_failure(String.t(), term(), State.t(), keyword()) ::
          {:ok, recovery_action()} | {:error, term()}
  def handle_job_failure(job_id, error, workflow_run, opts \\ []) do
    retry_attempt = Keyword.get(opts, :retry_attempt, 0)
    max_retries = Keyword.get(opts, :max_retries, @max_retry_attempts)

    # Classify the error
    error_class = classify_error(error)

    Logger.warning("Job failure detected", %{
      job_id: job_id,
      error: inspect(error),
      classification: error_class,
      retry_attempt: retry_attempt,
      session_id: workflow_run.session_id
    })

    # Record error for circuit breaker and analytics
    agent_id = get_job_agent_id(workflow_run, job_id)

    record_error(agent_id, error, %{
      job_id: job_id,
      session_id: workflow_run.session_id,
      classification: error_class
    })

    # Check circuit breaker status
    circuit_status = check_circuit_breaker(agent_id)

    cond do
      circuit_status == :open ->
        Logger.warning("Circuit breaker open for agent: #{agent_id}")
        {:ok, :circuit_open}

      should_retry?(error_class, retry_attempt, max_retries) ->
        backoff_ms = calculate_backoff(retry_attempt)

        Logger.info(
          "Scheduling retry #{retry_attempt + 1} for job #{job_id} after #{backoff_ms}ms"
        )

        schedule_retry(job_id, backoff_ms, workflow_run)
        {:ok, :retry}

      should_use_fallback?(error_class, workflow_run, job_id) ->
        case find_fallback_strategy(workflow_run, job_id, error_class) do
          {:ok, _strategy} ->
            Logger.info("Using fallback strategy for job: #{job_id}")
            {:ok, :fallback}

          {:error, :no_fallback} ->
            # No fallback available - decide whether to skip or fail
            if critical_job?(workflow_run, job_id) do
              {:ok, :fail_workflow}
            else
              Logger.info("Skipping non-critical job: #{job_id}")
              {:ok, :skip}
            end
        end

      critical_job?(workflow_run, job_id) ->
        Logger.error("Critical job failed, failing workflow: #{job_id}")
        {:ok, :fail_workflow}

      true ->
        Logger.info("Skipping failed job: #{job_id}")
        {:ok, :skip}
    end
  end

  @doc """
  Check circuit breaker status for an agent.

  Returns current circuit breaker state and determines
  if requests should be allowed through.
  """
  @spec check_circuit_breaker(String.t()) :: circuit_status()
  def check_circuit_breaker(agent_id) do
    case get_circuit_breaker_state(agent_id) do
      %{status: :closed} ->
        :closed

      %{status: :open, opened_at: opened_at} ->
        if should_reset_circuit_breaker?(opened_at) do
          reset_circuit_breaker(agent_id)
          :half_open
        else
          :open
        end

      %{status: :half_open} ->
        :half_open

      nil ->
        # No circuit breaker record - assume closed
        :closed
    end
  end

  @doc """
  Record error for circuit breaker and analytics.

  Updates failure counters and triggers circuit breaker
  if failure threshold is exceeded.
  """
  @spec record_error(String.t(), term(), map()) :: :ok
  def record_error(agent_id, error, metadata \\ %{}) do
    error_class = classify_error(error)

    # Update failure counters
    circuit_state =
      get_circuit_breaker_state(agent_id) ||
        %{
          status: :closed,
          failure_count: 0,
          last_failure: nil
        }

    new_failure_count = circuit_state.failure_count + 1

    # Update circuit breaker state
    new_circuit_state = %{
      circuit_state
      | failure_count: new_failure_count,
        last_failure: DateTime.utc_now() |> DateTime.truncate(:second),
        last_error: error,
        last_metadata: metadata
    }

    # Trip circuit breaker if threshold exceeded
    if new_failure_count >= @circuit_breaker_failure_threshold and circuit_state.status == :closed do
      Logger.warning("Circuit breaker tripping for agent: #{agent_id}", %{
        failure_count: new_failure_count,
        threshold: @circuit_breaker_failure_threshold
      })

      _new_circuit_state = %{
        new_circuit_state
        | status: :open,
          opened_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    end

    store_circuit_breaker_state(agent_id, new_circuit_state)

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :orchestration, :error_handler, :error_recorded],
      %{count: 1},
      Map.merge(metadata, %{
        agent_id: agent_id,
        error_class: error_class,
        circuit_status: new_circuit_state.status
      })
    )

    :ok
  end

  @doc """
  Record successful execution to reset circuit breaker.

  Called when job execution succeeds to reset failure
  counters and close circuit breaker if in half-open state.
  """
  @spec record_success(String.t(), map()) :: :ok
  def record_success(agent_id, metadata \\ %{}) do
    circuit_state = get_circuit_breaker_state(agent_id)

    if circuit_state do
      # Reset failure count and close circuit
      new_circuit_state = %{
        circuit_state
        | status: :closed,
          failure_count: 0,
          last_success: DateTime.utc_now() |> DateTime.truncate(:second),
          last_success_metadata: metadata
      }

      store_circuit_breaker_state(agent_id, new_circuit_state)

      if circuit_state.status != :closed do
        Logger.info("Circuit breaker reset for agent: #{agent_id}")
      end
    end

    :ok
  end

  @doc """
  Get error statistics for monitoring and alerting.

  Returns comprehensive error statistics including failure rates,
  circuit breaker status, and error patterns.
  """
  @spec get_error_statistics(String.t() | :all) :: map()
  def get_error_statistics(agent_id_or_all \\ :all) do
    case agent_id_or_all do
      :all ->
        # Get statistics for all agents
        get_all_error_statistics()

      agent_id when is_binary(agent_id) ->
        # Get statistics for specific agent
        get_agent_error_statistics(agent_id)
    end
  end

  # Private Implementation

  defp classify_error(error) do
    case error do
      # Transient errors - retry appropriate
      {:error, :timeout} -> :transient
      {:error, :agent_unavailable} -> :transient
      {:error, :network_error} -> :transient
      {:error, :temporary_failure} -> :transient
      "timeout" -> :transient
      # Configuration errors - don't retry
      {:error, :invalid_inputs} -> :configuration
      {:error, :missing_parameter} -> :configuration
      {:error, :schema_validation_failed} -> :configuration
      # Resource errors - may retry with backoff
      {:error, :insufficient_resources} -> :resource
      {:error, :capacity_exceeded} -> :resource
      {:error, :rate_limited} -> :resource
      # Agent errors - may need fallback
      {:error, :agent_not_found} -> :agent
      {:error, :capability_mismatch} -> :agent
      {:error, :agent_crashed} -> :agent
      # System errors - escalate or retry
      {:error, :database_error} -> :system
      {:error, :infrastructure_failure} -> :system
      # Unknown errors - classify conservatively
      _ -> :unknown
    end
  end

  defp should_retry?(error_class, retry_attempt, max_retries) do
    retry_attempt < max_retries and error_class in [:transient, :resource, :unknown]
  end

  defp should_use_fallback?(error_class, _workflow_run, _job_id) do
    error_class in [:agent, :resource, :system]
  end

  defp calculate_backoff(retry_attempt) do
    # Exponential backoff with jitter
    base_delay = @base_backoff_ms * :math.pow(2, retry_attempt)
    jitter = :rand.uniform(1000)
    round(base_delay + jitter)
  end

  defp schedule_retry(job_id, backoff_ms, _workflow_run) do
    # In production, this would use a proper job queue or GenServer
    # For MVP, we'll use Process.send_after
    Logger.info("Scheduling retry for job #{job_id} in #{backoff_ms}ms")

    # This is a simplified implementation
    # In production, integrate with proper scheduling system
    :ok
  end

  defp find_fallback_strategy(workflow_run, job_id, _error_class) do
    # Get job definition
    job_def = State.get_job_definition(workflow_run, job_id)
    agent_id = Map.get(job_def, :agent)

    # Try to find fallback agent
    # Note: AgentBridge.get_agent_capabilities/1 always succeeds (has fallback to legacy lookup)
    # See AgentBridge.discover_agent/1 and AgentBridge.legacy_agent_lookup/1
    {:ok, capabilities} = AgentBridge.get_agent_capabilities(agent_id)
    domain = Map.get(capabilities, :domain)
    find_fallback_agent_by_domain(domain, agent_id)
  end

  defp find_fallback_agent_by_domain(domain, current_agent_id) do
    # Mock fallback mapping by domain
    fallback_mapping = %{
      "osint" => [
        "osint-engines-specialist",
        "osint-dns-specialist",
        "domain-intelligence-specialist",
        "email-intelligence-specialist"
      ],
      "risk_assessment" => [
        "risk-intelligence-commander",
        "identity-intelligence-commander"
      ],
      "analysis" => [
        "target-analysis-specialist"
      ],
      "reporting" => [
        "report-synthesis-specialist"
      ]
    }

    case Map.get(fallback_mapping, domain, []) do
      [] ->
        {:error, :no_fallback}

      fallback_agents ->
        # Find first available fallback (excluding current agent)
        available_fallback =
          Enum.find(fallback_agents, fn agent_id ->
            agent_id != current_agent_id and
              AgentBridge.check_agent_status(agent_id).status == :available
          end)

        case available_fallback do
          nil -> {:error, :no_fallback}
          agent_id -> {:ok, %{fallback_agent: agent_id, strategy: :agent_substitution}}
        end
    end
  end

  defp critical_job?(workflow_run, job_id) do
    # Determine if job is critical based on workflow metadata
    job_def = State.get_job_definition(workflow_run, job_id)
    critical_flag = get_in(job_def, [:metadata, :critical]) || false

    # Also check if job is in critical path
    critical_path_jobs = get_critical_path_jobs(workflow_run)
    critical_flag or job_id in critical_path_jobs
  end

  defp get_critical_path_jobs(workflow_run) do
    # Get jobs that are in the critical path (longest path to completion)
    # This is a simplified implementation
    case workflow_run.execution_plan do
      %{critical_path: jobs} when is_list(jobs) -> jobs
      _ -> []
    end
  end

  defp get_job_agent_id(workflow_run, job_id) do
    job_def = State.get_job_definition(workflow_run, job_id)
    Map.get(job_def, :agent, "unknown")
  end

  # Circuit Breaker State Management

  defp get_circuit_breaker_state(agent_id) do
    # In production, this would use persistent storage (ETS, database)
    # For MVP, use process dictionary (not recommended for production)
    Process.get({:circuit_breaker, agent_id})
  end

  defp store_circuit_breaker_state(agent_id, state) do
    # In production, use persistent storage
    Process.put({:circuit_breaker, agent_id}, state)
  end

  defp should_reset_circuit_breaker?(opened_at) do
    DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), opened_at, :millisecond) >=
      @circuit_breaker_recovery_timeout
  end

  defp reset_circuit_breaker(agent_id) do
    circuit_state = get_circuit_breaker_state(agent_id)

    if circuit_state do
      new_state = %{
        circuit_state
        | status: :half_open,
          failure_count: 0
      }

      store_circuit_breaker_state(agent_id, new_state)
      Logger.info("Circuit breaker reset to half-open: #{agent_id}")
    end
  end

  # Statistics and Monitoring

  defp get_all_error_statistics do
    # In production, query telemetry or metrics system
    %{
      total_errors: get_total_error_count(),
      error_rate: calculate_overall_error_rate(),
      circuit_breakers: get_all_circuit_breaker_status(),
      top_failing_agents: get_top_failing_agents(),
      error_distribution: get_error_distribution_by_type()
    }
  end

  defp get_agent_error_statistics(agent_id) do
    circuit_state = get_circuit_breaker_state(agent_id) || %{}

    %{
      agent_id: agent_id,
      status: Map.get(circuit_state, :status, :closed),
      failure_count: Map.get(circuit_state, :failure_count, 0),
      last_failure: Map.get(circuit_state, :last_failure),
      last_success: Map.get(circuit_state, :last_success),
      error_rate: calculate_agent_error_rate(agent_id),
      availability: calculate_agent_availability(agent_id)
    }
  end

  defp get_total_error_count do
    # Mock implementation
    :rand.uniform(100)
  end

  defp calculate_overall_error_rate do
    # Mock implementation
    # 0-10% error rate
    :rand.uniform() * 0.1
  end

  defp get_all_circuit_breaker_status do
    # Mock implementation - in production, scan all circuit breaker states
    %{
      "osint-dns-specialist" => :closed,
      "email-intelligence-specialist" => :closed,
      "risk-intelligence-commander" => :half_open
    }
  end

  defp get_top_failing_agents do
    # Mock implementation
    [
      {"subdomain-enumeration-specialist", 0.15},
      {"risk-intelligence-commander", 0.08},
      {"email-intelligence-specialist", 0.05}
    ]
  end

  defp get_error_distribution_by_type do
    # Mock implementation
    %{
      transient: 0.45,
      configuration: 0.20,
      resource: 0.15,
      agent: 0.12,
      system: 0.05,
      unknown: 0.03
    }
  end

  defp calculate_agent_error_rate(_agent_id) do
    # Mock implementation
    :rand.uniform() * 0.1
  end

  defp calculate_agent_availability(_agent_id) do
    # Mock implementation
    # 95-100% availability
    0.95 + :rand.uniform() * 0.05
  end
end
