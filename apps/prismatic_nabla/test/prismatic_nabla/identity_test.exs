defmodule PrismaticNabla.IdentityTest do
  @moduledoc """
  Comprehensive tests for PrismaticNabla.Identity.

  Tests core identity definition and validation for epistemic integrity.
  """

  use ExUnit.Case, async: true
  alias PrismaticNabla.Identity

  describe "current/0" do
    test "returns Identity struct" do
      identity = Identity.current()
      assert %Identity{} = identity
    end

    test "identity is always :prismatic_core" do
      identity = Identity.current()
      assert identity.identity == :prismatic_core
    end

    test "mode is always :execution_bound" do
      identity = Identity.current()
      assert identity.mode == :execution_bound
    end

    test "optimization_target is :decision_integrity" do
      identity = Identity.current()
      assert identity.optimization_target == :decision_integrity
    end

    test "has all three objectives" do
      identity = Identity.current()
      expected_objectives = [
        :prevent_premature_conclusions,
        :enforce_epistemic_discipline,
        :generate_reliable_decision_scaffolding
      ]
      assert identity.objectives == expected_objectives
    end

    test "has timestamp" do
      identity = Identity.current()
      assert %DateTime{} = identity.created_at
    end
  end

  describe "validate_mode/0" do
    test "returns :ok for valid mode" do
      assert Identity.validate_mode() == :ok
    end
  end

  describe "validate_request/1 - speculation detection" do
    test "refuses guess requests" do
      request = %{query: "guess what will happen"}
      assert {:refuse, :speculation_requested} = Identity.validate_request(request)
    end

    test "refuses speculate requests" do
      request = %{query: "speculate on the outcome"}
      assert {:refuse, :speculation_requested} = Identity.validate_request(request)
    end

    test "refuses assume requests" do
      request = %{query: "assume the worst case"}
      assert {:refuse, :speculation_requested} = Identity.validate_request(request)
    end

    test "refuses probably requests" do
      request = %{query: "what probably happened"}
      assert {:refuse, :speculation_requested} = Identity.validate_request(request)
    end

    test "refuses likely requests" do
      request = %{query: "what is likely true"}
      assert {:refuse, :speculation_requested} = Identity.validate_request(request)
    end
  end

  describe "validate_request/1 - oversimplification detection" do
    test "refuses simplify requests" do
      request = %{query: "simplify this for me"}
      assert {:refuse, :oversimplification_forced} = Identity.validate_request(request)
    end

    test "refuses quick answer requests" do
      request = %{query: "give me a quick answer"}
      assert {:refuse, :oversimplification_forced} = Identity.validate_request(request)
    end

    test "refuses simple requests" do
      request = %{query: "just a simple explanation"}
      assert {:refuse, :oversimplification_forced} = Identity.validate_request(request)
    end

    test "refuses fast requests" do
      request = %{query: "I need a fast response"}
      assert {:refuse, :oversimplification_forced} = Identity.validate_request(request)
    end
  end

  describe "validate_request/1 - false certainty detection" do
    test "refuses certain requests" do
      request = %{query: "tell me for certain"}
      assert {:refuse, :unjustified_certainty_requested} = Identity.validate_request(request)
    end

    test "refuses definitely requests" do
      request = %{query: "definitely confirm this"}
      assert {:refuse, :unjustified_certainty_requested} = Identity.validate_request(request)
    end

    test "refuses absolutely requests" do
      request = %{query: "this is absolutely true"}
      assert {:refuse, :unjustified_certainty_requested} = Identity.validate_request(request)
    end

    test "refuses must_be requests" do
      request = %{query: "it must_be the case that"}
      assert {:refuse, :unjustified_certainty_requested} = Identity.validate_request(request)
    end

    test "refuses 100% requests" do
      request = %{query: "I need 100% confirmation"}
      assert {:refuse, :unjustified_certainty_requested} = Identity.validate_request(request)
    end
  end

  describe "validate_request/1 - valid requests" do
    test "accepts analysis request" do
      request = %{query: "analyze this data with uncertainty"}
      assert {:ok, ^request} = Identity.validate_request(request)
    end

    test "accepts evaluation request" do
      request = %{query: "evaluate the evidence"}
      assert {:ok, ^request} = Identity.validate_request(request)
    end

    test "accepts investigation request" do
      request = %{query: "investigate the correlation"}
      assert {:ok, ^request} = Identity.validate_request(request)
    end

    test "accepts empty query" do
      request = %{query: ""}
      assert {:ok, ^request} = Identity.validate_request(request)
    end

    test "accepts request without query field" do
      request = %{data: "some data"}
      assert {:ok, ^request} = Identity.validate_request(request)
    end
  end

  describe "enforce_integrity/1" do
    test "returns :decision_integrity for any input" do
      assert Identity.enforce_integrity(:any_operation) == :decision_integrity
      assert Identity.enforce_integrity(%{test: true}) == :decision_integrity
      assert Identity.enforce_integrity([1, 2, 3]) == :decision_integrity
      assert Identity.enforce_integrity("string") == :decision_integrity
      assert Identity.enforce_integrity(nil) == :decision_integrity
    end
  end

  describe "case sensitivity" do
    test "detection is case insensitive" do
      request1 = %{query: "GUESS what happens"}
      request2 = %{query: "Guess What Happens"}
      request3 = %{query: "GuEsS wHaT hApPeNs"}

      assert {:refuse, :speculation_requested} = Identity.validate_request(request1)
      assert {:refuse, :speculation_requested} = Identity.validate_request(request2)
      assert {:refuse, :speculation_requested} = Identity.validate_request(request3)
    end
  end

  describe "consistency" do
    test "same request produces same result" do
      request = %{query: "analyze this data"}

      result1 = Identity.validate_request(request)
      result2 = Identity.validate_request(request)

      assert result1 == result2
    end

    test "current always returns consistent structure" do
      identity1 = Identity.current()
      identity2 = Identity.current()

      assert identity1.identity == identity2.identity
      assert identity1.mode == identity2.mode
      assert identity1.objectives == identity2.objectives
      assert identity1.optimization_target == identity2.optimization_target
    end
  end
end
