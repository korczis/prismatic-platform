defmodule Prismatic.Investigations.ReportBuilderTest do
  # doctest  Prismatic.Investigations.ReportBuilder
  # (broken: %{...} placeholder in @doc)

  use Prismatic.DataCase, async: true

  alias Prismatic.Investigations
  alias Prismatic.Investigations.ReportBuilder

  describe "build_report/2" do
    test "builds report from mixed IRResults" do
      {:ok, case_record} = create_test_case()
      {:ok, run} = Investigations.start_epistemic_run(case_record)

      # Create diverse IR results
      osint_results = create_osint_results(run.id)
      analysis_results = create_analysis_results(run.id)
      all_results = osint_results ++ analysis_results

      assert {:ok, report_data} = ReportBuilder.build_report(run.id, all_results)

      # Verify report structure
      assert is_binary(report_data.summary)
      assert is_list(report_data.sections)
      assert is_list(report_data.sources)
      assert is_map(report_data.risk_assessment)
      assert is_list(report_data.evidence)
      assert is_map(report_data.metadata)
    end

    test "summary mentions artifact counts" do
      {:ok, case_record} = create_test_case()
      {:ok, run} = Investigations.start_epistemic_run(case_record)

      osint_results = create_osint_results(run.id, count: 3)
      analysis_results = create_analysis_results(run.id, count: 2)

      {:ok, report_data} = ReportBuilder.build_report(run.id, osint_results ++ analysis_results)

      assert String.contains?(report_data.summary, "3 data collection")
      assert String.contains?(report_data.summary, "2 analytical assessments")
    end

    test "generates sections for each agent type" do
      {:ok, case_record} = create_test_case()
      {:ok, run} = Investigations.start_epistemic_run(case_record)

      # Create results from specific agents
      results = [
        create_ir_result(run.id, "email_intelligence_specialist", :osint_data),
        create_ir_result(run.id, "osint_engines_specialist", :osint_data),
        create_ir_result(run.id, "risk_intelligence_commander", :analysis)
      ]

      {:ok, report_data} = ReportBuilder.build_report(run.id, results)

      # Verify sections created
      assert length(report_data.sections) == 3

      section_titles =
        report_data.sections
        |> Enum.map(& &1.title)

      assert "Email Intelligence Analysis" in section_titles
      assert "Open Source Intelligence Collection" in section_titles
      assert "Risk Assessment" in section_titles
    end

    test "extracts sources from IRResults" do
      {:ok, case_record} = create_test_case()
      {:ok, run} = Investigations.start_epistemic_run(case_record)

      results = create_osint_results(run.id, count: 3)

      {:ok, report_data} = ReportBuilder.build_report(run.id, results)

      # Verify sources extracted
      assert length(report_data.sources) == 3
      assert Enum.all?(report_data.sources, &is_map/1)
      assert Enum.all?(report_data.sources, &Map.has_key?(&1, :name))
      assert Enum.all?(report_data.sources, &Map.has_key?(&1, :confidence))
    end

    test "aggregates risk assessment from analysis results" do
      {:ok, case_record} = create_test_case()
      {:ok, run} = Investigations.start_epistemic_run(case_record)

      # Create risk analysis result
      risk_result =
        create_ir_result(run.id, "risk_intelligence_commander", :analysis, %{
          "risk_level" => "high",
          "risk_score" => 0.85,
          "risk_factors" => [
            %{"factor" => "data_breach", "severity" => "high"},
            %{"factor" => "public_exposure", "severity" => "medium"}
          ],
          "mitigation_strategies" => [
            %{"action" => "Enable 2FA"},
            %{"action" => "Monitor activity"}
          ]
        })

      {:ok, report_data} = ReportBuilder.build_report(run.id, [risk_result])

      # Verify risk assessment aggregated
      assert report_data.risk_assessment.overall_risk == "high"
      assert report_data.risk_assessment.risk_score == 0.85
      assert length(report_data.risk_assessment.factors) == 2
      assert "data_breach" in report_data.risk_assessment.factors
    end

    test "compiles evidence from high-confidence OSINT" do
      {:ok, case_record} = create_test_case()
      {:ok, run} = Investigations.start_epistemic_run(case_record)

      # Create high-confidence OSINT results
      high_confidence_results =
        Enum.map(1..3, fn i ->
          create_ir_result(run.id, "osint_agent_#{i}", :osint_data, %{}, confidence: 0.95)
        end)

      {:ok, report_data} = ReportBuilder.build_report(run.id, high_confidence_results)

      # Verify evidence compiled from high-confidence findings
      assert length(report_data.evidence) >= 3
      assert Enum.all?(report_data.evidence, &(&1.type == "osint_finding"))
    end

    test "calculates overall confidence score" do
      {:ok, case_record} = create_test_case()
      {:ok, run} = Investigations.start_epistemic_run(case_record)

      results = [
        create_ir_result(run.id, "agent1", :osint_data, %{}, confidence: 0.8),
        create_ir_result(run.id, "agent2", :osint_data, %{}, confidence: 0.9),
        create_ir_result(run.id, "agent3", :analysis, %{}, confidence: 0.7)
      ]

      {:ok, report_data} = ReportBuilder.build_report(run.id, results)

      # Average confidence: (0.8 + 0.9 + 0.7) / 3 = 0.8
      expected_confidence = 0.8
      assert_in_delta(report_data.metadata.confidence_score, expected_confidence, 0.01)
    end

    test "handles empty IRResults list" do
      {:ok, case_record} = create_test_case()
      {:ok, run} = Investigations.start_epistemic_run(case_record)

      {:ok, report_data} = ReportBuilder.build_report(run.id, [])

      assert is_binary(report_data.summary)
      assert report_data.sections == []
      assert report_data.sources == []
      assert report_data.risk_assessment == %{}
      assert report_data.evidence == []
    end

    test "Czech business section handles IČO identifiers" do
      {:ok, case_record} = create_test_case()
      {:ok, run} = Investigations.start_epistemic_run(case_record)

      business_result =
        create_ir_result(run.id, "czech_business_intelligence_specialist", :osint_data, %{
          "ico" => "12345678",
          "company_name" => "Test s.r.o.",
          "status" => "active"
        })

      {:ok, report_data} = ReportBuilder.build_report(run.id, [business_result])

      # Verify business section created
      business_section =
        Enum.find(report_data.sections, &(&1.title == "Business Intelligence - Czech Registry"))

      assert business_section
      assert String.contains?(business_section.content, "Test s.r.o.")
      assert String.contains?(business_section.content, "12345678")
    end
  end

  # Helper Functions

  defp create_test_case(attrs \\ %{}) do
    default_attrs = %{
      identifier: "test-#{System.unique_integer([:positive])}@example.com",
      identifier_type: :email,
      priority: :normal
    }

    Investigations.create_case(Map.merge(default_attrs, attrs))
  end

  defp create_osint_results(run_id, opts \\ []) do
    count = Keyword.get(opts, :count, 2)

    Enum.map(1..count, fn i ->
      create_ir_result(run_id, "osint_agent_#{i}", :osint_data, %{
        source: "test_source_#{i}",
        findings: ["finding_1", "finding_2"]
      })
    end)
  end

  defp create_analysis_results(run_id, opts \\ []) do
    count = Keyword.get(opts, :count, 2)

    Enum.map(1..count, fn i ->
      create_ir_result(run_id, "analysis_agent_#{i}", :analysis, %{
        analysis: "test analysis #{i}"
      })
    end)
  end

  defp create_ir_result(run_id, agent_id, artifact_type, data \\ %{}, opts \\ []) do
    confidence = Keyword.get(opts, :confidence, 0.85)

    {:ok, result} =
      Investigations.create_ir_result(%{
        run_id: run_id,
        agent_id: agent_id,
        artifact_type: artifact_type,
        confidence: confidence,
        data: data,
        source: "test"
      })

    result
  end
end
