defmodule Prismatic.DecisionBridgeTest do
  use ExUnit.Case, async: false

  alias Prismatic.DecisionBridge

  describe "from_osint/2" do
    test "produces decision from signals" do
      ctx = %{
        id: "session-123",
        identifier: "test@example.com",
        investigation_type: :email
      }

      export_data = %{
        signals: [
          %{
            id: "sig-1",
            category: :breach,
            description: "Email found in data breach",
            score: 0.8,
            source: "haveibeenpwned",
            created_at: DateTime.utc_now()
          },
          %{
            id: "sig-2",
            category: :reputation,
            description: "Domain has clean reputation",
            score: 0.2,
            source: "domain_check",
            created_at: DateTime.utc_now()
          }
        ],
        artifacts: [
          %{
            "type" => "osint_data",
            "source" => "haveibeenpwned",
            "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601()
          }
        ]
      }

      assert {:ok, decision} = DecisionBridge.from_osint(ctx, export_data)
      assert decision.status == :decided
      assert is_float(decision.confidence)
      assert decision.confidence >= 0.0 and decision.confidence <= 1.0
      assert decision.selected != nil
      assert is_binary(decision.selected.label)
      assert is_list(decision.reasoning_trace)
      assert is_map(decision.evidence_summary)
      assert decision.evidence_summary.total_items == 3
    end

    test "returns empty decision when no signals or artifacts" do
      ctx = %{id: "session-empty", identifier: "clean@example.com"}
      export_data = %{signals: [], artifacts: []}

      assert {:ok, decision} = DecisionBridge.from_osint(ctx, export_data)
      assert decision.status == :no_evidence
      assert decision.confidence == 0.0
    end

    test "handles missing signal fields gracefully" do
      ctx = %{id: "session-partial", identifier: "x@test.com", investigation_type: :email}

      export_data = %{
        signals: [%{id: "sig-min", score: 0.6}],
        artifacts: []
      }

      assert {:ok, decision} = DecisionBridge.from_osint(ctx, export_data)
      assert decision.status == :decided
    end
  end

  describe "from_dd/3" do
    test "produces decision from DD findings" do
      findings = [
        %{
          id: "f-1",
          title: "ARES registration found",
          risk_level: :low,
          confidence: 0.9,
          source_id: "ares",
          inserted_at: DateTime.utc_now()
        },
        %{
          id: "f-2",
          title: "Active insolvency proceedings",
          risk_level: :critical,
          confidence: 0.95,
          source_id: "isir",
          inserted_at: DateTime.utc_now()
        }
      ]

      assert {:ok, decision} =
               DecisionBridge.from_dd(
                 "case-456",
                 findings,
                 subject_name: "Acme s.r.o.",
                 entity_type: :company,
                 sources_used: ["ares", "isir"]
               )

      assert decision.status == :decided
      assert is_float(decision.confidence)
      assert decision.selected != nil
      assert decision.evidence_summary.total_items == 2
    end

    test "returns empty decision for zero findings" do
      assert {:ok, decision} = DecisionBridge.from_dd("case-empty", [])
      assert decision.status == :no_evidence
    end
  end

  describe "from_investigation/3" do
    test "produces decision from IR results" do
      ir_results = [
        %{
          id: "ir-1",
          agent_id: "risk-intelligence-commander",
          result_type: :analysis,
          confidence_score: 0.85,
          timestamp: DateTime.utc_now()
        },
        %{
          id: "ir-2",
          agent_id: "email-intelligence-specialist",
          result_type: :osint_data,
          confidence_score: 0.90,
          timestamp: DateTime.utc_now()
        }
      ]

      report_data = %{
        confidence_score: 0.87,
        risk_assessment: %{level: :medium}
      }

      assert {:ok, decision} =
               DecisionBridge.from_investigation("run-789", ir_results, report_data)

      assert decision.status == :decided
      assert decision.evidence_summary.total_items == 2
    end

    test "returns empty decision for no IR results" do
      assert {:ok, decision} = DecisionBridge.from_investigation("run-empty", [], %{})
      assert decision.status == :no_evidence
    end
  end
end
