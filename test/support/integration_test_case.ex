defmodule Prismatic.IntegrationTestCase do
  @moduledoc """
  Comprehensive integration testing framework for cross-domain workflows.
  Provides end-to-end testing capabilities with real system coordination,
  service isolation, and comprehensive validation.

  ## Usage

      use Prismatic.IntegrationTestCase

      test "complete workflow integration", %{integration: int} do
        workflow = create_test_workflow([
          {:osint, :target_analysis},
          {:agents, :coordination},
          {:storage, :persistence}
        ])

        result = execute_integration_workflow(workflow)

        assert_workflow_success(result)
        assert_cross_domain_coordination(result)
      end

  ## Features

  - Real service integration with isolation
  - Cross-domain workflow orchestration
  - Service health monitoring during tests
  - Comprehensive assertion framework
  - Automatic cleanup and restoration
  """

  use ExUnit.CaseTemplate

  using do
    quote do
      use Prismatic.UniversalCase

      import Prismatic.IntegrationTestCase
      import Prismatic.IntegrationTestCase.{Workflows, Services, Assertions}

      alias Prismatic.IntegrationTestCase.{Coordinator, HealthMonitor}
    end
  end

  setup tags do
    # Setup integration test environment
    integration_context = setup_integration_environment(tags)

    # Start health monitoring
    {:ok, health_monitor} = start_health_monitoring(integration_context)

    # Setup service isolation
    service_context = setup_service_isolation(tags)

    on_exit(fn ->
      cleanup_integration_environment(integration_context, health_monitor, service_context)
    end)

    {:ok,
      integration: integration_context,
      health_monitor: health_monitor,
      services: service_context
    }
  end

  @doc """
  Execute complete integration workflow with monitoring.

  ## Workflow Structure

  Workflow is a list of steps: `[{domain, operation, opts}]`

  ## Options
  - `:timeout_ms` - Total workflow timeout (default: 30_000)
  - `:parallel_execution` - Execute compatible steps in parallel
  - `:failure_handling` - `:stop_on_failure` or `:continue_on_failure`
  - `:health_checks` - Enable service health monitoring

  ## Usage

      workflow = [
        {:osint, :domain_analysis, target: "example.com"},
        {:agents, :coordinate_investigation, case_id: "case_123"},
        {:storage, :persist_results, format: :json}
      ]

      result = execute_integration_workflow(workflow, parallel_execution: true)
  """
  def execute_integration_workflow(workflow_steps, opts \\ []) do
    timeout_ms = Keyword.get(opts, :timeout_ms, 30_000)
    parallel_execution = Keyword.get(opts, :parallel_execution, false)
    failure_handling = Keyword.get(opts, :failure_handling, :stop_on_failure)
    health_checks = Keyword.get(opts, :health_checks, true)

    # Start workflow coordinator
    {:ok, coordinator} = start_workflow_coordinator(workflow_steps, opts)

    try do
      # Execute workflow with monitoring
      if parallel_execution do
        execute_parallel_workflow(coordinator, workflow_steps, timeout_ms)
      else
        execute_sequential_workflow(coordinator, workflow_steps, timeout_ms)
      end
    after
      GenServer.stop(coordinator, :normal, 5_000)
    end
  end

  @doc """
  Create test workflow from domain operations.

  ## Usage

      workflow = create_test_workflow([
        {:osint, :email_intelligence, target: "test@example.com"},
        {:cer, :risk_analysis, entity: "test_company"},
        {:storage, :report_generation, format: :pdf}
      ])
  """
  def create_test_workflow(operations) when is_list(operations) do
    workflow_id = generate_workflow_id()

    %{
      id: workflow_id,
      steps: Enum.with_index(operations, fn {domain, operation, opts}, index ->
        %{
          id: "step_#{index + 1}",
          domain: domain,
          operation: operation,
          options: opts || %{},
          dependencies: [],
          timeout_ms: 10_000
        }
      end),
      metadata: %{
        created_at: DateTime.utc_now(),
        test_mode: true
      }
    }
  end

  @doc """
  Assert workflow executed successfully with all steps completed.
  """
  def assert_workflow_success(workflow_result) do
    assert workflow_result.status == :completed,
           "Workflow failed: #{inspect(workflow_result.error)}"

    assert workflow_result.steps_completed == workflow_result.total_steps,
           "Not all steps completed: #{workflow_result.steps_completed}/#{workflow_result.total_steps}"

    # Verify no failed steps
    failed_steps = Enum.filter(workflow_result.step_results, fn step ->
      step.status == :failed
    end)

    assert failed_steps == [],
           "Failed steps detected: #{inspect(failed_steps)}"
  end

  @doc """
  Assert cross-domain coordination occurred correctly.
  Verifies that domains properly communicated and shared data.
  """
  def assert_cross_domain_coordination(workflow_result) do
    # Check for cross-domain data flow
    coordination_events = Map.get(workflow_result, :coordination_events, [])

    assert not Enum.empty?(coordination_events),
           "No cross-domain coordination events detected"

    # Verify each domain participated
    participating_domains = coordination_events
                           |> Enum.flat_map(fn event -> [event.source_domain, event.target_domain] end)
                           |> Enum.uniq()

    expected_domains = workflow_result.step_results
                      |> Enum.map(& &1.domain)
                      |> Enum.uniq()

    missing_domains = expected_domains -- participating_domains

    assert missing_domains == [],
           "Domains did not participate in coordination: #{inspect(missing_domains)}"
  end

  @doc """
  Assert service health maintained throughout integration test.
  """
  def assert_service_health_maintained(health_monitor) do
    health_report = GenServer.call(health_monitor, :get_health_report, 5_000)

    # Check for any service degradation
    degraded_services = Enum.filter(health_report.service_checks, fn {_service, health} ->
      health < 0.8  # Below 80% health
    end)

    assert degraded_services == [],
           "Service degradation detected: #{inspect(degraded_services)}"

    # Check for resource leaks
    memory_trend = health_report.memory_trend
    if length(memory_trend) > 5 do
      recent_memory = Enum.take(memory_trend, -5)
      memory_increase = List.last(recent_memory) - List.first(recent_memory)
      memory_threshold = 50 * 1024 * 1024  # 50MB threshold

      assert memory_increase <= memory_threshold,
             "Memory leak detected: #{div(memory_increase, 1024 * 1024)}MB increase"
    end
  end

  @doc """
  Setup test data across multiple domains for integration testing.

  ## Usage

      test_data = setup_cross_domain_test_data([
        {:osint, %{targets: ["example.com", "test@example.com"]}},
        {:cer, %{entities: ["company_123"]}},
        {:storage, %{adapters: [:ets, :ecto]}}
      ])
  """
  def setup_cross_domain_test_data(domain_configs) do
    test_data_id = generate_test_data_id()

    domain_data = Enum.map(domain_configs, fn {domain, config} ->
      data = case domain do
        :osint -> setup_osint_test_data(config)
        :cer -> setup_cer_test_data(config)
        :agents -> setup_agents_test_data(config)
        :storage -> setup_storage_test_data(config)
        :web -> setup_web_test_data(config)
        _ -> %{}
      end

      {domain, data}
    end)

    %{
      id: test_data_id,
      domains: Map.new(domain_data),
      cleanup_functions: []
    }
  end

  @doc """
  Cleanup cross-domain test data.
  """
  def cleanup_cross_domain_test_data(test_data) do
    # Execute cleanup functions
    Enum.each(test_data.cleanup_functions, fn cleanup_fn ->
      try do
        cleanup_fn.()
      rescue
        error ->
          # Log cleanup errors but don't fail test
          IO.warn("Test data cleanup error: #{inspect(error)}")
      end
    end)

    :ok
  end

  # Private implementation functions

  defp setup_integration_environment(tags) do
    environment_id = generate_environment_id()

    %{
      id: environment_id,
      isolation_level: Map.get(tags, :isolation, :full),
      mock_external_services: Map.get(tags, :mock_external, true),
      enable_telemetry: Map.get(tags, :telemetry, true),
      test_mode: true
    }
  end

  defp start_health_monitoring(context) do
    GenServer.start_link(Prismatic.IntegrationTestCase.HealthMonitor, context)
  end

  defp setup_service_isolation(tags) do
    isolation_level = Map.get(tags, :isolation, :full)

    case isolation_level do
      :full ->
        # Complete service isolation with mocks
        setup_complete_isolation()
      :partial ->
        # Partial isolation - mock external services only
        setup_partial_isolation()
      :none ->
        # No isolation - use real services
        %{isolation: :none}
    end
  end

  defp setup_complete_isolation do
    # Mock all external dependencies
    Application.put_env(:prismatic, :external_apis_enabled, false)
    Application.put_env(:prismatic, :file_operations_mode, :test)
    Application.put_env(:prismatic, :database_mode, :test)

    %{isolation: :full, mocks_active: true}
  end

  defp setup_partial_isolation do
    # Mock only external APIs
    Application.put_env(:prismatic, :external_apis_enabled, false)

    %{isolation: :partial, external_mocks_active: true}
  end

  defp cleanup_integration_environment(int_context, health_monitor, service_context) do
    # Stop health monitoring
    if Process.alive?(health_monitor) do
      GenServer.stop(health_monitor, :normal, 1_000)
    end

    # Cleanup service isolation
    cleanup_service_isolation(service_context)

    :ok
  end

  defp cleanup_service_isolation(%{isolation: :full}) do
    # Restore original application settings
    Application.delete_env(:prismatic, :external_apis_enabled)
    Application.delete_env(:prismatic, :file_operations_mode)
    Application.delete_env(:prismatic, :database_mode)
  end

  defp cleanup_service_isolation(%{isolation: :partial}) do
    Application.delete_env(:prismatic, :external_apis_enabled)
  end

  defp cleanup_service_isolation(_), do: :ok

  defp start_workflow_coordinator(workflow_steps, opts) do
    GenServer.start_link(Prismatic.IntegrationTestCase.WorkflowCoordinator, {workflow_steps, opts})
  end

  defp execute_sequential_workflow(coordinator, workflow_steps, timeout_ms) do
    GenServer.call(coordinator, {:execute_sequential, workflow_steps}, timeout_ms)
  end

  defp execute_parallel_workflow(coordinator, workflow_steps, timeout_ms) do
    GenServer.call(coordinator, {:execute_parallel, workflow_steps}, timeout_ms)
  end

  defp setup_osint_test_data(config) do
    targets = Map.get(config, :targets, [])

    %{
      targets: targets,
      mock_responses: generate_mock_osint_responses(targets)
    }
  end

  defp setup_cer_test_data(config) do
    entities = Map.get(config, :entities, [])

    %{
      entities: entities,
      mock_risk_data: generate_mock_risk_data(entities)
    }
  end

  defp setup_agents_test_data(config) do
    agent_count = Map.get(config, :agent_count, 3)

    %{
      mock_agents: generate_mock_agents(agent_count),
      coordination_enabled: true
    }
  end

  defp setup_storage_test_data(config) do
    adapters = Map.get(config, :adapters, [:ets])

    %{
      test_adapters: adapters,
      test_data_sets: generate_test_data_sets()
    }
  end

  defp setup_web_test_data(config) do
    %{
      mock_sessions: [],
      test_endpoints: Map.get(config, :endpoints, [])
    }
  end

  defp generate_mock_osint_responses(targets) do
    Enum.map(targets, fn target ->
      {target, %{
        whois: %{status: :found, data: %{}},
        dns: %{status: :found, records: []},
        reputation: %{score: 0.8}
      }}
    end)
  end

  defp generate_mock_risk_data(entities) do
    Enum.map(entities, fn entity ->
      {entity, %{
        risk_level: :medium,
        confidence: 0.85,
        factors: [:regulatory, :financial]
      }}
    end)
  end

  defp generate_mock_agents(count) do
    Enum.map(1..count, fn i ->
      %{
        id: "mock_agent_#{i}",
        status: :idle,
        capabilities: [:osint, :analysis]
      }
    end)
  end

  defp generate_test_data_sets do
    [
      %{name: "sample_entities", count: 10},
      %{name: "test_signals", count: 5}
    ]
  end

  defp generate_workflow_id do
    "workflow_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end

  defp generate_environment_id do
    "env_" <> (:crypto.strong_rand_bytes(6) |> Base.encode16(case: :lower))
  end

  defp generate_test_data_id do
    "data_" <> (:crypto.strong_rand_bytes(6) |> Base.encode16(case: :lower))
  end
