defmodule AiAlignmentCoreTest do
  use ExUnit.Case, async: true

  alias PrismaticAiAlignmentCore.Traits

  describe "list_traits/0" do
    test "returns all 12 traits" do
      traits = PrismaticAiAlignmentCore.list_traits()
      assert length(traits) == 12
    end

    test "includes all core traits" do
      traits = PrismaticAiAlignmentCore.list_traits()
      assert Traits.Alignable in traits
      assert Traits.ValueAssessable in traits
      assert Traits.SafetyCheckable in traits
    end

    test "includes all analysis traits" do
      traits = PrismaticAiAlignmentCore.list_traits()
      assert Traits.Interpretable in traits
      assert Traits.Transparent in traits
      assert Traits.Measurable in traits
    end

    test "includes all evolution traits" do
      traits = PrismaticAiAlignmentCore.list_traits()
      assert Traits.Evolvable in traits
      assert Traits.Verifiable in traits
    end

    test "includes all integration traits" do
      traits = PrismaticAiAlignmentCore.list_traits()
      assert Traits.Mycelializable in traits
      assert Traits.EpistemicAware in traits
      assert Traits.Observable in traits
      assert Traits.Configurable in traits
    end
  end

  describe "validate_config/1" do
    test "accepts empty config" do
      assert {:ok, []} = PrismaticAiAlignmentCore.validate_config([])
    end

    test "accepts keyword list config" do
      assert {:ok, [timeout: 5000]} = PrismaticAiAlignmentCore.validate_config(timeout: 5000)
    end
  end

  describe "Traits grouping" do
    test "core/0 returns 3 core traits" do
      core = Traits.core()
      assert length(core) == 3
      assert Traits.Alignable in core
      assert Traits.ValueAssessable in core
      assert Traits.SafetyCheckable in core
    end

    test "analysis/0 returns 3 analysis traits" do
      analysis = Traits.analysis()
      assert length(analysis) == 3
      assert Traits.Interpretable in analysis
      assert Traits.Transparent in analysis
      assert Traits.Measurable in analysis
    end

    test "evolution/0 returns 2 evolution traits" do
      evolution = Traits.evolution()
      assert length(evolution) == 2
      assert Traits.Evolvable in evolution
      assert Traits.Verifiable in evolution
    end

    test "integration/0 returns 4 integration traits" do
      integration = Traits.integration()
      assert length(integration) == 4
      assert Traits.Mycelializable in integration
      assert Traits.EpistemicAware in integration
      assert Traits.Observable in integration
      assert Traits.Configurable in integration
    end

    test "all groups are disjoint and exhaustive" do
      all = Traits.all()
      grouped = Traits.core() ++ Traits.analysis() ++ Traits.evolution() ++ Traits.integration()
      assert Enum.sort(all) == Enum.sort(grouped)
      assert length(all) == length(grouped)
    end
  end
end
