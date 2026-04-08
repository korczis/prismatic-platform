defmodule PrismaticDd.Core.HypothesisGeneratorTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias PrismaticDd.Core.HypothesisGenerator

  describe "generate/1" do
    test "generates at least 3 hypotheses for minimal input" do
      input = %{
        title: "Should we invest?",
        problem_statement: "Evaluate the opportunity",
        structured_data: %{},
        constraints: %{}
      }

      hypotheses = HypothesisGenerator.generate(input)

      assert length(hypotheses) >= 3
    end

    test "hypotheses have sequential ordinals starting at 1" do
      input = %{
        title: "Test decision",
        problem_statement: "Test problem",
        structured_data: %{},
        constraints: %{}
      }

      hypotheses = HypothesisGenerator.generate(input)
      ordinals = Enum.map(hypotheses, & &1.ordinal)

      assert ordinals == Enum.to_list(1..length(hypotheses))
    end

    test "each hypothesis has required fields" do
      input = %{
        title: "Test",
        problem_statement: "Test",
        structured_data: %{},
        constraints: %{}
      }

      for h <- HypothesisGenerator.generate(input) do
        assert is_integer(h.ordinal)
        assert is_binary(h.claim)
        assert is_binary(h.reasoning_summary)
        assert is_list(h.assumptions)
        assert is_list(h.supporting_signals)
        assert is_list(h.contradictory_signals)
      end
    end

    test "includes positive, alternative, and contrary hypotheses" do
      input = %{
        title: "Should we acquire X?",
        problem_statement: "Evaluate acquisition target",
        structured_data: %{},
        constraints: %{}
      }

      hypotheses = HypothesisGenerator.generate(input)
      claims = Enum.map(hypotheses, & &1.claim) |> Enum.join(" ")

      assert claims =~ "Proceed"
      assert claims =~ "Defer"
      assert claims =~ "Reject"
    end

    test "generates additional hypothesis when constraints are present" do
      input = %{
        title: "Investment decision",
        problem_statement: "Evaluate investment",
        structured_data: %{"revenue" => 1_000_000, "employees" => 50, "growth" => 0.15},
        constraints: %{"budget" => "limited"}
      }

      hypotheses = HypothesisGenerator.generate(input)

      assert length(hypotheses) >= 4
    end

    test "generates additional hypothesis for rich structured data" do
      input = %{
        title: "Complex decision",
        problem_statement: "Many data points",
        structured_data: %{"a" => 1, "b" => 2, "c" => 3, "d" => 4},
        constraints: %{}
      }

      hypotheses = HypothesisGenerator.generate(input)

      assert length(hypotheses) >= 4
    end

    test "is deterministic - same input produces same output" do
      input = %{
        title: "Determinism test",
        problem_statement: "Should produce identical results",
        structured_data: %{"key" => "value"},
        constraints: %{}
      }

      result1 = HypothesisGenerator.generate(input)
      result2 = HypothesisGenerator.generate(input)

      assert result1 == result2
    end

    test "handles nil fields gracefully" do
      input = %{
        title: nil,
        problem_statement: nil,
        structured_data: nil,
        constraints: nil
      }

      hypotheses = HypothesisGenerator.generate(input)

      assert length(hypotheses) >= 3
    end
  end
end
