defmodule PrismaticLabs.Executors.Lean4ExecutorTest do
  use ExUnit.Case, async: true

  alias PrismaticLabs.Executors.Lean4Executor

  describe "execute/2 type_check" do
    test "type checks Nat expression" do
      input = %{
        "operation" => "type_check",
        "expression" => "Nat.add",
        "expected_type" => "Type"
      }

      assert {:ok, result} = Lean4Executor.execute(input, %{})
      assert result["operation"] == "type_check"
      assert result["expression"] == "Nat.add"
      assert result["inferred_type"] == "Type"
      assert result["type_correct"] == true
      assert %DateTime{} = result["timestamp"]
    end

    test "type checks arithmetic expression" do
      input = %{
        "operation" => "type_check",
        "expression" => "2 + 2"
      }

      assert {:ok, result} = Lean4Executor.execute(input, %{})
      assert result["inferred_type"] == "Nat \u2192 Nat \u2192 Nat"
      assert result["type_correct"] == true
    end

    test "type checks theorem expression" do
      input = %{
        "operation" => "type_check",
        "expression" => "theorem example"
      }

      assert {:ok, result} = Lean4Executor.execute(input, %{})
      assert result["inferred_type"] == "Prop"
    end

    test "type checks numeric literal" do
      input = %{
        "operation" => "type_check",
        "expression" => "42"
      }

      assert {:ok, result} = Lean4Executor.execute(input, %{})
      assert result["inferred_type"] == "Nat"
    end

    test "type checks True" do
      input = %{"operation" => "type_check", "expression" => "True"}

      assert {:ok, result} = Lean4Executor.execute(input, %{})
      assert result["inferred_type"] == "Prop"
    end

    test "type checks False" do
      input = %{"operation" => "type_check", "expression" => "False"}

      assert {:ok, result} = Lean4Executor.execute(input, %{})
      assert result["inferred_type"] == "Prop"
    end

    test "type check with mismatched expected type" do
      input = %{
        "operation" => "type_check",
        "expression" => "42",
        "expected_type" => "String"
      }

      assert {:ok, result} = Lean4Executor.execute(input, %{})
      assert result["type_correct"] == false
    end

    test "type check with unknown expression type returns error in result" do
      input = %{
        "operation" => "type_check",
        "expression" => "some_unknown"
      }

      assert {:ok, result} = Lean4Executor.execute(input, %{})
      assert result["type_correct"] == false
      assert result["error"] == "Unknown expression type"
    end
  end

  describe "execute/2 prove_theorem" do
    test "proves valid theorem 2 + 2 = 4" do
      input = %{
        "operation" => "prove_theorem",
        "theorem" => "2 + 2 = 4",
        "proof" => "by norm_num",
        "tactics" => ["norm_num"]
      }

      assert {:ok, result} = Lean4Executor.execute(input, %{})
      assert result["operation"] == "prove_theorem"
      assert result["proof_valid"] == true
      assert result["qed"] == true
      assert result["tactics"] == ["norm_num"]
      assert result["proof_steps"] == ["norm_num"]
    end

    test "proves valid theorem 1 + 1 = 2" do
      input = %{
        "operation" => "prove_theorem",
        "theorem" => "1 + 1 = 2",
        "proof" => "by norm_num",
        "tactics" => ["norm_num"]
      }

      assert {:ok, result} = Lean4Executor.execute(input, %{})
      assert result["proof_valid"] == true
    end

    test "proves trivial theorem True" do
      input = %{
        "operation" => "prove_theorem",
        "theorem" => "True",
        "proof" => "trivial",
        "tactics" => ["trivial"]
      }

      assert {:ok, result} = Lean4Executor.execute(input, %{})
      assert result["proof_valid"] == true
      assert result["proof_steps"] == ["trivial"]
    end

    test "fails empty proof" do
      input = %{
        "operation" => "prove_theorem",
        "theorem" => "impossible",
        "proof" => "",
        "tactics" => []
      }

      assert {:ok, result} = Lean4Executor.execute(input, %{})
      assert result["proof_valid"] == false
      assert result["error"] == "Empty proof"
    end

    test "fails with invalid proof" do
      input = %{
        "operation" => "prove_theorem",
        "theorem" => "P \u2227 Q",
        "proof" => "sorry",
        "tactics" => ["sorry"]
      }

      assert {:ok, result} = Lean4Executor.execute(input, %{})
      assert result["proof_valid"] == false
    end

    test "parses string tactics" do
      input = %{
        "operation" => "prove_theorem",
        "theorem" => "2 + 2 = 4",
        "proof" => "by norm_num",
        "tactics" => "intro h; norm_num"
      }

      assert {:ok, result} = Lean4Executor.execute(input, %{})
      assert result["proof_valid"] == true
      assert not Enum.empty?(result["proof_steps"])
    end

    test "handles non-list non-string tactics" do
      input = %{
        "operation" => "prove_theorem",
        "theorem" => "2 + 2 = 4",
        "proof" => "by norm_num",
        "tactics" => 42
      }

      assert {:ok, result} = Lean4Executor.execute(input, %{})
      assert result["proof_valid"] == true
      assert result["proof_steps"] == []
    end
  end

  describe "execute/2 evaluate" do
    test "evaluates arithmetic expression 2 + 2" do
      input = %{
        "operation" => "evaluate",
        "expression" => "2 + 2",
        "environment" => %{}
      }

      assert {:ok, result} = Lean4Executor.execute(input, %{})
      assert result["operation"] == "evaluate"
      assert result["result"] == 4
      assert result["result_type"] == "Nat"
    end

    test "evaluates 1 + 1" do
      input = %{"operation" => "evaluate", "expression" => "1 + 1"}

      assert {:ok, result} = Lean4Executor.execute(input, %{})
      assert result["result"] == 2
    end

    test "evaluates True" do
      input = %{"operation" => "evaluate", "expression" => "True"}

      assert {:ok, result} = Lean4Executor.execute(input, %{})
      assert result["result"] == true
      assert result["result_type"] == "Bool"
    end

    test "evaluates False" do
      input = %{"operation" => "evaluate", "expression" => "False"}

      assert {:ok, result} = Lean4Executor.execute(input, %{})
      assert result["result"] == false
      assert result["result_type"] == "Bool"
    end

    test "evaluates empty list" do
      input = %{"operation" => "evaluate", "expression" => "[]"}

      assert {:ok, result} = Lean4Executor.execute(input, %{})
      assert result["result"] == []
      assert result["result_type"] == "List"
    end

    test "evaluates variable from environment" do
      input = %{
        "operation" => "evaluate",
        "expression" => "myVar",
        "environment" => %{"myVar" => "hello"}
      }

      assert {:ok, result} = Lean4Executor.execute(input, %{})
      assert result["result"] == "hello"
      assert result["result_type"] == "String"
    end

    test "fails for unknown identifier" do
      input = %{
        "operation" => "evaluate",
        "expression" => "undefined_var",
        "environment" => %{}
      }

      assert {:error, msg} = Lean4Executor.execute(input, %{})
      assert msg =~ "Evaluation failed"
    end
  end

  describe "execute/2 import" do
    test "imports Mathlib.Data.Nat.Basic" do
      input = %{
        "operation" => "import",
        "module" => "Mathlib.Data.Nat.Basic"
      }

      assert {:ok, result} = Lean4Executor.execute(input, %{})
      assert result["operation"] == "import"
      assert result["imported"] == true
      assert result["module"] == "Mathlib.Data.Nat.Basic"
      assert "Nat" in result["available_definitions"]
    end

    test "imports Mathlib.Logic.Basic" do
      input = %{
        "operation" => "import",
        "module" => "Mathlib.Logic.Basic"
      }

      assert {:ok, result} = Lean4Executor.execute(input, %{})
      assert "True" in result["available_definitions"]
      assert "False" in result["available_definitions"]
    end

    test "imports Init.Prelude" do
      input = %{
        "operation" => "import",
        "module" => "Init.Prelude"
      }

      assert {:ok, result} = Lean4Executor.execute(input, %{})
      assert "eq" in result["available_definitions"]
    end

    test "imports unknown module returns placeholder" do
      input = %{
        "operation" => "import",
        "module" => "Custom.Module"
      }

      assert {:ok, result} = Lean4Executor.execute(input, %{})
      assert result["imported"] == true
      assert "unknown_module" in result["available_definitions"]
    end

    test "imports with alias" do
      input = %{
        "operation" => "import",
        "module" => "Mathlib.Data.Nat.Basic",
        "alias" => "NatBasic"
      }

      assert {:ok, result} = Lean4Executor.execute(input, %{})
      assert result["alias"] == "NatBasic"
    end

    test "returns error when module is missing" do
      input = %{"operation" => "import"}

      assert {:error, msg} = Lean4Executor.execute(input, %{})
      assert msg =~ "module"
    end
  end

  describe "execute/2 unsupported operation" do
    test "returns error for unknown operation" do
      input = %{"operation" => "compile"}

      assert {:error, msg} = Lean4Executor.execute(input, %{})
      assert msg =~ "Unsupported Lean4 operation"
    end
  end

  describe "run_loop/1 message handling" do
    test "processes execute messages" do
      config = %{
        session_id: Ecto.UUID.generate(),
        config: %{},
        classification_level: "public"
      }

      pid = spawn(fn -> Lean4Executor.run_loop(config) end)

      execution = %{
        id: Ecto.UUID.generate(),
        input_data: %{
          "operation" => "evaluate",
          "expression" => "2 + 2",
          "environment" => %{}
        },
        reply_to: self()
      }

      send(pid, {:execute, execution})
      assert_receive {:execution_result, {:ok, result}}, 2000
      assert result["result"] == 4

      send(pid, :terminate)
      PrismaticLabs.TestHelpers.wait_until(fn -> not Process.alive?(pid) end, 2000)
    end

    test "handles execution errors and continues" do
      config = %{
        session_id: Ecto.UUID.generate(),
        config: %{},
        classification_level: "public"
      }

      pid = spawn(fn -> Lean4Executor.run_loop(config) end)

      # Send an operation that will fail
      execution = %{
        id: Ecto.UUID.generate(),
        input_data: %{
          "operation" => "evaluate",
          "expression" => "unknown_identifier",
          "environment" => %{}
        },
        reply_to: self()
      }

      send(pid, {:execute, execution})
      assert_receive {:execution_result, {:error, _}}, 2000
      assert Process.alive?(pid)

      send(pid, :terminate)
      PrismaticLabs.TestHelpers.wait_until(fn -> not Process.alive?(pid) end, 2000)
    end
  end
end
