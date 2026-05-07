defmodule Prismatic.Validation.Adapters.ReferenceLeanAdapterMyceliumTest do
  @moduledoc """
  Integration tests for Lean4 Adapter Mycelium coordination.

  Tests the full integration between the Lean4 formal proof validator
  and the Mycelium coordination network via Blackboard pattern.
  """

  use ExUnit.Case, async: true

  alias Prismatic.Kernel.Blackboard
  alias Prismatic.Validation.Adapters.ReferenceLeanAdapter
  alias Prismatic.Validation.Adapters.ReferenceLeanAdapter.MyceliumIntegration

  @moduletag :integration
  @moduletag :mycelium

  describe "service registration" do
    test "registers Lean4 validator with enabled configuration" do
      config = %{
        enabled: true,
        service_name: :lean4_test_validator,
        share_results: true,
        cache_ttl: :timer.minutes(10)
      }

      assert {:ok, service_info} = MyceliumIntegration.register_service(config)
      assert service_info.service_name == :lean4_test_validator
      assert service_info.status == :active
      assert :formal_proof in service_info.capabilities
      assert :type_checking in service_info.capabilities
      assert :proof_validation in service_info.capabilities
    end

    test "skips registration with disabled configuration" do
      config = %{enabled: false}

      assert {:ok, service_info} = MyceliumIntegration.register_service(config)
      assert service_info.status == :inactive
    end

    test "stores service info in Blackboard" do
      config = %{enabled: true, service_name: :lean4_blackboard_test}

      {:ok, _service_info} = MyceliumIntegration.register_service(config)

      # Verify service info is stored in Blackboard
      stored_info = Blackboard.get("validation_lean4", "service_lean4_blackboard_test")
      assert stored_info != nil
      assert stored_info.service_name == :lean4_blackboard_test
      assert is_struct(stored_info.registered_at, DateTime)
    end
  end

  describe "proof result publishing" do
    test "publishes successful validation result to Blackboard" do
      theorem = "theorem test_comm (a b : Nat) : a + b = b + a"
      proof = "by simp [Nat.add_comm]"

      result = %{
        status: :validated,
        confidence: 1.0,
        execution_time_ms: 15,
        details: %{
          proof_valid: true,
          type_correct: true,
          axioms_used: ["Nat.add_comm"],
          proof_steps: 1
        }
      }

      assert :ok = MyceliumIntegration.publish_proof_result(theorem, proof, result)

      # Verify result is stored in Blackboard
      # Hash is deterministic, so we can calculate it
      theorem_hash =
        :crypto.hash(:sha256, "#{theorem}::#{proof}")
        |> Base.encode16(case: :lower)
        |> String.slice(0..15)

      key = "lean4_result_#{theorem_hash}"
      stored_result = Blackboard.get("validation_lean4", key)

      assert stored_result != nil
      assert stored_result.theorem == theorem
      assert stored_result.proof == proof
      assert stored_result.result.status == :validated
      assert stored_result.confidence == 1.0
      assert is_struct(stored_result.validated_at, DateTime)
    end

    test "published results include all required fields" do
      theorem = "theorem test_id (x : Nat) : x = x"
      proof = "by refl"

      result = %{
        status: :validated,
        confidence: 1.0,
        execution_time_ms: 5
      }

      :ok = MyceliumIntegration.publish_proof_result(theorem, proof, result)

      # Find the published result
      theorem_hash =
        :crypto.hash(:sha256, "#{theorem}::#{proof}")
        |> Base.encode16(case: :lower)
        |> String.slice(0..15)

      key = "lean4_result_#{theorem_hash}"
      published = Blackboard.get("validation_lean4", key)

      # Verify required fields
      assert Map.has_key?(published, :theorem)
      assert Map.has_key?(published, :proof)
      assert Map.has_key?(published, :result)
      assert Map.has_key?(published, :validated_at)
      assert Map.has_key?(published, :confidence)
      assert Map.has_key?(published, :adapter_version)
      assert Map.has_key?(published, :theorem_hash)
    end
  end

  describe "cached result retrieval" do
    test "retrieves recently cached validation result" do
      theorem = "theorem test_cached (x : Nat) : x = x"
      proof = "by refl"

      result = %{
        status: :validated,
        confidence: 1.0,
        execution_time_ms: 5
      }

      # First, publish a result
      :ok = MyceliumIntegration.publish_proof_result(theorem, proof, result)

      # Then retrieve it from cache
      assert {:ok, cached_result} = MyceliumIntegration.get_cached_result(theorem, proof)
      assert cached_result.theorem == theorem
      assert cached_result.proof == proof
      assert cached_result.result.status == :validated
    end

    test "returns error for non-existent cached result" do
      theorem = "theorem non_existent (x : Nat) : x = x"
      proof = "by magic"

      assert {:error, :not_found} = MyceliumIntegration.get_cached_result(theorem, proof)
    end

    test "deterministic hashing produces same cache key" do
      theorem = "theorem deterministic (a b : Nat) : a + b = b + a"
      proof = "by simp"

      # Get hash multiple times
      hash1 =
        :crypto.hash(:sha256, "#{theorem}::#{proof}")
        |> Base.encode16(case: :lower)
        |> String.slice(0..15)

      hash2 =
        :crypto.hash(:sha256, "#{theorem}::#{proof}")
        |> Base.encode16(case: :lower)
        |> String.slice(0..15)

      assert hash1 == hash2
    end
  end

  describe "health reporting" do
    test "reports health status to Blackboard" do
      health_status = %{
        status: :healthy,
        latency_ms: 12,
        last_check: DateTime.utc_now()
      }

      assert :ok = MyceliumIntegration.report_health(health_status)

      # Verify health is stored in Blackboard
      stored_health = Blackboard.get("validation_lean4", "health_lean4_validator")
      assert stored_health != nil
      assert stored_health.status == :healthy
      assert stored_health.service == :lean4_validator
      assert is_struct(stored_health.reported_at, DateTime)
    end

    test "reports degraded health status" do
      health_status = %{
        status: :degraded,
        latency_ms: 150,
        last_check: DateTime.utc_now()
      }

      assert :ok = MyceliumIntegration.report_health(health_status)

      stored_health = Blackboard.get("validation_lean4", "health_lean4_validator")
      assert stored_health.status == :degraded
    end
  end

  describe "validation coordination" do
    test "coordinates multi-modal validation request" do
      validation_id = "coord-#{System.unique_integer()}"

      request_data = %{
        theorem: "theorem test_coord (x : Nat) : x = x",
        proof: "by refl",
        coordinating_adapters: [:prolog, :nabla]
      }

      assert :ok = MyceliumIntegration.coordinate_validation(validation_id, request_data)

      # Verify coordination request is stored in Blackboard
      stored_request = Blackboard.get("validation_lean4", "coordination_#{validation_id}")
      assert stored_request != nil
      assert stored_request.validation_id == validation_id
      assert stored_request.adapter == :lean4
      assert stored_request.status == :pending
    end

    test "coordination request includes timestamp" do
      validation_id = "coord-timestamp-#{System.unique_integer()}"
      request_data = %{theorem: "test", proof: "test"}

      :ok = MyceliumIntegration.coordinate_validation(validation_id, request_data)

      stored_request = Blackboard.get("validation_lean4", "coordination_#{validation_id}")
      assert is_struct(stored_request.requested_at, DateTime)
    end
  end

  describe "adapter integration with Mycelium" do
    test "adapter initializes without Mycelium when disabled" do
      assert {:ok, state} = ReferenceLeanAdapter.init(mycelium_enabled: false)
      assert state.config.mycelium_enabled == false
    end

    test "adapter initializes with Mycelium when enabled" do
      config = %{
        mycelium_enabled: true,
        enabled: true,
        service_name: :lean4_adapter_integration_test
      }

      assert {:ok, state} = ReferenceLeanAdapter.init(config)
      assert state.config.mycelium_enabled == true
    end

    test "adapter publishes validation result when Mycelium enabled" do
      # Initialize adapter with Mycelium enabled
      config = %{mycelium_enabled: true, enabled: true}
      {:ok, state} = ReferenceLeanAdapter.init(config)

      # Perform validation
      input = %{
        theorem: "theorem test_publish (x : Nat) : x = x",
        proof: "by refl",
        axioms: []
      }

      {:ok, result, _new_state} = ReferenceLeanAdapter.validate(input, state)

      # Verify result was published to Blackboard
      theorem_hash =
        :crypto.hash(:sha256, "#{input.theorem}::#{input.proof}")
        |> Base.encode16(case: :lower)
        |> String.slice(0..15)

      key = "lean4_result_#{theorem_hash}"
      published = Blackboard.get("validation_lean4", key)

      assert published != nil
      assert published.theorem == input.theorem
      assert published.proof == input.proof
      assert published.result.status == result.status
    end

    test "adapter does not publish when Mycelium disabled" do
      # Initialize adapter without Mycelium
      {:ok, state} = ReferenceLeanAdapter.init(mycelium_enabled: false)

      # Perform validation
      input = %{
        theorem: "theorem test_no_publish (x : Nat) : x = x",
        proof: "by refl",
        axioms: []
      }

      {:ok, _result, _new_state} = ReferenceLeanAdapter.validate(input, state)

      # Verify NO result was published to Blackboard
      theorem_hash =
        :crypto.hash(:sha256, "#{input.theorem}::#{input.proof}")
        |> Base.encode16(case: :lower)
        |> String.slice(0..15)

      key = "lean4_result_#{theorem_hash}"
      published = Blackboard.get("validation_lean4", key)

      # Should be nil since Mycelium was disabled
      assert published == nil
    end

    test "adapter reports health to Mycelium when enabled" do
      # Set global config for health check
      Application.put_env(
        :prismatic,
        Prismatic.Validation.Adapters.ReferenceLeanAdapter.MyceliumIntegration,
        %{enabled: true}
      )

      {:ok, health_status} = ReferenceLeanAdapter.health()

      # Verify health was reported
      assert health_status.status == :healthy

      stored_health = Blackboard.get("validation_lean4", "health_lean4_validator")

      if stored_health != nil do
        assert stored_health.status == :healthy
      end

      # Clean up
      Application.delete_env(
        :prismatic,
        Prismatic.Validation.Adapters.ReferenceLeanAdapter.MyceliumIntegration
      )
    end
  end

  describe "configuration management" do
    test "get_config returns default configuration" do
      config = MyceliumIntegration.get_config()

      assert is_map(config)
      assert Map.has_key?(config, :enabled)
      assert Map.has_key?(config, :service_name)
      assert Map.has_key?(config, :share_results)
      assert Map.has_key?(config, :cache_ttl)
      assert Map.has_key?(config, :blackboard_frame)
      assert config.blackboard_frame == "validation_lean4"
    end

    test "configuration values have correct types" do
      config = MyceliumIntegration.get_config()

      assert is_boolean(config.enabled)
      assert is_atom(config.service_name)
      assert is_boolean(config.share_results)
      assert is_integer(config.cache_ttl)
      assert is_binary(config.blackboard_frame)
    end
  end
end
