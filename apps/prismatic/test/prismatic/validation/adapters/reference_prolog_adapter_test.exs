defmodule Prismatic.Validation.Adapters.ReferencePrologAdapterTest do
  use ExUnit.Case, async: true

  alias Prismatic.Validation.Adapters.ReferencePrologAdapter

  describe "init/1" do
    test "initializes with empty facts and rules" do
      {:ok, state} = ReferencePrologAdapter.init([])

      assert state.facts == []
      assert state.rules == []
      assert is_map(state.config)
    end

    test "initializes with custom config" do
      {:ok, state} = ReferencePrologAdapter.init(max_iterations: 50)

      assert state.config == %{max_iterations: 50}
    end
  end

  describe "validate/2 - basic facts" do
    setup do
      {:ok, state} = ReferencePrologAdapter.init([])
      %{state: state}
    end

    test "validates simple facts without contradictions", %{state: state} do
      input = %{
        "facts" => [
          "company(navigara, active)",
          "director(navigara, zaruba)",
          "ico(navigara, 21893641)"
        ]
      }

      {:ok, result, _state} = ReferencePrologAdapter.validate(input, state)

      assert result.status == :validated
      assert result.confidence == 1.0
      assert result.details.logical_consistency == true
      assert result.details.contradictions == []
      assert result.details.facts_count == 3
    end

    test "detects contradictions in facts", %{state: state} do
      input = %{
        "facts" => [
          "company(navigara, active)",
          "company(navigara, inactive)"
        ]
      }

      {:ok, result, _state} = ReferencePrologAdapter.validate(input, state)

      assert result.status == :failed
      assert result.details.logical_consistency == false
      assert !Enum.empty?(result.details.contradictions)
      assert result.confidence < 1.0
    end
  end

  describe "validate/2 - rules and inference" do
    setup do
      {:ok, state} = ReferencePrologAdapter.init([])
      %{state: state}
    end

    test "infers new facts from rules", %{state: state} do
      input = %{
        "facts" => [
          "company(navigara, active)",
          "ico(navigara, 21893641)"
        ],
        "rules" => [
          "valid_company(X) :- company(X, active), ico(X, Y)"
        ]
      }

      {:ok, result, _state} = ReferencePrologAdapter.validate(input, state)

      assert result.status == :validated
      assert result.details.logical_consistency == true

      # Should have inferred valid_company(navigara)
      inferred = result.details.inferred_facts
      assert Enum.any?(inferred, &String.contains?(&1, "valid_company"))
    end

    test "applies multiple rules in sequence", %{state: state} do
      input = %{
        "facts" => [
          "number(1)",
          "number(2)"
        ],
        "rules" => [
          "positive(X) :- number(X)",
          "valid(X) :- positive(X)"
        ]
      }

      {:ok, result, _state} = ReferencePrologAdapter.validate(input, state)

      assert result.status == :validated

      # Should have inferred both positive and valid for 1 and 2
      inferred = result.details.inferred_facts
      assert Enum.any?(inferred, &String.contains?(&1, "positive"))
      assert Enum.any?(inferred, &String.contains?(&1, "valid"))
    end
  end

  describe "validate/2 - query evaluation" do
    setup do
      {:ok, state} = ReferencePrologAdapter.init([])
      %{state: state}
    end

    test "evaluates query successfully when fact exists", %{state: state} do
      input = %{
        "facts" => [
          "company(navigara, active)"
        ],
        "query" => "company(navigara, active)"
      }

      {:ok, result, _state} = ReferencePrologAdapter.validate(input, state)

      assert result.status == :validated
      assert result.details.query_result == true
      assert result.confidence == 1.0
    end

    test "evaluates query with variable", %{state: state} do
      input = %{
        "facts" => [
          "company(navigara, active)",
          "company(acme, inactive)"
        ],
        "query" => "company(navigara, X)"
      }

      {:ok, result, _state} = ReferencePrologAdapter.validate(input, state)

      assert result.status == :validated
      assert result.details.query_result == true
    end

    test "query fails when fact doesn't exist", %{state: state} do
      input = %{
        "facts" => [
          "company(navigara, active)"
        ],
        "query" => "company(nonexistent, active)"
      }

      {:ok, result, _state} = ReferencePrologAdapter.validate(input, state)

      assert result.status == :failed
      assert result.details.query_result == false
      assert result.confidence < 1.0
    end

    test "query succeeds after inference", %{state: state} do
      input = %{
        "facts" => [
          "company(navigara, active)",
          "ico(navigara, 21893641)"
        ],
        "rules" => [
          "valid_company(X) :- company(X, active), ico(X, Y)"
        ],
        "query" => "valid_company(navigara)"
      }

      {:ok, result, _state} = ReferencePrologAdapter.validate(input, state)

      assert result.status == :validated
      assert result.details.query_result == true
      assert result.confidence == 1.0
    end
  end

  describe "validate/2 - complex scenarios" do
    setup do
      {:ok, state} = ReferencePrologAdapter.init([])
      %{state: state}
    end

    test "handles transitive rules", %{state: state} do
      input = %{
        "facts" => [
          "parent(john, mary)",
          "parent(mary, alice)"
        ],
        "rules" => [
          "grandparent(X, Z) :- parent(X, Y), parent(Y, Z)"
        ],
        "query" => "grandparent(john, alice)"
      }

      {:ok, result, _state} = ReferencePrologAdapter.validate(input, state)

      assert result.status == :validated
      assert result.details.query_result == true
    end

    test "handles multiple facts and rules", %{state: state} do
      input = %{
        "facts" => [
          "employee(alice, engineering)",
          "employee(bob, sales)",
          "department(engineering, tech)",
          "department(sales, business)"
        ],
        "rules" => [
          "works_in_tech(X) :- employee(X, D), department(D, tech)"
        ]
      }

      {:ok, result, _state} = ReferencePrologAdapter.validate(input, state)

      assert result.status == :validated

      # Should infer works_in_tech(alice)
      inferred = result.details.inferred_facts
      assert Enum.any?(inferred, &String.contains?(&1, "works_in_tech(alice"))
      refute Enum.any?(inferred, &String.contains?(&1, "works_in_tech(bob"))
    end
  end

  describe "validate/2 - execution metrics" do
    setup do
      {:ok, state} = ReferencePrologAdapter.init([])
      %{state: state}
    end

    test "includes execution time", %{state: state} do
      input = %{
        "facts" => ["test(1)"]
      }

      {:ok, result, _state} = ReferencePrologAdapter.validate(input, state)

      assert is_integer(result.execution_time_ms)
      assert result.execution_time_ms >= 0
      assert result.execution_time_ms < 1000
    end

    test "includes fact and rule counts", %{state: state} do
      input = %{
        "facts" => ["a(1)", "b(2)", "c(3)"],
        "rules" => ["d(X) :- a(X)"]
      }

      {:ok, result, _state} = ReferencePrologAdapter.validate(input, state)

      # Original facts + inferred
      assert result.details.facts_count > 3
      assert result.details.rules_count == 1
    end
  end

  describe "health/0" do
    test "returns healthy status" do
      {:ok, health} = ReferencePrologAdapter.health()

      assert health.status == :healthy
      assert is_integer(health.latency_ms)
      assert health.latency_ms > 0
      assert %DateTime{} = health.last_check
    end
  end

  describe "capabilities/0" do
    test "returns adapter capabilities" do
      {:ok, capabilities} = ReferencePrologAdapter.capabilities()

      assert capabilities.type == :logical_consistency
      assert :fact_checking in capabilities.features
      assert :rule_inference in capabilities.features
      assert :contradiction_detection in capabilities.features
      assert :query_evaluation in capabilities.features
      assert capabilities.max_complexity == :medium
      assert "facts" in capabilities.supported_inputs
      assert "rules" in capabilities.supported_inputs
      assert "query" in capabilities.supported_inputs
    end
  end

  describe "error handling" do
    setup do
      {:ok, state} = ReferencePrologAdapter.init([])
      %{state: state}
    end

    test "handles invalid input gracefully", %{state: state} do
      input = %{
        "facts" => ["invalid syntax here!!!"]
      }

      assert {:error, {:validation_error, _message}} =
               ReferencePrologAdapter.validate(input, state)
    end

    test "handles empty input", %{state: state} do
      input = %{}

      {:ok, result, _state} = ReferencePrologAdapter.validate(input, state)

      assert result.status == :validated
      assert result.details.facts_count == 0
    end
  end
end
