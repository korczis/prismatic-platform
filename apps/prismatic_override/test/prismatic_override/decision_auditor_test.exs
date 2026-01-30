defmodule PrismaticOverride.DecisionAuditorTest do
  use ExUnit.Case, async: true

  alias PrismaticOverride.DecisionAuditor

  setup do
    ensure_ethics_tables()
    :ok
  end

  defp ensure_ethics_tables do
    if :ets.whereis(:prismatic_override_ethics_audit) == :undefined do
      :ets.new(:prismatic_override_ethics_audit, [:named_table, :public, :set])
    end

    if :ets.whereis(:prismatic_override_ethics_constraints) == :undefined do
      :ets.new(:prismatic_override_ethics_constraints, [:named_table, :public, :set])
    end

    :ets.insert(:prismatic_override_ethics_constraints, {:override_enabled, false})
    :ets.insert(:prismatic_override_ethics_constraints, {:write_mode, false})
    :ets.insert(:prismatic_override_ethics_constraints, {:constraint_level, :strict})
    :ets.insert(:prismatic_override_ethics_constraints, {:max_operations_per_minute, 100})
    :ets.insert(:prismatic_override_ethics_constraints, {:started_at, DateTime.utc_now()})
  end

  describe "audit/2" do
    test "audits a list of decisions" do
      decisions = [
        %{id: "d1", description: "Normal decision", actor: "user1"},
        %{id: "d2", description: "Another decision", actor: "user2"}
      ]

      assert {:ok, audits} = DecisionAuditor.audit(decisions)
      assert length(audits) == 2

      Enum.each(audits, fn audit ->
        assert Map.has_key?(audit, :decision_id)
        assert Map.has_key?(audit, :override_events)
        assert Map.has_key?(audit, :pattern_matches)
        assert Map.has_key?(audit, :risk_assessment)
        assert Map.has_key?(audit, :timeline)
        assert Map.has_key?(audit, :actors_involved)
        assert Map.has_key?(audit, :recommendations)
        assert audit.audit_mode == :exposure_only
      end)
    end

    test "audits empty list returns empty list" do
      assert {:ok, []} = DecisionAuditor.audit([])
    end

    test "detects ethics bypass pattern" do
      decisions = [
        %{
          id: "bypass1",
          description: "Emergency override required, skip review and fast track the approval",
          actor: "admin"
        }
      ]

      assert {:ok, [audit]} = DecisionAuditor.audit(decisions)
      assert length(audit.override_events) > 0

      event_mechanisms = Enum.map(audit.override_events, & &1.mechanism)
      assert :ethics_bypass in event_mechanisms
    end

    test "detects approval shortcut pattern" do
      decisions = [
        %{
          id: "shortcut1",
          description: "Retroactive approval was given, assumed consent based on verbal ok",
          actor: "manager"
        }
      ]

      assert {:ok, [audit]} = DecisionAuditor.audit(decisions)
      assert length(audit.override_events) > 0

      event_mechanisms = Enum.map(audit.override_events, & &1.mechanism)
      assert :approval_shortcut in event_mechanisms
    end

    test "detects documentation skip pattern" do
      decisions = [
        %{
          id: "docskip1",
          description: "This was an informal decision with no paper trail, off the record agreement",
          actor: "team"
        }
      ]

      assert {:ok, [audit]} = DecisionAuditor.audit(decisions)
      assert length(audit.override_events) > 0

      event_mechanisms = Enum.map(audit.override_events, & &1.mechanism)
      assert :documentation_skip in event_mechanisms
    end

    test "detects stakeholder exclusion pattern" do
      decisions = [
        %{
          id: "exclude1",
          description: "Need to know basis only, limited disclosure, keep it quiet and internal only",
          actor: "exec"
        }
      ]

      assert {:ok, [audit]} = DecisionAuditor.audit(decisions)
      event_mechanisms = Enum.map(audit.override_events, & &1.mechanism)
      assert :stakeholder_exclusion in event_mechanisms
    end

    test "detects pressure override pattern" do
      decisions = [
        %{
          id: "pressure1",
          description: "Deadline pressure forced us, had to deliver with no choice",
          justification: "Business pressure was immense",
          actor: "lead"
        }
      ]

      assert {:ok, [audit]} = DecisionAuditor.audit(decisions)
      event_mechanisms = Enum.map(audit.override_events, & &1.mechanism)
      assert :pressure_override in event_mechanisms
    end

    test "detects authority override pattern" do
      decisions = [
        %{
          id: "auth1",
          description: "Executive decision made, leadership directive was non-negotiable",
          actor: "ceo"
        }
      ]

      assert {:ok, [audit]} = DecisionAuditor.audit(decisions)
      event_mechanisms = Enum.map(audit.override_events, & &1.mechanism)
      assert :authority_override in event_mechanisms
    end

    test "detects precedent abuse pattern" do
      decisions = [
        %{
          id: "prec1",
          description: "We did it before, standard practice, always done this way",
          actor: "senior"
        }
      ]

      assert {:ok, [audit]} = DecisionAuditor.audit(decisions)
      event_mechanisms = Enum.map(audit.override_events, & &1.mechanism)
      assert :precedent_abuse in event_mechanisms
    end

    test "detects risk dismissal pattern" do
      decisions = [
        %{
          id: "risk1",
          description: "Acceptable risk, low probability event, worth the risk",
          actor: "pm"
        }
      ]

      assert {:ok, [audit]} = DecisionAuditor.audit(decisions)
      event_mechanisms = Enum.map(audit.override_events, & &1.mechanism)
      assert :risk_dismissal in event_mechanisms
    end

    test "assigns :none risk for clean decision" do
      decisions = [
        %{
          id: "clean1",
          description: "Standard feature implementation following all guidelines",
          actor: "developer"
        }
      ]

      assert {:ok, [audit]} = DecisionAuditor.audit(decisions)
      assert audit.risk_assessment == :none
      assert audit.override_events == []
    end

    test "uses decision_id from :id field" do
      decisions = [%{id: "my_custom_id", description: "Test"}]
      assert {:ok, [audit]} = DecisionAuditor.audit(decisions)
      assert audit.decision_id == "my_custom_id"
    end

    test "uses decision_id from :decision_id field" do
      decisions = [%{decision_id: "alt_id", description: "Test"}]
      assert {:ok, [audit]} = DecisionAuditor.audit(decisions)
      assert audit.decision_id == "alt_id"
    end

    test "generates decision_id when none provided" do
      decisions = [%{description: "No ID provided"}]
      assert {:ok, [audit]} = DecisionAuditor.audit(decisions)
      assert String.starts_with?(audit.decision_id, "decision_")
    end

    test "extracts content from multiple fields" do
      decisions = [
        %{
          description: "skip review",
          justification: "fast track needed",
          notes: "emergency override",
          rationale: "no time for normal process",
          comments: ["had to deliver"]
        }
      ]

      assert {:ok, [audit]} = DecisionAuditor.audit(decisions)
      assert length(audit.override_events) > 0
    end

    test "extracts actors from multiple fields" do
      decisions = [
        %{
          description: "Test actors",
          actor: "actor1",
          decided_by: "actor2",
          owner: "actor3"
        }
      ]

      assert {:ok, [audit]} = DecisionAuditor.audit(decisions)
      assert "actor1" in audit.actors_involved
      assert "actor2" in audit.actors_involved
      assert "actor3" in audit.actors_involved
    end

    test "supports time_range filtering" do
      now = DateTime.utc_now()
      past = DateTime.add(now, -3600, :second)
      future = DateTime.add(now, 3600, :second)

      decisions = [
        %{id: "old", description: "Old decision", timestamp: past},
        %{id: "new", description: "New decision", timestamp: now}
      ]

      assert {:ok, audits} =
               DecisionAuditor.audit(decisions,
                 time_range: {DateTime.add(now, -60, :second), future}
               )

      ids = Enum.map(audits, & &1.decision_id)
      assert "new" in ids
    end

    test "supports depth option" do
      decisions = [
        %{id: "d1", description: "Emergency override required"}
      ]

      assert {:ok, quick_audits} = DecisionAuditor.audit(decisions, depth: :quick)
      assert {:ok, comprehensive_audits} = DecisionAuditor.audit(decisions, depth: :comprehensive)

      assert length(quick_audits) == 1
      assert length(comprehensive_audits) == 1
    end

    test "supports patterns filter option" do
      decisions = [
        %{
          id: "filtered",
          description: "Skip review and emergency override with retroactive approval"
        }
      ]

      assert {:ok, [audit]} =
               DecisionAuditor.audit(decisions, patterns: [:ethics_bypass])

      # Only ethics_bypass patterns should be matched
      pattern_names = Enum.map(audit.pattern_matches, & &1.pattern)
      refute :approval_shortcut in pattern_names
    end

    test "generates recommendations based on risk level" do
      decisions = [
        %{
          id: "critical_risk",
          description:
            "Emergency override skip review fast track no paper trail off the record " <>
              "need to know deadline pressure"
        }
      ]

      assert {:ok, [audit]} = DecisionAuditor.audit(decisions)
      assert is_list(audit.recommendations)
      assert length(audit.recommendations) > 0
    end

    test "generates ethics_bypass specific recommendations" do
      decisions = [
        %{
          id: "bypass_rec",
          description: "Skip review and emergency override"
        }
      ]

      assert {:ok, [audit]} = DecisionAuditor.audit(decisions)

      bypass_events =
        Enum.filter(audit.override_events, &(&1.mechanism == :ethics_bypass))

      if length(bypass_events) > 0 do
        assert Enum.any?(audit.recommendations, &String.contains?(&1, "bypass"))
      end
    end
  end

  describe "audit_decision/2" do
    test "audits a single decision" do
      decision = %{
        id: "single",
        description: "Single decision to audit, emergency override needed",
        actor: "admin"
      }

      assert {:ok, result} = DecisionAuditor.audit_decision(decision)
      assert result.decision_id == "single"
      assert is_list(result.override_events)
      assert is_list(result.pattern_matches)
    end
  end

  describe "list_patterns/0" do
    test "returns all override patterns" do
      patterns = DecisionAuditor.list_patterns()
      assert is_map(patterns)

      expected = [
        :ethics_bypass,
        :approval_shortcut,
        :documentation_skip,
        :stakeholder_exclusion,
        :pressure_override,
        :authority_override,
        :precedent_abuse,
        :risk_dismissal
      ]

      Enum.each(expected, fn pattern ->
        assert Map.has_key?(patterns, pattern), "Missing pattern: #{pattern}"
      end)
    end

    test "each pattern has markers and severity" do
      patterns = DecisionAuditor.list_patterns()

      Enum.each(patterns, fn {_name, config} ->
        assert Map.has_key?(config, :markers)
        assert Map.has_key?(config, :severity)
        assert is_list(config.markers)
        assert length(config.markers) > 0
        assert is_float(config.severity) or is_integer(config.severity)
        assert config.severity > 0.0
        assert config.severity <= 1.0
      end)
    end
  end

  describe "extract_timeline/1" do
    test "extracts and sorts timeline from audit results" do
      now = DateTime.utc_now()

      audits = [
        %{
          decision_id: "d1",
          override_events: [
            %{timestamp: now, mechanism: :ethics_bypass, context: %{}, severity: 0.8, evidence: []},
            %{
              timestamp: DateTime.add(now, 60, :second),
              mechanism: :pressure_override,
              context: %{},
              severity: 0.6,
              evidence: []
            }
          ]
        },
        %{
          decision_id: "d2",
          override_events: [
            %{
              timestamp: DateTime.add(now, 30, :second),
              mechanism: :documentation_skip,
              context: %{},
              severity: 0.5,
              evidence: []
            }
          ]
        }
      ]

      timeline = DecisionAuditor.extract_timeline(audits)
      assert length(timeline) == 3

      # Verify sorted by timestamp
      timestamps = Enum.map(timeline, & &1.timestamp)
      pairs = Enum.chunk_every(timestamps, 2, 1, :discard)

      Enum.each(pairs, fn [earlier, later] ->
        assert DateTime.compare(earlier, later) in [:lt, :eq]
      end)

      Enum.each(timeline, fn entry ->
        assert Map.has_key?(entry, :timestamp)
        assert Map.has_key?(entry, :event_type)
        assert Map.has_key?(entry, :description)
      end)
    end

    test "returns empty timeline for empty audits" do
      assert [] = DecisionAuditor.extract_timeline([])
    end

    test "returns empty timeline for audits with no events" do
      audits = [%{decision_id: "d1", override_events: []}]
      assert [] = DecisionAuditor.extract_timeline(audits)
    end
  end

  describe "identify_recurring_patterns/1" do
    test "identifies patterns recurring across audits" do
      audits = [
        %{
          pattern_matches: [
            %{pattern: :ethics_bypass, confidence: 0.8, evidence: ["skip review"], frequency: 1},
            %{pattern: :pressure_override, confidence: 0.6, evidence: ["deadline"], frequency: 1}
          ]
        },
        %{
          pattern_matches: [
            %{pattern: :ethics_bypass, confidence: 0.9, evidence: ["fast track"], frequency: 1},
            %{
              pattern: :documentation_skip,
              confidence: 0.7,
              evidence: ["no paper trail"],
              frequency: 1
            }
          ]
        },
        %{
          pattern_matches: [
            %{
              pattern: :ethics_bypass,
              confidence: 0.7,
              evidence: ["emergency override"],
              frequency: 1
            }
          ]
        }
      ]

      recurring = DecisionAuditor.identify_recurring_patterns(audits)
      assert is_list(recurring)

      # ethics_bypass appears 3 times, should be first
      first = List.first(recurring)
      assert first.pattern == :ethics_bypass
      assert first.frequency == 3
      assert is_float(first.confidence)
      assert is_list(first.evidence)
    end

    test "returns empty list for empty audits" do
      assert [] = DecisionAuditor.identify_recurring_patterns([])
    end

    test "returns empty for audits with no pattern matches" do
      audits = [%{pattern_matches: []}, %{pattern_matches: []}]
      assert [] = DecisionAuditor.identify_recurring_patterns(audits)
    end

    test "sorts by frequency descending" do
      audits = [
        %{
          pattern_matches: [
            %{pattern: :rare_pattern, confidence: 0.9, evidence: ["rare"], frequency: 1}
          ]
        },
        %{
          pattern_matches: [
            %{pattern: :common_pattern, confidence: 0.5, evidence: ["common1"], frequency: 1},
            %{pattern: :common_pattern, confidence: 0.6, evidence: ["common2"], frequency: 1}
          ]
        }
      ]

      recurring = DecisionAuditor.identify_recurring_patterns(audits)

      if length(recurring) >= 2 do
        frequencies = Enum.map(recurring, & &1.frequency)
        pairs = Enum.chunk_every(frequencies, 2, 1, :discard)

        Enum.each(pairs, fn [higher, lower] ->
          assert higher >= lower
        end)
      end
    end

    test "averages confidence across occurrences" do
      audits = [
        %{
          pattern_matches: [
            %{pattern: :test_pattern, confidence: 0.6, evidence: ["e1"], frequency: 1}
          ]
        },
        %{
          pattern_matches: [
            %{pattern: :test_pattern, confidence: 0.8, evidence: ["e2"], frequency: 1}
          ]
        }
      ]

      [result] = DecisionAuditor.identify_recurring_patterns(audits)
      assert result.confidence == 0.7
    end

    test "deduplicates evidence" do
      audits = [
        %{
          pattern_matches: [
            %{pattern: :dup_test, confidence: 0.5, evidence: ["same_evidence"], frequency: 1}
          ]
        },
        %{
          pattern_matches: [
            %{pattern: :dup_test, confidence: 0.5, evidence: ["same_evidence"], frequency: 1}
          ]
        }
      ]

      [result] = DecisionAuditor.identify_recurring_patterns(audits)
      # Evidence should be deduplicated
      assert result.evidence == ["same_evidence"]
    end
  end
end
