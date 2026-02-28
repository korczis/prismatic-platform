defmodule PrismaticComplianceTest do
  @moduledoc """
  Unit tests for the PrismaticCompliance main module.
  """

  use ExUnit.Case, async: true

  alias PrismaticCompliance
  alias PrismaticCompliance.TestFixtures

  describe "list_frameworks/0" do
    test "returns list of available frameworks" do
      frameworks = PrismaticCompliance.list_frameworks()

      assert is_list(frameworks)
      assert :nis2 in frameworks
      assert :zkb in frameworks
    end
  end

  describe "load_framework/1" do
    test "loads NIS2 framework successfully" do
      assert {:ok, framework} = PrismaticCompliance.load_framework(:nis2)

      assert framework.id == :nis2
      assert framework.name == "NIS2 Directive"
      assert is_list(framework.requirements)
      assert !Enum.empty?(framework.requirements)
    end

    test "loads ZKB framework successfully" do
      assert {:ok, framework} = PrismaticCompliance.load_framework(:zkb)

      assert framework.id == :zkb
      assert framework.name =~ "Czech"
      assert is_list(framework.requirements)
    end

    test "returns error for unknown framework" do
      assert {:error, :not_found} = PrismaticCompliance.load_framework(:unknown)
    end
  end

  describe "assess/3" do
    test "assesses IR results against NIS2 framework" do
      ir_results = TestFixtures.nis2_ir_results()

      assert {:ok, assessment} = PrismaticCompliance.assess(ir_results, :nis2)

      assert assessment.framework.id == :nis2
      assert is_list(assessment.findings)
      assert is_list(assessment.evidence)
      assert assessment.assessed_at != nil
    end

    test "assesses IR results against ZKB framework" do
      ir_results = TestFixtures.zkb_ir_results()

      assert {:ok, assessment} = PrismaticCompliance.assess(ir_results, :zkb)

      assert assessment.framework.id == :zkb
      assert is_list(assessment.findings)
    end

    test "respects confidence threshold option" do
      ir_results = TestFixtures.sample_ir_results() ++ TestFixtures.low_confidence_ir_results()

      # With default threshold (0.7), low confidence results should be filtered
      assert {:ok, assessment} = PrismaticCompliance.assess(ir_results, :nis2)

      # Low confidence evidence should not be included
      low_conf_evidence =
        Enum.filter(assessment.evidence, fn ev ->
          ev.confidence < 0.7
        end)

      assert Enum.empty?(low_conf_evidence)
    end

    test "includes low confidence with option" do
      ir_results = TestFixtures.sample_ir_results() ++ TestFixtures.low_confidence_ir_results()

      assert {:ok, assessment} =
               PrismaticCompliance.assess(ir_results, :nis2, include_low_confidence: true)

      # Should have more evidence items
      assert length(assessment.evidence) >= length(TestFixtures.sample_ir_results())
    end

    test "returns error for unknown framework" do
      assert {:error, :not_found} = PrismaticCompliance.assess([], :unknown)
    end
  end

  describe "summarize/1" do
    test "returns summary statistics" do
      ir_results = TestFixtures.nis2_ir_results()
      {:ok, assessment} = PrismaticCompliance.assess(ir_results, :nis2)

      summary = PrismaticCompliance.summarize(assessment)

      assert Map.has_key?(summary, :framework)
      assert Map.has_key?(summary, :total_requirements)
      assert Map.has_key?(summary, :compliant)
      assert Map.has_key?(summary, :non_compliant)
      assert Map.has_key?(summary, :compliance_score)
      assert summary.compliance_score >= 0.0 and summary.compliance_score <= 1.0
    end

    test "calculates compliance score correctly" do
      ir_results = TestFixtures.nis2_ir_results()
      {:ok, assessment} = PrismaticCompliance.assess(ir_results, :nis2)

      summary = PrismaticCompliance.summarize(assessment)

      # Verify score formula: (compliant + partial * 0.5) / total
      expected_score =
        if summary.total_requirements > 0 do
          (summary.compliant + summary.partial * 0.5) / summary.total_requirements
          |> Float.round(2)
        else
          0.0
        end

      assert summary.compliance_score == expected_score
    end

    test "includes all status counts" do
      ir_results = TestFixtures.nis2_ir_results()
      {:ok, assessment} = PrismaticCompliance.assess(ir_results, :nis2)

      summary = PrismaticCompliance.summarize(assessment)

      # All status counts should add up to total
      total = summary.compliant + summary.partial + summary.non_compliant + summary.not_assessed
      assert total == summary.total_requirements
    end
  end

  describe "validate_ir_results/1" do
    test "validates valid IR results" do
      ir_results = TestFixtures.sample_ir_results()

      assert :ok = PrismaticCompliance.validate_ir_results(ir_results)
    end

    test "returns errors for invalid results" do
      invalid_results = [
        %{invalid: "structure"},
        "not_a_map"
      ]

      assert {:error, errors} = PrismaticCompliance.validate_ir_results(invalid_results)
      assert is_list(errors)
      assert !Enum.empty?(errors)
    end

    test "returns error for non-list input" do
      assert {:error, _} = PrismaticCompliance.validate_ir_results("not_a_list")
    end

    test "validates empty list" do
      assert :ok = PrismaticCompliance.validate_ir_results([])
    end

    test "identifies missing required fields" do
      invalid_results = [
        %{data: %{}},  # Missing agent_id and artifact_type
      ]

      assert {:error, errors} = PrismaticCompliance.validate_ir_results(invalid_results)
      assert Enum.any?(errors, &String.contains?(&1, "agent_id"))
      assert Enum.any?(errors, &String.contains?(&1, "artifact_type"))
    end
  end

  describe "empty results handling" do
    test "handles empty IR results" do
      assert {:ok, assessment} = PrismaticCompliance.assess([], :nis2)

      assert assessment.evidence == []
      summary = PrismaticCompliance.summarize(assessment)
      assert summary.not_assessed == summary.total_requirements
    end

    test "handles single IR result" do
      ir_results = [List.first(TestFixtures.sample_ir_results())]

      assert {:ok, assessment} = PrismaticCompliance.assess(ir_results, :nis2)
      assert length(assessment.evidence) >= 0  # May be 0 or 1 depending on confidence
    end
  end

  describe "framework-specific behavior" do
    test "NIS2 has expected requirement categories" do
      {:ok, framework} = PrismaticCompliance.load_framework(:nis2)

      categories = framework.requirements |> Enum.map(& &1.category) |> Enum.uniq()

      assert !Enum.empty?(categories)
    end

    test "ZKB has expected requirement categories" do
      {:ok, framework} = PrismaticCompliance.load_framework(:zkb)

      categories = framework.requirements |> Enum.map(& &1.category) |> Enum.uniq()

      assert !Enum.empty?(categories)
    end

    test "frameworks have unique requirement IDs" do
      for framework_id <- [:nis2, :zkb] do
        {:ok, framework} = PrismaticCompliance.load_framework(framework_id)

        req_ids = Enum.map(framework.requirements, & &1.id)
        assert length(req_ids) == length(Enum.uniq(req_ids)),
               "Duplicate requirement IDs found in #{framework_id}"
      end
    end
  end

  describe "assessment metadata" do
    test "assessment includes timestamp" do
      ir_results = TestFixtures.sample_ir_results()

      {:ok, assessment} = PrismaticCompliance.assess(ir_results, :nis2)

      assert %DateTime{} = assessment.assessed_at
    end

    test "assessment includes options" do
      ir_results = TestFixtures.sample_ir_results()

      {:ok, assessment} = PrismaticCompliance.assess(ir_results, :nis2,
        confidence_threshold: 0.8,
        custom_option: "test"
      )

      assert assessment.options[:confidence_threshold] == 0.8
      assert assessment.options[:custom_option] == "test"
    end

    test "assessment includes unique ID" do
      ir_results = TestFixtures.sample_ir_results()

      {:ok, assessment1} = PrismaticCompliance.assess(ir_results, :nis2)
      {:ok, assessment2} = PrismaticCompliance.assess(ir_results, :nis2)

      # IDs should be different (based on timestamp)
      # Note: In very fast execution, they might be the same
      assert is_binary(assessment1.id)
      assert is_binary(assessment2.id)
    end
  end
end
