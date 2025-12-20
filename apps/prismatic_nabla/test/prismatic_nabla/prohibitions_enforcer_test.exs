defmodule PrismaticNabla.ProhibitionsEnforcerTest do
  @moduledoc """
  Tests for ProhibitionsEnforcer - the final guard for epistemic integrity in NABLA.

  These tests ensure that all 7 absolute prohibitions are properly detected and enforced,
  protecting the system from internal corruption at the exit point.
  """

  use ExUnit.Case, async: true

  alias PrismaticNabla.ProhibitionsEnforcer

  # ===========================================================================
  # Test Fixtures
  # ===========================================================================

  defp valid_output do
    %{
      id: "output-123",
      generated_at: DateTime.utc_now(),
      entity_estimate: %{
        confidence_level: :medium,
        # Claims without subject are treated as generic claims supported by any evidence
        claims: []
      },
      signal_clusters: [
        %{
          modality: :textual,
          signals: [
            %{id: "s1", source: "web", modality: :textual, timestamp: DateTime.utc_now()},
            %{id: "s2", source: "email", modality: :textual, timestamp: DateTime.utc_now()}
          ]
        },
        %{
          modality: :behavioral,
          signals: [
            %{id: "s3", source: "logs", modality: :behavioral, timestamp: DateTime.utc_now()}
          ]
        }
      ],
      supporting_signals: [
        %{id: "s1", source: "web", modality: :textual, timestamp: DateTime.utc_now()},
        %{id: "s2", source: "email", modality: :textual, timestamp: DateTime.utc_now()},
        %{id: "s3", source: "logs", modality: :behavioral, timestamp: DateTime.utc_now()}
      ],
      contradictions: [],
      epistemic_state: %{current_state: :held, confidence_level: :medium},
      recommendation: :observe,
      confidence_boundaries: %{},
      absences_considered: []
    }
  end

  defp output_with_speculation do
    %{
      id: "spec-output",
      entity_estimate: %{
        confidence_level: :medium,
        # Claims about subjects with no matching evidence
        claims: [
          %{subject: "unknown_entity", type: :speculation}
        ]
      },
      # No evidence relates to "unknown_entity"
      supporting_signals: [
        %{id: "s1", source: "web", relates_to: "different_subject"},
        %{id: "s2", source: "api", relates_to: "another_subject"}
      ],
      contradictions: [],
      recommendation: :observe
    }
  end

  defp output_with_false_certainty do
    %{
      id: "certainty-output",
      entity_estimate: %{confidence_level: :high, claims: []},
      # Only 1 signal is insufficient to justify high confidence
      supporting_signals: [
        %{id: "s1", source: "web", modality: :textual}
      ],
      contradictions: [],
      # Not :engage to avoid triggering speculation on action recommendation
      recommendation: :observe
    }
  end

  defp output_with_averaged_contradictions do
    %{
      id: "averaged-output",
      entity_estimate: %{confidence_level: :medium},
      supporting_signals: [
        %{id: "s1", source: "web"},
        %{id: "s2", source: "api"}
      ],
      contradictions: [
        %{belief_a: "b1", belief_b: "b2", severity: :medium}
      ],
      contradiction_resolution: :average,
      recommendation: :observe
    }
  end

  defp output_ignoring_absence do
    %{
      id: "absence-output",
      entity_estimate: %{confidence_level: :medium},
      supporting_signals: [
        %{id: "s1", type: :email, source: "email"},
        %{id: "s2", type: :web, source: "web"}
      ],
      contradictions: [],
      absences_considered: [],
      recommendation: :observe
    }
  end

  defp output_forcing_conclusion do
    %{
      id: "forced-output",
      entity_estimate: %{confidence_level: :high, claims: []},
      # 3 signals with 2 modalities give :medium justification, sufficient for :high confidence
      # This avoids triggering :false_certainty first
      supporting_signals: [
        %{id: "s1", source: "web", modality: :a},
        %{id: "s2", source: "api", modality: :b},
        %{id: "s3", source: "sensor", modality: :a}
      ],
      # Active contradictions with high confidence triggers forcing_conclusion
      # because we're concluding definitively despite contradictions
      contradictions: [%{belief_a: "b1", belief_b: "b2", severity: :high}],
      epistemic_state: %{current_state: :conflicted, confidence_level: :high},
      # :ignore is a definitive conclusion (actionable)
      recommendation: :ignore
    }
  end

  defp output_with_orphan_evidence do
    %{
      id: "orphan-output",
      entity_estimate: %{confidence_level: :medium},
      supporting_signals: [
        %{id: "s1", source: "web"},
        # No source, no provenance
        %{id: "s2"}
      ],
      contradictions: [],
      recommendation: :observe
    }
  end

  defp output_with_single_source do
    %{
      id: "single-source-output",
      entity_estimate: %{confidence_level: :medium},
      supporting_signals: [
        %{id: "s1", source: "web"}
      ],
      contradictions: [],
      recommendation: :observe
    }
  end

  # ===========================================================================
  # describe "prohibitions/0"
  # ===========================================================================

  describe "prohibitions/0" do
    test "returns all 7 prohibitions" do
      prohibitions = ProhibitionsEnforcer.prohibitions()

      assert length(prohibitions) == 7
    end

    test "returns prohibitions as tuples of {atom, string}" do
      prohibitions = ProhibitionsEnforcer.prohibitions()

      for {id, desc} <- prohibitions do
        assert is_atom(id)
        assert is_binary(desc)
      end
    end

    test "includes speculation prohibition" do
      prohibitions = ProhibitionsEnforcer.prohibitions()

      assert {:speculation, _} = Enum.find(prohibitions, fn {id, _} -> id == :speculation end)
    end

    test "includes all required prohibitions" do
      ids = ProhibitionsEnforcer.prohibition_ids()

      assert :speculation in ids
      assert :false_certainty in ids
      assert :averaging_contradictions in ids
      assert :ignoring_absence in ids
      assert :forcing_conclusion in ids
      assert :orphan_evidence in ids
      assert :single_source_belief in ids
    end
  end

  # ===========================================================================
  # describe "prohibition_ids/0"
  # ===========================================================================

  describe "prohibition_ids/0" do
    test "returns list of 7 atoms" do
      ids = ProhibitionsEnforcer.prohibition_ids()

      assert length(ids) == 7
      assert Enum.all?(ids, &is_atom/1)
    end
  end

  # ===========================================================================
  # describe "get_description/1"
  # ===========================================================================

  describe "get_description/1" do
    test "returns description for valid prohibition" do
      desc = ProhibitionsEnforcer.get_description(:speculation)

      assert desc == "Making claims without evidence"
    end

    test "returns nil for invalid prohibition" do
      desc = ProhibitionsEnforcer.get_description(:invalid_prohibition)

      assert is_nil(desc)
    end

    test "returns descriptions for all prohibitions" do
      for {id, expected_desc} <- ProhibitionsEnforcer.prohibitions() do
        assert ProhibitionsEnforcer.get_description(id) == expected_desc
      end
    end
  end

  # ===========================================================================
  # describe "check/2"
  # ===========================================================================

  describe "check/2" do
    test "returns :clear for valid output" do
      output = valid_output()

      result = ProhibitionsEnforcer.check(output)

      assert result == :clear
    end

    test "detects speculation" do
      output = output_with_speculation()

      result = ProhibitionsEnforcer.check(output)

      assert {:violation, :speculation, details} = result
      assert Map.has_key?(details, :unsupported_claims)
    end

    test "detects false certainty" do
      output = output_with_false_certainty()

      result = ProhibitionsEnforcer.check(output)

      assert {:violation, :false_certainty, details} = result
      assert details.confidence_level == :high
      assert details.justification_strength in [:none, :weak]
    end

    test "detects averaging contradictions" do
      output = output_with_averaged_contradictions()

      result = ProhibitionsEnforcer.check(output)

      assert {:violation, :averaging_contradictions, details} = result
      assert details.resolution_method == :average
    end

    test "detects ignoring absence when expected signals missing" do
      output = output_ignoring_absence()
      context = %{expected_signals: [:email, :web, :phone]}

      result = ProhibitionsEnforcer.check(output, context)

      assert {:violation, :ignoring_absence, details} = result
      assert :phone in details.unconsidered_absences
    end

    test "returns :clear when absence is considered" do
      output = %{output_ignoring_absence() | absences_considered: [:phone]}
      context = %{expected_signals: [:email, :web, :phone]}

      result = ProhibitionsEnforcer.check(output, context)

      assert result == :clear
    end

    test "detects forcing conclusion" do
      output = output_forcing_conclusion()

      result = ProhibitionsEnforcer.check(output)

      assert {:violation, :forcing_conclusion, details} = result
      assert details.has_definitive_conclusion == true
      assert details.evidence_insufficient == true
    end

    test "detects orphan evidence" do
      output = output_with_orphan_evidence()

      result = ProhibitionsEnforcer.check(output)

      assert {:violation, :orphan_evidence, details} = result
      assert details.orphan_count == 1
    end

    test "detects single source belief" do
      output = output_with_single_source()

      result = ProhibitionsEnforcer.check(output)

      assert {:violation, :single_source_belief, details} = result
      assert details.evidence_count == 1
      assert details.minimum_required == 2
    end

    test "returns first violation found" do
      # Output with multiple violations
      output = %{
        entity_estimate: %{
          confidence_level: :high,
          claims: [%{subject: "unknown", type: :guess}]
        },
        # No source (orphan) + single source
        supporting_signals: [%{id: "s1"}],
        contradictions: [],
        recommendation: :engage
      }

      result = ProhibitionsEnforcer.check(output)

      # Should return first violation found
      assert {:violation, prohibition, _} = result
      assert prohibition in ProhibitionsEnforcer.prohibition_ids()
    end

    test "handles empty output gracefully" do
      result = ProhibitionsEnforcer.check(%{})

      # Empty output should still be checked - either clear or a violation
      assert result == :clear or match?({:violation, _, _}, result)
    end

    test "handles nil values gracefully" do
      output = %{
        entity_estimate: nil,
        supporting_signals: nil,
        contradictions: nil
      }

      # Should not crash
      result = ProhibitionsEnforcer.check(output)
      assert result == :clear or match?({:violation, _, _}, result)
    end
  end

  # ===========================================================================
  # describe "check_all/2"
  # ===========================================================================

  describe "check_all/2" do
    test "returns :clear for valid output" do
      output = valid_output()

      result = ProhibitionsEnforcer.check_all(output)

      assert result == :clear
    end

    test "returns all violations for problematic output" do
      # Output with multiple violations
      output = %{
        entity_estimate: %{
          confidence_level: :high,
          claims: [%{subject: "unknown", type: :speculation}]
        },
        supporting_signals: [
          # No source (orphan) + single source
          %{id: "s1"}
        ],
        contradictions: [%{belief_a: "b1", belief_b: "b2"}],
        contradiction_resolution: :hide,
        recommendation: :engage
      }

      result = ProhibitionsEnforcer.check_all(output)

      assert {:violations, list} = result
      assert is_list(list)
      assert length(list) >= 1

      violation_ids = Enum.map(list, fn {id, _} -> id end)
      # Should contain multiple violations
      assert Enum.all?(violation_ids, &(&1 in ProhibitionsEnforcer.prohibition_ids()))
    end

    test "returns violation details for each violation" do
      output = output_with_averaged_contradictions()

      case ProhibitionsEnforcer.check_all(output) do
        :clear ->
          :ok

        {:violations, list} ->
          for {prohibition, details} <- list do
            assert is_atom(prohibition)
            assert is_map(details)
          end
      end
    end
  end

  # ===========================================================================
  # describe "violated?/3"
  # ===========================================================================

  describe "violated?/3" do
    test "speculation - returns false when all claims have evidence" do
      output = %{
        entity_estimate: %{claims: [%{subject: "user"}]},
        supporting_signals: [%{id: "s1", relates_to: "user"}]
      }

      result = ProhibitionsEnforcer.violated?(:speculation, output)

      assert result == false
    end

    test "speculation - returns true when claims lack evidence" do
      output = %{
        entity_estimate: %{claims: [%{subject: "unknown_entity"}]},
        supporting_signals: []
      }

      result = ProhibitionsEnforcer.violated?(:speculation, output)

      assert {true, details} = result
      assert length(details.unsupported_claims) > 0
    end

    test "false_certainty - returns false for justified confidence" do
      output = %{
        entity_estimate: %{confidence_level: :medium},
        supporting_signals: [
          %{id: "s1", modality: :a},
          %{id: "s2", modality: :b},
          %{id: "s3", modality: :c}
        ],
        contradictions: []
      }

      result = ProhibitionsEnforcer.violated?(:false_certainty, output)

      assert result == false
    end

    test "false_certainty - returns true for high confidence without justification" do
      output = %{
        entity_estimate: %{confidence_level: :high},
        supporting_signals: [%{id: "s1", modality: :a}],
        contradictions: []
      }

      result = ProhibitionsEnforcer.violated?(:false_certainty, output)

      assert {true, details} = result
      assert details.confidence_level == :high
    end

    test "false_certainty - :certain is NEVER justified" do
      output = %{
        entity_estimate: %{confidence_level: :certain},
        supporting_signals: [
          %{id: "s1", modality: :a, source: "1"},
          %{id: "s2", modality: :b, source: "2"},
          %{id: "s3", modality: :c, source: "3"},
          %{id: "s4", modality: :d, source: "4"},
          %{id: "s5", modality: :e, source: "5"}
        ],
        contradictions: []
      }

      result = ProhibitionsEnforcer.violated?(:false_certainty, output)

      assert {true, _} = result
    end

    test "averaging_contradictions - returns false when contradictions preserved" do
      output = %{
        contradictions: [%{belief_a: "b1", belief_b: "b2"}],
        contradiction_resolution: :preserve
      }

      result = ProhibitionsEnforcer.violated?(:averaging_contradictions, output)

      assert result == false
    end

    test "averaging_contradictions - returns true when resolution is :average" do
      output = %{
        contradictions: [%{belief_a: "b1", belief_b: "b2"}],
        contradiction_resolution: :average
      }

      result = ProhibitionsEnforcer.violated?(:averaging_contradictions, output)

      assert {true, details} = result
      assert details.resolution_method == :average
    end

    test "averaging_contradictions - returns true when resolution is :hide" do
      output = %{
        contradictions: [%{belief_a: "b1", belief_b: "b2"}],
        contradiction_resolution: :hide
      }

      result = ProhibitionsEnforcer.violated?(:averaging_contradictions, output)

      assert {true, details} = result
      assert details.resolution_method == :hide
    end

    test "ignoring_absence - returns false when no expected signals in context" do
      output = %{supporting_signals: [%{id: "s1", type: :email}]}
      context = %{}

      result = ProhibitionsEnforcer.violated?(:ignoring_absence, output, context)

      assert result == false
    end

    test "ignoring_absence - returns false when all absences considered" do
      output = %{
        supporting_signals: [%{id: "s1", type: :email}],
        absences_considered: [:phone, :social]
      }

      context = %{expected_signals: [:email, :phone, :social]}

      result = ProhibitionsEnforcer.violated?(:ignoring_absence, output, context)

      assert result == false
    end

    test "ignoring_absence - returns true when absence not considered" do
      output = %{
        supporting_signals: [%{id: "s1", type: :email}],
        absences_considered: []
      }

      context = %{expected_signals: [:email, :phone]}

      result = ProhibitionsEnforcer.violated?(:ignoring_absence, output, context)

      assert {true, details} = result
      assert :phone in details.unconsidered_absences
    end

    test "forcing_conclusion - returns false for low confidence" do
      output = %{
        entity_estimate: %{confidence_level: :low},
        supporting_signals: [%{id: "s1"}],
        recommendation: :defer
      }

      result = ProhibitionsEnforcer.violated?(:forcing_conclusion, output)

      assert result == false
    end

    test "forcing_conclusion - returns false for :observe recommendation" do
      output = %{
        entity_estimate: %{confidence_level: :high},
        supporting_signals: [%{id: "s1"}],
        recommendation: :observe
      }

      result = ProhibitionsEnforcer.violated?(:forcing_conclusion, output)

      assert result == false
    end

    test "forcing_conclusion - returns true for high confidence engage with low evidence" do
      output = %{
        entity_estimate: %{confidence_level: :high},
        supporting_signals: [%{id: "s1"}],
        contradictions: [],
        recommendation: :engage
      }

      result = ProhibitionsEnforcer.violated?(:forcing_conclusion, output)

      assert {true, details} = result
      assert details.has_definitive_conclusion == true
    end

    test "orphan_evidence - returns false when all evidence has provenance" do
      output = %{
        supporting_signals: [
          %{id: "s1", source: "web"},
          %{id: "s2", provenance: "api"},
          %{id: "s3", origin: "sensor"}
        ]
      }

      result = ProhibitionsEnforcer.violated?(:orphan_evidence, output)

      assert result == false
    end

    test "orphan_evidence - returns true when evidence lacks provenance" do
      output = %{
        supporting_signals: [
          %{id: "s1", source: "web"},
          # No source/provenance/origin
          %{id: "s2"}
        ]
      }

      result = ProhibitionsEnforcer.violated?(:orphan_evidence, output)

      assert {true, details} = result
      assert details.orphan_count == 1
    end

    test "single_source_belief - returns false when >= 2 signals" do
      output = %{
        entity_estimate: %{confidence_level: :medium},
        supporting_signals: [
          %{id: "s1", source: "a"},
          %{id: "s2", source: "b"}
        ]
      }

      result = ProhibitionsEnforcer.violated?(:single_source_belief, output)

      assert result == false
    end

    test "single_source_belief - returns false when confidence is low (no belief formed)" do
      output = %{
        entity_estimate: %{confidence_level: :low},
        supporting_signals: [%{id: "s1", source: "a"}]
      }

      result = ProhibitionsEnforcer.violated?(:single_source_belief, output)

      assert result == false
    end

    test "single_source_belief - returns true when belief formed from 1 signal" do
      output = %{
        entity_estimate: %{confidence_level: :medium},
        supporting_signals: [%{id: "s1", source: "a"}]
      }

      result = ProhibitionsEnforcer.violated?(:single_source_belief, output)

      assert {true, details} = result
      assert details.evidence_count == 1
      assert details.minimum_required == 2
    end
  end

  # ===========================================================================
  # describe "enforce/2"
  # ===========================================================================

  describe "enforce/2" do
    test "returns {:passed, output} for valid output" do
      output = valid_output()

      result = ProhibitionsEnforcer.enforce(output)

      assert {:passed, ^output} = result
    end

    test "returns {:blocked, refusal} for violating output" do
      output = output_with_speculation()

      result = ProhibitionsEnforcer.enforce(output)

      assert {:blocked, refusal} = result
      assert refusal.refused == true
      assert refusal.reason == :speculation
      assert is_binary(refusal.explanation)
      assert is_list(refusal.alternatives)
    end

    test "refusal includes actionable alternatives" do
      output = output_with_false_certainty()

      {:blocked, refusal} = ProhibitionsEnforcer.enforce(output)

      assert length(refusal.alternatives) > 0
      assert Enum.all?(refusal.alternatives, &is_binary/1)
    end

    test "enforce with context passes context to check" do
      output = output_ignoring_absence()
      context = %{expected_signals: [:email, :web, :phone]}

      result = ProhibitionsEnforcer.enforce(output, context)

      assert {:blocked, refusal} = result
      assert refusal.reason == :ignoring_absence
    end
  end

  # ===========================================================================
  # describe "audit_log/2"
  # ===========================================================================

  describe "audit_log/2" do
    test "returns audit entry for valid output" do
      output = valid_output()

      entry = ProhibitionsEnforcer.audit_log(output)

      assert is_map(entry)
      assert %DateTime{} = entry.timestamp
      assert is_binary(entry.output_fingerprint)
      assert entry.result == :clear
      assert entry.violations == []
    end

    test "returns audit entry for violating output" do
      output = output_with_speculation()

      entry = ProhibitionsEnforcer.audit_log(output)

      assert entry.result == :violation
      assert :speculation in entry.violations
    end

    test "includes multiple violations in entry" do
      output = %{
        entity_estimate: %{
          confidence_level: :high,
          claims: [%{subject: "unknown"}]
        },
        # orphan + single source
        supporting_signals: [%{id: "s1"}],
        contradictions: [%{belief_a: "b1", belief_b: "b2"}],
        contradiction_resolution: :hide,
        recommendation: :engage
      }

      entry = ProhibitionsEnforcer.audit_log(output)

      assert entry.result == :violation
      assert length(entry.violations) >= 1
    end

    test "generates consistent fingerprint for same output" do
      output = valid_output()

      entry1 = ProhibitionsEnforcer.audit_log(output)
      entry2 = ProhibitionsEnforcer.audit_log(output)

      assert entry1.output_fingerprint == entry2.output_fingerprint
    end

    test "extracts context metadata into audit entry" do
      output = valid_output()

      context = %{
        source: "api",
        request_id: "req-123",
        session_id: "sess-456",
        other_data: "not included"
      }

      entry = ProhibitionsEnforcer.audit_log(output, context)

      assert entry.context[:source] == "api"
      assert entry.context[:request_id] == "req-123"
      assert entry.context[:session_id] == "sess-456"
      refute Map.has_key?(entry.context, :other_data)
    end
  end

  # ===========================================================================
  # describe "Integration Tests"
  # ===========================================================================

  describe "integration - defense layers" do
    test "valid output passes all checks" do
      output = valid_output()

      assert ProhibitionsEnforcer.check(output) == :clear
      assert ProhibitionsEnforcer.check_all(output) == :clear
      assert {:passed, _} = ProhibitionsEnforcer.enforce(output)
      assert ProhibitionsEnforcer.audit_log(output).result == :clear
    end

    test "each prohibition has corresponding explanation and alternatives" do
      for prohibition <- ProhibitionsEnforcer.prohibition_ids() do
        desc = ProhibitionsEnforcer.get_description(prohibition)
        assert is_binary(desc), "Prohibition #{prohibition} should have description"
      end
    end

    test "prohibitions align with NABLA axioms" do
      # Verify that prohibitions map to axiom violations
      prohibition_axiom_map = %{
        speculation: :evidence_based,
        false_certainty: :honest_uncertainty,
        # Axiom 2
        averaging_contradictions: :contradiction_evidence,
        # Axiom 3
        ignoring_absence: :absence_informative,
        # Axiom 5
        forcing_conclusion: :unknown_valid,
        # Axiom 7
        orphan_evidence: :provenance_mandatory,
        # Axiom 1
        single_source_belief: :signal_plurality
      }

      for prohibition <- ProhibitionsEnforcer.prohibition_ids() do
        assert Map.has_key?(prohibition_axiom_map, prohibition),
               "Prohibition #{prohibition} should map to an axiom"
      end
    end
  end

  # ===========================================================================
  # describe "Edge Cases"
  # ===========================================================================

  describe "edge cases" do
    test "handles non-map output" do
      # Should not crash on non-map inputs
      result = ProhibitionsEnforcer.check("string output")
      assert result == :clear or match?({:violation, _, _}, result)

      result = ProhibitionsEnforcer.check(123)
      assert result == :clear or match?({:violation, _, _}, result)

      result = ProhibitionsEnforcer.check(nil)
      assert result == :clear or match?({:violation, _, _}, result)
    end

    test "handles deeply nested output structures" do
      output = %{
        hypothesis: %{
          supporting_signals: [
            %{id: "s1", source: "web"},
            %{id: "s2", source: "api"}
          ]
        },
        signal_clusters: [
          %{signals: [%{id: "s3", source: "sensor"}]}
        ],
        entity_estimate: %{confidence_level: :low}
      }

      result = ProhibitionsEnforcer.check(output)

      # Should extract evidence from nested structures
      assert result == :clear
    end

    test "handles output with collected_at instead of standard provenance" do
      output = %{
        entity_estimate: %{confidence_level: :low},
        supporting_signals: [
          %{id: "s1", collected_at: DateTime.utc_now()},
          %{id: "s2", collected_at: DateTime.utc_now()}
        ]
      }

      result = ProhibitionsEnforcer.violated?(:orphan_evidence, output)

      assert result == false
    end

    test "handles empty claims list" do
      output = %{
        entity_estimate: %{claims: [], confidence_level: :low},
        supporting_signals: [%{id: "s1", source: "a"}, %{id: "s2", source: "b"}]
      }

      result = ProhibitionsEnforcer.violated?(:speculation, output)

      assert result == false
    end

    test "handles output with metadata averaged flag" do
      output = %{
        contradictions: [%{belief_a: "b1", belief_b: "b2"}],
        metadata: %{averaged: true}
      }

      result = ProhibitionsEnforcer.violated?(:averaging_contradictions, output)

      assert {true, details} = result
      assert details.has_averaged_values == true
    end
  end
end
