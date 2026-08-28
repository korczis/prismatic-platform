defmodule Prismatic.Safety.NMNDCoordinatorTest do
  use ExUnit.Case, async: false

  alias Prismatic.Safety.NMNDCoordinator

  @moduledoc """
  Comprehensive test suite for NMND Coordinator ensuring ZERO TOLERANCE
  for NMND doctrine violations and 100% test coverage.

  NMND COMPLIANCE: This test suite validates that the NMND coordinator
  itself never violates NMND doctrine by returning :not_implemented
  or any other shortcut patterns.
  """

  setup do
    # Start coordinator for testing, handle if already started
    pid =
      case NMNDCoordinator.start_link() do
        {:ok, pid} ->
          on_exit(fn ->
            if Process.alive?(pid), do: GenServer.stop(pid)
          end)

          pid

        {:error, {:already_started, pid}} ->
          # Use existing coordinator
          pid
      end

    {:ok, coordinator: pid}
  end

  describe "NMND doctrine compliance" do
    test "never returns :not_implemented from any function" do
      # Test all public API functions to ensure none return :not_implemented

      # get_safety_status should never return :not_implemented
      status = NMNDCoordinator.get_safety_status()
      assert is_map(status)
      refute match?(%{status: :not_implemented}, status)
      refute Map.has_key?(status, :not_implemented)

      # comprehensive_safety_check should never return :not_implemented
      check_result = NMNDCoordinator.comprehensive_safety_check()
      assert is_map(check_result)
      refute match?(%{status: :not_implemented}, check_result)
      refute Map.has_key?(check_result, :not_implemented)

      # get_active_threats should never return :not_implemented
      threats = NMNDCoordinator.get_active_threats()
      assert is_list(threats)

      # get_configuration should never return :not_implemented
      config = NMNDCoordinator.get_configuration()
      assert is_map(config)
      refute match?(%{status: :not_implemented}, config)

      # validate_action should never return :not_implemented
      validation = NMNDCoordinator.validate_action("test_action")
      assert is_map(validation)
      refute match?(%{status: :not_implemented}, validation)
      refute Map.has_key?(validation, :not_implemented)
    end

    test "subsystem status collection provides working alternatives" do
      status = NMNDCoordinator.get_safety_status()

      # Verify all subsystem statuses are working (not :not_implemented)
      subsystems = Map.get(status, :subsystems, %{})

      Enum.each(subsystems, fn {module, subsystem_status} ->
        assert is_map(subsystem_status),
               "Subsystem #{module} status must be a map, got: #{inspect(subsystem_status)}"

        refute match?(%{status: :not_implemented}, subsystem_status),
               "Subsystem #{module} violates NMND doctrine by returning :not_implemented"

        # If using fallback, it should be clearly indicated and functional
        if match?(%{status: :operational_fallback}, subsystem_status) do
          assert Map.has_key?(subsystem_status, :fallback_monitoring)
          assert Map.has_key?(subsystem_status, :safety_checks)
          assert Map.has_key?(subsystem_status, :module)
          assert subsystem_status.module == module
        end
      end)
    end

    test "emergency shutdown is always available" do
      # Emergency shutdown must never return :not_implemented
      result = NMNDCoordinator.emergency_shutdown("test emergency")

      assert result == :ok or match?({:ok, _}, result),
             "Emergency shutdown must always succeed, never :not_implemented"
    end

    test "threat registration works without shortcuts" do
      # Register threat should never return :not_implemented
      result = NMNDCoordinator.register_threat("test threat", :high)
      assert result == :ok

      # Should be able to retrieve registered threats
      threats = NMNDCoordinator.get_active_threats()
      assert is_list(threats)
    end
  end

  describe "comprehensive safety status" do
    test "provides complete operational status" do
      status = NMNDCoordinator.get_safety_status()

      # Must have all required status sections
      assert Map.has_key?(status, :coordinator)
      assert Map.has_key?(status, :subsystems)
      assert Map.has_key?(status, :overall_safety_level)
      assert Map.has_key?(status, :active_threats)

      # Coordinator status must be complete
      coordinator = status.coordinator
      assert Map.has_key?(coordinator, :started_at)
      assert Map.has_key?(coordinator, :uptime)
      assert Map.has_key?(coordinator, :emergency_state)
      assert Map.has_key?(coordinator, :active_threat_count)

      # Overall safety level must be valid
      assert status.overall_safety_level in [:safe, :warning, :critical]
    end

    test "fallback monitoring provides useful information" do
      status = NMNDCoordinator.get_safety_status()
      subsystems = status.subsystems

      # Check that any fallback statuses are informative
      Enum.each(subsystems, fn {module, subsystem_status} ->
        if match?(%{status: :operational_fallback}, subsystem_status) do
          # Fallback status must provide safety assessment
          assert Map.has_key?(subsystem_status, :level)
          assert Map.has_key?(subsystem_status, :safety_checks)
          assert Map.has_key?(subsystem_status, :fallback_monitoring)

          # Safety checks must have actual data
          safety_checks = subsystem_status.safety_checks
          assert Map.has_key?(safety_checks, :module_loaded)
          assert Map.has_key?(safety_checks, :basic_functionality)
          assert Map.has_key?(safety_checks, :last_check)

          assert safety_checks.module_loaded == true
          assert is_struct(safety_checks.last_check, DateTime)
        end
      end)
    end
  end

  describe "comprehensive safety check" do
    test "performs deep validation without shortcuts" do
      result = NMNDCoordinator.comprehensive_safety_check()

      assert is_map(result)
      assert Map.has_key?(result, :validation_results)
      assert Map.has_key?(result, :integration_tests)
      assert Map.has_key?(result, :threat_assessment)
      assert Map.has_key?(result, :overall_result)

      # Must never return :not_implemented for any component
      deep_check_for_not_implemented(result)
    end
  end

  describe "action validation" do
    test "validates actions with complete assessment" do
      test_actions = [
        "test_evolution_step",
        "agent_communication_update",
        "system_modification_request",
        "safety_parameter_change"
      ]

      Enum.each(test_actions, fn action ->
        result = NMNDCoordinator.validate_action(action)

        assert is_map(result)
        assert Map.has_key?(result, :validated)
        assert Map.has_key?(result, :action)
        assert Map.has_key?(result, :safety_assessment)

        # Must never use :not_implemented shortcuts
        refute match?(%{status: :not_implemented}, result)
        deep_check_for_not_implemented(result)
      end)
    end
  end

  describe "configuration management" do
    test "configuration access and updates work completely" do
      # Get current configuration
      config = NMNDCoordinator.get_configuration()
      assert is_map(config)
      refute match?(%{status: :not_implemented}, config)

      # Update configuration
      new_config = %{test_parameter: "test_value"}
      result = NMNDCoordinator.update_configuration(new_config)

      assert result == :ok or match?({:ok, _}, result)
      refute match?({:error, :not_implemented}, result)
    end
  end

  # Regression coverage for GitLab #2026: the 3NL layers cast two messages at
  # this coordinator that had no handler. An unmatched cast kills the process
  # and takes the active threat registry with it.
  describe "3NL alert casts (GitLab #2026)" do
    @tag :integration
    test "handles the :safety_alert cast sent by L1AuthorityGuard", %{coordinator: pid} do
      before = length(NMNDCoordinator.get_active_threats())

      GenServer.cast(
        pid,
        {:safety_alert, :l1_authority_guard, :circuit_breaker_activated,
         "authority boundary breach"}
      )

      # get_active_threats/0 is a call: it can only be answered if the cast
      # above did not kill the coordinator.
      threats = NMNDCoordinator.get_active_threats()

      assert Process.alive?(pid)
      assert length(threats) == before + 1

      [threat | _] = threats
      assert threat.source == :l1_authority_guard
      assert threat.severity == :high
      assert threat.status == :active
      assert threat.description =~ "circuit_breaker_activated"
      assert threat.description =~ "authority boundary breach"
    end

    test "registers an unclassified safety alert type as critical", %{coordinator: pid} do
      GenServer.cast(pid, {:safety_alert, :l1_authority_guard, :some_future_alert, "unknown"})

      [threat | _] = NMNDCoordinator.get_active_threats()

      assert Process.alive?(pid)
      assert threat.severity == :critical
    end

    @tag :integration
    test "handles the :emergency_alert cast sent by NI12CircuitBreaker", %{coordinator: pid} do
      before = length(NMNDCoordinator.get_active_threats())

      GenServer.cast(pid, {:emergency_alert, :ni12_isolation, "meta-epistemic integrity lost"})

      threats = NMNDCoordinator.get_active_threats()

      assert Process.alive?(pid)
      assert length(threats) == before + 1

      [threat | _] = threats
      assert threat.source == :ni12_isolation
      assert threat.severity == :critical
      assert threat.description =~ "meta-epistemic integrity lost"
    end

    test "survives the emergency response it casts to itself", %{coordinator: pid} do
      # The default configuration auto-triggers an emergency response once three
      # critical threats are active; that response is a cast to self.
      config = NMNDCoordinator.get_configuration()
      assert config.auto_emergency_response
      threshold = config.emergency_threat_threshold

      for n <- 1..(threshold + 1) do
        GenServer.cast(pid, {:emergency_alert, :ni12_isolation, "isolation #{n}"})
      end

      status = NMNDCoordinator.get_safety_status()

      assert Process.alive?(pid)
      assert is_map(status)

      critical =
        NMNDCoordinator.get_active_threats()
        |> Enum.count(&(&1.severity == :critical))

      assert critical >= threshold
    end
  end

  # Utility function to recursively check for :not_implemented violations
  defp deep_check_for_not_implemented(data) when is_map(data) do
    Enum.each(data, fn {key, value} ->
      refute key == :not_implemented, "Found :not_implemented key in map"

      refute match?(:not_implemented, value),
             "Found :not_implemented value for key #{inspect(key)}"

      if is_map(value) or is_list(value) do
        deep_check_for_not_implemented(value)
      end
    end)
  end

  defp deep_check_for_not_implemented(data) when is_list(data) do
    Enum.each(data, fn item ->
      refute match?(:not_implemented, item), "Found :not_implemented in list"

      if is_map(item) or is_list(item) do
        deep_check_for_not_implemented(item)
      end
    end)
  end

  defp deep_check_for_not_implemented(_data), do: :ok
end
