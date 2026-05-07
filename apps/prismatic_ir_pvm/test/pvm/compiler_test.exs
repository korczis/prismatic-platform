defmodule PVM.CompilerTest do
  use ExUnit.Case, async: true

  alias IR.{Case, Edge, Node}
  alias PVM.{Compiler, Program}

  describe "compile/1" do
    test "compiles valid E2E OSINT IR case to PVM program" do
      {:ok, ir_case} = IR.Examples.E2EOSINT.build()

      assert {:ok, program} = Compiler.compile(ir_case)

      # Verify program structure
      assert %Program{} = program
      assert program.version == "1.0.0"
      assert program.source_ir_id == ir_case.case_id
      assert %DateTime{} = program.compiled_at
      assert is_list(program.instructions)
      assert is_map(program.registers)
      assert is_list(program.parallel_groups)
      assert is_map(program.resource_limits)
      assert is_map(program.metadata)

      # Verify metadata contains pilot scenario info
      assert program.metadata.pilot_scenario == "e2e_osint_investigation_v1"
      assert program.metadata.node_count == 9
      assert program.metadata.edge_count > 0
    end

    test "validates IR before compilation" do
      # Create invalid IR with duplicate node IDs
      invalid_case = %Case{
        case_id: "test-invalid",
        version: "1.0.0",
        pilot_scenario: "test",
        nodes: [
          %Node{
            id: "n1",
            kind: :input,
            name: "Node 1",
            op: "fetch",
            params: %{},
            inputs: [],
            outputs: [%{artifact: "data", type: :json}],
            constraints: %{timeout_ms: 30_000, max_retries: 2, required: true}
          },
          %Node{
            id: "n1",
            kind: :input,
            name: "Node 1 Duplicate",
            op: "fetch",
            params: %{},
            inputs: [],
            outputs: [%{artifact: "data2", type: :json}],
            constraints: %{timeout_ms: 30_000, max_retries: 2, required: true}
          }
        ],
        edges: [],
        outputs: []
      }

      assert {:error, error_msg} = Compiler.compile(invalid_case)
      assert String.contains?(error_msg, "validation failed")
    end
  end

  describe "topological_sort/1" do
    test "returns nodes in valid execution order" do
      {:ok, ir_case} = IR.Examples.E2EOSINT.build()

      assert {:ok, execution_order} = Compiler.topological_sort(ir_case)

      # Should return all node IDs
      assert length(execution_order) == length(ir_case.nodes)
      assert is_list(execution_order)
      assert Enum.all?(execution_order, &is_binary/1)
    end

    test "respects dependencies in execution order" do
      simple_case = %Case{
        case_id: "test-deps",
        version: "1.0.0",
        pilot_scenario: "test",
        nodes: [
          %Node{
            id: "n1",
            kind: :input,
            name: "Source",
            op: "fetch",
            params: %{},
            inputs: [],
            outputs: [%{artifact: "data1", type: :json}],
            constraints: %{timeout_ms: 30_000, max_retries: 2, required: true}
          },
          %Node{
            id: "n2",
            kind: :transform,
            name: "Process",
            op: "process",
            params: %{},
            inputs: [%{from: "n1", artifact: "data1", type: :json}],
            outputs: [%{artifact: "data2", type: :json}],
            constraints: %{timeout_ms: 30_000, max_retries: 2, required: true}
          },
          %Node{
            id: "n3",
            kind: :side_effect,
            name: "Save",
            op: "save",
            params: %{},
            inputs: [%{from: "n2", artifact: "data2", type: :json}],
            outputs: [],
            constraints: %{timeout_ms: 30_000, max_retries: 2, required: true}
          }
        ],
        edges: [
          %Edge{from: "n1", to: "n2", artifacts: ["data1"], kind: :data},
          %Edge{from: "n2", to: "n3", artifacts: ["data2"], kind: :data}
        ],
        outputs: []
      }

      assert {:ok, execution_order} = Compiler.topological_sort(simple_case)

      # n1 must come before n2, n2 must come before n3
      n1_idx = Enum.find_index(execution_order, &(&1 == "n1"))
      n2_idx = Enum.find_index(execution_order, &(&1 == "n2"))
      n3_idx = Enum.find_index(execution_order, &(&1 == "n3"))

      assert n1_idx < n2_idx
      assert n2_idx < n3_idx
    end
  end

  describe "allocate_registers/1" do
    test "allocates unique registers for all artifacts" do
      {:ok, ir_case} = IR.Examples.E2EOSINT.build()

      assert {:ok, registers} = Compiler.allocate_registers(ir_case)

      # Should be a map
      assert is_map(registers)

      # All values should be unique register names
      register_values = Map.values(registers)
      assert length(register_values) == length(Enum.uniq(register_values))

      # All register names should follow r1, r2, r3 pattern
      assert Enum.all?(register_values, fn reg ->
        String.starts_with?(reg, "r") and
        String.slice(reg, 1..-1//1) =~ ~r/^\d+$/
      end)
    end
  end
end
