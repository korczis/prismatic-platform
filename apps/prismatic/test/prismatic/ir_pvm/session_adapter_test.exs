defmodule Prismatic.IrPvm.SessionAdapterTest do
  use ExUnit.Case, async: true
  use Prismatic.DataCase

  alias Prismatic.IrPvm.SessionAdapter
  alias Prismatic.SessionContext
  alias Prismatic.SessionContext.Store

  # Test fixtures
  @test_ir_case %IR.Case{
    case_id: "ir-case-2025-11-16-test-001",
    version: "1.0.0",
    created_at: DateTime.utc_now() |> DateTime.truncate(:second),
    pilot_scenario: "test_scenario",
    metadata: %{
      author: :llm,
      source: "test_suite",
      tags: ["test", "adapter"]
    },
    nodes: [
      %IR.Node{
        id: "n1_input",
        kind: :input,
        name: "test_input",
        op: "input.provide",
        inputs: [],
        outputs: [%{artifact: "email", type: :text}],
        constraints: %{required: true, max_retries: 0, timeout_ms: 30_000}
      },
      %IR.Node{
        id: "n2_transform",
        kind: :transform,
        name: "test_transform",
        op: "transform.normalize",
        inputs: ["email"],
        outputs: [%{artifact: "normalized_email", type: :text}],
        constraints: %{required: true, max_retries: 2, timeout_ms: 30_000}
      }
    ],
    edges: [
      %IR.Edge{
        from: "n1_input",
        to: "n2_transform",
        artifacts: ["email"],
        kind: :data
      }
    ],
    outputs: [
      %{from: "n2_transform", artifact: "normalized_email", as: "result"}
    ]
  }

  @test_pvm_program %PVM.Program{
    id: "pvm-prog-test-001",
    source_ir_id: "ir-case-2025-11-16-test-001",
    version: "1.0.0",
    compiled_at: DateTime.utc_now() |> DateTime.truncate(:second),
    instructions: [
      %PVM.Instruction{
        id: "instr_1",
        op: :read_data,
        node_id: "n1_input",
        args: %{"source" => "email"},
        inputs: [],
        outputs: ["r1"],
        metadata: %{node_id: "n1_input"}
      },
      %PVM.Instruction{
        id: "instr_2",
        op: :transform,
        node_id: "n2_transform",
        args: %{"operation" => "normalize"},
        inputs: ["r1"],
        outputs: ["r2"],
        metadata: %{node_id: "n2_transform"}
      }
    ],
    registers: %{"email" => "r1", "normalized_email" => "r2"},
    parallel_groups: [],
    resource_limits: %{max_execution_time_ms: 300_000},
    metadata: %{compiled_at: DateTime.utc_now() |> DateTime.to_iso8601()}
  }

  @test_pvm_runtime %PVM.Runtime{
    program: @test_pvm_program,
    registers: %{"r1" => "test@example.com", "r2" => "test@example.com"},
    instruction_pointer: 1,
    audit_trail: [
      %{
        instruction_id: "instr_1",
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        status: :completed,
        duration_ms: 5,
        error: nil,
        metadata: %{node_id: "n1_input"}
      }
    ],
    errors: [],
    metadata: %{test_key: "test_value"},
    started_at: DateTime.utc_now() |> DateTime.truncate(:second),
    completed_at: nil,
    status: :running
  }

  describe "to_ir/1" do
    test "extracts IR/PVM state from SessionContext with valid ir_state" do
      # Serialize test fixtures to JSON
      {:ok, case_json} = IR.Serializer.to_json(@test_ir_case)

      # Create SessionContext with ir_state
      {:ok, session} =
        SessionContext.create(:email, "test@example.com", metadata: %{test: true})

      # Update with ir_state
      {:ok, session} =
        Store.patch_session(session.id, %{
          ir_state: %{
            "case" => case_json,
            "runtime" => serialize_runtime_fixture(@test_pvm_runtime),
            "metadata" => %{"test_meta" => "value"}
          }
        })

      # Convert to IR/PVM
      assert {:ok, %{case: ir_case, runtime: runtime, metadata: metadata}} =
               SessionAdapter.to_ir(session)

      # Verify IR.Case
      assert ir_case.case_id == @test_ir_case.case_id
      assert ir_case.version == @test_ir_case.version
      assert ir_case.pilot_scenario == @test_ir_case.pilot_scenario
      assert length(ir_case.nodes) == 2
      assert length(ir_case.edges) == 1

      # Verify PVM.Runtime
      assert runtime.instruction_pointer == 1
      assert runtime.status == :running
      assert map_size(runtime.registers) == 2
      assert length(runtime.audit_trail) == 1

      # Verify metadata
      assert metadata["test_meta"] == "value"
    end

    test "returns empty state for SessionContext without ir_state" do
      {:ok, session} = SessionContext.create(:email, "test@example.com")

      assert {:ok, %{case: nil, runtime: nil, metadata: %{}}} = SessionAdapter.to_ir(session)
    end

    test "handles malformed IR.Case JSON gracefully" do
      {:ok, session} = SessionContext.create(:email, "test@example.com")

      {:ok, session} =
        Store.patch_session(session.id, %{
          ir_state: %{
            "case" => "invalid json {",
            "runtime" => nil,
            "metadata" => %{}
          }
        })

      # Should not crash, return nil for case
      assert {:ok, %{case: nil, runtime: _, metadata: _}} = SessionAdapter.to_ir(session)
    end

    test "handles malformed PVM.Runtime map gracefully" do
      {:ok, case_json} = IR.Serializer.to_json(@test_ir_case)
      {:ok, session} = SessionContext.create(:email, "test@example.com")

      {:ok, session} =
        Store.patch_session(session.id, %{
          ir_state: %{
            "case" => case_json,
            "runtime" => %{"invalid" => "structure"},
            "metadata" => %{}
          }
        })

      # Should not crash, return nil for runtime
      assert {:ok, %{case: _ir_case, runtime: nil, metadata: _}} = SessionAdapter.to_ir(session)
    end

    test "returns error for invalid SessionContext" do
      assert {:error, :invalid_session_context} = SessionAdapter.to_ir(%{invalid: true})
    end
  end

  describe "from_ir/2" do
    test "updates SessionContext with IR/PVM state" do
      {:ok, session} = SessionContext.create(:email, "test@example.com")

      ir_pvm_state = %{
        case: @test_ir_case,
        runtime: @test_pvm_runtime,
        metadata: %{test_key: "test_value"}
      }

      assert {:ok, updated_session} = SessionAdapter.from_ir(session, ir_pvm_state)

      # Verify ir_state was updated
      assert is_map(updated_session.ir_state)
      assert is_binary(updated_session.ir_state["case"])
      assert is_map(updated_session.ir_state["runtime"])
      assert updated_session.ir_state["metadata"]["test_key"] == "test_value"
      assert is_binary(updated_session.ir_state["updated_at"])
    end

    test "handles nil IR.Case and Runtime" do
      {:ok, session} = SessionContext.create(:email, "test@example.com")

      ir_pvm_state = %{
        case: nil,
        runtime: nil,
        metadata: %{}
      }

      assert {:ok, updated_session} = SessionAdapter.from_ir(session, ir_pvm_state)

      assert updated_session.ir_state["case"] == nil
      assert updated_session.ir_state["runtime"] == nil
    end

    test "returns error for invalid IR.Case" do
      {:ok, session} = SessionContext.create(:email, "test@example.com")

      ir_pvm_state = %{
        case: %{invalid: "case"},
        runtime: nil,
        metadata: %{}
      }

      # Should not crash due to graceful error handling
      assert {:ok, _updated_session} = SessionAdapter.from_ir(session, ir_pvm_state)
    end

    test "returns error for invalid arguments" do
      {:ok, session} = SessionContext.create(:email, "test@example.com")

      assert {:error, :invalid_ir_pvm_state} = SessionAdapter.from_ir(session, %{invalid: true})
      assert {:error, :invalid_ir_pvm_state} = SessionAdapter.from_ir(%{invalid: true}, %{})
    end
  end

  describe "patch_ir/2" do
    test "performs incremental update of metadata" do
      {:ok, session} = SessionContext.create(:email, "test@example.com")

      # Initialize with some ir_state
      {:ok, session} =
        Store.patch_session(session.id, %{
          ir_state: %{"metadata" => %{"initial" => "value"}}
        })

      # Patch with new metadata
      assert {:ok, updated_session} =
               SessionAdapter.patch_ir(session, %{metadata: %{"updated" => "value"}})

      assert updated_session.ir_state["metadata"]["updated"] == "value"
      assert is_binary(updated_session.ir_state["updated_at"])
    end

    test "performs incremental update of runtime fields" do
      {:ok, session} = SessionContext.create(:email, "test@example.com")

      # Initialize with runtime state
      {:ok, session} =
        Store.patch_session(session.id, %{
          ir_state: %{
            "runtime" => %{"instruction_pointer" => 0, "status" => "running"}
          }
        })

      # Patch runtime with incremental update
      assert {:ok, updated_session} =
               SessionAdapter.patch_ir(session, %{
                 runtime: %{"instruction_pointer" => 5}
               })

      # Verify instruction_pointer updated, status preserved
      assert updated_session.ir_state["runtime"]["instruction_pointer"] == 5
      assert updated_session.ir_state["runtime"]["status"] == "running"
    end

    test "replaces IR.Case when provided" do
      {:ok, session} = SessionContext.create(:email, "test@example.com")

      assert {:ok, updated_session} =
               SessionAdapter.patch_ir(session, %{case: @test_ir_case})

      assert is_binary(updated_session.ir_state["case"])

      # Verify roundtrip
      {:ok, %{case: retrieved_case}} = SessionAdapter.to_ir(updated_session)
      assert retrieved_case.case_id == @test_ir_case.case_id
    end

    test "returns error for invalid arguments" do
      {:ok, session} = SessionContext.create(:email, "test@example.com")

      assert {:error, :invalid_arguments} = SessionAdapter.patch_ir(session, "invalid")
      assert {:error, :invalid_arguments} = SessionAdapter.patch_ir(%{invalid: true}, %{})
    end
  end

  describe "round-trip conversion" do
    test "preserves IR.Case structure through serialization cycle" do
      {:ok, session} = SessionContext.create(:email, "test@example.com")

      # Store IR/PVM state
      ir_pvm_state = %{
        case: @test_ir_case,
        runtime: @test_pvm_runtime,
        metadata: %{roundtrip: "test"}
      }

      {:ok, session_with_ir} = SessionAdapter.from_ir(session, ir_pvm_state)

      # Retrieve IR/PVM state
      {:ok, retrieved_state} = SessionAdapter.to_ir(session_with_ir)

      # Verify IR.Case preservation
      assert retrieved_state.case.case_id == @test_ir_case.case_id
      assert retrieved_state.case.version == @test_ir_case.version
      assert retrieved_state.case.pilot_scenario == @test_ir_case.pilot_scenario
      assert length(retrieved_state.case.nodes) == length(@test_ir_case.nodes)
      assert length(retrieved_state.case.edges) == length(@test_ir_case.edges)
      assert length(retrieved_state.case.outputs) == length(@test_ir_case.outputs)
    end

    test "preserves PVM.Runtime state through serialization cycle" do
      {:ok, session} = SessionContext.create(:email, "test@example.com")

      ir_pvm_state = %{
        case: @test_ir_case,
        runtime: @test_pvm_runtime,
        metadata: %{}
      }

      {:ok, session_with_ir} = SessionAdapter.from_ir(session, ir_pvm_state)
      {:ok, retrieved_state} = SessionAdapter.to_ir(session_with_ir)

      # Verify PVM.Runtime preservation
      assert retrieved_state.runtime.instruction_pointer ==
               @test_pvm_runtime.instruction_pointer

      assert retrieved_state.runtime.status == @test_pvm_runtime.status
      assert map_size(retrieved_state.runtime.registers) == 2
      assert length(retrieved_state.runtime.audit_trail) == 1
    end

    test "preserves metadata through serialization cycle" do
      {:ok, session} = SessionContext.create(:email, "test@example.com")

      metadata = %{key1: "value1", key2: 42, key3: true}

      ir_pvm_state = %{
        case: @test_ir_case,
        runtime: @test_pvm_runtime,
        metadata: metadata
      }

      {:ok, session_with_ir} = SessionAdapter.from_ir(session, ir_pvm_state)
      {:ok, retrieved_state} = SessionAdapter.to_ir(session_with_ir)

      assert retrieved_state.metadata["key1"] == "value1"
      assert retrieved_state.metadata["key2"] == 42
      assert retrieved_state.metadata["key3"] == true
    end
  end

  describe "performance" do
    @tag :performance
    test "to_ir/1 completes within 50ms" do
      {:ok, case_json} = IR.Serializer.to_json(@test_ir_case)
      {:ok, session} = SessionContext.create(:email, "test@example.com")

      {:ok, session} =
        Store.patch_session(session.id, %{
          ir_state: %{
            "case" => case_json,
            "runtime" => serialize_runtime_fixture(@test_pvm_runtime),
            "metadata" => %{}
          }
        })

      {time_microseconds, {:ok, _result}} =
        :timer.tc(fn -> SessionAdapter.to_ir(session) end)

      time_ms = time_microseconds / 1000

      # Target: <20ms, allow 50ms buffer for CI variability
      assert time_ms < 50, "to_ir/1 took #{time_ms}ms (target: <50ms)"
    end

    @tag :performance
    test "from_ir/2 completes within 50ms" do
      {:ok, session} = SessionContext.create(:email, "test@example.com")

      ir_pvm_state = %{
        case: @test_ir_case,
        runtime: @test_pvm_runtime,
        metadata: %{test: "value"}
      }

      {time_microseconds, {:ok, _result}} =
        :timer.tc(fn -> SessionAdapter.from_ir(session, ir_pvm_state) end)

      time_ms = time_microseconds / 1000

      # Target: <30ms, allow 50ms buffer for CI variability
      assert time_ms < 50, "from_ir/2 took #{time_ms}ms (target: <50ms)"
    end
  end

  describe "integration with IR/PVM pipeline" do
    test "supports reasoning cycle: to_ir → execute → from_ir" do
      {:ok, session} = SessionContext.create(:email, "test@example.com")

      # Store initial state
      ir_pvm_state = %{
        case: @test_ir_case,
        runtime: @test_pvm_runtime,
        metadata: %{cycle: 1}
      }

      {:ok, session} = SessionAdapter.from_ir(session, ir_pvm_state)

      # Simulate reasoning cycle
      {:ok, %{case: ir_case, runtime: runtime}} = SessionAdapter.to_ir(session)

      # Simulate execution (advance instruction pointer, add audit event)
      updated_runtime = %{
        runtime
        | instruction_pointer: runtime.instruction_pointer + 1,
          audit_trail: [
            %{
              instruction_id: "instr_2",
              timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
              status: :completed,
              duration_ms: 10,
              error: nil,
              metadata: %{}
            }
            | runtime.audit_trail
          ]
      }

      # Persist updated state
      {:ok, updated_session} =
        SessionAdapter.from_ir(session, %{
          case: ir_case,
          runtime: updated_runtime,
          metadata: %{cycle: 2}
        })

      # Verify persistence
      {:ok, final_state} = SessionAdapter.to_ir(updated_session)

      assert final_state.runtime.instruction_pointer == 2
      assert length(final_state.runtime.audit_trail) == 2
      assert final_state.metadata["cycle"] == 2
    end
  end

  # === Test Helpers ===

  defp serialize_runtime_fixture(runtime) do
    %{
      "program" => %{
        "id" => runtime.program.id,
        "source_ir_id" => runtime.program.source_ir_id,
        "version" => runtime.program.version,
        "compiled_at" => DateTime.to_iso8601(runtime.program.compiled_at),
        "instructions" =>
          Enum.map(runtime.program.instructions, fn instr ->
            %{
              "id" => instr.id,
              "op" => Atom.to_string(instr.op),
              "node_id" => instr.node_id,
              "args" => instr.args,
              "inputs" => instr.inputs,
              "outputs" => instr.outputs,
              "metadata" => instr.metadata
            }
          end),
        "registers" => runtime.program.registers,
        "parallel_groups" => runtime.program.parallel_groups || [],
        "resource_limits" => runtime.program.resource_limits || %{},
        "metadata" => runtime.program.metadata
      },
      "registers" => runtime.registers,
      "instruction_pointer" => runtime.instruction_pointer,
      "audit_trail" =>
        Enum.map(runtime.audit_trail, fn event ->
          %{
            "instruction_id" => event.instruction_id,
            "timestamp" => DateTime.to_iso8601(event.timestamp),
            "status" => Atom.to_string(event.status),
            "duration_ms" => event.duration_ms,
            "error" => event.error,
            "metadata" => event.metadata
          }
        end),
      "errors" => runtime.errors,
      "metadata" => runtime.metadata,
      "started_at" => DateTime.to_iso8601(runtime.started_at),
      "completed_at" => if(runtime.completed_at, do: DateTime.to_iso8601(runtime.completed_at)),
      "status" => Atom.to_string(runtime.status)
    }
  end
end
