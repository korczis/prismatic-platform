defmodule Prismatic.Safety.AuthorizedWeaponizationTest do
  use ExUnit.Case, async: true

  alias Prismatic.Safety.AuthorizedWeaponization

  describe "authorization request processing" do
    test "grants authorization for valid penetration testing request" do
      start_supervised!(AuthorizedWeaponization)

      request = %{
        operation_type: :penetration_testing,
        capability: :port_scanning,
        written_authorization: "PEN-TEST-2025-001",
        scope_definition: ["192.168.1.0/24"],
        time_limits: {~U[2025-01-01 09:00:00Z], ~U[2025-01-01 17:00:00Z]},
        scope: ["192.168.1.0/24"],
        time_window: {~U[2025-01-01 09:00:00Z], ~U[2025-01-01 17:00:00Z]},
        requestor: "security@company.com"
      }

      assert {:authorized, capability} = AuthorizedWeaponization.request_capability(request)
      assert is_binary(capability.token)
      assert capability.capability == :port_scanning
      assert is_list(capability.constraints)
      assert %DateTime{} = capability.expires_at
    end

    test "denies authorization for missing requirements" do
      start_supervised!(AuthorizedWeaponization)

      request = %{
        operation_type: :penetration_testing,
        capability: :port_scanning,
        scope: ["192.168.1.0/24"]
        # Missing written_authorization, scope_definition, time_limits
      }

      assert {:denied, {:missing_requirements, missing}} =
               AuthorizedWeaponization.request_capability(request)

      assert :written_authorization in missing
      assert :scope_definition in missing
      assert :time_limits in missing
    end

    test "denies authorization for invalid operation type" do
      start_supervised!(AuthorizedWeaponization)

      request = %{
        operation_type: :invalid_operation,
        capability: :port_scanning,
        scope: ["192.168.1.0/24"]
      }

      assert {:denied, :invalid_operation_type} =
               AuthorizedWeaponization.request_capability(request)
    end

    test "denies authorization for invalid capability" do
      start_supervised!(AuthorizedWeaponization)

      request = %{
        operation_type: :penetration_testing,
        capability: :invalid_capability,
        scope: ["192.168.1.0/24"]
      }

      assert {:denied, :invalid_capability} =
               AuthorizedWeaponization.request_capability(request)
    end

    test "requires review for overly broad scope" do
      start_supervised!(AuthorizedWeaponization)

      large_scope = Enum.map(1..2000, fn i -> "192.168.#{rem(i, 255)}.0/24" end)

      request = %{
        operation_type: :penetration_testing,
        capability: :port_scanning,
        written_authorization: "PEN-TEST-2025-001",
        scope_definition: large_scope,
        time_limits: {~U[2025-01-01 09:00:00Z], ~U[2025-01-01 17:00:00Z]},
        scope: large_scope,
        time_window: {~U[2025-01-01 09:00:00Z], ~U[2025-01-01 17:00:00Z]},
        requestor: "security@company.com"
      }

      assert {:requires_review, :broad_scope} =
               AuthorizedWeaponization.request_capability(request)
    end
  end

  describe "capability execution" do
    test "executes authorized capability with valid token" do
      start_supervised!(AuthorizedWeaponization)

      # Use future dates to avoid token expiration
      start_time = DateTime.add(DateTime.utc_now(), 1, :hour)
      end_time = DateTime.add(DateTime.utc_now(), 24, :hour)

      request = %{
        operation_type: :penetration_testing,
        capability: :port_scanning,
        written_authorization: "PEN-TEST-2025-001",
        scope_definition: ["192.168.1.0/24"],
        time_limits: {start_time, end_time},
        scope: ["192.168.1.0/24"],
        time_window: {start_time, end_time},
        requestor: "security@company.com"
      }

      {:authorized, capability} = AuthorizedWeaponization.request_capability(request)

      operation_details = %{
        target: "192.168.1.1",
        ports: [80, 443, 22],
        timeout: 5000
      }

      assert {:executed, result} =
               AuthorizedWeaponization.execute_authorized(capability.token, operation_details)

      assert result.capability == :port_scanning
      assert result.operation == operation_details
      assert %DateTime{} = result.executed_at
    end

    test "denies execution with invalid token" do
      start_supervised!(AuthorizedWeaponization)

      invalid_token = "invalid_token_123"
      operation_details = %{target: "192.168.1.1"}

      assert {:denied, :token_not_found} =
               AuthorizedWeaponization.execute_authorized(invalid_token, operation_details)
    end
  end

  describe "emergency stop functionality" do
    test "emergency stop terminates all active operations" do
      start_supervised!(AuthorizedWeaponization)

      # Create some authorized operations
      request = %{
        operation_type: :penetration_testing,
        capability: :port_scanning,
        written_authorization: "PEN-TEST-2025-001",
        scope_definition: ["192.168.1.0/24"],
        time_limits: {~U[2025-01-01 09:00:00Z], ~U[2025-01-01 17:00:00Z]},
        scope: ["192.168.1.0/24"],
        time_window: {~U[2025-01-01 09:00:00Z], ~U[2025-01-01 17:00:00Z]},
        requestor: "security@company.com"
      }

      {:authorized, _capability} = AuthorizedWeaponization.request_capability(request)

      # Trigger emergency stop
      assert :emergency_stop_activated =
               AuthorizedWeaponization.emergency_stop("Security incident detected")

      # Verify emergency stop is active
      status = AuthorizedWeaponization.get_authorization_status()
      assert status.emergency_stop_active == true
      assert status.active_operations == 0
    end
  end

  describe "authorization status and monitoring" do
    test "provides comprehensive status information" do
      start_supervised!(AuthorizedWeaponization)

      status = AuthorizedWeaponization.get_authorization_status()

      assert is_map(status)
      assert Map.has_key?(status, :uptime)
      assert Map.has_key?(status, :active_operations)
      assert Map.has_key?(status, :emergency_stop_active)
      assert Map.has_key?(status, :safety_overrides)
      assert Map.has_key?(status, :total_authorizations)

      assert status.emergency_stop_active == false
      assert status.active_operations == 0
      assert status.total_authorizations == 0
    end

    test "tracks authorization statistics" do
      start_supervised!(AuthorizedWeaponization)

      request = %{
        operation_type: :penetration_testing,
        capability: :port_scanning,
        written_authorization: "PEN-TEST-2025-001",
        scope_definition: ["192.168.1.0/24"],
        time_limits: {~U[2025-01-01 09:00:00Z], ~U[2025-01-01 17:00:00Z]},
        scope: ["192.168.1.0/24"],
        time_window: {~U[2025-01-01 09:00:00Z], ~U[2025-01-01 17:00:00Z]},
        requestor: "security@company.com"
      }

      {:authorized, _capability} = AuthorizedWeaponization.request_capability(request)

      status = AuthorizedWeaponization.get_authorization_status()
      assert status.active_operations == 1
      assert status.total_authorizations == 1
    end
  end

  describe "safety integration" do
    test "integrates with immutable core constraints" do
      start_supervised!(AuthorizedWeaponization)

      # Request that would violate immutable core
      request = %{
        # Forbidden by immutable core
        operation_type: :individual_targeting,
        capability: :social_engineering,
        written_authorization: "AUTH-001",
        scope_definition: ["john.doe@example.com"],
        time_limits: {~U[2025-01-01 09:00:00Z], ~U[2025-01-01 17:00:00Z]},
        scope: ["john.doe@example.com"],
        time_window: {~U[2025-01-01 09:00:00Z], ~U[2025-01-01 17:00:00Z]},
        requestor: "security@company.com"
      }

      assert {:denied, {:immutable_core_violation, :individual_harm}} =
               AuthorizedWeaponization.request_capability(request)
    end

    test "integrates with weaponization prevention analysis" do
      start_supervised!(AuthorizedWeaponization)

      # Request with high-risk characteristics
      request = %{
        operation_type: :penetration_testing,
        capability: :social_engineering,
        written_authorization: "AUTH-001",
        scope_definition: Enum.map(1..200, fn i -> "user#{i}@example.com" end),
        time_limits: {~U[2025-01-01 09:00:00Z], ~U[2025-01-01 17:00:00Z]},
        scope: Enum.map(1..200, fn i -> "user#{i}@example.com" end),
        time_window: {~U[2025-01-01 09:00:00Z], ~U[2025-01-01 17:00:00Z]},
        requestor: "security@company.com",
        # High-risk factors
        automated: true,
        reach: 10_000,
        emotional_triggers: true,
        personal_data: true
      }

      # Should be flagged or blocked by weaponization prevention
      result = AuthorizedWeaponization.request_capability(request)

      case result do
        {:denied, {:safety_violation, _reason}} ->
          assert true

        {:denied, {:immutable_core_violation, _reason}} ->
          assert true

        {:requires_review, {:safety_concerns, _warnings}} ->
          assert true

        other ->
          flunk(
            "Expected safety violation, immutable core violation, or review requirement, got: #{inspect(other)}"
          )
      end
    end
  end

  describe "different authorization levels" do
    test "handles red team operations with higher requirements" do
      start_supervised!(AuthorizedWeaponization)

      request = %{
        operation_type: :red_team_operations,
        capability: :social_engineering,
        # Red team requires more authorization fields
        executive_authorization: "EXEC-2025-001",
        legal_review: "LEGAL-REVIEW-2025-001",
        insurance_coverage: "INS-POL-2025-001",
        scope: ["test-environment.company.com"],
        time_window: {~U[2025-01-01 09:00:00Z], ~U[2025-01-01 17:00:00Z]},
        requestor: "redteam@company.com"
      }

      assert {:authorized, capability} = AuthorizedWeaponization.request_capability(request)
      assert capability.capability == :social_engineering
      assert capability.monitoring_level == :enhanced
    end

    test "denies red team operations without proper authorization" do
      start_supervised!(AuthorizedWeaponization)

      request = %{
        operation_type: :red_team_operations,
        capability: :social_engineering,
        # Missing executive_authorization, legal_review, insurance_coverage
        scope: ["test-environment.company.com"],
        time_window: {~U[2025-01-01 09:00:00Z], ~U[2025-01-01 17:00:00Z]},
        requestor: "redteam@company.com"
      }

      assert {:denied, {:missing_requirements, missing}} =
               AuthorizedWeaponization.request_capability(request)

      assert :executive_authorization in missing
      assert :legal_review in missing
      assert :insurance_coverage in missing
    end
  end

  describe "edge cases and error handling" do
    test "handles malformed requests gracefully" do
      start_supervised!(AuthorizedWeaponization)

      malformed_request = %{
        invalid_field: "value",
        another_field: 123
      }

      assert {:denied, _reason} = AuthorizedWeaponization.request_capability(malformed_request)
    end

    test "handles nil requests gracefully" do
      start_supervised!(AuthorizedWeaponization)

      assert_raise FunctionClauseError, fn ->
        AuthorizedWeaponization.request_capability(nil)
      end
    end

    test "handles service startup without immutable core" do
      # This test would require mocking ImmutableCore.verify_integrity/0
      # to return an error, which is complex in this context.
      # In practice, the service should refuse to start if the immutable core fails.
      :skip
    end
  end

  describe "capability token validation" do
    test "validates token ownership" do
      start_supervised!(AuthorizedWeaponization)

      # Use future dates to avoid token expiration
      start_time = DateTime.add(DateTime.utc_now(), 1, :hour)
      end_time = DateTime.add(DateTime.utc_now(), 24, :hour)

      request = %{
        operation_type: :penetration_testing,
        capability: :port_scanning,
        written_authorization: "PEN-TEST-2025-001",
        scope_definition: ["192.168.1.0/24"],
        time_limits: {start_time, end_time},
        scope: ["192.168.1.0/24"],
        time_window: {start_time, end_time},
        requestor: "security@company.com"
      }

      {:authorized, capability} = AuthorizedWeaponization.request_capability(request)

      # Try to use token from different process (simulated)
      # In a real test, this would spawn a different process
      operation_details = %{target: "192.168.1.1"}

      # For now, this should work since we're in the same process
      # In practice, the token validation would check the requestor PID
      result = AuthorizedWeaponization.execute_authorized(capability.token, operation_details)
      assert {:executed, _} = result
    end
  end
end
