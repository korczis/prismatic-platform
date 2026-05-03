defmodule Prismatic.DecisionPipeline.VerdictsTest do
  use ExUnit.Case, async: true
  doctest Prismatic.DecisionPipeline.Verdicts

  alias Prismatic.DecisionPipeline.Verdicts

  describe "all/0" do
    test "lists all canonical verdicts" do
      verdicts = Verdicts.all()
      assert is_list(verdicts)

      assert :proceed in verdicts
      assert :proceed_with_conditions in verdicts
      assert :caution in verdicts
      assert :escalate in verdicts
      assert :halt in verdicts
      assert :halt_due_to_error in verdicts
      assert :insufficient_input in verdicts
    end

    test "no duplicates" do
      verdicts = Verdicts.all()
      assert length(verdicts) == length(Enum.uniq(verdicts))
    end
  end

  describe "known?/1" do
    test "true for registered verdicts" do
      for v <- Verdicts.all(), do: assert(Verdicts.known?(v))
    end

    test "false for unregistered atoms" do
      refute Verdicts.known?(:make_it_so)
      refute Verdicts.known?(:bypass)
      refute Verdicts.known?(nil)
      refute Verdicts.known?("proceed")
    end
  end

  describe "to_string/1" do
    test "every registered verdict has a string mapping" do
      for v <- Verdicts.all() do
        s = Verdicts.to_string(v)
        assert is_binary(s)
        assert byte_size(s) > 0
      end
    end

    test "canonical mappings" do
      assert Verdicts.to_string(:proceed) == "proceed"
      assert Verdicts.to_string(:proceed_with_conditions) == "proceed_with_conditions"
      assert Verdicts.to_string(:caution) == "caution"
      assert Verdicts.to_string(:escalate) == "escalate"
      assert Verdicts.to_string(:halt) == "halt"
      assert Verdicts.to_string(:halt_due_to_error) == "halt_due_to_error"
      assert Verdicts.to_string(:insufficient_input) == "insufficient_input"
    end

    test "unknown atom falls through to Atom.to_string/1" do
      assert Verdicts.to_string(:custom_unknown) == "custom_unknown"
    end

    test "non-atom input is inspected" do
      assert Verdicts.to_string("already string") == "\"already string\""
      assert Verdicts.to_string(42) == "42"
    end
  end

  describe "severity/1" do
    test "severity is monotonic across the canonical band" do
      assert Verdicts.severity(:proceed) < Verdicts.severity(:proceed_with_conditions)
      assert Verdicts.severity(:proceed_with_conditions) < Verdicts.severity(:caution)
      assert Verdicts.severity(:caution) < Verdicts.severity(:escalate)
      assert Verdicts.severity(:escalate) < Verdicts.severity(:halt)
      assert Verdicts.severity(:halt) < Verdicts.severity(:halt_due_to_error)
      assert Verdicts.severity(:halt_due_to_error) <= Verdicts.severity(:insufficient_input)
    end

    test "every registered verdict has severity in [0, 100]" do
      for v <- Verdicts.all() do
        s = Verdicts.severity(v)
        assert is_integer(s)
        assert s >= 0
        assert s <= 100
      end
    end

    test "unknown verdict gets neutral severity 50" do
      assert Verdicts.severity(:make_it_so) == 50
      assert Verdicts.severity(:bypass) == 50
    end
  end
end