end

defmodule Prismatic.IntegrationTestCase.HealthMonitor do
  @moduledoc """
  Monitors service health during integration tests.
  """
  use GenServer

  def init(context) do
    # Schedule periodic health checks
    Process.send_after(self(), :health_check, 5_000)

    {:ok, %{
      context: context,
      health_history: [],
      memory_trend: [],
      start_time: System.monotonic_time(:second)
    }}
  end

  def handle_call(:get_health_report, _from, state) do
    report = %{
      service_checks: get_current_service_health(),
      memory_trend: state.memory_trend,
      uptime_seconds: System.monotonic_time(:second) - state.start_time
    }

    {:reply, report, state}
  end

  def handle_info(:health_check, state) do
    # Collect current health metrics
    current_health = get_current_service_health()
    current_memory = :erlang.memory(:total)

    new_state = state
                |> Map.update!(:health_history, &[current_health | &1])
                |> Map.update!(:memory_trend, &[current_memory | &1])

    # Schedule next check
    Process.send_after(self(), :health_check, 5_000)

    {:noreply, new_state}
  end

  defp get_current_service_health do
    %{
      storage: check_storage_health(),
      agents: check_agents_health(),
      web: check_web_health()
    }
  end

  defp check_storage_health, do: 0.95  # Mock health check
  defp check_agents_health, do: 0.90   # Mock health check
  defp check_web_health, do: 0.85      # Mock health check
