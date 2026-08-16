defmodule Prismatic.DecisionPipeline.Adapters.OsintBusinessFinancialTest do
  use ExUnit.Case, async: true

  alias Prismatic.Decision
  alias Prismatic.DecisionPipeline.Adapters.OsintBusinessFinancial

  defp osint_input(opts \\ []) do
    %{
      domain: :osint_business_financial,
      decision_case_id: Keyword.get(opts, :id, "case-osint-001"),
      company_profile: %{company_name: "Acme Corp"},
      risk_assessment:
        Keyword.get(opts, :risk, %{
          overall_score: 0.4,
          level: :medium,
          dimensions: %{
            sanctions: %{score: 0.0},
            jurisdiction: %{score: 0.3},
            ownership: %{score: 0.2},
            financial: %{score: 0.5},
            pep: %{score: 0.0},
            adverse_media: %{score: 0.1},
            aml_cft: %{score: 0.2}
          }
        }),
      sanctions_result: Keyword.get(opts, :sanctions, %{match: false, confidence: :high, screened_lists: [:ofac, :eu]}),
      ownership_chain: Keyword.get(opts, :ownership, %{ultimate_owners: [%{name: "John Doe"}]})
    }
  end

  describe "to_pipeline_input/1" do
    test "carries decision_case_id into context" do
      assert %{context: %{decision_case_id: "case-osint-001"}} =
               OsintBusinessFinancial.to_pipeline_input(osint_input())
    end

    test "produces signals from sanctions, dimensions, and ownership" do
      pipeline_input = OsintBusinessFinancial.to_pipeline_input(osint_input())

      categories = Enum.map(pipeline_input.signals, & &1.category) |> Enum.sort()
      assert :sanctions in categories
      assert :ownership in categories
      assert :financial in categories
    end
  end

  describe "build_signals/3" do
    test "sanctions match → refutes signal" do
      [signal | _] = OsintBusinessFinancial.build_signals(%{}, %{match: true, confidence: :high}, nil)
      assert signal.category == :sanctions
      assert signal.direction == :refutes
      assert signal.strength >= 0.8
    end

    test "sanctions clean → supports signal" do
      [signal] = OsintBusinessFinancial.build_signals(%{}, %{match: false, complete: true}, nil)
      assert signal.category == :sanctions
      assert signal.direction == :supports
    end

    # match: false has a third meaning: a candidate was collected but graded
    # below the auto-report bar. Reading that as clean turns an unjudged
    # transliteration variant or partial name into a green light — the same
    # defect as the outage case below, one band lower.
    test "candidate below the bar → refutes, and says a person must look" do
      [signal] =
        OsintBusinessFinancial.build_signals(
          %{},
          %{match: false, complete: true, review_required: true, candidates: 2},
          nil
        )

      assert signal.category == :sanctions

      assert signal.direction == :refutes,
             "an unreviewed candidate must not support proceeding"

      assert signal.summary =~ "review",
             "the signal has to say a person is required, not just carry a number"
    end

    # SanctionsScreener returns match: false both for "checked, nothing found"
    # and for "a list never answered". Treating the second as support for
    # proceeding turns a screening outage into a green light.
    test "incomplete screen → refutes, and names the lists that did not answer" do
      [signal] =
        OsintBusinessFinancial.build_signals(
          %{},
          %{match: false, complete: false, failed_lists: [:un, :eu]},
          nil
        )

      assert signal.category == :sanctions
      assert signal.direction == :refutes
      assert signal.hypothesis_id == :proceed
      assert signal.summary =~ "INCOMPLETE"
      assert signal.summary =~ "un"
      assert signal.summary =~ "eu"
    end

    test "a screen with no completeness information is still treated as clean" do
      # Callers predating the complete/failed_lists fields keep their behaviour;
      # only an explicit complete: false downgrades the signal.
      [signal] = OsintBusinessFinancial.build_signals(%{}, %{match: false}, nil)
      assert signal.direction == :supports
    end

    test "high-risk dimension → refutes signal" do
      risk = %{dimensions: %{sanctions: %{score: 0.9}}}
      signals = OsintBusinessFinancial.build_signals(risk, %{}, nil)
      sig = Enum.find(signals, &(&1.category == :sanctions))
      assert sig.direction == :refutes
      assert sig.strength == 0.9
    end

    test "no UBO data → refutes ownership signal" do
      signals = OsintBusinessFinancial.build_signals(%{}, %{}, %{ultimate_owners: []})
      sig = Enum.find(signals, &(&1.category == :ownership))
      assert sig.direction == :refutes
    end

    test "UBOs present → supports ownership signal" do
      signals =
        OsintBusinessFinancial.build_signals(%{}, %{}, %{ultimate_owners: [%{name: "J"}, %{name: "K"}]})

      sig = Enum.find(signals, &(&1.category == :ownership))
      assert sig.direction == :supports
    end
  end

  describe "score_via_pipeline/2" do
    test "returns ok with decision, scorecard, and recommendation" do
      assert {:ok, result} = OsintBusinessFinancial.score_via_pipeline(osint_input())

      assert %Decision{} = result.decision
      assert is_map(result.scorecard)
      assert is_map(result.recommendation)
    end

    test "scorecard contains canonical OSINT keys" do
      assert {:ok, %{scorecard: scorecard}} =
               OsintBusinessFinancial.score_via_pipeline(osint_input())

      keys = Map.keys(scorecard) |> Enum.sort()

      expected =
        ~w(confidence decision_case_id flags level overall_score top_drivers)a
        |> Enum.sort()

      assert keys == expected
    end

    test "recommendation has verdict and risk_level" do
      assert {:ok, %{recommendation: rec}} =
               OsintBusinessFinancial.score_via_pipeline(osint_input())

      assert is_binary(rec.verdict)
      assert rec.risk_level in ~w(low medium high critical)
      assert is_binary(rec.summary)
    end

    test "sanctions match drives the verdict to caution or halt" do
      input =
        osint_input(
          sanctions: %{match: true, confidence: :high, screened_lists: [:ofac]},
          risk: %{
            overall_score: 0.9,
            level: :critical,
            dimensions: %{
              sanctions: %{score: 1.0},
              jurisdiction: %{score: 0.8},
              ownership: %{score: 0.6},
              financial: %{score: 0.5},
              pep: %{score: 0.5},
              adverse_media: %{score: 0.5},
              aml_cft: %{score: 0.5}
            }
          },
          ownership: %{ultimate_owners: []}
        )

      assert {:ok, %{recommendation: rec}} = OsintBusinessFinancial.score_via_pipeline(input)
      assert rec.verdict in ~w(caution halt)
    end

    test "telemetry source is :osint_business_financial_adapter" do
      handler_id = "osint-source-#{System.unique_integer([:positive])}"
      test_pid = self()

      :telemetry.attach(
        handler_id,
        [:prismatic, :decision, :complete],
        fn _, _, metadata, _ -> send(test_pid, {:source, metadata.source}) end,
        nil
      )

      try do
        {:ok, _} = OsintBusinessFinancial.score_via_pipeline(osint_input())
        assert_received {:source, :osint_business_financial_adapter}
      after
        :telemetry.detach(handler_id)
      end
    end

    test "flags from risk_assessment propagate to scorecard" do
      input =
        osint_input(
          risk: %{
            dimensions: %{sanctions: %{score: 0.0}},
            flags: [
              %{severity: :critical, code: "SANCTIONS_MATCH"},
              %{severity: :warning, code: "NO_UBO_DATA"}
            ]
          }
        )

      assert {:ok, %{scorecard: scorecard}} = OsintBusinessFinancial.score_via_pipeline(input)
      assert "[critical] SANCTIONS_MATCH" in scorecard.flags
      assert "[warning] NO_UBO_DATA" in scorecard.flags
    end
  end
end
