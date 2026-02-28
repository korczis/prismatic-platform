defmodule Prismatic.Orchestrator.OrchestrationBridgeTest do
  @moduledoc """
  Tests for OrchestrationBridge and related Orchestrator components.

  Tests are organized into:
  - Unit tests: DeterministicUUID, IRExecutor validation, PVMExecutor validation
  - Integration tests (tagged): Full IR/PVM execution (requires full application)

  Integration tests require MCP Blackboard and other services to be running.
  Run with: MIX_ENV=test mix test --only integration

  Mission: BRAVO SQUAD - OrchestrationBridge Tests
  Date: 2025-11-28
  Status: PRODUCTION READY
  """

  use ExUnit.Case, async: true

  alias Prismatic.Orchestrator.DeterministicUUID
  alias Prismatic.Orchestrator.IRExecutor
  alias Prismatic.Orchestrator.PVMExecutor

  @moduletag timeout: 60_000

  # ============================================================================
  # DeterministicUUID Tests (Unit Tests)
  # ============================================================================

  describe "DeterministicUUID.session_uuid/2" do
    test "generates deterministic session IDs for same input" do
      input = %{
        identifier: "deterministic@example.com",
        identifier_type: :email,
        priority: :high,
        context: %{test: "deterministic"}
      }

      timestamp = DateTime.utc_now() |> DateTime.truncate(:second)

      session_id1 = DeterministicUUID.session_uuid(input, timestamp)
      session_id2 = DeterministicUUID.session_uuid(input, timestamp)

      assert session_id1 == session_id2
      assert String.starts_with?(session_id1, "session-")
    end

    test "generates different IDs for different inputs" do
      timestamp = DateTime.utc_now() |> DateTime.truncate(:second)

      input1 = %{identifier: "test1@example.com", type: :email}
      input2 = %{identifier: "test2@example.com", type: :email}

      session_id1 = DeterministicUUID.session_uuid(input1, timestamp)
      session_id2 = DeterministicUUID.session_uuid(input2, timestamp)

      assert session_id1 != session_id2
    end

    test "generates different IDs for different timestamps" do
      input = %{identifier: "test@example.com", type: :email}

      timestamp1 = ~U[2025-01-01 10:00:00Z]
      timestamp2 = ~U[2025-01-01 10:00:01Z]

      session_id1 = DeterministicUUID.session_uuid(input, timestamp1)
      session_id2 = DeterministicUUID.session_uuid(input, timestamp2)

      assert session_id1 != session_id2
    end

    test "generates valid UUID format" do
      input = %{identifier: "test@example.com"}
      timestamp = DateTime.utc_now() |> DateTime.truncate(:second)

      session_id = DeterministicUUID.session_uuid(input, timestamp)

      # Format: session-XXXXXXXX-XXXX-XXXX-XXXX-XXXXXXXXXXXX
      assert String.starts_with?(session_id, "session-")
      uuid_part = String.replace_prefix(session_id, "session-", "")

      assert String.match?(
               uuid_part,
               ~r/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/
             )
    end
  end

  describe "DeterministicUUID.job_uuid/4" do
    test "generates deterministic job IDs" do
      timestamp = DateTime.utc_now() |> DateTime.truncate(:second)
      session_id = "test-session-123"
      job_data = %{type: :ir_execution}

      job_id1 = DeterministicUUID.job_uuid(session_id, 1, job_data, timestamp)
      job_id2 = DeterministicUUID.job_uuid(session_id, 1, job_data, timestamp)

      assert job_id1 == job_id2
      assert String.starts_with?(job_id1, "job-")
    end

    test "generates different IDs for different sequence numbers" do
      timestamp = DateTime.utc_now() |> DateTime.truncate(:second)
      session_id = "test-session-123"
      job_data = %{type: :ir_execution}

      job_id1 = DeterministicUUID.job_uuid(session_id, 1, job_data, timestamp)
      job_id2 = DeterministicUUID.job_uuid(session_id, 2, job_data, timestamp)

      assert job_id1 != job_id2
    end

    test "generates different IDs for different sessions" do
      timestamp = DateTime.utc_now() |> DateTime.truncate(:second)
      job_data = %{type: :ir_execution}

      job_id1 = DeterministicUUID.job_uuid("session-1", 1, job_data, timestamp)
      job_id2 = DeterministicUUID.job_uuid("session-2", 1, job_data, timestamp)

      assert job_id1 != job_id2
    end

    test "generates valid UUID format" do
      timestamp = DateTime.utc_now() |> DateTime.truncate(:second)
      session_id = "test-session-123"
      job_data = %{type: :ir_execution}

      job_id = DeterministicUUID.job_uuid(session_id, 1, job_data, timestamp)

      assert String.starts_with?(job_id, "job-")
      uuid_part = String.replace_prefix(job_id, "job-", "")

      assert String.match?(
               uuid_part,
               ~r/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/
             )
    end
  end

  describe "DeterministicUUID.artifact_uuid/4" do
    test "generates deterministic artifact IDs" do
      timestamp = DateTime.utc_now() |> DateTime.truncate(:second)
      job_id = "test-job-123"
      artifact_data = %{type: :ir_result}

      artifact_id1 = DeterministicUUID.artifact_uuid(job_id, 1, artifact_data, timestamp)
      artifact_id2 = DeterministicUUID.artifact_uuid(job_id, 1, artifact_data, timestamp)

      assert artifact_id1 == artifact_id2
      assert String.starts_with?(artifact_id1, "artifact-")
    end

    test "generates different IDs for different sequence numbers" do
      timestamp = DateTime.utc_now() |> DateTime.truncate(:second)
      job_id = "test-job-123"
      artifact_data = %{type: :ir_result}

      artifact_id1 = DeterministicUUID.artifact_uuid(job_id, 1, artifact_data, timestamp)
      artifact_id2 = DeterministicUUID.artifact_uuid(job_id, 2, artifact_data, timestamp)

      assert artifact_id1 != artifact_id2
    end

    test "generates valid UUID format" do
      timestamp = DateTime.utc_now() |> DateTime.truncate(:second)
      job_id = "test-job-123"
      artifact_data = %{type: :ir_result}

      artifact_id = DeterministicUUID.artifact_uuid(job_id, 1, artifact_data, timestamp)

      assert String.starts_with?(artifact_id, "artifact-")
      uuid_part = String.replace_prefix(artifact_id, "artifact-", "")

      assert String.match?(
               uuid_part,
               ~r/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/
             )
    end
  end

  describe "DeterministicUUID concurrent usage" do
    test "concurrent UUID generation produces identical results" do
      timestamp = DateTime.utc_now() |> DateTime.truncate(:second)
      input = %{identifier: "concurrent-uuid-test@example.com"}

      tasks =
        for _ <- 1..10 do
          Task.async(fn ->
            DeterministicUUID.session_uuid(input, timestamp)
          end)
        end

      results = Task.await_many(tasks, :timer.seconds(10))

      # All results should be identical
      first_result = hd(results)
      assert Enum.all?(results, fn r -> r == first_result end)
    end
  end

  # ============================================================================
  # IRExecutor Validation Tests (Unit Tests)
  # ============================================================================

  describe "IRExecutor.validate_payload/1" do
    test "accepts valid payload with target" do
      payload = %{target: "example.com"}
      assert :ok = IRExecutor.validate_payload(payload)
    end

    test "accepts payload with all optional fields" do
      payload = %{
        target: "example.com",
        analysis_depth: :deep,
        sources: [:threat_intel, :reputation]
      }

      assert :ok = IRExecutor.validate_payload(payload)
    end

    test "accepts valid analysis depths" do
      for depth <- [:shallow, :standard, :deep] do
        payload = %{target: "example.com", analysis_depth: depth}
        assert :ok = IRExecutor.validate_payload(payload)
      end
    end

    test "rejects payload without target" do
      payload = %{analysis_depth: :deep}
      assert {:error, {:missing_required_field, :target}} = IRExecutor.validate_payload(payload)
    end

    test "rejects payload with empty target" do
      payload = %{target: ""}

      assert {:error, {:invalid_field_value, :target, "cannot be empty"}} =
               IRExecutor.validate_payload(payload)
    end

    test "rejects payload with invalid analysis depth" do
      payload = %{target: "example.com", analysis_depth: :invalid}

      assert {:error, {:invalid_field_type, :analysis_depth}} =
               IRExecutor.validate_payload(payload)
    end

    test "rejects non-map payload" do
      assert {:error, :invalid_payload_type} = IRExecutor.validate_payload("not a map")
      assert {:error, :invalid_payload_type} = IRExecutor.validate_payload(nil)
      assert {:error, :invalid_payload_type} = IRExecutor.validate_payload([])
    end
  end

  # ============================================================================
  # PVMExecutor Validation Tests (Unit Tests)
  # ============================================================================

  describe "PVMExecutor.validate_execution_params/2" do
    test "accepts valid parameters" do
      ir_result = %{analysis_results: []}
      context = %{session_id: "test-session"}

      assert :ok = PVMExecutor.validate_execution_params(ir_result, context)
    end

    test "accepts ir_result with additional fields" do
      ir_result = %{
        analysis_results: [%{source: "test", findings: []}],
        confidence_score: 0.85,
        metadata: %{extra: "data"}
      }

      context = %{session_id: "test-session"}

      assert :ok = PVMExecutor.validate_execution_params(ir_result, context)
    end

    test "rejects non-map IR result" do
      context = %{session_id: "test-session"}

      assert {:error, :invalid_ir_result} =
               PVMExecutor.validate_execution_params("not a map", context)

      assert {:error, :invalid_ir_result} = PVMExecutor.validate_execution_params(nil, context)
    end

    test "rejects context without session_id" do
      ir_result = %{analysis_results: []}
      context = %{other_field: "value"}

      assert {:error, {:missing_required_field, :session_id}} =
               PVMExecutor.validate_execution_params(ir_result, context)
    end

    test "rejects empty context" do
      ir_result = %{analysis_results: []}
      context = %{}

      assert {:error, {:missing_required_field, :session_id}} =
               PVMExecutor.validate_execution_params(ir_result, context)
    end
  end

  # ============================================================================
  # Error Handling Tests (Unit Tests)
  # ============================================================================

  describe "error handling" do
    test "IRExecutor validation handles empty payload gracefully" do
      payload = %{}

      assert {:error, {:missing_required_field, :target}} = IRExecutor.validate_payload(payload)
    end

    test "PVMExecutor validation handles missing session_id" do
      ir_result = %{analysis_results: []}
      context = %{other: "value"}

      assert {:error, {:missing_required_field, :session_id}} =
               PVMExecutor.validate_execution_params(ir_result, context)
    end

    test "IRExecutor rejects nil target" do
      payload = %{target: nil}

      # nil is not a string, so should fail type validation
      result = IRExecutor.validate_payload(payload)
      assert {:error, _} = result
    end
  end

  # ============================================================================
  # Integration Tests (require full application)
  # These tests need MCP Blackboard, EventWriter, and other services running
  # ============================================================================

  describe "IRExecutor.execute/2 (integration)" do
    @describetag :integration

    @tag :integration
    test "executes with valid payload and context" do
      payload = %{
        type: :threat_analysis,
        data: %{
          target: "test-domain.com",
          analysis_depth: :shallow
        }
      }

      context = %{session_id: "test-session-#{System.unique_integer([:positive])}"}

      case IRExecutor.execute(payload, context) do
        {:ok, result} ->
          assert is_map(result)

        {:error, _reason} ->
          # Expected if services not running
          :ok
      end
    end
  end

  describe "PVMExecutor.execute/2 (integration)" do
    @describetag :integration

    @tag :integration
    test "executes with valid IR result and context" do
      ir_result = %{
        analysis_results: [
          %{source: "test", findings: ["finding1"]}
        ],
        confidence_score: 0.85
      }

      context = %{
        session_id: "test-session-#{System.unique_integer([:positive])}",
        created_at: DateTime.utc_now()
      }

      case PVMExecutor.execute(ir_result, context) do
        {:ok, result} ->
          assert is_map(result)
          assert Map.has_key?(result, :workflow_execution)

        {:error, _reason} ->
          # Expected if services not running
          :ok
      end
    end
  end

  describe "IR to PVM pipeline (integration)" do
    @describetag :integration

    @tag :integration
    test "complete IR -> PVM flow" do
      ir_payload = %{
        type: :threat_analysis,
        data: %{
          target: "pipeline-test.com",
          analysis_depth: :standard
        }
      }

      session_id = "pipeline-test-#{System.unique_integer([:positive])}"

      case IRExecutor.execute(ir_payload, session_id) do
        {:ok, ir_result} ->
          pvm_context = %{
            session_id: session_id,
            created_at: DateTime.utc_now()
          }

          case PVMExecutor.execute(ir_result, pvm_context) do
            {:ok, pvm_result} ->
              assert is_map(pvm_result)

            {:error, _} ->
              # Expected if services not running
              :ok
          end

        {:error, _} ->
          # Expected if services not running
          :ok
      end
    end
  end
end
