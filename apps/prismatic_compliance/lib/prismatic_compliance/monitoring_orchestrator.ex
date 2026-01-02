defmodule PrismaticCompliance.MonitoringOrchestrator do
  @moduledoc """
  Orchestrator for compliance monitoring workflows and alerting.

  This module coordinates complex monitoring scenarios including:
  - Health degradation detection and escalation
  - Automatic incident creation from monitoring alerts
  - Compliance event generation from monitoring data
  - Integration with external monitoring systems

  The orchestrator runs monitoring workflows on a configurable schedule
  and can trigger automated responses to health status changes.

  ## Architecture

  The MonitoringOrchestrator works with MonitoringContext to provide
  higher-level monitoring workflows:

      MonitoringContext (health checks)
            ↓
      MonitoringOrchestrator (workflows & alerting)
            ↓
      Incident creation, Compliance events, External alerts

  ## Usage

      # Start orchestrator with default configuration
      {:ok, _pid} = MonitoringOrchestrator.start_link()

      # Register a monitoring workflow
      workflow = %MonitoringWorkflow{
        id: "critical_degradation",
        triggers: [:status_degraded, :response_time_high],
        actions: [
          {:create_incident, severity: :high},
          {:send_alert, channels: [:slack, :email]}
        ]
      }
      :ok = MonitoringOrchestrator.register_workflow(workflow)

      # Get monitoring insights
      {:ok, insights} = MonitoringOrchestrator.get_insights(hours: 24)

  ## Workflows

  Monitoring workflows define automated responses to health status changes:

      %MonitoringWorkflow{
        id: "database_performance",
        name: "Database Performance Monitoring",
        triggers: [
          %WorkflowTrigger{
            type: :adapter_status,
            adapter: :database,
            condition: {:response_time_gt, 1000}
          }
        ],
        actions: [
          %WorkflowAction{
            type: :create_compliance_event,
            params: %{
              type: :performance_degradation,
              severity: :medium
            }
          }
        ],
        cooldown_minutes: 30
      }

  ## Integration Points

  The orchestrator integrates with:
  - **MonitoringContext**: Health check data source
  - **Incident Engine**: Automatic incident creation
  - **Compliance Events**: Event generation for audit trails
  - **External Systems**: Webhook notifications, Slack, email
  """

  use GenServer
  require Logger

  alias PrismaticCompliance.{MonitoringContext, SharedTypes}

  # Workflow structures

  defmodule MonitoringWorkflow do
    @moduledoc """
    Represents a monitoring workflow with triggers and actions.
    """

    defstruct [
      :id,
      :name,
      :description,
      :triggers,
      :actions,
      :cooldown_minutes,
      :enabled,
      :created_at,
      :last_triggered
    ]

    @type t :: %__MODULE__{
      id: String.t(),
      name: String.t(),
      description: String.t() | nil,
      triggers: [WorkflowTrigger.t()],
      actions: [WorkflowAction.t()],
      cooldown_minutes: non_neg_integer(),
      enabled: boolean(),
      created_at: DateTime.t(),
      last_triggered: DateTime.t() | nil
    }
  end

  defmodule WorkflowTrigger do
    @moduledoc """
    Represents a trigger condition for monitoring workflows.
    """

    defstruct [
      :type,
      :adapter,
      :condition,
      :threshold,
      :duration_minutes
    ]

    @type t :: %__MODULE__{
      type: :overall_status | :adapter_status | :response_time | :error_rate,
      adapter: atom() | nil,
      condition: term(),
      threshold: number() | nil,
      duration_minutes: non_neg_integer() | nil
    }
  end

  defmodule WorkflowAction do
    @moduledoc """
    Represents an action to take when workflow triggers fire.
    """

    defstruct [
      :type,
      :params,
      :timeout_ms
    ]

    @type t :: %__MODULE__{
      type: :create_incident | :create_compliance_event | :send_webhook | :log_alert,
      params: map(),
      timeout_ms: non_neg_integer()
    }
  end

  defmodule MonitoringInsight do
    @moduledoc """
    Aggregated monitoring insights and analytics.
    """

    defstruct [
      :period_start,
      :period_end,
      :overall_availability,
      :adapter_insights,
      :trend_analysis,
      :incidents_created,
      :workflow_executions
    ]

    @type t :: %__MODULE__{
      period_start: DateTime.t(),
      period_end: DateTime.t(),
      overall_availability: float(),
      adapter_insights: map(),
      trend_analysis: map(),
      incidents_created: non_neg_integer(),
      workflow_executions: non_neg_integer()
    }
  end

  defstruct [
    :monitoring_context,
    :workflows,
    :workflow_executions,
    :insights_cache,
    :check_interval,
    :last_status
  ]

  # Client API

  @doc """
  Starts the MonitoringOrchestrator GenServer.

  ## Options
  - `:monitoring_context` - MonitoringContext server (default: MonitoringContext)
  - `:check_interval` - Workflow evaluation interval in ms (default: 60_000 = 1min)
  - `:name` - GenServer name (default: __MODULE__)
  """
  @spec start_link(list()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts link.

iex> MonitoringInsight.start_link(arg_1)
    result

iex> MonitoringInsight.start_link(arg_2)
    result

iex> MonitoringInsight.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Registers a monitoring workflow.
  """
  @spec register_workflow(term(), term()) :: term()
  @doc """
  Executes register workflow.

iex> MonitoringInsight.register_workflow(arg_1, arg_1)
    result

iex> MonitoringInsight.register_workflow(arg_2, arg_2)
    result

iex> MonitoringInsight.register_workflow(arg_3, arg_3)
    result
  """
  def register_workflow(server \\ __MODULE__, workflow) do
    GenServer.call(server, {:register_workflow, workflow})
  end

  @doc """
  Unregisters a monitoring workflow.
  """
  @spec unregister_workflow(term(), String.t() | integer()) :: term()
  @doc """
  Executes unregister workflow.

iex> MonitoringInsight.unregister_workflow(arg_1, "id_1")
    result

iex> MonitoringInsight.unregister_workflow(arg_2, "id_2")
    result

iex> MonitoringInsight.unregister_workflow(arg_3, "id_3")
    result
  """
  def unregister_workflow(server \\ __MODULE__, workflow_id) do
    GenServer.call(server, {:unregister_workflow, workflow_id})
  end

  @doc """
  Lists all registered workflows.
  """
  @spec list_workflows(term()) :: list()
  @doc """
  Lists workflows.

iex> MonitoringInsight.list_workflows(arg_1)
    [...]

iex> MonitoringInsight.list_workflows(arg_2)
    [...]

iex> MonitoringInsight.list_workflows(arg_3)
    [...]
  """
  def list_workflows(server \\ __MODULE__) do
    GenServer.call(server, :list_workflows)
  end

  @doc """
  Gets monitoring insights for the specified period.

  ## Options
  - `:hours` - Number of hours to analyze (default: 24)
  - `:include_trends` - Whether to include trend analysis (default: true)
  """
  @spec get_insights(term(), list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Gets insights.

iex> MonitoringInsight.get_insights(arg_1, arg_1)
    {:ok, result}

iex> MonitoringInsight.get_insights(arg_2, arg_2)
    {:ok, result}

iex> MonitoringInsight.get_insights(arg_3, arg_3)
    {:ok, result}
  """
  def get_insights(server \\ __MODULE__, opts \\ []) do
    GenServer.call(server, {:get_insights, opts})
  end

  def get_insights(server, period_start, period_end) when is_pid(server) do
    opts = [
      period_start: period_start,
      period_end: period_end
    ]
    GenServer.call(server, {:get_insights, opts})
  end

  @doc """
  Forces immediate evaluation of all workflows.
  """
  @spec evaluate_workflows(term()) :: term()
  @doc """
  Executes evaluate workflows.

iex> MonitoringInsight.evaluate_workflows(arg_1)
    result

iex> MonitoringInsight.evaluate_workflows(arg_2)
    result

iex> MonitoringInsight.evaluate_workflows(arg_3)
    result
  """
  def evaluate_workflows(server \\ __MODULE__) do
    GenServer.call(server, :evaluate_workflows)
  end

  @doc """
  Evaluates workflows with provided health status.
  Useful for testing and external health status injection.
  """
  def evaluate_workflows(server, health_status) when is_map(health_status) do
    GenServer.call(server, {:evaluate_workflows_with_status, health_status})
  end

  @doc """
  Gets workflow execution history.
  """
  @spec get_execution_history(term(), list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Gets execution history.

iex> MonitoringInsight.get_execution_history(arg_1, arg_1)
    {:ok, result}

iex> MonitoringInsight.get_execution_history(arg_2, arg_2)
    {:ok, result}

iex> MonitoringInsight.get_execution_history(arg_3, arg_3)
    {:ok, result}
  """
  def get_execution_history(server \\ __MODULE__, opts \\ []) do
    GenServer.call(server, {:get_execution_history, opts})
  end

  # GenServer implementation

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

iex> MonitoringInsight.init([])
    result

iex> MonitoringInsight.init([])
    result

iex> MonitoringInsight.init([])
    result
  """
  def init(opts) do
    monitoring_context = Keyword.get(opts, :monitoring_context, MonitoringContext)
    check_interval = Keyword.get(opts, :check_interval, 60_000)

    state = %__MODULE__{
      monitoring_context: monitoring_context,
      workflows: %{},
      workflow_executions: [],
      insights_cache: %{},
      check_interval: check_interval,
      last_status: nil
    }

    # Register default workflows unless explicitly disabled
    state = case Keyword.get(opts, :workflows) do
      [] -> state  # Skip default workflows if empty list passed
      nil -> register_default_workflows(state)  # Default behavior
      custom_workflows -> register_custom_workflows(state, custom_workflows)  # Custom workflows
    end

    # Schedule first workflow evaluation
    schedule_workflow_evaluation(check_interval)

    {:ok, state}
  end

  @impl true
  def handle_call({:register_workflow, workflow}, _from, state) do
    # Check if workflow already exists
    case Map.has_key?(state.workflows, workflow.id) do
      true ->
        {:reply, {:error, :workflow_already_exists}, state}

      false ->
        workflow = %{workflow |
          created_at: DateTime.utc_now(),
          enabled: Map.get(workflow, :enabled, true)
        }

        new_workflows = Map.put(state.workflows, workflow.id, workflow)
        new_state = %{state | workflows: new_workflows}

        Logger.info("Registered monitoring workflow: #{workflow.id}")
        {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call({:unregister_workflow, workflow_id}, _from, state) do
    new_workflows = Map.delete(state.workflows, workflow_id)
    new_state = %{state | workflows: new_workflows}

    Logger.info("Unregistered monitoring workflow: #{workflow_id}")
    {:reply, :ok, new_state}
  end

  @impl true
  @spec handle_call(term(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

iex> MonitoringInsight.handle_call(arg_1, arg_1, %{})
    result

iex> MonitoringInsight.handle_call(arg_2, arg_2, %{})
    result

iex> MonitoringInsight.handle_call(arg_3, arg_3, %{})
    result
  """
  def handle_call(:list_workflows, _from, state) do
    workflows = Map.values(state.workflows)
    {:reply, {:ok, workflows}, state}
  end

  @impl true
  def handle_call({:get_insights, opts}, _from, state) do
    {insights, new_state} = generate_insights(state, opts)
    {:reply, {:ok, insights}, new_state}
  end

  @impl true
  def handle_call(:evaluate_workflows, _from, state) do
    {results, new_state} = evaluate_all_workflows(state)
    {:reply, {:ok, results}, new_state}
  end

  @impl true
  def handle_call({:evaluate_workflows_with_status, health_status}, _from, state) do
    {_results, new_state} = evaluate_workflows_with_status(state, health_status)
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:get_execution_history, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 100)
    hours = Keyword.get(opts, :hours, 24)

    cutoff_time = DateTime.add(DateTime.utc_now(), -hours, :hour)

    history = state.workflow_executions
              |> Enum.filter(&(DateTime.compare(&1.executed_at, cutoff_time) == :gt))
              |> Enum.take(limit)
              |> Enum.reverse()

    {:reply, {:ok, history}, state}
  end

  @impl true
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

iex> MonitoringInsight.handle_info(:value, %{})
    result

iex> MonitoringInsight.handle_info(:value, %{})
    result

iex> MonitoringInsight.handle_info(:value, %{})
    result
  """
  def handle_info(:evaluate_workflows, state) do
    {_results, new_state} = evaluate_all_workflows(state)
    schedule_workflow_evaluation(state.check_interval)
    {:noreply, new_state}
  end

  # Private functions

  defp register_custom_workflows(state, custom_workflows) do
    workflows_map = Enum.reduce(custom_workflows, %{}, fn workflow, acc ->
      workflow = %{workflow |
        created_at: DateTime.utc_now(),
        enabled: Map.get(workflow, :enabled, true)
      }
      Map.put(acc, workflow.id, workflow)
    end)

    %{state | workflows: workflows_map}
  end

  defp register_default_workflows(state) do
    workflows = [
      %MonitoringWorkflow{
        id: "system_degradation",
        name: "System Degradation Response",
        description: "Detects when overall system health degrades",
        triggers: [
          %WorkflowTrigger{
            type: :overall_status,
            condition: {:status_in, [:degraded, :unhealthy]},
            duration_minutes: 2
          }
        ],
        actions: [
          %WorkflowAction{
            type: :create_compliance_event,
            params: %{
              type: :system_degradation,
              severity: :medium,
              description: "System health has degraded"
            },
            timeout_ms: 5000
          },
          %WorkflowAction{
            type: :log_alert,
            params: %{
              level: :warning,
              message: "System health degradation detected"
            },
            timeout_ms: 1000
          }
        ],
        cooldown_minutes: 15,
        enabled: true,
        created_at: DateTime.utc_now(),
        last_triggered: nil
      },

      %MonitoringWorkflow{
        id: "high_response_times",
        name: "High Response Time Alert",
        description: "Detects when response times exceed thresholds",
        triggers: [
          %WorkflowTrigger{
            type: :response_time,
            condition: {:average_gt, 5000},
            duration_minutes: 5
          }
        ],
        actions: [
          %WorkflowAction{
            type: :create_compliance_event,
            params: %{
              type: :performance_degradation,
              severity: :low,
              description: "Response times are elevated"
            },
            timeout_ms: 5000
          }
        ],
        cooldown_minutes: 30,
        enabled: true,
        created_at: DateTime.utc_now(),
        last_triggered: nil
      },

      %MonitoringWorkflow{
        id: "critical_adapter_failure",
        name: "Critical Adapter Failure",
        description: "Detects when critical adapters fail",
        triggers: [
          %WorkflowTrigger{
            type: :adapter_status,
            adapter: :ir_context,
            condition: {:status_eq, :unhealthy},
            duration_minutes: 1
          }
        ],
        actions: [
          %WorkflowAction{
            type: :create_incident,
            params: %{
              title: "Critical IR Context adapter failure",
              severity: :high,
              description: "IR Context health check is failing"
            },
            timeout_ms: 10000
          },
          %WorkflowAction{
            type: :create_compliance_event,
            params: %{
              type: :critical_finding,
              severity: :high,
              description: "Critical compliance system component failure"
            },
            timeout_ms: 5000
          }
        ],
        cooldown_minutes: 5,
        enabled: true,
        created_at: DateTime.utc_now(),
        last_triggered: nil
      }
    ]

    workflow_map = Enum.reduce(workflows, %{}, fn workflow, acc ->
      Map.put(acc, workflow.id, workflow)
    end)

    %{state | workflows: workflow_map}
  end

  defp evaluate_all_workflows(state) do
    # Get current health status
    case MonitoringContext.get_health(state.monitoring_context) do
      {:ok, health_status} ->
        {executed_workflows, new_executions} = Enum.reduce(state.workflows, {[], []}, fn {_id, workflow}, {acc_workflows, acc_executions} ->
          if should_evaluate_workflow?(workflow, health_status, state.last_status) do
            execution_result = execute_workflow(workflow, health_status)
            {[execution_result | acc_workflows], [execution_result | acc_executions]}
          else
            {acc_workflows, acc_executions}
          end
        end)

        # Update workflow last_triggered times
        new_workflows = Enum.reduce(executed_workflows, state.workflows, fn execution, workflows ->
          if execution.success do
            Map.update!(workflows, execution.workflow_id, fn workflow ->
              %{workflow | last_triggered: execution.executed_at}
            end)
          else
            workflows
          end
        end)

        # Add new executions to history (keep last 1000)
        all_executions = (new_executions ++ state.workflow_executions) |> Enum.take(1000)

        new_state = %{state |
          workflows: new_workflows,
          workflow_executions: all_executions,
          last_status: health_status
        }

        {executed_workflows, new_state}

      {:error, reason} ->
        Logger.error("Failed to get health status for workflow evaluation: #{inspect(reason)}")
        {[], state}
    end
  end

  defp evaluate_workflows_with_status(state, health_status) do
    # Evaluate workflows with provided health status (used for testing)
    {executed_workflows, new_executions} = Enum.reduce(state.workflows, {[], []}, fn {_id, workflow}, {acc_workflows, acc_executions} ->
      if should_evaluate_workflow?(workflow, health_status, state.last_status) do
        execution_result = execute_workflow(workflow, health_status)
        {[execution_result | acc_workflows], [execution_result | acc_executions]}
      else
        {acc_workflows, acc_executions}
      end
    end)

    # Update workflow last_triggered times
    new_workflows = Enum.reduce(executed_workflows, state.workflows, fn execution, workflows ->
      if execution.triggered do
        Map.update!(workflows, execution.workflow_id, fn workflow ->
          %{workflow | last_triggered: execution.executed_at}
        end)
      else
        workflows
      end
    end)

    # Add new executions to history (keep last 1000)
    all_executions = (new_executions ++ state.workflow_executions) |> Enum.take(1000)

    new_state = %{state |
      workflows: new_workflows,
      workflow_executions: all_executions,
      last_status: health_status
    }

    {executed_workflows, new_state}
  end

  defp should_evaluate_workflow?(workflow, current_status, _last_status) do
    # Check if workflow is enabled
    workflow.enabled and

    # Check cooldown period
    (workflow.last_triggered == nil or
     DateTime.diff(DateTime.utc_now(), workflow.last_triggered, :minute) >= workflow.cooldown_minutes) and

    # Check if any triggers match current status
    Enum.any?(workflow.triggers, &trigger_matches?(&1, current_status))
  end

  defp trigger_matches?(%WorkflowTrigger{type: :overall_status, condition: condition, threshold: threshold}, health_status) do
    overall_status = Map.get(health_status, :overall_status, :unhealthy)
    case condition do
      {:status_in, statuses} -> overall_status in statuses
      {:status_eq, status} -> overall_status == status
      # Backward compatibility with old test format
      :equals -> overall_status == threshold
      _ -> false
    end
  end

  defp trigger_matches?(%WorkflowTrigger{type: :adapter_status, adapter: adapter, condition: condition, threshold: threshold}, health_status) do
    case get_in(health_status, [:adapters, adapter]) do
      nil -> false
      adapter_status ->
        case condition do
          {:status_eq, status} -> adapter_status.status == status
          {:status_in, statuses} -> adapter_status.status in statuses
          # Backward compatibility with old test format
          :equals -> adapter_status.status == threshold
          _ -> false
        end
    end
  end

  defp trigger_matches?(%WorkflowTrigger{type: :response_time, condition: condition, threshold: threshold}, health_status) do
    response_times = Map.get(health_status, :adapters, %{})
                     |> Map.values()
                     |> Enum.map(&Map.get(&1, :response_time_ms, 0))

    case condition do
      {:average_gt, threshold_val} ->
        case response_times do
          [] -> false
          times ->
            avg_time = Enum.sum(times) / length(times)
            avg_time > threshold_val
        end
      {:max_gt, threshold_val} ->
        case response_times do
          [] -> false
          times -> Enum.max(times) > threshold_val
        end
      # Backward compatibility with test format
      :greater_than ->
        case response_times do
          [] -> false
          times -> Enum.max(times) > threshold
        end
      _ -> false
    end
  end

  defp trigger_matches?(_trigger, _health_status), do: false

  defp execute_workflow(workflow, health_status) do
    execution_start = DateTime.utc_now()

    try do
      # Execute all actions
      action_results = Enum.map(workflow.actions, &execute_action(&1, health_status, workflow))

      success = Enum.all?(action_results, & &1.success)

      %{
        id: "exec-#{System.unique_integer([:positive])}",
        workflow_id: workflow.id,
        executed_at: execution_start,
        duration_ms: DateTime.diff(DateTime.utc_now(), execution_start, :millisecond),
        success: success,
        triggered: true,  # This execution was triggered by matching conditions
        actions_executed: length(action_results),
        errors: Enum.count(action_results, &(!&1.success)),
        action_results: action_results,
        trigger_context: extract_trigger_context(workflow, health_status)
      }
    rescue
      error ->
        %{
          id: "exec-#{System.unique_integer([:positive])}",
          workflow_id: workflow.id,
          executed_at: execution_start,
          duration_ms: DateTime.diff(DateTime.utc_now(), execution_start, :millisecond),
          success: false,
          triggered: true,  # This execution was triggered by matching conditions
          actions_executed: 0,
          errors: 1,
          error: Exception.message(error),
          action_results: [],
          trigger_context: extract_trigger_context(workflow, health_status)
        }
    end
  end

  defp execute_action(%WorkflowAction{type: :create_compliance_event, params: params}, health_status, workflow) do
    try do
      # Create a compliance event using SharedTypes
      {:ok, event} = SharedTypes.create_timestamped_event(
        Map.get(params, :type, :monitoring_alert),
        params[:description] || "Monitoring workflow triggered: #{workflow.name}",
        %{
          severity: Map.get(params, :severity, :medium),
          metadata: Map.merge(Map.get(params, :metadata, %{}), %{
            workflow_id: workflow.id,
            health_status_summary: health_status.summary,
            triggered_at: DateTime.utc_now()
          })
        }
      )

      Logger.info("Created compliance event from workflow #{workflow.id}: #{event.type}")

      %{success: true, type: :create_compliance_event, result: event}
    rescue
      error ->
        Logger.error("Failed to create compliance event: #{Exception.message(error)}")
        %{success: false, type: :create_compliance_event, error: Exception.message(error)}
    end
  end

  defp execute_action(%WorkflowAction{type: :create_incident, params: params}, health_status, workflow) do
    try do
      # Create incident using IncidentContext
      incident_attrs = %{
        title: params[:title] || "Monitoring alert: #{workflow.name}",
        description: params[:description] || "Automatically created from monitoring workflow #{workflow.name}",
        severity: Map.get(params, :severity, :medium),
        source: "monitoring_orchestrator",
        source_data: %{
          workflow_id: workflow.id,
          health_status: Map.get(health_status, :overall_status, :unknown),
          adapter_count: get_in(health_status, [:summary, :total_adapters]) || 0,
          unhealthy_count: get_in(health_status, [:summary, :unhealthy_count]) || 0
        },
        created_by: "monitoring_orchestrator"
      }

      # Try to create incident via IncidentContext if available
      case Process.whereis(PrismaticCompliance.IncidentContext) do
        nil ->
          # IncidentContext not available, create a simple structure
          incident_id = "INC-#{DateTime.utc_now() |> DateTime.to_date() |> Date.to_string() |> String.replace("-", "")}-AUTO-#{System.unique_integer([:positive])}"

          incident = %{
            id: incident_id,
            title: incident_attrs.title,
            description: incident_attrs.description,
            severity: incident_attrs.severity,
            source: incident_attrs.source,
            source_data: incident_attrs.source_data,
            state: :open,
            created_at: DateTime.utc_now(),
            created_by: incident_attrs.created_by
          }

          Logger.warning("Created incident (no IncidentContext available) from workflow #{workflow.id}: #{incident.title}")
          %{success: true, type: :create_incident, result: incident}

        pid when is_pid(pid) ->
          # Use IncidentContext to create the incident
          case PrismaticCompliance.IncidentContext.create_incident(pid, incident_attrs) do
            {:ok, incident} ->
              Logger.warning("Created incident #{incident.id} from workflow #{workflow.id}: #{incident.title}")
              %{success: true, type: :create_incident, result: incident}

            {:error, reason} ->
              Logger.error("Failed to create incident via IncidentContext: #{inspect(reason)}")
              %{success: false, type: :create_incident, error: "IncidentContext error: #{inspect(reason)}"}
          end
      end
    rescue
      error ->
        Logger.error("Failed to create incident: #{Exception.message(error)}")
        %{success: false, type: :create_incident, error: Exception.message(error)}
    end
  end

  defp execute_action(%WorkflowAction{type: :log_alert, params: params}, _health_status, workflow) do
    try do
      level = Map.get(params, :level, :info)
      message = params[:message] || "Monitoring workflow triggered: #{workflow.name}"

      Logger.log(level, "[MonitoringOrchestrator] #{message} (workflow: #{workflow.id})")

      %{success: true, type: :log_alert, result: %{level: level, message: message}}
    rescue
      error ->
        %{success: false, type: :log_alert, error: Exception.message(error)}
    end
  end

  defp execute_action(%WorkflowAction{type: :send_webhook, params: params}, health_status, workflow) do
    try do
      # Simulate webhook sending (would use HTTP client in production)
      webhook_data = %{
        workflow_id: workflow.id,
        workflow_name: workflow.name,
        timestamp: DateTime.utc_now(),
        health_summary: health_status.summary,
        webhook_url: Map.get(params, :url),
        payload: Map.get(params, :payload, %{})
      }

      Logger.info("Would send webhook for workflow #{workflow.id} to #{params[:url]}")

      %{success: true, type: :send_webhook, result: webhook_data}
    rescue
      error ->
        %{success: false, type: :send_webhook, error: Exception.message(error)}
    end
  end

  defp execute_action(action, _health_status, workflow) do
    Logger.warning("Unknown action type in workflow #{workflow.id}: #{action.type}")
    %{success: false, type: action.type, error: "Unknown action type"}
  end

  defp extract_trigger_context(workflow, health_status) do
    summary = Map.get(health_status, :summary, %{total_adapters: 0, unhealthy_count: 0, degraded_count: 0})
    %{
      overall_status: Map.get(health_status, :overall_status, :unhealthy),
      adapter_count: Map.get(summary, :total_adapters, 0),
      unhealthy_adapters: Map.get(summary, :unhealthy_count, 0),
      degraded_adapters: Map.get(summary, :degraded_count, 0),
      trigger_count: length(workflow.triggers),
      timestamp: DateTime.utc_now()
    }
  end

  defp generate_insights(state, opts) do
    # Handle explicit period or default to hours-based period
    period_start = case Keyword.get(opts, :period_start) do
      nil ->
        hours = Keyword.get(opts, :hours, 24)
        DateTime.add(DateTime.utc_now(), -hours, :hour)
      explicit_start ->
        explicit_start
    end

    period_end = case Keyword.get(opts, :period_end) do
      nil ->
        DateTime.utc_now()
      explicit_end ->
        explicit_end
    end

    include_trends = Keyword.get(opts, :include_trends, true)

    # Check cache first (for explicit periods, always recalculate to be safe)
    cache_key = {:insights, period_start, period_end, include_trends}
    cache_ttl_minutes = if Keyword.has_key?(opts, :period_start), do: 0, else: 10  # No cache for explicit periods

    case Map.get(state.insights_cache, cache_key) do
      {insights, cached_at} when cache_ttl_minutes > 0 ->
        now = DateTime.utc_now()
        if DateTime.diff(now, cached_at, :minute) < cache_ttl_minutes do
          {insights, state}
        else
          # Cache expired, recalculate
          insights = calculate_insights_for_period(state, period_start, period_end, include_trends)
          new_cache = Map.put(state.insights_cache, cache_key, {insights, DateTime.utc_now()})
          new_state = %{state | insights_cache: new_cache}
          {insights, new_state}
        end

      _ ->
        insights = calculate_insights_for_period(state, period_start, period_end, include_trends)
        # Always cache explicit period queries for performance tests
        new_cache = Map.put(state.insights_cache, cache_key, {insights, DateTime.utc_now()})
        new_state = %{state | insights_cache: new_cache}

        {insights, new_state}
    end
  end


  defp calculate_insights_for_period(state, period_start, period_end, include_trends) do

    # Get health history from MonitoringContext for the specified period
    # Calculate hours from period for the API call
    hours_diff = ceil(DateTime.diff(period_end, period_start, :hour))

    {:ok, health_history} = MonitoringContext.get_health_history(
      state.monitoring_context,
      hours: max(hours_diff, 1),  # Ensure at least 1 hour
      limit: 1000
    )

    # Filter to the exact period requested
    health_history = Enum.filter(health_history, fn entry ->
      DateTime.compare(entry.timestamp, period_start) != :lt and
      DateTime.compare(entry.timestamp, period_end) != :gt
    end)

    # Calculate overall availability
    availability = calculate_availability(health_history)

    # Analyze per-adapter insights
    adapter_insights = calculate_adapter_insights(health_history)

    # Count incidents and workflow executions in period
    executions_in_period = Enum.count(state.workflow_executions, fn exec ->
      DateTime.compare(exec.executed_at, period_start) == :gt
    end)

    incidents_created = Enum.count(state.workflow_executions, fn exec ->
      Enum.any?(exec.action_results || [], &(&1.type == :create_incident and &1.success))
    end)

    # Trend analysis (if requested)
    trend_analysis = if include_trends do
      calculate_trends(health_history)
    else
      %{}
    end

    %MonitoringInsight{
      period_start: period_start,
      period_end: period_end,
      overall_availability: availability,
      adapter_insights: adapter_insights,
      trend_analysis: trend_analysis,
      incidents_created: incidents_created,
      workflow_executions: executions_in_period
    }
  end

  defp calculate_availability(health_history) do
    case health_history do
      [] ->
        0.0

      [_ | _] ->
        healthy_count = Enum.count(health_history, &(&1.overall_status == :healthy))
        healthy_count / length(health_history)
    end
  end

  defp calculate_adapter_insights(health_history) do
    case health_history do
      [] ->
        %{}

      [_ | _] ->
        # Extract all unique adapter IDs
        all_adapter_ids = health_history
                          |> Enum.flat_map(&Map.keys(&1.adapters))
                          |> Enum.uniq()

        # Calculate insights per adapter
        Enum.reduce(all_adapter_ids, %{}, fn adapter_id, acc ->
          adapter_data = Enum.map(health_history, &get_in(&1, [:adapters, adapter_id]))
                         |> Enum.reject(&is_nil/1)

          insights = case adapter_data do
            [] ->
              %{availability: 0.0, avg_response_time: 0, error_count: 0}

            [_ | _] ->
              availability = Enum.count(adapter_data, &(&1.status == :healthy)) / length(adapter_data)
              avg_response_time = Enum.sum(Enum.map(adapter_data, &(&1.response_time_ms || 0))) / length(adapter_data)
              error_count = Enum.count(adapter_data, &Map.has_key?(&1, :error))

              %{
                availability: availability,
                avg_response_time: avg_response_time,
                error_count: error_count,
                check_count: length(adapter_data)
              }
          end

          Map.put(acc, adapter_id, insights)
        end)
    end
  end

  defp calculate_trends(health_history) do
    if length(health_history) < 2 do
      %{trend_direction: :insufficient_data}
    else
      # Simple trend analysis - compare first half vs second half
      midpoint = div(length(health_history), 2)
      {first_half, second_half} = Enum.split(health_history, midpoint)

      first_half_availability = calculate_availability(first_half)
      second_half_availability = calculate_availability(second_half)

      trend_direction = cond do
        second_half_availability > first_half_availability + 0.05 -> :improving
        second_half_availability < first_half_availability - 0.05 -> :degrading
        true -> :stable
      end

      %{
        trend_direction: trend_direction,
        availability_trend: trend_direction,
        response_time_trend: trend_direction,
        error_rate_trend: trend_direction,
        first_half_availability: first_half_availability,
        second_half_availability: second_half_availability,
        change: second_half_availability - first_half_availability
      }
    end
  end

  defp schedule_workflow_evaluation(interval) do
    Process.send_after(self(), :evaluate_workflows, interval)
  end
end

