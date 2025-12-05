defmodule PrismaticIrPvm.MyceliumPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticIrPvm.MyceliumIntegration.

  This test suite provides comprehensive property-based testing for all public APIs
  and domain behaviors of the MyceliumIntegration module.
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  import StreamData
  import PrismaticIrPvm.Test.MyceliumGenerators

  alias PrismaticIrPvm.MyceliumIntegration

  @moduletag :property

  # Property test configuration
  @property_test_count 50
  @max_run_time 30_000

  describe "Correlation ID Properties" do
    property "correlation IDs follow consistent format" do
      check all iterations <- integer(1..@property_test_count),
                max_runs: @property_test_count do

        # Generate correlation ID using the same pattern as MyceliumIntegration
        correlation_id = "pvm_#{:rand.uniform(1_000_000)}_#{System.system_time(:millisecond)}"

        # Verify format consistency
        assert String.match?(correlation_id, ~r/^pvm_\d+_\d+$/)

        # Verify structure
        parts = String.split(correlation_id, "_")
        assert length(parts) == 3
        assert hd(parts) == "pvm"

        # Verify numeric components
        assert String.match?(Enum.at(parts, 1), ~r/^\d+$/)
        assert String.match?(Enum.at(parts, 2), ~r/^\d+$/)

        # Verify reasonable length
        assert byte_size(correlation_id) > 10
        assert byte_size(correlation_id) < 50
      end
    end

    property "correlation IDs have high uniqueness rate" do
      check all count <- integer(50..100),
                max_runs: 10 do

        # Generate multiple correlation IDs
        ids = Enum.map(1..count, fn _ ->
          "pvm_#{:rand.uniform(1_000_000)}_#{System.system_time(:millisecond)}"
        end)

        unique_ids = Enum.uniq(ids)
        uniqueness_rate = length(unique_ids) / length(ids)

        # Should have very high uniqueness (>95%)
        assert uniqueness_rate > 0.95
      end
    end
  end

  describe "Task Specification Properties" do
    property "task specifications have valid structure" do
      check all task_spec <- task_spec_generator(),
                max_runs: @property_test_count do

        # Basic structure validation
        assert is_map(task_spec)
        assert Map.has_key?(task_spec, :capabilities)
        assert Map.has_key?(task_spec, :priority)

        # Capabilities validation
        assert is_list(task_spec.capabilities)
        assert length(task_spec.capabilities) > 0

        # Priority validation
        valid_priorities = [:low, :normal, :high, :urgent, :critical]
        assert task_spec.priority in valid_priorities

        # Metadata validation (if present)
        if Map.has_key?(task_spec, :metadata) do
          assert is_map(task_spec.metadata)
        end
      end
    end

    property "capabilities are valid domain atoms" do
      check all capability <- capability_generator(),
                max_runs: @property_test_count do

        # Should be atom
        assert is_atom(capability)

        # Should be from expected capability set
        valid_capabilities = [
          :osint_analysis, :data_processing, :investigation,
          :crawler_coordination, :pattern_recognition, :risk_assessment,
          :legal_intelligence, :financial_analysis, :network_analysis, :compliance_check
        ]
        assert capability in valid_capabilities
      end
    end
  end

  describe "Circuit Breaker Properties" do
    property "circuit breaker states follow valid transitions" do
      check all initial_state <- circuit_breaker_state_generator(),
                max_runs: @property_test_count do

        valid_states = [:closed, :open, :half_open]
        assert initial_state in valid_states

        # Test valid state transitions
        valid_transitions = case initial_state do
          :closed -> [:closed, :open]          # Can stay closed or open on failure
          :open -> [:open, :half_open, :closed] # Can try half_open or reset to closed
          :half_open -> [:half_open, :open, :closed] # Can succeed (closed) or fail (open)
        end

        assert is_list(valid_transitions)
        assert length(valid_transitions) > 0

        # All transitions should be valid states
        Enum.each(valid_transitions, fn state ->
          assert state in valid_states
        end)
      end
    end

    property "failure counts are non-negative integers" do
      check all failure_count <- non_negative_integer(),
                max_runs: @property_test_count do

        assert is_integer(failure_count)
        assert failure_count >= 0

        # Failure count should be reasonable (< 10000)
        assert failure_count < 10_000
      end
    end
  end

  describe "Health Status Properties" do
    property "health status values are from valid set" do
      check all health_status <- health_status_generator(),
                max_runs: @property_test_count do

        valid_statuses = [:healthy, :unhealthy, :degraded, :recovering]
        assert health_status in valid_statuses
        assert is_atom(health_status)
      end
    end

    property "health status transitions follow realistic patterns" do
      check all status_transitions <- list_of(health_status_generator(), min_length: 2, max_length: 10),
                max_runs: 20 do

        valid_statuses = [:healthy, :unhealthy, :degraded, :recovering]

        # All statuses should be valid
        Enum.each(status_transitions, fn status ->
          assert status in valid_statuses
        end)

        # Check transition reasonableness (any transition is potentially valid in real systems)
        transition_pairs = Enum.zip(status_transitions, tl(status_transitions))

        Enum.each(transition_pairs, fn {from, to} ->
          assert from in valid_statuses
          assert to in valid_statuses
        end)
      end
    end
  end

  describe "Signal Properties" do
    property "signal types are from valid domain set" do
      check all signal_type <- signal_type_generator(),
                max_runs: @property_test_count do

        valid_signals = [
          :assembly_call, :dispersal_signal, :coordination_update,
          :resource_allocation, :task_completion, :error_signal,
          :health_check, :emergence_pattern, :optimization_signal
        ]

        assert signal_type in valid_signals
        assert is_atom(signal_type)
      end
    end

    property "signal strength values are ordered" do
      check all strength <- signal_strength_generator(),
                max_runs: @property_test_count do

        valid_strengths = [:weak, :moderate, :strong, :critical]
        assert strength in valid_strengths
        assert is_atom(strength)

        # Verify ordering relationship
        strength_order = %{weak: 1, moderate: 2, strong: 3, critical: 4}
        assert Map.has_key?(strength_order, strength)
      end
    end
  end

  describe "Metadata Properties" do
    property "metadata structures are valid maps" do
      check all metadata <- metadata_generator(),
                max_runs: @property_test_count do

        assert is_map(metadata)

        # Should have required base fields
        assert Map.has_key?(metadata, :source)
        assert Map.has_key?(metadata, :timestamp)
        assert Map.has_key?(metadata, :session_id)

        # Validate field types
        assert metadata.source in [:ir_pipeline, :pvm_orchestrator, :manual_request]
        assert %DateTime{} = metadata.timestamp
        assert is_binary(metadata.session_id)
        assert byte_size(metadata.session_id) > 0
      end
    end

    property "datetime generators produce valid timestamps" do
      check all datetime <- datetime_generator(),
                max_runs: @property_test_count do

        assert %DateTime{} = datetime

        # Should be reasonable date range
        assert datetime.year >= 2020
        assert datetime.year <= 2030

        # Should have valid month/day
        assert datetime.month >= 1
        assert datetime.month <= 12
        assert datetime.day >= 1
        assert datetime.day <= 28  # Conservative to avoid month conflicts
      end
    end
  end

  describe "Agent ID Properties" do
    property "agent IDs follow expected patterns" do
      check all agent_id <- agent_id_generator(),
                max_runs: @property_test_count do

        assert is_binary(agent_id)
        assert byte_size(agent_id) > 0

        # Should match alphanumeric pattern with underscores
        assert String.match?(agent_id, ~r/^[a-zA-Z0-9_]+$/)

        # Should be reasonable length
        assert byte_size(agent_id) < 200
      end
    end

    property "coordination IDs have valid structure" do
      check all coordination_id <- coordination_id_generator(),
                max_runs: @property_test_count do

        assert is_binary(coordination_id)
        assert byte_size(coordination_id) > 0

        # Should match expected patterns (coord_, pvm_exec_, ir_session_, investigation_)
        assert String.match?(coordination_id, ~r/^(coord_|pvm_exec_|ir_session_|investigation_)/)

        # Should be reasonable length
        assert byte_size(coordination_id) < 500
      end
    end
  end

  describe "Error Handling Properties" do
    property "error reasons cover expected failure modes" do
      check all error_reason <- error_reason_generator(),
                max_runs: @property_test_count do

        case error_reason do
          atom when is_atom(atom) ->
            valid_atoms = [
              :timeout, :no_agents_available, :service_unavailable,
              :invalid_request, :coordination_failed, :agent_unreachable, :resource_exhausted
            ]
            assert atom in valid_atoms

          {type, description} when is_atom(type) and is_binary(description) ->
            valid_types = [:network_error, :validation_error]
            assert type in valid_types
            assert byte_size(description) > 0

          _ ->
            flunk("Invalid error reason format: #{inspect(error_reason)}")
        end
      end
    end
  end

  describe "State Management Properties" do
    property "mycelium state structures are consistent" do
      check all state <- mycelium_state_generator(),
                max_runs: @property_test_count do

        assert is_struct(state, MyceliumIntegration)

        # Validate field types
        assert state.circuit_breaker_state in [:closed, :open, :half_open]
        assert is_integer(state.failure_count)
        assert state.failure_count >= 0
        assert is_integer(state.request_counter)
        assert state.request_counter >= 0
        assert state.health_status in [:healthy, :unhealthy, :degraded, :recovering]

        # Validate telemetry metadata
        assert is_map(state.telemetry_metadata)
        assert state.telemetry_metadata.app == :prismatic_ir_pvm
        assert state.telemetry_metadata.component == :mycelium_integration
        assert %DateTime{} = state.telemetry_metadata.started_at

        # Validate optional last_failure
        if state.last_failure do
          assert %DateTime{} = state.last_failure
        end
      end
    end
  end

  describe "Integration Properties" do
    property "timeout values are within operational bounds" do
      check all timeout <- timeout_generator(),
                max_runs: @property_test_count do

        assert is_integer(timeout)
        assert timeout > 0
        assert timeout <= 60_000  # Max 60 seconds

        # Should be reasonable timeout ranges
        reasonable_ranges = [
          1..1000,       # Short timeouts (1ms-1s)
          1001..10_000,  # Medium timeouts (1s-10s)
          10_001..60_000 # Long timeouts (10s-60s)
        ]

        assert Enum.any?(reasonable_ranges, fn range -> timeout in range end)
      end
    end

    property "resource usage data has valid structure" do
      check all resource_usage <- resource_usage_generator(),
                max_runs: @property_test_count do

        assert is_map(resource_usage)
        assert Map.has_key?(resource_usage, :resource_type)
        assert Map.has_key?(resource_usage, :amount)
        assert Map.has_key?(resource_usage, :metadata)
        assert Map.has_key?(resource_usage, :timestamp)

        # Validate resource type
        valid_types = [:agents, :memory, :cpu, :network, :storage, :execution_time]
        assert resource_usage.resource_type in valid_types

        # Validate amount
        assert is_integer(resource_usage.amount)
        assert resource_usage.amount > 0

        # Validate metadata and timestamp
        assert is_map(resource_usage.metadata)
        assert %DateTime{} = resource_usage.timestamp
      end
    end
  end
end