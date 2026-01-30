defmodule PrismaticSuppressionTest do
  use ExUnit.Case, async: true

  describe "version/0" do
    test "returns a map with version string" do
      result = PrismaticSuppression.version()
      assert is_map(result)
      assert result.version == "0.1.0"
    end

    test "reports research_only mode" do
      result = PrismaticSuppression.version()
      assert result.mode == :research_only
    end

    test "includes all capability atoms" do
      result = PrismaticSuppression.version()
      assert :suppression_detection in result.capabilities
      assert :suppression_modeling in result.capabilities
      assert :plurality_analysis in result.capabilities
      assert :normalization_detection in result.capabilities
      assert :visibility_auditing in result.capabilities
    end

    test "includes ethics_version as a string" do
      result = PrismaticSuppression.version()
      assert is_binary(result.ethics_version)
    end

    test "includes operational constraints" do
      result = PrismaticSuppression.version()
      assert :read_only in result.operational_constraints
      assert :audit_required in result.operational_constraints
      assert :no_actual_suppression in result.operational_constraints
      assert :research_context_mandatory in result.operational_constraints
    end
  end

  describe "supported_suppression_types/0" do
    test "returns a list of atoms" do
      types = PrismaticSuppression.supported_suppression_types()
      assert is_list(types)
      assert Enum.all?(types, &is_atom/1)
    end

    test "contains all eight known suppression types" do
      types = PrismaticSuppression.supported_suppression_types()

      assert :visibility_reduction in types
      assert :alternative_hiding in types
      assert :narrative_monopoly in types
      assert :bifurcation_erasure in types
      assert :plurality_collapse in types
      assert :normalization_pressure in types
      assert :overton_manipulation in types
      assert :consensus_manufacturing in types
    end

    test "returns exactly eight types" do
      types = PrismaticSuppression.supported_suppression_types()
      assert length(types) == 8
    end

    test "returns consistent results on repeated calls" do
      first = PrismaticSuppression.supported_suppression_types()
      second = PrismaticSuppression.supported_suppression_types()
      assert first == second
    end
  end
end
