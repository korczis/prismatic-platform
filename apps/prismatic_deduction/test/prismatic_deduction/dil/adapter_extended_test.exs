defmodule PrismaticDeduction.DIL.AdapterExtendedTest do
  @moduledoc """
  Extended tests for DIL.Adapter to achieve higher coverage.

  Covers:
  - implied_missing to integrity constraints conversion
  - Import error handling paths
  - Additional verification report scenarios
  """
  use ExUnit.Case, async: true

  alias PrismaticDeduction.DIL.Adapter
  alias PrismaticDeduction.{Claim, Findings, Graph}

  describe "to_dil_format/2 with implied_missing" do
    test "generates integrity constraints from implied_missing" do
      findings = %Findings{
        contradictions: [],
        missing_requirements: [],
        implied_missing: [
          %{
            type: :implied_missing,
            source_id: "src1",
            missing_id: "missing1",
            reason: "Implied dependency missing",
            severity: 0.6,
            rule: "R4",
            relation: %{},
            meta: %{growth_hint: "expand"}
          }
        ],
        notes: [],
        meta: %{}
      }

      dil = Adapter.to_dil_format(findings)

      assert length(dil.integrity_constraints) == 1
      [constraint] = dil.integrity_constraints
      # implied_missing maps to :existence_implied
      assert constraint.constraint_type == :existence_implied
    end

    test "combines missing_requirements and implied_missing" do
      findings = %Findings{
        contradictions: [],
        missing_requirements: [
          %{
            type: :missing_requirement,
            source_id: "r1",
            missing_id: "m1",
            reason: "Required missing",
            severity: 0.7,
            rule: "R3",
            relation: %{},
            meta: %{}
          }
        ],
        implied_missing: [
          %{
            type: :implied_missing,
            source_id: "i1",
            missing_id: "im1",
            reason: "Implied missing",
            severity: 0.5,
            rule: "R4",
            relation: %{},
            meta: %{}
          }
        ],
        notes: [],
        meta: %{}
      }

      dil = Adapter.to_dil_format(findings)

      # Both should become integrity constraints
      assert length(dil.integrity_constraints) == 2
    end

    test "filters implied_missing by severity threshold" do
      findings = %Findings{
        contradictions: [],
        missing_requirements: [],
        implied_missing: [
          %{
            type: :implied_missing,
            source_id: "low1",
            missing_id: "low_m1",
            reason: "Low severity",
            severity: 0.2,
            rule: "R4",
            relation: %{},
            meta: %{}
          },
          %{
            type: :implied_missing,
            source_id: "high1",
            missing_id: "high_m1",
            reason: "High severity",
            severity: 0.8,
            rule: "R4",
            relation: %{},
            meta: %{}
          }
        ],
        notes: [],
        meta: %{}
      }

      dil = Adapter.to_dil_format(findings, severity_threshold: 0.5)

      # Only high severity should pass
      assert length(dil.integrity_constraints) == 1
    end
  end

  describe "import_dil_data/2 error handling" do
    test "handles invalid constraints gracefully" do
      {:ok, claim1} = Claim.new(%{id: "c1", subject: :a, predicate: :p, object: 1})
      graph = Graph.new() |> Graph.put_claim(claim1)

      dil_data = %{
        events: [],
        constraints: [
          %{invalid: true},
          %{constraint_type: :requires, source_id: "c1", target_id: "nonexistent"}
        ]
      }

      # Should not crash, skips invalid constraints
      {:ok, updated_graph} = Adapter.import_dil_data(graph, dil_data)
      assert is_struct(updated_graph, Graph)
    end

    test "handles mixed valid and invalid events" do
      graph = Graph.new()

      dil_data = %{
        events: [
          %{event_id: "e1", subject: :test, predicate: :value, object: 1},
          %{invalid: true},
          %{event_id: "e2", subject: :test2, predicate: :value2, object: 2}
        ],
        constraints: []
      }

      {:ok, updated_graph} = Adapter.import_dil_data(graph, dil_data)

      # Should import valid events only
      assert Graph.claim_count(updated_graph) == 2
    end

    test "handles empty events and constraints" do
      graph = Graph.new()
      dil_data = %{}

      {:ok, updated_graph} = Adapter.import_dil_data(graph, dil_data)
      assert Graph.claim_count(updated_graph) == 0
    end
  end

  describe "generate_verification_report/2 additional scenarios" do
    test "reports failed status for medium severity contradiction" do
      # Any contradiction results in :critical (if severity >= 0.8) or :failed
      findings = %Findings{
        contradictions: [
          %{
            type: :implication_contradiction,
            source_id: "c1",
            target_id: "c2",
            reason: "Medium",
            severity: 0.6,
            rule: "R1",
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

      # Contradictions (non-critical) result in :failed status
      assert report.summary.status == :failed
      assert report.summary.total_issues >= 1
    end

    test "reports warning status for missing requirements only" do
      findings = %Findings{
        contradictions: [],
        missing_requirements: [
          %{
            type: :missing_requirement,
            source_id: "s1",
            missing_id: "m1",
            reason: "Missing",
            severity: 0.5,
            rule: "R3",
            relation: %{},
            meta: %{}
          }
        ],
        implied_missing: [],
        notes: [],
        meta: %{}
      }

      report = Adapter.generate_verification_report(findings)

      assert report.summary.status == :warning
    end

    test "reports info status for implied_missing only" do
      findings = %Findings{
        contradictions: [],
        missing_requirements: [],
        implied_missing: [
          %{
            type: :implied_missing,
            source_id: "i1",
            missing_id: "im1",
            reason: "Implied",
            severity: 0.4,
            rule: "R4",
            relation: %{},
            meta: %{}
          }
        ],
        notes: [],
        meta: %{}
      }

      report = Adapter.generate_verification_report(findings)

      assert report.summary.status == :info
    end

    test "includes all findings in details" do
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
            meta: %{}
          }
        ],
        missing_requirements: [
          %{
            type: :missing_requirement,
            source_id: "s1",
            missing_id: "m1",
            reason: "Missing",
            severity: 0.5,
            rule: "R3",
            relation: %{},
            meta: %{}
          }
        ],
        implied_missing: [
          %{
            type: :implied_missing,
            source_id: "i1",
            missing_id: "im1",
            reason: "Implied",
            severity: 0.4,
            rule: "R4",
            relation: %{},
            meta: %{}
          }
        ],
        notes: ["Test note"],
        meta: %{custom: "value"}
      }

      report = Adapter.generate_verification_report(findings)

      # Check report structure
      assert Map.has_key?(report, :contradictions)
      assert Map.has_key?(report, :missing_requirements)
      assert report.summary.total_issues >= 3
    end

    test "generates recommendations for missing requirements" do
      findings = %Findings{
        contradictions: [],
        missing_requirements: [
          %{
            type: :missing_requirement,
            source_id: "s1",
            missing_id: "m1",
            reason: "Critical missing",
            severity: 0.9,
            rule: "R3",
            relation: %{},
            meta: %{mycelial_growth_hint: "acquire_knowledge"}
          }
        ],
        implied_missing: [],
        notes: [],
        meta: %{}
      }

      report = Adapter.generate_verification_report(findings)

      assert is_list(report.recommendations)
    end
  end

  describe "constraint_to_relation/1 additional types" do
    test "converts supports constraint" do
      constraint = %{
        constraint_type: :supports,
        source_id: "c1",
        target_id: "c2",
        weight: 0.8
      }

      {:ok, relation} = Adapter.constraint_to_relation(constraint)

      assert relation.type == :supports
    end

    test "converts contradicts constraint" do
      constraint = %{
        constraint_type: :contradicts,
        source_id: "c1",
        target_id: "c2"
      }

      {:ok, relation} = Adapter.constraint_to_relation(constraint)

      assert relation.type == :contradicts
    end

    test "unknown constraint type falls back to requires" do
      constraint = %{
        constraint_type: :unknown_type,
        source_id: "c1",
        target_id: "c2"
      }

      {:ok, relation} = Adapter.constraint_to_relation(constraint)

      # Unknown types default to :requires
      assert relation.type == :requires
    end

    test "uses default weight when not provided" do
      constraint = %{
        constraint_type: :requires,
        source_id: "c1",
        target_id: "c2"
      }

      {:ok, relation} = Adapter.constraint_to_relation(constraint)

      assert relation.weight == 1.0
    end

    test "preserves metadata in relation" do
      constraint = %{
        constraint_type: :implies,
        source_id: "c1",
        target_id: "c2",
        metadata: %{custom: "value"}
      }

      {:ok, relation} = Adapter.constraint_to_relation(constraint)

      assert relation.meta[:dil_source] == true
      assert relation.meta[:custom] == "value"
    end
  end

  describe "event_to_claim/1 with various data" do
    test "handles event with all optional fields" do
      event = %{
        event_id: "e1",
        subject: :test,
        predicate: :value,
        object: true,
        confidence: 0.9
      }

      {:ok, claim} = Adapter.event_to_claim(event)

      # Default polarity is :pos
      assert claim.polarity == :pos
      assert claim.confidence == 0.9
    end

    test "handles minimal event" do
      event = %{
        event_id: "e1",
        subject: :test,
        predicate: :value,
        object: 1
      }

      {:ok, claim} = Adapter.event_to_claim(event)

      # Default scope is :global
      assert claim.scope == :global
    end

    test "handles event with custom confidence" do
      event = %{
        event_id: "e1",
        subject: :test,
        predicate: :value,
        object: 1,
        confidence: 0.75
      }

      {:ok, claim} = Adapter.event_to_claim(event)

      assert claim.confidence == 0.75
    end
  end

  describe "to_dil_format/2 comprehensive" do
    test "generates complete DIL output with all finding types" do
      findings = %Findings{
        contradictions: [
          %{
            type: :direct_contradiction,
            source_id: "dc1",
            target_id: "dc2",
            reason: "Direct conflict",
            severity: 0.9,
            rule: "R2",
            relation: %{type: :contradicts},
            meta: %{dil_integration_hook: true}
          },
          %{
            type: :implication_contradiction,
            source_id: "ic1",
            target_id: "ic2",
            reason: "Implication conflict",
            severity: 0.7,
            rule: "R1",
            relation: %{type: :implies},
            meta: %{}
          }
        ],
        missing_requirements: [
          %{
            type: :missing_requirement,
            source_id: "mr1",
            missing_id: "mr_m1",
            reason: "Required missing",
            severity: 0.6,
            rule: "R3",
            relation: %{},
            meta: %{}
          }
        ],
        implied_missing: [
          %{
            type: :implied_missing,
            source_id: "im1",
            missing_id: "im_m1",
            reason: "Implied missing",
            severity: 0.5,
            rule: "R4",
            relation: %{},
            meta: %{}
          }
        ],
        notes: ["Analysis note 1", "Analysis note 2"],
        meta: %{session_id: "test123", analysis_version: "1.0"}
      }

      dil = Adapter.to_dil_format(findings, include_metadata: true)

      assert dil.protocol_version == "1.0.0"
      assert dil.source == "prismatic_deduction"
      assert length(dil.decision_events) == 2
      assert length(dil.integrity_constraints) == 2
      assert Map.has_key?(dil, :metadata)
      assert Map.has_key?(dil, :audit_trail)
    end

    test "respects all options" do
      findings = Findings.empty()

      dil =
        Adapter.to_dil_format(findings,
          namespace: "custom_ns",
          severity_threshold: 0.0,
          include_metadata: true,
          include_audit_trail: true
        )

      assert dil.namespace == "custom_ns"
      assert Map.has_key?(dil, :metadata)
      assert Map.has_key?(dil, :audit_trail)
    end
  end
end