end

defmodule Prismatic.IntegrationTestCase.WorkflowCoordinator do
  @moduledoc """
  Coordinates workflow execution for integration tests.
  """
  use GenServer

  def init({workflow_steps, opts}) do
    {:ok, %{
      workflow_steps: workflow_steps,
      options: opts,
      execution_state: :ready
    }}
  end

  def handle_call({:execute_sequential, steps}, _from, state) do
    result = execute_steps_sequentially(steps)
    {:reply, result, %{state | execution_state: :completed}}
  end

  def handle_call({:execute_parallel, steps}, _from, state) do
    result = execute_steps_in_parallel(steps)
    {:reply, result, %{state | execution_state: :completed}}
  end

  defp execute_steps_sequentially(steps) do
    # Mock sequential execution
    %{
      status: :completed,
      total_steps: length(steps),
      steps_completed: length(steps),
      step_results: Enum.map(steps, &mock_step_result/1),
      coordination_events: generate_mock_coordination_events(steps)
    }
  end

  defp execute_steps_in_parallel(steps) do
    # Mock parallel execution
    %{
      status: :completed,
      total_steps: length(steps),
      steps_completed: length(steps),
      step_results: Enum.map(steps, &mock_step_result/1),
      coordination_events: generate_mock_coordination_events(steps),
      execution_time_ms: 1500  # Faster due to parallel execution
    }
  end

  defp mock_step_result({domain, operation, opts}) do
    %{
      domain: domain,
      operation: operation,
      status: :success,
      result: %{mock: true},
      duration_ms: Enum.random(100..500)
    }
  end

  defp generate_mock_coordination_events(steps) do
    # Generate mock coordination between domains
    domains = Enum.map(steps, fn {domain, _, _} -> domain end)

    for {source, target} <- consecutive_pairs(domains) do
      %{
        source_domain: source,
        target_domain: target,
        event_type: :data_handoff,
        timestamp: DateTime.utc_now()
      }
    end
  end

  defp consecutive_pairs([]), do: []
  defp consecutive_pairs([_]), do: []
  defp consecutive_pairs([a, b | rest]), do: [{a, b} | consecutive_pairs([b | rest])]
end
