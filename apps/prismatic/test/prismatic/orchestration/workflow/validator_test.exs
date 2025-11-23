defmodule Prismatic.Orchestration.Workflow.ValidatorTest do
  use ExUnit.Case, async: true

  alias Prismatic.Orchestration.Workflow.Validator

  describe "topological_sort/1" do
    test "sorts acyclic graph correctly" do
      graph = %{
        "a" => [],
        "b" => ["a"],
        "c" => ["a", "b"],
        "d" => ["c"]
      }

      assert {:ok, sorted} = Validator.topological_sort(graph)
      assert sorted == ["a", "b", "c", "d"]
    end

    test "sorts graph with multiple roots" do
      graph = %{
        "a" => [],
        "b" => [],
        "c" => ["a", "b"]
      }

      assert {:ok, sorted} = Validator.topological_sort(graph)
      # a and b can be in any order, but both before c
      assert length(sorted) == 3
      assert Enum.at(sorted, 2) == "c"
    end

    test "detects simple cycle" do
      graph = %{
        "a" => ["b"],
        "b" => ["a"]
      }

      assert {:error, :cycle_detected} = Validator.topological_sort(graph)
    end

    test "detects complex cycle" do
      graph = %{
        "a" => ["b"],
        "b" => ["c"],
        "c" => ["d"],
        "d" => ["a"]
      }

      assert {:error, :cycle_detected} = Validator.topological_sort(graph)
    end

    test "handles empty graph" do
      graph = %{}

      assert {:ok, []} = Validator.topological_sort(graph)
    end

    test "handles single node" do
      graph = %{"a" => []}

      assert {:ok, ["a"]} = Validator.topological_sort(graph)
    end
  end

  describe "find_cycles/1" do
    test "finds simple cycle" do
      graph = %{
        "a" => ["b"],
        "b" => ["a"]
      }

      cycles = Validator.find_cycles(graph)
      assert length(cycles) == 1
      [cycle] = cycles
      assert "a" in cycle and "b" in cycle
    end

    test "finds complex cycle" do
      graph = %{
        "a" => ["b"],
        "b" => ["c"],
        "c" => ["a"]
      }

      cycles = Validator.find_cycles(graph)
      assert length(cycles) > 0
    end

    test "returns empty for acyclic graph" do
      graph = %{
        "a" => [],
        "b" => ["a"],
        "c" => ["b"]
      }

      cycles = Validator.find_cycles(graph)
      assert cycles == []
    end

    test "finds multiple cycles" do
      graph = %{
        "a" => ["b"],
        "b" => ["a"],
        "c" => ["d"],
        "d" => ["c"]
      }

      cycles = Validator.find_cycles(graph)
      # Should find at least 2 cycles
      assert length(cycles) >= 2
    end
  end

  describe "check_circular_dependencies/1" do
    test "passes for acyclic workflow" do
      workflow = %{
        jobs: [
          %{id: "job_a", depends_on: []},
          %{id: "job_b", depends_on: ["job_a"]},
          %{id: "job_c", depends_on: ["job_b"]}
        ]
      }

      assert :ok = Validator.check_circular_dependencies(workflow)
    end

    test "fails for workflow with cycle" do
      workflow = %{
        jobs: [
          %{id: "job_a", depends_on: ["job_b"]},
          %{id: "job_b", depends_on: ["job_a"]}
        ]
      }

      assert {:error, errors} = Validator.check_circular_dependencies(workflow)
      assert Enum.any?(errors, &String.contains?(&1, "Circular dependency"))
    end

    test "fails for workflow with self-dependency" do
      workflow = %{
        jobs: [
          %{id: "job_a", depends_on: ["job_a"]}
        ]
      }

      assert {:error, _errors} = Validator.check_circular_dependencies(workflow)
    end
  end

  describe "estimate_execution_time/1" do
    test "calculates linear execution time" do
      workflow = %{
        jobs: [
          %{id: "job_a", depends_on: [], timeout_ms: 10_000},
          %{id: "job_b", depends_on: ["job_a"], timeout_ms: 20_000},
          %{id: "job_c", depends_on: ["job_b"], timeout_ms: 15_000}
        ],
        parallel: nil
      }

      assert {:ok, estimated_ms} = Validator.estimate_execution_time(workflow)
      # Should be sum of all timeouts (linear execution)
      assert estimated_ms == 45_000
    end

    test "accounts for parallel execution" do
      workflow = %{
        jobs: [
          %{id: "job_a", depends_on: [], timeout_ms: 10_000},
          %{id: "job_b", depends_on: [], timeout_ms: 15_000},
          %{id: "job_c", depends_on: ["job_a", "job_b"], timeout_ms: 5_000}
        ],
        parallel: [
          %{group: "parallel1", jobs: ["job_a", "job_b"], strategy: :wait_all}
        ]
      }

      assert {:ok, estimated_ms} = Validator.estimate_execution_time(workflow)
      # Parallel execution: max(10000, 15000) + 5000 = 20000
      # Savings: (10000 + 15000) - 15000 = 10000
      # Total: 30000 - 10000 = 20000
      assert estimated_ms == 20_000
    end

    test "uses default timeout when not specified" do
      workflow = %{
        jobs: [
          %{id: "job_a", depends_on: []}
        ],
        parallel: nil
      }

      assert {:ok, estimated_ms} = Validator.estimate_execution_time(workflow)
      # Default is 60 seconds
      assert estimated_ms == 60_000
    end
  end

  describe "validate_agent_capabilities/2" do
    test "passes for valid agent IDs" do
      workflow = %{
        jobs: [
          %{id: "job_a", agent: "osint-specialist"},
          %{id: "job_b", agent: "risk-commander"}
        ]
      }

      errors = Validator.validate_agent_capabilities(workflow, [])
      assert errors == []
    end

    test "fails for empty agent ID" do
      workflow = %{
        jobs: [
          %{id: "job_a", agent: ""},
          %{id: "job_b", agent: "valid-agent"}
        ]
      }

      errors = Validator.validate_agent_capabilities(workflow, [])
      assert Enum.any?(errors, &String.contains?(&1, "Invalid agent IDs"))
    end

    test "fails for invalid agent format" do
      workflow = %{
        jobs: [
          %{id: "job_a", agent: "InvalidAgent"},
          %{id: "job_b", agent: "agent_with_underscore"}
        ]
      }

      errors = Validator.validate_agent_capabilities(workflow, [])
      assert Enum.any?(errors, &String.contains?(&1, "Invalid agent IDs"))
    end

    test "accepts valid agent formats" do
      workflow = %{
        jobs: [
          %{id: "job_a", agent: "osint-specialist"},
          %{id: "job_b", agent: "risk-intelligence-commander"},
          %{id: "job_c", agent: "agent123"}
        ]
      }

      errors = Validator.validate_agent_capabilities(workflow, [])
      assert errors == []
    end
  end

  describe "validate/1" do
    test "validates complete workflow successfully" do
      workflow = %{
        name: "test",
        version: "1.0.0",
        timeout_ms: 300_000,
        jobs: [
          %{id: "job_a", agent: "agent-a", depends_on: [], timeout_ms: 30_000},
          %{id: "job_b", agent: "agent-b", depends_on: ["job_a"], timeout_ms: 40_000}
        ]
      }

      assert :ok = Validator.validate(workflow)
    end

    test "fails for workflow with circular dependencies" do
      workflow = %{
        name: "test",
        version: "1.0.0",
        jobs: [
          %{id: "job_a", agent: "agent-a", depends_on: ["job_b"]},
          %{id: "job_b", agent: "agent-b", depends_on: ["job_a"]}
        ]
      }

      assert {:error, errors} = Validator.validate(workflow)
      assert Enum.any?(errors, &String.contains?(&1, "Circular dependency"))
    end

    test "fails for job timeout exceeding workflow timeout" do
      workflow = %{
        name: "test",
        version: "1.0.0",
        timeout_ms: 50_000,
        jobs: [
          %{id: "job_a", agent: "agent-a", depends_on: [], timeout_ms: 60_000}
        ]
      }

      assert {:error, errors} = Validator.validate(workflow)
      assert Enum.any?(errors, &String.contains?(&1, "timeout exceeding workflow timeout"))
    end

    test "fails for invalid agent IDs" do
      workflow = %{
        name: "test",
        version: "1.0.0",
        jobs: [
          %{id: "job_a", agent: "Invalid_Agent", depends_on: []}
        ]
      }

      assert {:error, errors} = Validator.validate(workflow)
      assert Enum.any?(errors, &String.contains?(&1, "Invalid agent IDs"))
    end
  end
end
