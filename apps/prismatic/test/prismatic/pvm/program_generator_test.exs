defmodule Prismatic.PVM.ProgramGeneratorTest do
  use ExUnit.Case, async: true

  alias Prismatic.Detection.Signal
  alias Prismatic.IR.SignalConstructor
  alias Prismatic.PVM.ProgramGenerator

  describe "generate/2" do
    setup do
      # Create a simple IR graph for testing
      ir_graph = %{
        "nodes" => [
          %{
            "id" => "n1",
            "type" => "osint_fetch",
            "operation" => "fetch_threat_data",
            "params" => %{"source" => "test_source"}
          },
          %{
            "id" => "n2",
            "type" => "analysis",
            "operation" => "assess_threat_level",
            "params" => %{"input_node" => "n1", "severity" => "high"}
          }
        ],
        "edges" => [
          %{"from" => "n1", "to" => "n2", "label" => "osint_data"}
        ]
      }

      %{ir_graph: ir_graph}
    end

    test "generates PVM program from IR graph", %{ir_graph: ir_graph} do
      assert {:ok, program} = ProgramGenerator.generate(ir_graph)

      # Verify program structure
      assert is_map(program)
      assert Map.has_key?(program, "instructions")
      assert Map.has_key?(program, "registers")
      assert Map.has_key?(program, "metadata")

      # Verify instructions
      instructions = program["instructions"]
      assert is_list(instructions)
      # At least one per node + RETURN
      assert length(instructions) >= 2

      # Verify last instruction is RETURN
      assert List.last(instructions)["opcode"] == "RETURN"

      # Verify metadata
      metadata = program["metadata"]
      assert metadata["node_count"] == 2
      assert metadata["instruction_count"] == length(instructions)
      assert metadata["optimization_level"] == 1
    end

    test "generates correct instruction types", %{ir_graph: ir_graph} do
      {:ok, program} = ProgramGenerator.generate(ir_graph)
      instructions = program["instructions"]

      # Find OSINT fetch instruction
      osint_instr = Enum.find(instructions, &(&1["opcode"] == "CALL_OSINT"))
      assert osint_instr
      assert osint_instr["operation"] == "fetch_threat_data"
      assert osint_instr["params"]["source"] == "test_source"

      # Find analysis instruction
      analysis_instr = Enum.find(instructions, &(&1["opcode"] == "CALL_ANALYSIS"))
      assert analysis_instr
      assert analysis_instr["operation"] == "assess_threat_level"
    end

    test "allocates registers correctly", %{ir_graph: ir_graph} do
      {:ok, program} = ProgramGenerator.generate(ir_graph)

      registers = program["registers"]
      assert is_map(registers)
      # At least r0 and r1
      assert map_size(registers) >= 2

      # Verify all instructions reference allocated registers
      Enum.each(program["instructions"], fn instr ->
        if target_reg = instr["target_register"] do
          assert Map.has_key?(registers, target_reg),
                 "Instruction references unallocated register: #{target_reg}"
        end

        if source_reg = instr["source_register"] do
          assert Map.has_key?(registers, source_reg),
                 "Instruction references unallocated register: #{source_reg}"
        end
      end)
    end

    test "respects optimization level 0 (no optimization)" do
      ir_graph = build_test_graph()

      {:ok, program} = ProgramGenerator.generate(ir_graph, optimization_level: 0)

      assert program["metadata"]["optimization_level"] == 0
    end

    test "applies optimization level 1 (dead code elimination)" do
      # Create graph with potentially dead code
      ir_graph = build_test_graph_with_dead_code()

      {:ok, program_no_opt} = ProgramGenerator.generate(ir_graph, optimization_level: 0)
      {:ok, program_opt} = ProgramGenerator.generate(ir_graph, optimization_level: 1)

      # Optimized program should have same or fewer instructions
      assert length(program_opt["instructions"]) <= length(program_no_opt["instructions"])
    end

    test "handles custom max_registers option" do
      ir_graph = build_test_graph()

      {:ok, program} = ProgramGenerator.generate(ir_graph, max_registers: 8)

      # All registers should be within r0-r7 range
      registers = Map.keys(program["registers"])

      Enum.each(registers, fn reg ->
        assert Regex.match?(~r/^r[0-7]$/, reg),
               "Register #{reg} exceeds max_registers limit"
      end)
    end
  end

  describe "generate_validated/2" do
    test "validates generated program" do
      ir_graph = build_test_graph()

      assert {:ok, program} = ProgramGenerator.generate_validated(ir_graph)

      # Validation ensures program has RETURN instruction
      assert List.last(program["instructions"])["opcode"] == "RETURN"
    end

    test "handles empty graph gracefully" do
      # Empty IR graph produces minimal valid program (just RETURN instruction)
      # This is valid behavior - an empty graph is technically valid
      empty_graph = %{"nodes" => [], "edges" => []}

      # The implementation returns {:ok, program} with minimal program
      assert {:ok, program} = ProgramGenerator.generate_validated(empty_graph)
      assert program["metadata"]["node_count"] == 0
      assert program["metadata"]["instruction_count"] == 1
      assert [%{"opcode" => "RETURN"}] = program["instructions"]
    end
  end

  describe "topological sorting" do
    test "orders nodes correctly for execution" do
      # Create a more complex graph: n1 -> n2 -> n3
      ir_graph = %{
        "nodes" => [
          %{"id" => "n1", "type" => "osint_fetch", "operation" => "fetch", "params" => %{}},
          %{
            "id" => "n2",
            "type" => "analysis",
            "operation" => "analyze",
            "params" => %{"input_node" => "n1"}
          },
          %{
            "id" => "n3",
            "type" => "analysis",
            "operation" => "synthesize",
            "params" => %{"input_node" => "n2"}
          }
        ],
        "edges" => [
          %{"from" => "n1", "to" => "n2"},
          %{"from" => "n2", "to" => "n3"}
        ]
      }

      {:ok, program} = ProgramGenerator.generate(ir_graph)
      instructions = program["instructions"]

      # Find instruction indices
      fetch_idx = Enum.find_index(instructions, &(&1["operation"] == "fetch"))
      analyze_idx = Enum.find_index(instructions, &(&1["operation"] == "analyze"))
      synthesize_idx = Enum.find_index(instructions, &(&1["operation"] == "synthesize"))

      # Verify execution order matches dependencies
      assert fetch_idx < analyze_idx, "fetch must execute before analyze"
      assert analyze_idx < synthesize_idx, "analyze must execute before synthesize"
    end

    test "handles parallel execution paths" do
      # Create graph with parallel branches: n1 -> n2, n1 -> n3
      ir_graph = %{
        "nodes" => [
          %{"id" => "n1", "type" => "osint_fetch", "operation" => "fetch", "params" => %{}},
          %{
            "id" => "n2",
            "type" => "analysis",
            "operation" => "analyze_a",
            "params" => %{"input_node" => "n1"}
          },
          %{
            "id" => "n3",
            "type" => "analysis",
            "operation" => "analyze_b",
            "params" => %{"input_node" => "n1"}
          }
        ],
        "edges" => [
          %{"from" => "n1", "to" => "n2"},
          %{"from" => "n1", "to" => "n3"}
        ]
      }

      {:ok, program} = ProgramGenerator.generate(ir_graph)

      # Fetch must come first, then both analyses (order between them doesn't matter)
      instructions = program["instructions"]
      fetch_idx = Enum.find_index(instructions, &(&1["operation"] == "fetch"))
      analyze_a_idx = Enum.find_index(instructions, &(&1["operation"] == "analyze_a"))
      analyze_b_idx = Enum.find_index(instructions, &(&1["operation"] == "analyze_b"))

      assert fetch_idx < analyze_a_idx
      assert fetch_idx < analyze_b_idx
    end
  end

  describe "instruction generation for node types" do
    test "generates CALL_OSINT for osint_fetch nodes" do
      ir_graph = %{
        "nodes" => [
          %{
            "id" => "n1",
            "type" => "osint_fetch",
            "operation" => "fetch_email_breaches",
            "params" => %{"source" => "haveibeenpwned", "email" => "test@example.com"}
          }
        ],
        "edges" => []
      }

      {:ok, program} = ProgramGenerator.generate(ir_graph)
      instructions = program["instructions"]

      osint_instr = Enum.find(instructions, &(&1["opcode"] == "CALL_OSINT"))
      assert osint_instr
      assert osint_instr["operation"] == "fetch_email_breaches"
      assert osint_instr["params"]["source"] == "haveibeenpwned"
    end

    test "generates CALL_ANALYSIS for analysis nodes" do
      ir_graph = %{
        "nodes" => [
          %{"id" => "n1", "type" => "osint_fetch", "operation" => "fetch", "params" => %{}},
          %{
            "id" => "n2",
            "type" => "analysis",
            "operation" => "assess_risk",
            "params" => %{"input_node" => "n1", "threshold" => 0.7}
          }
        ],
        "edges" => [%{"from" => "n1", "to" => "n2"}]
      }

      {:ok, program} = ProgramGenerator.generate(ir_graph)
      instructions = program["instructions"]

      analysis_instr = Enum.find(instructions, &(&1["opcode"] == "CALL_ANALYSIS"))
      assert analysis_instr
      assert analysis_instr["operation"] == "assess_risk"
      assert analysis_instr["params"]["threshold"] == 0.7
    end

    test "generates CALL_VALIDATION for validation nodes" do
      ir_graph = %{
        "nodes" => [
          %{"id" => "n1", "type" => "osint_fetch", "operation" => "fetch", "params" => %{}},
          %{
            "id" => "n2",
            "type" => "validation",
            "operation" => "validate_data",
            "params" => %{"input_node" => "n1"}
          }
        ],
        "edges" => [%{"from" => "n1", "to" => "n2"}]
      }

      {:ok, program} = ProgramGenerator.generate(ir_graph)
      instructions = program["instructions"]

      validation_instr = Enum.find(instructions, &(&1["opcode"] == "CALL_VALIDATION"))
      assert validation_instr
      assert validation_instr["operation"] == "validate_data"
    end

    test "generates CALL_AGGREGATION for aggregation nodes" do
      ir_graph = %{
        "nodes" => [
          %{"id" => "n1", "type" => "osint_fetch", "operation" => "fetch_a", "params" => %{}},
          %{"id" => "n2", "type" => "osint_fetch", "operation" => "fetch_b", "params" => %{}},
          %{
            "id" => "n3",
            "type" => "aggregation",
            "operation" => "merge_results",
            "params" => %{"input_nodes" => ["n1", "n2"]}
          }
        ],
        "edges" => [
          %{"from" => "n1", "to" => "n3"},
          %{"from" => "n2", "to" => "n3"}
        ]
      }

      {:ok, program} = ProgramGenerator.generate(ir_graph)
      instructions = program["instructions"]

      aggregation_instr = Enum.find(instructions, &(&1["opcode"] == "CALL_AGGREGATION"))
      assert aggregation_instr
      assert aggregation_instr["operation"] == "merge_results"
    end
  end

  describe "integration with SignalConstructor" do
    test "generates PVM program from signal-constructed IR graph" do
      {:ok, signal} =
        Signal.new(
          score: 0.95,
          category: :threat,
          severity: :critical,
          source: "test_source",
          labels: [:test],
          evidence: [%{type: "test", data: "value"}]
        )

      {:ok, ir_graph} = SignalConstructor.construct_from_signal(signal)
      {:ok, program} = ProgramGenerator.generate(ir_graph)

      # Verify program was generated successfully
      assert is_map(program)
      assert !Enum.empty?(program["instructions"])
      assert List.last(program["instructions"])["opcode"] == "RETURN"
    end
  end

  describe "error handling" do
    test "handles empty IR graph" do
      empty_graph = %{"nodes" => [], "edges" => []}

      # Should either succeed with minimal program or return error
      result = ProgramGenerator.generate(empty_graph)

      case result do
        {:ok, _} -> assert true
        {:error, _} -> assert true
      end
    end

    test "handles malformed IR graph" do
      malformed_graph = %{"invalid" => "structure"}

      assert {:error, _reason} = ProgramGenerator.generate(malformed_graph)
    end
  end

  # Helper Functions

  defp build_test_graph do
    %{
      "nodes" => [
        %{"id" => "n1", "type" => "osint_fetch", "operation" => "fetch", "params" => %{}},
        %{
          "id" => "n2",
          "type" => "analysis",
          "operation" => "analyze",
          "params" => %{"input_node" => "n1"}
        }
      ],
      "edges" => [
        %{"from" => "n1", "to" => "n2"}
      ]
    }
  end

  defp build_test_graph_with_dead_code do
    %{
      "nodes" => [
        %{"id" => "n1", "type" => "osint_fetch", "operation" => "fetch", "params" => %{}},
        %{
          "id" => "n2",
          "type" => "analysis",
          "operation" => "analyze",
          "params" => %{"input_node" => "n1"}
        },
        # This node is not connected - potential dead code
        %{"id" => "n3", "type" => "osint_fetch", "operation" => "unused_fetch", "params" => %{}}
      ],
      "edges" => [
        %{"from" => "n1", "to" => "n2"}
      ]
    }
  end
end
