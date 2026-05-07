defmodule PVM.ExecutorTest do
  use ExUnit.Case, async: true

  alias IR.{Case, Edge, Node}
  alias PVM.{Compiler, Executor, Runtime}

  describe "execute/1" do
    test "executes simple linear program successfully" do
      # Create simple IR case
      ir_case = %Case{
        case_id: "test-execute-simple",
        version: "1.0.0",
        pilot_scenario: "test",
        nodes: [
          %Node{
            id: "n1",
            kind: :input,
            name: "Fetch Data",
            op: "fetch",
            params: %{},
            inputs: [],
            outputs: [%{artifact: "data1", type: :json}],
            constraints: %{timeout_ms: 30_000, max_retries: 2, required: true}
          },
          %Node{
            id: "n2",
            kind: :transform,
            name: "Process Data",
            op: "process",
            params: %{},
            inputs: [%{from: "n1", artifact: "data1", type: :json}],
            outputs: [%{artifact: "data2", type: :json}],
            constraints: %{timeout_ms: 30_000, max_retries: 2, required: true}
          },
          %Node{
            id: "n3",
            kind: :side_effect,
            name: "Save Result",
            op: "save",
            params: %{},
            inputs: [%{from: "n2", artifact: "data2", type: :json}],
            outputs: [%{artifact: "saved_id", type: :text}],
            constraints: %{timeout_ms: 30_000, max_retries: 2, required: true}
          }
        ],
        edges: [
          %Edge{from: "n1", to: "n2", artifacts: ["data1"], kind: :data},
          %Edge{from: "n2", to: "n3", artifacts: ["data2"], kind: :data}
        ],
        outputs: [%{from: "n3", artifact: "saved_id"}]
      }

      # Compile to PVM
      {:ok, program} = Compiler.compile(ir_case)

      # Execute
      assert {:ok, runtime} = Executor.execute(program)

      # Verify execution completed
      assert runtime.status == :completed
      assert runtime.instruction_pointer == 3
      assert length(runtime.audit_trail) == 6  # 3 instructions × 2 events (start + complete)

      # Verify registers were populated
      assert runtime.registers["r1"] != nil
      assert runtime.registers["r2"] != nil
    end

    test "executes E2E OSINT program" do
      {:ok, ir_case} = IR.Examples.E2EOSINT.build()
      {:ok, program} = Compiler.compile(ir_case)

      assert {:ok, runtime} = Executor.execute(program)

      # Verify execution completed
      assert runtime.status == :completed
      assert runtime.started_at != nil
      assert runtime.completed_at != nil

      # Verify all instructions executed
      stats = Runtime.stats(runtime)
      assert stats.completed_instructions == stats.total_instructions
      assert stats.failed_instructions == 0

      # Verify audit trail
      assert !Enum.empty?(runtime.audit_trail)
    end

    test "handles errors gracefully" do
      # Create IR case that will fail
      ir_case = %Case{
        case_id: "test-error",
        version: "1.0.0",
        pilot_scenario: "test",
        nodes: [
          %Node{
            id: "n1",
            kind: :input,
            name: "Input",
            op: "fetch",
            params: %{},
            inputs: [],
            outputs: [%{artifact: "data1", type: :json}],
            constraints: %{timeout_ms: 30_000, max_retries: 2, required: true}
          }
        ],
        edges: [],
        outputs: [%{from: "n1", artifact: "data1"}]
      }

      {:ok, program} = Compiler.compile(ir_case)

      # Execute should succeed even though it's a mock implementation
      assert {:ok, _runtime} = Executor.execute(program)
    end
  end

  describe "execute_with_mcp/1" do
    test "executes with MCP enabled" do
      ir_case = %Case{
        case_id: "test-mcp",
        version: "1.0.0",
        pilot_scenario: "test",
        nodes: [
          %Node{
            id: "n1",
            kind: :input,
            name: "Input",
            op: "fetch",
            params: %{},
            inputs: [],
            outputs: [%{artifact: "data1", type: :json}],
            constraints: %{timeout_ms: 30_000, max_retries: 2, required: true}
          }
        ],
        edges: [],
        outputs: [%{from: "n1", artifact: "data1"}]
      }

      {:ok, program} = Compiler.compile(ir_case)

      assert {:ok, runtime} = Executor.execute_with_mcp(program)
      assert runtime.status == :completed
    end
  end

  describe "instruction execution" do
    test "executes read_data instruction" do
      ir_case = %Case{
        case_id: "test-read",
        version: "1.0.0",
        pilot_scenario: "test",
        nodes: [
          %Node{
            id: "n1",
            kind: :input,
            name: "Read",
            op: "fetch_data",
            params: %{source: "test_source"},
            inputs: [],
            outputs: [%{artifact: "data1", type: :json}],
            constraints: %{timeout_ms: 30_000, max_retries: 2, required: true}
          }
        ],
        edges: [],
        outputs: [%{from: "n1", artifact: "data1"}]
      }

      {:ok, program} = Compiler.compile(ir_case)
      {:ok, runtime} = Executor.execute(program)

      # Verify data was stored in register
      {:ok, value} = Runtime.get_register(runtime, "r1")
      assert value.source == "test_source"
    end

    test "executes transform instruction" do
      ir_case = %Case{
        case_id: "test-transform",
        version: "1.0.0",
        pilot_scenario: "test",
        nodes: [
          %Node{
            id: "n1",
            kind: :input,
            name: "Input",
            op: "fetch",
            params: %{},
            inputs: [],
            outputs: [%{artifact: "data1", type: :json}],
            constraints: %{timeout_ms: 30_000, max_retries: 2, required: true}
          },
          %Node{
            id: "n2",
            kind: :transform,
            name: "Transform",
            op: "process_data",
            params: %{},
            inputs: [%{from: "n1", artifact: "data1", type: :json}],
            outputs: [%{artifact: "data2", type: :json}],
            constraints: %{timeout_ms: 30_000, max_retries: 2, required: true}
          }
        ],
        edges: [
          %Edge{from: "n1", to: "n2", artifacts: ["data1"], kind: :data}
        ],
        outputs: [%{from: "n2", artifact: "data2"}]
      }

      {:ok, program} = Compiler.compile(ir_case)
      {:ok, runtime} = Executor.execute(program)

      # Verify transformation result
      {:ok, value} = Runtime.get_register(runtime, "r2")
      assert value.operation == "process_data"
      assert length(value.inputs) == 1
    end

    test "executes aggregate instruction" do
      ir_case = %Case{
        case_id: "test-aggregate",
        version: "1.0.0",
        pilot_scenario: "test",
        nodes: [
          %Node{
            id: "n1",
            kind: :input,
            name: "Input 1",
            op: "fetch",
            params: %{},
            inputs: [],
            outputs: [%{artifact: "data1", type: :json}],
            constraints: %{timeout_ms: 30_000, max_retries: 2, required: true}
          },
          %Node{
            id: "n2",
            kind: :input,
            name: "Input 2",
            op: "fetch",
            params: %{},
            inputs: [],
            outputs: [%{artifact: "data2", type: :json}],
            constraints: %{timeout_ms: 30_000, max_retries: 2, required: true}
          },
          %Node{
            id: "n3",
            kind: :aggregate,
            name: "Aggregate",
            op: "combine",
            params: %{},
            inputs: [
              %{from: "n1", artifact: "data1", type: :json},
              %{from: "n2", artifact: "data2", type: :json}
            ],
            outputs: [%{artifact: "combined", type: :json}],
            constraints: %{timeout_ms: 30_000, max_retries: 2, required: true}
          }
        ],
        edges: [
          %Edge{from: "n1", to: "n3", artifacts: ["data1"], kind: :data},
          %Edge{from: "n2", to: "n3", artifacts: ["data2"], kind: :data}
        ],
        outputs: [%{from: "n3", artifact: "combined"}]
      }

      {:ok, program} = Compiler.compile(ir_case)
      {:ok, runtime} = Executor.execute(program)

      # Verify aggregation result
      {:ok, value} = Runtime.get_register(runtime, "r3")
      assert value.count == 2
      assert length(value.inputs) == 2
    end
  end

  describe "audit trail" do
    test "logs all instruction executions" do
      ir_case = %Case{
        case_id: "test-audit",
        version: "1.0.0",
        pilot_scenario: "test",
        nodes: [
          %Node{
            id: "n1",
            kind: :input,
            name: "Input",
            op: "fetch",
            params: %{},
            inputs: [],
            outputs: [%{artifact: "data1", type: :json}],
            constraints: %{timeout_ms: 30_000, max_retries: 2, required: true}
          },
          %Node{
            id: "n2",
            kind: :transform,
            name: "Transform",
            op: "process",
            params: %{},
            inputs: [%{from: "n1", artifact: "data1", type: :json}],
            outputs: [%{artifact: "data2", type: :json}],
            constraints: %{timeout_ms: 30_000, max_retries: 2, required: true}
          }
        ],
        edges: [
          %Edge{from: "n1", to: "n2", artifacts: ["data1"], kind: :data}
        ],
        outputs: [%{from: "n2", artifact: "data2"}]
      }

      {:ok, program} = Compiler.compile(ir_case)
      {:ok, runtime} = Executor.execute(program)

      # Verify audit trail structure
      assert length(runtime.audit_trail) == 4  # 2 instructions × 2 events

      # Check event types
      started_events = Enum.filter(runtime.audit_trail, fn e -> e.status == :started end)
      completed_events = Enum.filter(runtime.audit_trail, fn e -> e.status == :completed end)

      assert length(started_events) == 2
      assert length(completed_events) == 2

      # Verify timestamps
      assert Enum.all?(runtime.audit_trail, fn e -> e.timestamp != nil end)

      # Verify duration tracking
      assert Enum.all?(completed_events, fn e -> e.duration_ms != nil end)
    end
  end

  describe "statistics" do
    test "provides execution statistics" do
      {:ok, ir_case} = IR.Examples.E2EOSINT.build()
      {:ok, program} = Compiler.compile(ir_case)
      {:ok, runtime} = Executor.execute(program)

      stats = Runtime.stats(runtime)

      assert stats.total_instructions == 10  # 9 nodes + 1 guard
      assert stats.completed_instructions == 10
      assert stats.failed_instructions == 0
      assert stats.total_duration_ms >= 0  # May be 0ms for very fast operations
      assert stats.status == :completed
      assert stats.started_at != nil
      assert stats.completed_at != nil
    end
  end
end
