defmodule PrismaticDd.PropertyTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  import PrismaticDd.TestGenerators

  alias PrismaticDd.Schemas.Signal
  alias PrismaticDd.Schemas.DueDiligenceContext
  alias PrismaticDd.Schemas.Evaluation
  alias PrismaticDd.Schemas.DecisionDraft
  alias PrismaticDd.Schemas.AuditEvent

  @moduletag :property

  # ===========================================================================
  # Signal invariants
  # ===========================================================================

  describe "Signal invariants" do
    property "valid signal attrs always produce valid changeset" do
      check all(attrs <- signal_attrs_gen()) do
        changeset = Signal.changeset(%Signal{}, attrs)
        assert changeset.valid?, "Expected valid changeset, got errors: #{inspect(changeset.errors)}"
      end
    end

    property "confidence outside 0.1-1.0 always produces invalid changeset" do
      check all(
              attrs <- signal_attrs_gen(),
              bad_confidence <-
                one_of([
                  float(min: -1.0, max: 0.09),
                  float(min: 1.01, max: 10.0)
                ])
            ) do
        attrs = Map.put(attrs, :confidence, bad_confidence)
        changeset = Signal.changeset(%Signal{}, attrs)
        refute changeset.valid?
        assert Keyword.has_key?(changeset.errors, :confidence)
      end
    end

    property "content hash is deterministic SHA-256" do
      check all(attrs <- signal_attrs_gen()) do
        changeset = Signal.changeset(%Signal{}, attrs)
        content = Ecto.Changeset.get_field(changeset, :content)
        expected_hash = :crypto.hash(:sha256, content) |> Base.encode16(case: :lower)
        actual_hash = Ecto.Changeset.get_field(changeset, :content_hash)
        assert actual_hash == expected_hash
      end
    end

    property "future observed_at always invalid" do
      check all(attrs <- signal_attrs_gen(), days_ahead <- integer(1..365)) do
        future = DateTime.add(DateTime.utc_now(), days_ahead, :day)
        attrs = Map.put(attrs, :observed_at, DateTime.truncate(future, :second))
        changeset = Signal.changeset(%Signal{}, attrs)
        refute changeset.valid?
        assert Keyword.has_key?(changeset.errors, :observed_at)
      end
    end

    property "default expires_at follows domain rules" do
      domain_days = %{
        financial: 90,
        legal: 180,
        technical: 30,
        operational: 60,
        reputational: 120,
        regulatory: 365
      }

      check all(attrs <- signal_attrs_gen()) do
        # Remove any explicit expires_at so the default kicks in
        attrs = Map.delete(attrs, :expires_at)
        changeset = Signal.changeset(%Signal{}, attrs)
        domain = Ecto.Changeset.get_field(changeset, :domain)
        observed_at = Ecto.Changeset.get_field(changeset, :observed_at)
        expires_at = Ecto.Changeset.get_field(changeset, :expires_at)

        expected_days = Map.fetch!(domain_days, domain)
        expected_expiry = DateTime.add(observed_at, expected_days, :day)
        diff_seconds = abs(DateTime.diff(expires_at, expected_expiry, :second))

        # Allow 1-day tolerance for time-boundary edge cases
        assert diff_seconds <= 86_400,
               "Expected expires_at within 1 day of #{expected_days}d from observed_at for #{domain}"
      end
    end

    property "effective_confidence never below 0.1" do
      check all(attrs <- signal_attrs_gen(), reliability <- member_of([:unknown, :poor, :fair, :good, :excellent])) do
        attrs = Map.put(attrs, :source_reliability, reliability)

        # Keep confidence <= 0.85 to avoid source_quality coupling
        attrs =
          if attrs.confidence > 0.85 do
            Map.put(attrs, :confidence, 0.85)
          else
            attrs
          end

        changeset = Signal.changeset(%Signal{}, attrs)

        if changeset.valid? do
          # Build a struct with the changeset fields applied
          signal =
            Ecto.Changeset.apply_changes(changeset)

          effective = Signal.effective_confidence(signal)
          assert_in_delta effective, effective, 1.0
          assert effective >= 0.1, "effective_confidence #{effective} fell below floor 0.1"
        end
      end
    end

    property "self-contradiction always rejected" do
      check all(attrs <- signal_attrs_gen()) do
        signal_id = Ecto.UUID.generate()

        attrs =
          attrs
          |> Map.put(:contradicts_signal_ids, [signal_id])

        signal = %Signal{id: signal_id}
        changeset = Signal.changeset(signal, attrs)
        refute changeset.valid?
        assert Keyword.has_key?(changeset.errors, :contradicts_signal_ids)
      end
    end
  end

  # ===========================================================================
  # DueDiligenceContext invariants
  # ===========================================================================

  describe "DueDiligenceContext invariants" do
    property "valid context attrs always produce valid changeset" do
      check all(attrs <- context_attrs_gen()) do
        changeset = DueDiligenceContext.changeset(%DueDiligenceContext{}, attrs)

        assert changeset.valid?,
               "Expected valid changeset for depth=#{attrs.dd_depth}, got errors: #{inspect(changeset.errors)}"
      end
    end

    property "insufficient scope for depth always invalid" do
      # For each depth that requires more than [:financial], strip a required domain
      check all(
              depth <- member_of([:standard, :deep, :forensic]),
              entity_suffix <- positive_integer()
            ) do
        full_scope = scope_for_depth(depth)
        # Remove the last required domain to make it insufficient
        incomplete_scope = Enum.take(full_scope, length(full_scope) - 1)

        attrs = %{
          entity_id: "entity-#{entity_suffix}",
          entity_type: :company,
          entity_name: "Test Entity #{entity_suffix}",
          scope: incomplete_scope,
          timeframe: :standard,
          dd_depth: depth,
          created_by: "test-user",
          authority_level: authority_for_depth_and_scope(depth, full_scope),
          assumptions: [
            "Entity operates under Czech jurisdiction with standard regulatory framework",
            "Financial statements have been independently audited within the last year"
          ]
        }

        changeset = DueDiligenceContext.changeset(%DueDiligenceContext{}, attrs)
        refute changeset.valid?
        assert Keyword.has_key?(changeset.errors, :scope)
      end
    end

    property "authority below minimum for depth always invalid" do
      # Map each depth to an authority that is one level below minimum
      depth_under_authority = %{
        standard: :system_recommendation,
        deep: :analyst_review,
        forensic: :senior_approval
      }

      check all({depth, bad_authority} <- member_of(Enum.to_list(depth_under_authority))) do
        scope = scope_for_depth(depth)

        attrs = %{
          entity_id: "entity-auth-test",
          entity_type: :company,
          entity_name: "Auth Test Entity",
          scope: scope,
          timeframe: :standard,
          dd_depth: depth,
          created_by: "test-user",
          authority_level: bad_authority,
          assumptions: [
            "Entity operates under Czech jurisdiction with standard regulatory framework",
            "Financial statements have been independently audited within the last year"
          ]
        }

        changeset = DueDiligenceContext.changeset(%DueDiligenceContext{}, attrs)
        refute changeset.valid?
        assert Keyword.has_key?(changeset.errors, :authority_level)
      end
    end

    property "assumptions with vague words always rejected" do
      vague_words = ["assume", "probably", "maybe"]

      check all(
              attrs <- context_attrs_gen(),
              vague_word <- member_of(vague_words)
            ) do
        bad_assumption = "We #{vague_word} that the entity is compliant with regulations"

        attrs = Map.put(attrs, :assumptions, [bad_assumption])

        changeset = DueDiligenceContext.changeset(%DueDiligenceContext{}, attrs)
        refute changeset.valid?
        assert Keyword.has_key?(changeset.errors, :assumptions)
      end
    end

    property "assumptions under 20 chars always rejected" do
      check all(
              attrs <- context_attrs_gen(),
              short <- string(:alphanumeric, min_length: 1, max_length: 18)
            ) do
        attrs = Map.put(attrs, :assumptions, [short])

        changeset = DueDiligenceContext.changeset(%DueDiligenceContext{}, attrs)
        refute changeset.valid?
        assert Keyword.has_key?(changeset.errors, :assumptions)
      end
    end

    property "automatic deadlines match depth" do
      deadline_days = %{
        light: 7,
        standard: 30,
        deep: 90,
        forensic: 180
      }

      check all(attrs <- context_attrs_gen()) do
        # Remove explicit deadlines to trigger automatic setting
        attrs =
          attrs
          |> Map.delete(:investigation_deadline)
          |> Map.delete(:evidence_cutoff_date)
          |> Map.delete(:decision_expiry)

        before = DateTime.utc_now()
        changeset = DueDiligenceContext.changeset(%DueDiligenceContext{}, attrs)

        if changeset.valid? do
          depth = Ecto.Changeset.get_field(changeset, :dd_depth)
          expected_days = Map.fetch!(deadline_days, depth)
          deadline = Ecto.Changeset.get_field(changeset, :investigation_deadline)

          expected_deadline = DateTime.add(before, expected_days, :day)
          diff_seconds = abs(DateTime.diff(deadline, expected_deadline, :second))

          # 1-day tolerance
          assert diff_seconds <= 86_400,
                 "Expected deadline ~#{expected_days}d from now for #{depth}, diff=#{diff_seconds}s"
        end
      end
    end

    property "locked contexts report as immutable" do
      check all(attrs <- context_attrs_gen()) do
        locked_context = %DueDiligenceContext{
          status: :locked,
          locked_at: DateTime.utc_now(),
          scope: attrs.scope,
          entity_id: attrs.entity_id
        }

        assert DueDiligenceContext.immutable?(locked_context)

        archived_context = %DueDiligenceContext{
          status: :archived,
          locked_at: nil,
          scope: attrs.scope,
          entity_id: attrs.entity_id
        }

        assert DueDiligenceContext.immutable?(archived_context)
      end
    end
  end

  # ===========================================================================
  # Evaluation invariants
  # ===========================================================================

  describe "Evaluation invariants" do
    property "valid evaluation attrs always produce valid changeset" do
      check all(attrs <- evaluation_attrs_gen()) do
        changeset = Evaluation.changeset(%Evaluation{}, attrs)

        assert changeset.valid?,
               "Expected valid changeset, got errors: #{inspect(changeset.errors)}"
      end
    end

    property "risk_score is monotonically increasing" do
      levels = [:minimal, :low, :moderate, :high, :critical]
      scores = Enum.map(levels, &Evaluation.risk_score/1)

      check all(_ <- constant(nil)) do
        pairs = Enum.zip(scores, tl(scores))

        Enum.each(pairs, fn {a, b} ->
          assert a < b, "Expected #{a} < #{b} for monotonically increasing risk scores"
        end)
      end
    end

    property "confidence interval width > 0.4 always rejected" do
      check all(attrs <- evaluation_attrs_gen(), extra_width <- float(min: 0.01, max: 0.5)) do
        confidence = attrs.confidence
        # Create an interval wider than 0.4
        half = 0.21 + extra_width / 2.0
        lower = max(0.0, confidence - half)
        upper = min(1.0, lower + 0.41 + extra_width)

        # Ensure interval is actually > 0.4 wide
        if upper - lower > 0.4 do
          attrs = Map.put(attrs, :confidence_interval, [Float.round(lower, 4), Float.round(upper, 4)])

          # Also ensure confidence is within the interval
          attrs =
            if confidence < lower or confidence > upper do
              Map.put(attrs, :confidence, Float.round((lower + upper) / 2.0, 4))
            else
              attrs
            end

          changeset = Evaluation.changeset(%Evaluation{}, attrs)
          refute changeset.valid?
          assert Keyword.has_key?(changeset.errors, :confidence_interval)
        end
      end
    end

    property "methodology under 100 chars always rejected" do
      check all(
              attrs <- evaluation_attrs_gen(),
              short_method <- string(:alphanumeric, min_length: 10, max_length: 99)
            ) do
        attrs = Map.put(attrs, :methodology, short_method)

        changeset = Evaluation.changeset(%Evaluation{}, attrs)
        refute changeset.valid?
        # Could be :methodology error for length OR for missing required elements
        has_methodology_error = Keyword.has_key?(changeset.errors, :methodology)
        assert has_methodology_error
      end
    end

    property "uncertainty count below depth minimum always rejected" do
      depth_minimums = %{
        surface: 2,
        standard: 3,
        deep: 5,
        exhaustive: 8
      }

      check all(
              {depth, min_count} <- member_of(Enum.to_list(depth_minimums)),
              deficit <- integer(1..min_count)
            ) do
        target_count = max(0, min_count - deficit)

        # Only test depths where we can actually produce a shortfall
        if target_count < min_count do
          attrs = %{
            context_id: Ecto.UUID.generate(),
            overall_risk: :moderate,
            confidence: 0.5,
            confidence_interval: [0.35, 0.65],
            methodology: build_valid_methodology(),
            aggregation_method: :weighted_average,
            evaluator_id: "evaluator-test",
            evaluation_depth: depth,
            source_signal_ids: [Ecto.UUID.generate()],
            contradictory_signal_ids: [],
            excluded_signal_ids: [],
            uncertainties: Enum.map(1..max(target_count, 1), &"Uncertainty #{&1}: placeholder item noted"),
            assumptions: [],
            data_gaps: []
          }

          # Trim uncertainties to exactly target_count (which is below minimum)
          attrs = Map.put(attrs, :uncertainties, Enum.take(attrs.uncertainties, target_count))

          # For deep/exhaustive, add bias assessment and regulatory requirements
          attrs =
            if depth in [:deep, :exhaustive] do
              attrs
              |> Map.put(:bias_assessment, %{"selection_bias" => "assessed"})
              |> Map.put(:potential_biases, ["selection bias in data sources"])
              |> Map.put(:regulatory_framework, ["EU_DD"])
            else
              attrs
            end

          changeset = Evaluation.changeset(%Evaluation{}, attrs)
          refute changeset.valid?
          assert Keyword.has_key?(changeset.errors, :uncertainties)
        end
      end
    end

    property "validity period follows depth-risk matrix" do
      validity_matrix = %{
        {:surface, :minimal} => 30,
        {:surface, :low} => 30,
        {:surface, :moderate} => 30,
        {:surface, :high} => 30,
        {:surface, :critical} => 30,
        {:standard, :critical} => 7,
        {:standard, :high} => 14,
        {:standard, :minimal} => 45,
        {:standard, :low} => 45,
        {:standard, :moderate} => 45
      }

      check all(attrs <- evaluation_attrs_gen()) do
        # Remove valid_until to trigger auto-set
        attrs = Map.delete(attrs, :valid_until)

        before = DateTime.utc_now()
        changeset = Evaluation.changeset(%Evaluation{}, attrs)

        if changeset.valid? do
          depth = Ecto.Changeset.get_field(changeset, :evaluation_depth)
          risk = Ecto.Changeset.get_field(changeset, :overall_risk)
          valid_until = Ecto.Changeset.get_field(changeset, :valid_until)

          key = {depth, risk}

          if Map.has_key?(validity_matrix, key) do
            expected_days = Map.fetch!(validity_matrix, key)
            expected_date = DateTime.add(before, expected_days, :day)
            diff_seconds = abs(DateTime.diff(valid_until, expected_date, :second))

            # 1-day tolerance
            assert diff_seconds <= 86_400,
                   "Expected valid_until ~#{expected_days}d for {#{depth}, #{risk}}, diff=#{diff_seconds}s"
          end
        end
      end
    end

    property "effective_confidence decreases per contradiction, floor 0.1" do
      check all(
              attrs <- evaluation_attrs_gen(),
              contradiction_count <- integer(0..15)
            ) do
        changeset = Evaluation.changeset(%Evaluation{}, attrs)

        if changeset.valid? do
          base = Ecto.Changeset.get_field(changeset, :confidence)

          contradictory_ids = Enum.map(1..max(contradiction_count, 1), fn _ -> Ecto.UUID.generate() end)
          contradictory_ids = Enum.take(contradictory_ids, contradiction_count)

          eval_struct =
            changeset
            |> Ecto.Changeset.apply_changes()
            |> Map.put(:contradictory_signal_ids, contradictory_ids)

          effective = Evaluation.effective_confidence(eval_struct)
          expected = max(0.1, base - contradiction_count * 0.1)

          assert_in_delta effective, expected, 0.001
          assert effective >= 0.1, "effective_confidence #{effective} fell below floor 0.1"
        end
      end
    end
  end

  # ===========================================================================
  # DecisionDraft invariants
  # ===========================================================================

  describe "DecisionDraft invariants" do
    property "valid decision attrs always produce valid changeset" do
      check all(attrs <- decision_draft_attrs_gen()) do
        changeset = DecisionDraft.changeset(%DecisionDraft{}, attrs)

        assert changeset.valid?,
               "Expected valid changeset for recommendation=#{attrs.recommendation}, got errors: #{inspect(changeset.errors)}"
      end
    end

    property "proceed with confidence < 0.7 always rejected" do
      check all(
              attrs <- decision_draft_attrs_gen(),
              low_conf <- float(min: 0.1, max: 0.69)
            ) do
        attrs =
          attrs
          |> Map.put(:recommendation, :proceed)
          |> Map.put(:confidence, Float.round(low_conf, 4))
          |> Map.put(:rationale, rationale_for_recommendation(:proceed))
          |> Map.put(:decision_authority_level, :analyst_review)

        changeset = DecisionDraft.changeset(%DecisionDraft{}, attrs)
        refute changeset.valid?
        assert Keyword.has_key?(changeset.errors, :recommendation)
      end
    end

    property "reject with confidence < 0.6 always rejected" do
      check all(
              attrs <- decision_draft_attrs_gen(),
              low_conf <- float(min: 0.1, max: 0.59)
            ) do
        attrs =
          attrs
          |> Map.put(:recommendation, :reject)
          |> Map.put(:confidence, Float.round(low_conf, 4))
          |> Map.put(:rationale, rationale_for_recommendation(:reject))
          |> Map.put(:decision_authority_level, :senior_approval)
          |> Map.put(:regulatory_implications, ["Subject to NIS2 Directive"])
          |> Map.put(:compliance_requirements, ["Annual audit required"])

        changeset = DecisionDraft.changeset(%DecisionDraft{}, attrs)
        refute changeset.valid?
        assert Keyword.has_key?(changeset.errors, :recommendation)
      end
    end

    property "rationale under 150 chars always rejected" do
      check all(
              attrs <- decision_draft_attrs_gen(),
              short_rationale <- string(:alphanumeric, min_length: 10, max_length: 149)
            ) do
        attrs = Map.put(attrs, :rationale, short_rationale)

        changeset = DecisionDraft.changeset(%DecisionDraft{}, attrs)
        refute changeset.valid?
        assert Keyword.has_key?(changeset.errors, :rationale)
      end
    end

    property "proceed_with_conditions without conditions always rejected" do
      check all(attrs <- decision_draft_attrs_gen()) do
        attrs =
          attrs
          |> Map.put(:recommendation, :proceed_with_conditions)
          |> Map.put(:confidence, 0.72)
          |> Map.put(:rationale, rationale_for_recommendation(:proceed_with_conditions))
          |> Map.put(:decision_authority_level, :analyst_review)
          |> Map.put(:conditions, [])
          |> Map.put(:risk_mitigation_steps, ["Step one: implement monitoring"])

        changeset = DecisionDraft.changeset(%DecisionDraft{}, attrs)
        refute changeset.valid?
        assert Keyword.has_key?(changeset.errors, :conditions)
      end
    end

    property "expiration follows recommendation-authority matrix" do
      expiry_matrix = %{
        {:proceed, :system_recommendation} => 30,
        {:proceed, :analyst_review} => 90,
        {:proceed, :senior_approval} => 180,
        {:proceed, :board_decision} => 180,
        {:proceed_with_conditions, :system_recommendation} => 90,
        {:proceed_with_conditions, :analyst_review} => 90,
        {:proceed_with_conditions, :senior_approval} => 90,
        {:proceed_with_conditions, :board_decision} => 90,
        {:hold, :system_recommendation} => 30,
        {:hold, :analyst_review} => 30,
        {:hold, :senior_approval} => 30,
        {:hold, :board_decision} => 30,
        {:reject, :system_recommendation} => 365,
        {:reject, :analyst_review} => 365,
        {:reject, :senior_approval} => 365,
        {:reject, :board_decision} => 365
      }

      check all(attrs <- decision_draft_attrs_gen()) do
        # Remove expires_at to trigger auto-set
        attrs = Map.delete(attrs, :expires_at)

        before = DateTime.utc_now()
        changeset = DecisionDraft.changeset(%DecisionDraft{}, attrs)

        if changeset.valid? do
          recommendation = Ecto.Changeset.get_field(changeset, :recommendation)
          authority = Ecto.Changeset.get_field(changeset, :decision_authority_level)
          expires_at = Ecto.Changeset.get_field(changeset, :expires_at)

          key = {recommendation, authority}

          if Map.has_key?(expiry_matrix, key) do
            expected_days = Map.fetch!(expiry_matrix, key)
            expected_date = DateTime.add(before, expected_days, :day)
            diff_seconds = abs(DateTime.diff(expires_at, expected_date, :second))

            # 1-day tolerance
            assert diff_seconds <= 86_400,
                   "Expected expires_at ~#{expected_days}d for {#{recommendation}, #{authority}}, diff=#{diff_seconds}s"
          end
        end
      end
    end

    property "appeal deadline follows authority specs" do
      appeal_days_map = %{
        analyst_review: 14,
        senior_approval: 30
      }

      check all(attrs <- decision_draft_attrs_gen()) do
        # Remove appeal_deadline to trigger auto-set
        attrs = Map.delete(attrs, :appeal_deadline)

        before = DateTime.utc_now()
        changeset = DecisionDraft.changeset(%DecisionDraft{}, attrs)

        if changeset.valid? do
          authority = Ecto.Changeset.get_field(changeset, :decision_authority_level)

          if Map.has_key?(appeal_days_map, authority) do
            appeal_deadline = Ecto.Changeset.get_field(changeset, :appeal_deadline)

            if appeal_deadline do
              expected_days = Map.fetch!(appeal_days_map, authority)
              expected_date = DateTime.add(before, expected_days, :day)
              diff_seconds = abs(DateTime.diff(appeal_deadline, expected_date, :second))

              # 1-day tolerance
              assert diff_seconds <= 86_400,
                     "Expected appeal_deadline ~#{expected_days}d for #{authority}, diff=#{diff_seconds}s"
            end
          end
        end
      end
    end
  end

  # ===========================================================================
  # AuditEvent invariants
  # ===========================================================================

  describe "AuditEvent invariants" do
    property "valid audit event attrs always produce valid changeset" do
      check all(attrs <- audit_event_attrs_gen()) do
        changeset = AuditEvent.changeset(%AuditEvent{}, attrs)

        assert changeset.valid?,
               "Expected valid changeset, got errors: #{inspect(changeset.errors)}"
      end
    end

    property "content hash is deterministic" do
      check all(attrs <- audit_event_attrs_gen()) do
        changeset1 = AuditEvent.changeset(%AuditEvent{}, attrs)
        changeset2 = AuditEvent.changeset(%AuditEvent{}, attrs)

        hash1 = Ecto.Changeset.get_field(changeset1, :content_hash)
        hash2 = Ecto.Changeset.get_field(changeset2, :content_hash)

        assert hash1 == hash2, "Content hash must be deterministic for identical inputs"
        assert is_binary(hash1) and byte_size(hash1) == 64, "Expected 64-char hex SHA-256"
      end
    end

    property "creation events with before_state always rejected" do
      creation_types = [:context_created, :signal_created, :evaluation_created, :decision_drafted]

      check all(
              attrs <- audit_event_attrs_gen(),
              event_type <- member_of(creation_types)
            ) do
        attrs =
          attrs
          |> Map.put(:event_type, event_type)
          |> Map.put(:event_category, :creation)
          |> Map.put(:before_state, %{"old" => "state"})

        changeset = AuditEvent.changeset(%AuditEvent{}, attrs)
        refute changeset.valid?
        assert Keyword.has_key?(changeset.errors, :before_state)
      end
    end

    property "event types enforce minimum significance" do
      type_significance = %{
        context_locked: :critical,
        decision_approved: :critical,
        decision_implemented: :significant,
        decision_appealed: :critical,
        emergency_override: :court_evidence,
        audit_export: :significant
      }

      significance_levels = [:routine, :significant, :critical, :court_evidence]

      check all({event_type, min_sig} <- member_of(Enum.to_list(type_significance))) do
        min_index = Enum.find_index(significance_levels, &(&1 == min_sig))

        # Pick a significance below the minimum
        below_levels = Enum.take(significance_levels, min_index)

        if below_levels != [] do
          bad_sig = Enum.random(below_levels)

          # These are non-creation event types, so they need before_state
          attrs = %{
            event_type: event_type,
            event_category: :state_change,
            actor_id: "actor-test",
            actor_type: :system_service,
            resource_type: "DueDiligenceContext",
            resource_id: Ecto.UUID.generate(),
            action_taken: "State change to #{event_type}",
            before_state: %{"status" => "previous"},
            after_state: %{"status" => "new"},
            change_summary: "State transition event for regulatory tracking purposes",
            event_timestamp: DateTime.truncate(DateTime.utc_now(), :microsecond),
            regulatory_significance: bad_sig
          }

          changeset = AuditEvent.changeset(%AuditEvent{}, attrs)
          refute changeset.valid?
          assert Keyword.has_key?(changeset.errors, :regulatory_significance)
        end
      end
    end

    property "loaded records always produce immutability error" do
      check all(attrs <- audit_event_attrs_gen()) do
        loaded_event = Ecto.put_meta(%AuditEvent{}, source: "dd_audit_events", state: :loaded)
        changeset = AuditEvent.changeset(loaded_event, attrs)
        refute changeset.valid?

        base_errors = Keyword.get_values(changeset.errors, :base)
        has_immutability_error = Enum.any?(base_errors, fn {msg, _} -> String.contains?(msg, "immutable") end)
        assert has_immutability_error, "Expected immutability error on loaded record"
      end
    end
  end
end
