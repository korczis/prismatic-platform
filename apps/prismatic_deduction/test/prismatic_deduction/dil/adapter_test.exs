defmodule PrismaticDeduction.DIL.AdapterTest do
  use ExUnit.Case, async: true

  alias PrismaticDeduction.DIL.Adapter
  alias PrismaticDeduction.{Findings, Graph, Claim}

  describe "to_dil_format/2" do
    test "converts empty findings to DIL format" do
      findings = Findings.empty()
      dil = Adapter.to_dil_format(findings)

      assert is_map(dil)
      assert dil.protocol_version == "1.0.0"
      assert dil.source == "prismatic_deduction"
      assert is_list(dil.decision_events)
      assert is_list(dil.integrity_constraints)
    end

    test "includes metadata by default" do
      findings = Findings.empty()
      dil = Adapter.to_dil_format(findings)

      assert Map.has_key?(dil, :metadata)
      assert dil.metadata.findings_summary.total_contradictions == 0
    end

    test "excludes metadata when disabled" do
      findings = Findings.empty()
      dil = Adapter.to_dil_format(findings, include_metadata: false)

      refute Map.has_key?(dil, :metadata)
    end

    test "includes audit trail by default" do
      findings = Findings.empty()
      dil = Adapter.to_dil_format(findings)

      assert Map.has_key?(dil, :audit_trail)
      assert Map.has_key?(dil.audit_trail, :created_at)
    end

    test "generates decision events from contradictions" do
      findings = %Findings{
        contradictions: [
          %{
            type: :direct_contradiction,
            source_id: "c1",
            target_id: "c2",
            reason: "Test",
            severity: 0.8,
            rule: "R2",
            relation: %{},
            meta: %{dil_integration_hook: true}
          }
        ],
        missing_requirements: [],
        implied_missing: [],
        notes: [],
        meta: %{}
      }

      dil = Adapter.to_dil_format(findings)

      assert length(dil.decision_events) == 1
      [event] = dil.decision_events
      assert event.event_type == :contradiction_detected
      assert event.verification_status == :failed
    end

    test "generates integrity constraints from gaps" do
      findings = %Findings{
        contradictions: [],
        missing_requirements: [
          %{
            type: :missing_requirement,
            source_id: "c1",
            missing_id: "c2",
            reason: "Test",
            severity: 0.5,
            rule: "R3",
            relation: %{},
            meta: %{mycelial_growth_hint: true}
          }
        ],
        implied_missing: [],
        notes: [],
        meta: %{}
      }

      dil = Adapter.to_dil_format(findings)

      assert length(dil.integrity_constraints) == 1
      [constraint] = dil.integrity_constraints
      assert constraint.constraint_type == :existence_required
    end

    test "respects severity threshold" do
      findings = %Findings{
        contradictions: [
          %{
            type: :direct_contradiction,
            source_id: "c1",
            target_id: "c2",
            reason: "Low severity",
            severity: 0.3,
            rule: "R2",
            relation: %{},
            meta: %{}
          },
          %{
            type: :direct_contradiction,
            source_id: "c3",
            target_id: "c4",
            reason: "High severity",
            severity: 0.9,
            rule: "R2",
            relation: %{},
            meta: %{}
          }
        ],
        missing_requirements: [],
        implied_missing: [],
        notes: [],
        meta: %{}
      }

      dil = Adapter.to_dil_format(findings, severity_threshold: 0.5)

      assert length(dil.decision_events) == 1
    end

    test "uses custom namespace" do
      findings = Findings.empty()
      dil = Adapter.to_dil_format(findings, namespace: "custom_namespace")

      assert dil.namespace == "custom_namespace"
    end
  end

  describe "constraint_to_relation/1" do
    test "converts requires constraint to relation" do
      constraint = %{
        constraint_type: :requires,
        source_id: "c1",
        target_id: "c2",
        weight: 0.9
      }

      {:ok, relation} = Adapter.constraint_to_relation(constraint)

      assert relation.type == :requires
      assert relation.from_id == "c1"
      assert relation.to_id == "c2"
      assert relation.weight == 0.9
    end

    test "converts implies constraint to relation" do
      constraint = %{
        constraint_type: :implies,
        source_id: "a",
        target_id: "b"
      }

      {:ok, relation} = Adapter.constraint_to_relation(constraint)

      assert relation.type == :implies
    end

    test "returns error for invalid constraint" do
      assert {:error, :invalid_constraint_format} =
               Adapter.constraint_to_relation(%{invalid: true})
    end
  end

  describe "event_to_claim/1" do
    test "converts event to claim" do
      event = %{
        event_id: "e1",
        subject: :alice,
        predicate: :status,
        object: :active,
        confidence: 0.95
      }

      {:ok, claim} = Adapter.event_to_claim(event)

      assert claim.id == "e1"
      assert claim.subject == :alice
      assert claim.predicate == :status
      assert claim.object == :active
      assert claim.confidence == 0.95
    end

    test "uses default confidence when not provided" do
      event = %{
        event_id: "e1",
        subject: :test,
        predicate: :value,
        object: 1
      }

      {:ok, claim} = Adapter.event_to_claim(event)

      assert claim.confidence == 1.0
    end

    test "returns error for invalid event" do
      assert {:error, :invalid_event_format} = Adapter.event_to_claim(%{invalid: true})
    end
  end

  describe "import_dil_data/2" do
    test "imports empty DIL data" do
      graph = Graph.new()
      dil_data = %{events: [], constraints: []}

      {:ok, updated_graph} = Adapter.import_dil_data(graph, dil_data)

      assert Graph.claim_count(updated_graph) == 0
    end

    test "imports events as claims" do
      graph = Graph.new()

      dil_data = %{
        events: [
          %{event_id: "e1", subject: :test, predicate: :value, object: 1}
        ],
        constraints: []
      }

      {:ok, updated_graph} = Adapter.import_dil_data(graph, dil_data)

      assert Graph.claim_count(updated_graph) == 1
      assert Graph.has_claim?(updated_graph, "e1")
    end

    test "imports constraints as relations" do
      {:ok, claim1} = Claim.new(%{id: "c1", subject: :a, predicate: :p, object: 1})
      {:ok, claim2} = Claim.new(%{id: "c2", subject: :b, predicate: :p, object: 2})

      graph =
        Graph.new()
        |> Graph.put_claim(claim1)
        |> Graph.put_claim(claim2)

      dil_data = %{
        events: [],
        constraints: [
          %{constraint_type: :requires, source_id: "c1", target_id: "c2"}
        ]
      }

      {:ok, updated_graph} = Adapter.import_dil_data(graph, dil_data)

      assert Graph.relation_count(updated_graph) == 1
    end

    test "handles invalid events gracefully" do
      graph = Graph.new()

      dil_data = %{
        events: [%{invalid: true}],
        constraints: []
      }

      {:ok, updated_graph} = Adapter.import_dil_data(graph, dil_data)

      assert Graph.claim_count(updated_graph) == 0
    end
  end

  describe "generate_verification_report/2" do
    test "generates report for empty findings" do
      findings = Findings.empty()
      report = Adapter.generate_verification_report(findings)

      assert is_map(report)
      assert Map.has_key?(report, :report_id)
      assert Map.has_key?(report, :summary)
      assert report.summary.status == :passed
    end

    test "reports critical status for high severity contradictions" do
      findings = %Findings{
        contradictions: [
          %{
            type: :direct_contradiction,
            source_id: "c1",
            target_id: "c2",
            reason: "Critical",
            severity: 0.9,
            rule: "R2",
            relation: %{},
            meta: %{}
          }
        ],
        missing_requirements: [],
        implied_missing: [],
        notes: [],
        meta: %{}
      }

      report = Adapter.generate_verification_report(findings)

      assert report.summary.status == :critical
      assert report.summary.critical_issues == 1
    end

    test "includes recommendations" do
      findings = %Findings{
        contradictions: [
          %{
            type: :direct_contradiction,
            source_id: "c1",
            target_id: "c2",
            reason: "Test",
            severity: 0.5,
            rule: "R2",
            relation: %{},
            meta: %{lean_proof_hook: true}
          }
        ],
        missing_requirements: [],
        implied_missing: [],
        notes: [],
        meta: %{}
      }

      report = Adapter.generate_verification_report(findings)

      assert is_list(report.recommendations)
      assert length(report.recommendations) > 0
    end

    test "uses custom session ID" do
      findings = Findings.empty()
      report = Adapter.generate_verification_report(findings, session_id: "my_session")

      assert report.session_id == "my_session"
    end
  end

  describe "validate_dil_format/1" do
    test "validates correct format" do
      assert {:ok, :valid} = Adapter.validate_dil_format(%{events: [], constraints: []})
    end

    test "accepts empty map" do
      assert {:ok, :valid} = Adapter.validate_dil_format(%{})
    end

    test "rejects invalid events type" do
      assert {:error, :events_must_be_list} = Adapter.validate_dil_format(%{events: "invalid"})
    end

    test "rejects invalid constraints type" do
      assert {:error, :constraints_must_be_list} =
               Adapter.validate_dil_format(%{constraints: "invalid"})
    end

    test "rejects non-map input" do
      assert {:error, :invalid_format} = Adapter.validate_dil_format("not a map")
    end
  end
end
