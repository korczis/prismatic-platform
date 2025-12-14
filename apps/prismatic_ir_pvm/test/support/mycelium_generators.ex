defmodule PrismaticIrPvm.Test.MyceliumGenerators do
  @moduledoc """
  Property-based testing generators for Mycelium Integration domain objects.

  Provides comprehensive data generators for all Mycelium entities to enable
  property-based testing with realistic, edge-case, and boundary condition data.
  """

  use ExUnitProperties
  import StreamData

  alias PrismaticIrPvm.MyceliumIntegration

  ## Task Spec Generators

  @doc """
  Generates valid task specifications for agent allocation requests.
  """
  def task_spec_generator do
    gen all capabilities <- list_of(capability_generator(), min_length: 1, max_length: 10),
            priority <- priority_generator(),
            preferred_agents <- list_of(agent_id_generator(), max_length: 5),
            exclude_agents <- list_of(agent_id_generator(), max_length: 5),
            metadata <- optional_metadata_generator() do
      %{
        capabilities: capabilities,
        priority: priority,
        preferred_agents: preferred_agents,
        exclude_agents: exclude_agents,
        metadata: metadata
      }
    end
  end

  @doc """
  Generates realistic capability atoms for agents.
  """
  def capability_generator do
    one_of([
      constant(:osint_analysis),
      constant(:data_processing),
      constant(:investigation),
      constant(:crawler_coordination),
      constant(:pattern_recognition),
      constant(:risk_assessment),
      constant(:legal_intelligence),
      constant(:financial_analysis),
      constant(:network_analysis),
      constant(:compliance_check)
    ])
  end

  @doc """
  Generates priority levels for task execution.
  """
  def priority_generator do
    one_of([
      constant(:low),
      constant(:normal),
      constant(:high),
      constant(:urgent),
      constant(:critical)
    ])
  end

  ## Coordination and Agent ID Generators

  @doc """
  Generates coordination IDs with realistic patterns.
  """
  def coordination_id_generator do
    one_of([
      # Standard UUID-like format
      bind(string(:alphanumeric, min_length: 32, max_length: 32), fn uuid ->
        constant("coord_#{uuid}")
      end),
      # PVM execution format
      bind(positive_integer(), fn exec_id ->
        constant("pvm_exec_#{exec_id}")
      end),
      # IR pipeline format
      bind(string(:alphanumeric, min_length: 8, max_length: 16), fn session ->
        constant("ir_session_#{session}")
      end),
      # Investigation format
      bind(positive_integer(), fn inv_id ->
        constant("investigation_#{inv_id}")
      end)
    ])
  end

  @doc """
  Generates agent IDs with various realistic formats.
  """
  def agent_id_generator do
    one_of([
      # UUID format agents
      bind(string(:alphanumeric, min_length: 16, max_length: 36), fn id ->
        constant("agent_#{id}")
      end),
      # Specialized agent formats
      bind(capability_generator(), fn capability ->
        bind(positive_integer(), fn num ->
          constant("#{capability}_agent_#{num}")
        end)
      end),
      # Fallback stub agents (for testing)
      bind(string(:alphanumeric, min_length: 8, max_length: 12), fn id ->
        constant("stub_agent_#{id}")
      end)
    ])
  end

  ## Request and Response Generators

  @doc """
  Generates correlation IDs matching the pattern used by MyceliumIntegration.
  """
  def correlation_id_generator do
    gen all random_part <- positive_integer(),
            timestamp <- positive_integer() do
      "pvm_#{random_part}_#{timestamp}"
    end
  end

  @doc """
  Generates signal types for emission testing.
  """
  def signal_type_generator do
    one_of([
      constant(:assembly_call),
      constant(:dispersal_signal),
      constant(:coordination_update),
      constant(:resource_allocation),
      constant(:task_completion),
      constant(:error_signal),
      constant(:health_check),
      constant(:emergence_pattern),
      constant(:optimization_signal)
    ])
  end

  @doc """
  Generates signal strength levels.
  """
  def signal_strength_generator do
    one_of([
      constant(:weak),
      constant(:moderate),
      constant(:strong),
      constant(:critical)
    ])
  end

  ## Metadata and Usage Data Generators

  @doc """
  Generates optional metadata maps with realistic key-value pairs.
  """
  def optional_metadata_generator do
    one_of([
      constant(%{}),
      metadata_generator()
    ])
  end

  @doc """
  Generates metadata maps with common Mycelium metadata patterns.
  """
  def metadata_generator do
    gen all source <- one_of([constant(:ir_pipeline), constant(:pvm_orchestrator), constant(:manual_request)]),
            timestamp <- datetime_generator(),
            session_id <- string(:alphanumeric, min_length: 8, max_length: 16),
            additional_fields <- optional_additional_metadata() do
      base_metadata = %{
        source: source,
        timestamp: timestamp,
        session_id: session_id
      }
      Map.merge(base_metadata, additional_fields)
    end
  end

  defp optional_additional_metadata do
    one_of([
      constant(%{}),
      gen all execution_id <- string(:alphanumeric, min_length: 8, max_length: 16),
              user_id <- one_of([constant(nil), string(:alphanumeric, min_length: 4, max_length: 12)]),
              tags <- list_of(string(:alphanumeric, min_length: 3, max_length: 8), max_length: 5) do
        %{
          execution_id: execution_id,
          user_id: user_id,
          tags: tags
        }
        |> Enum.reject(fn {_k, v} -> is_nil(v) end)
        |> Enum.into(%{})
      end
    ])
  end

  @doc """
  Generates resource usage data for testing reporting functionality.
  """
  def resource_usage_generator do
    gen all resource_type <- resource_type_generator(),
            amount <- positive_integer(),
            metadata <- metadata_generator(),
            timestamp <- datetime_generator() do
      %{
        resource_type: resource_type,
        amount: amount,
        metadata: metadata,
        timestamp: timestamp
      }
    end
  end

  defp resource_type_generator do
    one_of([
      constant(:agents),
      constant(:memory),
      constant(:cpu),
      constant(:network),
      constant(:storage),
      constant(:execution_time)
    ])
  end

  ## Error and Edge Case Generators

  @doc """
  Generates various error conditions for testing failure scenarios.
  """
  def error_reason_generator do
    one_of([
      constant(:timeout),
      constant(:no_agents_available),
      constant(:service_unavailable),
      constant(:invalid_request),
      constant(:coordination_failed),
      constant(:agent_unreachable),
      constant(:resource_exhausted),
      {constant(:network_error), string(:alphanumeric, min_length: 5, max_length: 20)},
      {constant(:validation_error), string(:alphanumeric, min_length: 10, max_length: 50)}
    ])
  end

  @doc """
  Generates circuit breaker states for testing resilience.
  """
  def circuit_breaker_state_generator do
    one_of([
      constant(:closed),
      constant(:open),
      constant(:half_open)
    ])
  end

  @doc """
  Generates health status values.
  """
  def health_status_generator do
    one_of([
      constant(:healthy),
      constant(:unhealthy),
      constant(:degraded),
      constant(:recovering)
    ])
  end

  ## Utility Generators

  @doc """
  Generates DateTime instances with realistic ranges.
  """
  def datetime_generator do
    gen all year <- integer(2020..2030),
            month <- integer(1..12),
            day <- integer(1..28), # Conservative to avoid month/day conflicts
            hour <- integer(0..23),
            minute <- integer(0..59),
            second <- integer(0..59) do
      {:ok, datetime} = DateTime.new(Date.new!(year, month, day), Time.new!(hour, minute, second))
      datetime
    end
  end

  @doc """
  Generates timeout values in milliseconds.
  """
  def timeout_generator do
    one_of([
      integer(1..1000),      # Short timeouts
      integer(1001..10_000), # Medium timeouts
      integer(10_001..60_000) # Long timeouts
    ])
  end

  @doc """
  Generates MyceliumIntegration state for testing GenServer behavior.
  """
  def mycelium_state_generator do
    gen all circuit_breaker_state <- circuit_breaker_state_generator(),
            failure_count <- non_negative_integer(),
            last_failure <- one_of([constant(nil), datetime_generator()]),
            request_counter <- non_negative_integer(),
            health_status <- health_status_generator(),
            started_at <- datetime_generator() do
      %MyceliumIntegration{
        circuit_breaker_state: circuit_breaker_state,
        failure_count: failure_count,
        last_failure: last_failure,
        request_counter: request_counter,
        health_status: health_status,
        telemetry_metadata: %{
          app: :prismatic_ir_pvm,
          component: :mycelium_integration,
          started_at: started_at
        }
      }
    end
  end

  ## Edge Case and Boundary Generators

  @doc """
  Generates edge case task specs for boundary testing.
  """
  def edge_case_task_spec_generator do
    one_of([
      # Empty capabilities
      constant(%{capabilities: [], priority: :normal}),
      # Maximum capabilities
      bind(list_of(capability_generator(), length: 10), fn caps ->
        constant(%{capabilities: caps, priority: :critical})
      end),
      # Invalid priority (for negative testing)
      constant(%{capabilities: [:test], priority: :invalid_priority}),
      # Missing required fields
      constant(%{capabilities: [:test]}),
      # Nil values
      constant(%{capabilities: nil, priority: nil})
    ])
  end

  @doc """
  Generates large coordination IDs for stress testing.
  """
  def large_coordination_id_generator do
    bind(string(:alphanumeric, min_length: 1000, max_length: 10_000), fn long_id ->
      constant("large_coord_#{long_id}")
    end)
  end

  ## Helper Functions for Property Testing

  @doc """
  Checks if a given task spec is valid according to Mycelium requirements.
  """
  def valid_task_spec?(task_spec) do
    is_map(task_spec) and
      is_list(Map.get(task_spec, :capabilities)) and
      length(Map.get(task_spec, :capabilities, [])) > 0 and
      Map.get(task_spec, :priority) in [:low, :normal, :high, :urgent, :critical]
  end

  @doc """
  Checks if a coordination ID follows expected patterns.
  """
  def valid_coordination_id?(coordination_id) do
    is_binary(coordination_id) and
      byte_size(coordination_id) > 0 and
      String.match?(coordination_id, ~r/^[a-zA-Z0-9_]+$/)
  end

  @doc """
  Checks if an agent ID follows expected patterns.
  """
  def valid_agent_id?(agent_id) do
    is_binary(agent_id) and
      byte_size(agent_id) > 0 and
      String.match?(agent_id, ~r/^[a-zA-Z0-9_]+$/)
  end
end
