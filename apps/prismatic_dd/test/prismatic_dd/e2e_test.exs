defmodule PrismaticDd.E2eTest do
  use ExUnit.Case
  # NOT async - full system interaction with shared ETS

  alias PrismaticDd
  alias PrismaticDd.Schemas.{DueDiligenceContext, Signal, Evaluation, DecisionDraft, AuditEvent}

  @moduletag :e2e

  setup do
    # Clean stores
    for entity <- PrismaticDd.list_entities() do
      PrismaticDd.delete_entity(entity.id)
    end

    for rel <- PrismaticDd.list_relationships() do
      PrismaticDd.delete_relationship(rel.id)
    end

    for case_data <- PrismaticDd.list_cases() do
      PrismaticDd.delete_case(case_data.id)
    end

    :ok
  end

  # ============================================================================
  # Light DD Workflow
  # ============================================================================

  describe "light DD workflow" do
    test "complete light DD lifecycle" do
      # 1. Create person + company entities
      {:ok, person} = PrismaticDd.create_person("Jan Novak")
      {:ok, company} = PrismaticDd.create_company("Novak s.r.o.")
      {:ok, _rel} = PrismaticDd.create_relationship(person.id, company.id, :director_of)

      # 2. Create case
      {:ok, case_data} = PrismaticDd.create_case("Novak Light DD")
      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, person.id)
      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, company.id)

      # 3. Create DueDiligenceContext (light: only financial, system_recommendation OK)
      context_cs =
        DueDiligenceContext.changeset(%DueDiligenceContext{}, %{
          entity_id: company.id,
          entity_type: :company,
          entity_name: "Novak s.r.o.",
          scope: [:financial],
          timeframe: :express,
          dd_depth: :light,
          created_by: "system@test.com",
          authority_level: :system_recommendation
        })

      assert context_cs.valid?
      context = %{Ecto.Changeset.apply_changes(context_cs) | id: Ecto.UUID.generate()}

      # 4. Verify 7-day investigation deadline
      deadline = context.investigation_deadline
      assert DateTime.diff(deadline, DateTime.utc_now(), :day) in 6..8

      # 5. Verify 90-day evidence staleness
      assert DueDiligenceContext.evidence_staleness_days(context) == 90

      # 6. Create financial signal
      signal_cs =
        Signal.changeset(%Signal{}, %{
          context_id: context.id,
          domain: :financial,
          type: :document,
          source: "annual_report_2025.pdf",
          source_type: :primary,
          content: "Revenue increased 12% year-over-year with stable margins.",
          confidence: 0.75,
          observed_at: DateTime.add(DateTime.utc_now(), -3600, :second),
          collector_id: "system-agent",
          source_reliability: :good,
          information_quality: :verified,
          collection_method: "automated_scrape",
          provenance: %{
            "source_url" => "https://example.com/report",
            "access_method" => "download",
            "jurisdiction" => "CZ"
          }
        })

      assert signal_cs.valid?
      signal = Ecto.Changeset.apply_changes(signal_cs)

      # 7. Verify signal expiration is 90 days (financial domain)
      expires_days = DateTime.diff(signal.expires_at, signal.observed_at, :day)
      assert expires_days in 89..91

      # 8. Create evaluation (surface depth)
      eval_cs =
        Evaluation.changeset(%Evaluation{}, %{
          context_id: context.id,
          overall_risk: :low,
          confidence: 0.7,
          confidence_interval: [0.55, 0.85],
          methodology:
            "This evaluation uses signal collection with weighted scoring methodology. " <>
              "Each signal is assigned a weight proportional to source reliability. " <>
              "We then aggregate all weighted scores and derive a confidence level.",
          aggregation_method: :weighted_average,
          evaluation_depth: :surface,
          evaluator_id: "system-agent",
          source_signal_ids: [signal.id || Ecto.UUID.generate()],
          uncertainties: [
            "Limited financial data for Q4",
            "No on-site verification performed"
          ],
          data_gaps: ["Missing 2024 Q4 report"]
        })

      assert eval_cs.valid?
      eval = Ecto.Changeset.apply_changes(eval_cs)

      # 9. Verify risk score
      assert Evaluation.risk_score(:low) == 30

      # 10. Create decision draft (hold - system can hold)
      draft_cs =
        DecisionDraft.changeset(%DecisionDraft{}, %{
          context_id: context.id,
          evaluation_id: eval.id || Ecto.UUID.generate(),
          recommendation: :hold,
          confidence: 0.5,
          rationale:
            "There is uncertainty in the financial data that requires additional data collection. " <>
              "We recommend to hold this decision pending further analysis and additional evidence gathering.",
          decision_authority_level: :analyst_review,
          decision_maker_id: "analyst@test.com",
          supporting_evidence_ids: [Ecto.UUID.generate()],
          key_evidence_summary:
            "Financial report shows positive growth but Q4 data is missing, creating gaps in assessment."
        })

      assert draft_cs.valid?
    end

    test "financial signal expiration is 90 days" do
      signal = build_signal(:financial)
      expires_days = DateTime.diff(signal.expires_at, signal.observed_at, :day)
      assert expires_days in 89..91
    end

    test "evidence staleness threshold is 90 days for light DD" do
      context = build_context(:light)
      assert DueDiligenceContext.evidence_staleness_days(context) == 90
    end
  end

  # ============================================================================
  # Standard DD Workflow
  # ============================================================================

  describe "standard DD workflow" do
    test "multi-domain assessment with analyst review" do
      # Create entities, relationships, case
      {:ok, person} = PrismaticDd.create_person("Eva Svobodova")
      {:ok, company} = PrismaticDd.create_company("Svoboda Holdings a.s.")
      {:ok, _rel} = PrismaticDd.create_relationship(person.id, company.id, :shareholder_of)

      {:ok, case_data} = PrismaticDd.create_case("Svoboda Standard DD")
      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, person.id)
      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, company.id)

      # Context: dd_depth: :standard, scope: [:financial, :legal]
      # Authority must be >= :senior_approval (because :legal bumps it up)
      context_cs =
        DueDiligenceContext.changeset(%DueDiligenceContext{}, %{
          entity_id: company.id,
          entity_type: :company,
          entity_name: "Svoboda Holdings a.s.",
          scope: [:financial, :legal],
          timeframe: :standard,
          dd_depth: :standard,
          created_by: "analyst@test.com",
          authority_level: :senior_approval
        })

      assert context_cs.valid?
      context = %{Ecto.Changeset.apply_changes(context_cs) | id: Ecto.UUID.generate()}

      # Collect 2 signals: financial + legal
      financial_signal_cs =
        Signal.changeset(%Signal{}, %{
          context_id: context.id,
          domain: :financial,
          type: :document,
          source: "balance_sheet_2025.pdf",
          source_type: :primary,
          content: "Company balance sheet shows stable assets with moderate debt-to-equity ratio.",
          confidence: 0.8,
          observed_at: DateTime.add(DateTime.utc_now(), -7200, :second),
          collector_id: "analyst-agent",
          source_reliability: :good,
          information_quality: :verified,
          collection_method: "manual_review",
          provenance: %{
            "source_url" => "https://or.justice.cz/report",
            "access_method" => "download",
            "jurisdiction" => "CZ"
          }
        })

      assert financial_signal_cs.valid?
      financial_signal = Ecto.Changeset.apply_changes(financial_signal_cs)

      legal_signal_cs =
        Signal.changeset(%Signal{}, %{
          context_id: context.id,
          domain: :legal,
          type: :external_report,
          source: "court_registry_search.pdf",
          source_type: :primary,
          content: "No pending litigation found in Czech court registry for subject entity.",
          confidence: 0.75,
          observed_at: DateTime.add(DateTime.utc_now(), -3600, :second),
          collector_id: "legal-agent",
          source_reliability: :good,
          information_quality: :verified,
          collection_method: "automated_scrape",
          provenance: %{
            "source_url" => "https://isir.justice.cz",
            "access_method" => "api_query",
            "jurisdiction" => "CZ"
          }
        })

      assert legal_signal_cs.valid?
      legal_signal = Ecto.Changeset.apply_changes(legal_signal_cs)

      # Evaluation: :standard depth, 3+ uncertainties
      eval_cs =
        Evaluation.changeset(%Evaluation{}, %{
          context_id: context.id,
          overall_risk: :moderate,
          confidence: 0.7,
          confidence_interval: [0.55, 0.85],
          methodology:
            "This evaluation uses signal collection across financial and legal domains " <>
              "with weighted scoring based on source reliability. Each signal is assigned a weight " <>
              "and we aggregate all weighted scores to derive the confidence level.",
          aggregation_method: :weighted_average,
          evaluation_depth: :standard,
          evaluator_id: "senior-analyst",
          source_signal_ids: [
            financial_signal.id || Ecto.UUID.generate(),
            legal_signal.id || Ecto.UUID.generate()
          ],
          uncertainties: [
            "Limited historical financial trend data available",
            "Court registry may not reflect recent filings",
            "No on-site operational verification conducted"
          ],
          data_gaps: ["Missing beneficial ownership chain details"]
        })

      assert eval_cs.valid?
      eval = Ecto.Changeset.apply_changes(eval_cs)

      # Decision: :proceed_with_conditions, requires conditions + mitigation
      draft_cs =
        DecisionDraft.changeset(%DecisionDraft{}, %{
          context_id: context.id,
          evaluation_id: eval.id || Ecto.UUID.generate(),
          recommendation: :proceed_with_conditions,
          confidence: 0.7,
          rationale:
            "Based on the condition that financial health is stable and no legal issues found, " <>
              "we recommend to proceed with conditions. Risk mitigation measures include quarterly " <>
              "financial reviews and beneficial ownership verification to mitigate remaining uncertainties.",
          decision_authority_level: :senior_approval,
          decision_maker_id: "senior-analyst@test.com",
          conditions: [
            "Quarterly financial review required",
            "Beneficial ownership chain must be verified within 30 days"
          ],
          risk_mitigation_steps: [
            "Establish ongoing financial monitoring",
            "Verify beneficial ownership through independent sources"
          ],
          supporting_evidence_ids: [Ecto.UUID.generate()],
          key_evidence_summary:
            "Financial analysis shows stable balance sheet. Legal search confirms no pending " <>
              "litigation. Beneficial ownership chain requires further verification.",
          regulatory_implications: ["Czech Commercial Code compliance required"],
          compliance_requirements: ["Quarterly reporting obligation per investment agreement"]
        })

      assert draft_cs.valid?
    end

    test "contradiction preservation through signal pipeline" do
      context_id = Ecto.UUID.generate()

      # Create first signal
      signal1_cs =
        Signal.changeset(%Signal{}, %{
          context_id: context_id,
          domain: :financial,
          type: :document,
          source: "annual_report_2024.pdf",
          source_type: :primary,
          content: "Company reports stable revenue growth of 15% year over year.",
          confidence: 0.8,
          observed_at: DateTime.add(DateTime.utc_now(), -7200, :second),
          collector_id: "agent-1",
          source_reliability: :good,
          information_quality: :verified,
          collection_method: "manual_review",
          provenance: %{
            "source_url" => "https://example.com/report1",
            "access_method" => "download",
            "jurisdiction" => "CZ"
          }
        })

      assert signal1_cs.valid?
      signal1 = Ecto.Changeset.apply_changes(signal1_cs)

      # Create contradicting signal in same domain
      signal2_cs =
        Signal.changeset(%Signal{}, %{
          context_id: context_id,
          domain: :financial,
          type: :external_report,
          source: "credit_agency_report.pdf",
          source_type: :secondary,
          content: "Credit agency downgrades company outlook due to declining margins.",
          confidence: 0.7,
          observed_at: DateTime.add(DateTime.utc_now(), -1800, :second),
          collector_id: "agent-2",
          source_reliability: :good,
          information_quality: :verified,
          collection_method: "api_query",
          contradicts_signal_ids: [signal1.id || Ecto.UUID.generate()],
          provenance: %{
            "source_url" => "https://example.com/credit",
            "access_method" => "api",
            "jurisdiction" => "CZ"
          }
        })

      assert signal2_cs.valid?
      signal2 = Ecto.Changeset.apply_changes(signal2_cs)

      # Verify Signal.has_contradictions? on contradicting signal
      assert Signal.has_contradictions?(signal2)
      refute Signal.has_contradictions?(signal1)

      # Mark first signal as :contradicted via status_changeset
      contradicted_cs =
        Signal.status_changeset(signal1, %{
          status: :contradicted,
          contradicts_signal_ids: [signal2.id || Ecto.UUID.generate()]
        })

      assert contradicted_cs.valid?

      # Create Evaluation with contradictory_signal_ids
      eval_cs =
        Evaluation.changeset(%Evaluation{}, %{
          context_id: context_id,
          overall_risk: :moderate,
          confidence: 0.65,
          confidence_interval: [0.50, 0.80],
          methodology:
            "This evaluation uses signal collection with weighted average methodology. " <>
              "Each signal is assigned a weight based on source reliability. " <>
              "We aggregate all weighted scores and derive the confidence level.",
          aggregation_method: :weighted_average,
          evaluation_depth: :standard,
          evaluator_id: "analyst",
          source_signal_ids: [signal1.id || Ecto.UUID.generate()],
          contradictory_signal_ids: [signal2.id || Ecto.UUID.generate()],
          uncertainties: [
            "Contradictory financial signals detected",
            "Revenue growth claim conflicts with credit downgrade",
            "Unable to reconcile without additional data"
          ],
          data_gaps: ["Missing management commentary on margin decline"]
        })

      assert eval_cs.valid?
      eval = Ecto.Changeset.apply_changes(eval_cs)

      # Verify effective_confidence is penalized
      effective = Evaluation.effective_confidence(eval)
      assert effective < eval.confidence
      # 1 contradictory signal = 0.1 penalty -> 0.65 - 0.1 = 0.55
      assert_in_delta effective, 0.55, 0.01
    end

    test "graph traversal within case scope" do
      # Create A -> B -> C -> D
      {:ok, entity_a} = PrismaticDd.create_person("Entity A")
      {:ok, entity_b} = PrismaticDd.create_company("Entity B")
      {:ok, entity_c} = PrismaticDd.create_person("Entity C")
      {:ok, entity_d} = PrismaticDd.create_company("Entity D")

      {:ok, _} = PrismaticDd.create_relationship(entity_a.id, entity_b.id, :director_of)
      {:ok, _} = PrismaticDd.create_relationship(entity_b.id, entity_c.id, :employs)
      {:ok, _} = PrismaticDd.create_relationship(entity_c.id, entity_d.id, :invested_in)

      # Add A, B, C to case (not D)
      {:ok, case_data} = PrismaticDd.create_case("Scoped Graph Test")
      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, entity_a.id)
      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, entity_b.id)
      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, entity_c.id)

      # case_graph returns only relationships between case entities (A->B, B->C)
      {:ok, case_rels} = PrismaticDd.case_graph(case_data.id)
      rel_pairs = Enum.map(case_rels, fn r -> {r.from_id, r.to_id} end) |> MapSet.new()

      assert MapSet.member?(rel_pairs, {entity_a.id, entity_b.id})
      assert MapSet.member?(rel_pairs, {entity_b.id, entity_c.id})
      # C->D should NOT be in case graph since D is not in case
      refute MapSet.member?(rel_pairs, {entity_c.id, entity_d.id})

      # Explore from A with depth 2 covers A, B, C
      exploration = PrismaticDd.explore(entity_a.id, depth: 2)
      assert exploration.center.id == entity_a.id
      related_ids = Enum.map(exploration.related, & &1.entity.id) |> MapSet.new()
      assert MapSet.member?(related_ids, entity_b.id)
      assert MapSet.member?(related_ids, entity_c.id)
    end

    test "authority escalation for legal scope" do
      # light + legal -> minimum authority :analyst_review
      light_legal =
        DueDiligenceContext.changeset(%DueDiligenceContext{}, %{
          entity_id: "e1",
          entity_type: :company,
          entity_name: "Test",
          scope: [:financial, :legal],
          timeframe: :standard,
          dd_depth: :light,
          created_by: "test",
          authority_level: :system_recommendation
        })

      refute light_legal.valid?

      # standard + legal -> minimum :senior_approval
      std_legal =
        DueDiligenceContext.changeset(%DueDiligenceContext{}, %{
          entity_id: "e1",
          entity_type: :company,
          entity_name: "Test",
          scope: [:financial, :legal],
          timeframe: :standard,
          dd_depth: :standard,
          created_by: "test",
          authority_level: :analyst_review
        })

      refute std_legal.valid?
    end
  end

  # ============================================================================
  # Deep DD Workflow
  # ============================================================================

  describe "deep DD workflow" do
    test "comprehensive assessment with senior approval" do
      # Context: dd_depth: :deep, scope: [:financial, :legal, :operational]
      # Authority: :senior_approval
      context_cs =
        DueDiligenceContext.changeset(%DueDiligenceContext{}, %{
          entity_id: "deep-entity-1",
          entity_type: :company,
          entity_name: "DeepCorp s.r.o.",
          scope: [:financial, :legal, :operational],
          timeframe: :comprehensive,
          dd_depth: :deep,
          created_by: "senior@test.com",
          authority_level: :senior_approval
        })

      assert context_cs.valid?
      context = %{Ecto.Changeset.apply_changes(context_cs) | id: Ecto.UUID.generate()}

      # Signals across all 3 domains
      signal_ids =
        Enum.map([:financial, :legal, :operational], fn domain ->
          cs =
            Signal.changeset(%Signal{}, %{
              context_id: context.id,
              domain: domain,
              type: :document,
              source: "#{domain}_report.pdf",
              source_type: :primary,
              content: "Detailed #{domain} domain analysis report with comprehensive findings.",
              confidence: 0.75,
              observed_at: DateTime.add(DateTime.utc_now(), -3600, :second),
              collector_id: "deep-agent",
              source_reliability: :good,
              information_quality: :verified,
              collection_method: "manual_review",
              provenance: %{
                "source_url" => "https://example.com/#{domain}",
                "access_method" => "download",
                "jurisdiction" => "CZ"
              }
            })

          assert cs.valid?
          signal = Ecto.Changeset.apply_changes(cs)
          signal.id || Ecto.UUID.generate()
        end)

      # Evaluation: :deep, 5+ uncertainties, bias_assessment, potential_biases, regulatory_framework
      eval_cs =
        Evaluation.changeset(%Evaluation{}, %{
          context_id: context.id,
          overall_risk: :moderate,
          confidence: 0.7,
          confidence_interval: [0.55, 0.85],
          methodology:
            "This evaluation uses comprehensive signal collection across financial, legal, and " <>
              "operational domains with weighted average methodology. Each signal is assigned a weight " <>
              "based on source reliability and cross-verification status. We then aggregate all " <>
              "weighted scores and derive a confidence level for each domain and overall.",
          aggregation_method: :weighted_average,
          evaluation_depth: :deep,
          evaluator_id: "senior-evaluator",
          source_signal_ids: signal_ids,
          uncertainties: [
            "Limited operational site visit data available",
            "Legal jurisdiction complexity across multiple entities",
            "Financial projections rely on management estimates",
            "No independent technical audit conducted",
            "Regulatory landscape evolving with upcoming EU directive"
          ],
          data_gaps: ["Missing subsidiary financial consolidation"],
          potential_biases: [
            "Management-provided financial data may contain optimistic bias",
            "Single-source legal assessment may miss local jurisdiction nuances"
          ],
          bias_assessment: %{
            "methodology" => "Cross-source verification applied where possible",
            "identified_biases" => ["management_optimism", "single_source_legal"],
            "mitigation_applied" => true
          },
          regulatory_framework: ["EU_DD", "Czech_Commercial_Code"]
        })

      assert eval_cs.valid?
      eval = Ecto.Changeset.apply_changes(eval_cs)

      # Decision: :proceed with confidence >= 0.8
      draft_cs =
        DecisionDraft.changeset(%DecisionDraft{}, %{
          context_id: context.id,
          evaluation_id: eval.id || Ecto.UUID.generate(),
          recommendation: :proceed,
          confidence: 0.8,
          rationale:
            "After comprehensive deep due diligence across financial, legal, and operational domains, " <>
              "the risk profile is moderate with manageable uncertainties. The benefit of proceeding " <>
              "outweighs identified risks. We recommend to proceed with ongoing monitoring.",
          decision_authority_level: :senior_approval,
          decision_maker_id: "senior@test.com",
          supporting_evidence_ids: [Ecto.UUID.generate()],
          key_evidence_summary:
            "Three-domain assessment shows moderate risk with stable financials, clear legal standing, " <>
              "and adequate operational controls. Remaining gaps are manageable with monitoring.",
          regulatory_implications: ["EU Due Diligence Directive compliance verified"],
          compliance_requirements: ["Annual reassessment required per regulatory framework"]
        })

      assert draft_cs.valid?

      # Audit event for decision
      resource_id = Ecto.UUID.generate()

      audit_cs =
        AuditEvent.changeset(%AuditEvent{}, %{
          context_id: context.id,
          event_type: :decision_drafted,
          event_category: :creation,
          actor_id: "senior@test.com",
          actor_type: :human_user,
          actor_session_id: "session-#{Ecto.UUID.generate()}",
          resource_type: "DecisionDraft",
          resource_id: resource_id,
          action_taken: "Created decision draft for DeepCorp DD",
          after_state: %{"recommendation" => "proceed", "confidence" => 0.8},
          change_summary: "New decision draft created with proceed recommendation",
          event_timestamp: DateTime.utc_now()
        })

      assert audit_cs.valid?
      audit_event = Ecto.Changeset.apply_changes(audit_cs)

      # Verify audit event integrity
      assert AuditEvent.verify_integrity(audit_event)
    end

    test "evaluation validity periods by risk level" do
      # deep + critical -> 14 days
      critical_eval = build_evaluation(:deep, :critical)
      critical_days = DateTime.diff(critical_eval.valid_until, DateTime.utc_now(), :day)
      assert critical_days in 13..15

      # deep + high -> 30 days
      high_eval = build_evaluation(:deep, :high)
      high_days = DateTime.diff(high_eval.valid_until, DateTime.utc_now(), :day)
      assert high_days in 29..31

      # deep + low -> 90 days
      low_eval = build_evaluation(:deep, :low)
      low_days = DateTime.diff(low_eval.valid_until, DateTime.utc_now(), :day)
      assert low_days in 89..91
    end

    test "context locking for court admissibility" do
      # Create context in :completed status (bypassing changeset validation for setup)
      context_cs =
        DueDiligenceContext.changeset(%DueDiligenceContext{}, %{
          entity_id: "lock-test-entity",
          entity_type: :company,
          entity_name: "LockTest Corp",
          scope: [:financial],
          timeframe: :standard,
          dd_depth: :light,
          created_by: "test@test.com",
          authority_level: :system_recommendation,
          status: :draft,
          assumptions: ["The entity financial records are complete and accurate as filed"]
        })

      assert context_cs.valid?
      context = Ecto.Changeset.apply_changes(context_cs)

      # Manually set status to :completed for lock test
      completed_context = %{context | status: :completed}

      # Lock with lock_changeset
      lock_cs =
        DueDiligenceContext.lock_changeset(completed_context, %{
          locked_by: "senior@test.com",
          lock_reason: "Investigation complete, locking for court admissibility"
        })

      assert lock_cs.valid?
      locked = Ecto.Changeset.apply_changes(lock_cs)

      # Verify immutable? returns true
      assert DueDiligenceContext.immutable?(locked)

      # Verify further changeset on locked struct fails
      modify_cs =
        DueDiligenceContext.changeset(locked, %{
          entity_name: "Modified Name"
        })

      refute modify_cs.valid?
    end
  end

  # ============================================================================
  # Forensic DD Workflow
  # ============================================================================

  describe "forensic DD workflow" do
    test "full board-level decision with all domains" do
      all_domains = [:financial, :legal, :technical, :operational, :reputational, :regulatory]

      # Context: dd_depth: :forensic, ALL 6 domains
      # Authority: :board_decision
      context_cs =
        DueDiligenceContext.changeset(%DueDiligenceContext{}, %{
          entity_id: "forensic-entity-1",
          entity_type: :company,
          entity_name: "ForensicTarget a.s.",
          scope: all_domains,
          timeframe: :comprehensive,
          dd_depth: :forensic,
          created_by: "board@test.com",
          authority_level: :board_decision
        })

      assert context_cs.valid?
      context = %{Ecto.Changeset.apply_changes(context_cs) | id: Ecto.UUID.generate()}

      # 6 signals (one per domain)
      signal_ids =
        Enum.map(all_domains, fn domain ->
          cs =
            Signal.changeset(%Signal{}, %{
              context_id: context.id,
              domain: domain,
              type: :document,
              source: "forensic_#{domain}_analysis.pdf",
              source_type: :primary,
              content: "Comprehensive forensic #{domain} domain analysis with detailed findings.",
              confidence: 0.75,
              observed_at: DateTime.add(DateTime.utc_now(), -3600, :second),
              collector_id: "forensic-agent",
              source_reliability: :good,
              information_quality: :verified,
              collection_method: "manual_review",
              provenance: %{
                "source_url" => "https://example.com/forensic/#{domain}",
                "access_method" => "secure_download",
                "jurisdiction" => "CZ"
              }
            })

          assert cs.valid?
          signal = Ecto.Changeset.apply_changes(cs)
          signal.id || Ecto.UUID.generate()
        end)

      # Evaluation: :exhaustive, 8+ uncertainties, bias_assessment, regulatory_framework
      eval_cs =
        Evaluation.changeset(%Evaluation{}, %{
          context_id: context.id,
          overall_risk: :high,
          confidence: 0.7,
          confidence_interval: [0.55, 0.85],
          methodology:
            "This exhaustive evaluation uses signal collection across all six DD domains with " <>
              "weighted average methodology. Each signal is assigned a weight based on source " <>
              "reliability, information quality, and cross-verification. We then aggregate all " <>
              "weighted scores and derive a confidence level for the overall risk assessment.",
          aggregation_method: :weighted_average,
          evaluation_depth: :exhaustive,
          evaluator_id: "forensic-evaluator",
          source_signal_ids: signal_ids,
          uncertainties: [
            "Complex corporate structure limits transparency",
            "Cross-border regulatory implications not fully mapped",
            "Historical financial data has gaps in Q2 2024",
            "Technical infrastructure audit was limited in scope",
            "Operational processes rely on self-reported metrics",
            "Reputational assessment based on limited media coverage",
            "Regulatory compliance across multiple jurisdictions uncertain",
            "Beneficial ownership chain has unverified nodes"
          ],
          data_gaps: ["Missing subsidiary financials for 2 entities"],
          potential_biases: [
            "Management cooperation may introduce information asymmetry bias",
            "Limited independent verification of operational metrics"
          ],
          bias_assessment: %{
            "methodology" => "Independent cross-verification and multi-source triangulation",
            "identified_biases" => ["information_asymmetry", "limited_independent_verification"],
            "mitigation_applied" => true
          },
          regulatory_framework: ["EU_DD", "NIS2", "GDPR", "Czech_Commercial_Code"]
        })

      assert eval_cs.valid?
      eval = Ecto.Changeset.apply_changes(eval_cs)

      # Decision: :reject, confidence >= 0.6
      draft_cs =
        DecisionDraft.changeset(%DecisionDraft{}, %{
          context_id: context.id,
          evaluation_id: eval.id || Ecto.UUID.generate(),
          recommendation: :reject,
          confidence: 0.75,
          rationale:
            "Forensic due diligence reveals unacceptable risk levels across multiple domains. " <>
              "The combination of complex corporate structure, cross-border regulatory uncertainty, " <>
              "and data gaps creates a risk profile that warrants rejection of the proposed engagement. " <>
              "We recommend to reject based on the high overall risk assessment.",
          decision_authority_level: :board_decision,
          decision_maker_id: "board-chair@test.com",
          supporting_evidence_ids: Enum.map(1..3, fn _ -> Ecto.UUID.generate() end),
          key_evidence_summary:
            "Six-domain forensic assessment reveals high risk with complex corporate structure, " <>
              "cross-border regulatory issues, and significant data gaps that cannot be resolved.",
          regulatory_implications: [
            "NIS2 compliance gaps identified",
            "GDPR data processing concerns"
          ],
          compliance_requirements: [
            "Board resolution required for rejection",
            "Notification to counterparty within 30 days"
          ]
        })

      assert draft_cs.valid?

      # Full audit event chain
      resource_id = Ecto.UUID.generate()

      audit_cs =
        AuditEvent.changeset(%AuditEvent{}, %{
          context_id: context.id,
          event_type: :decision_drafted,
          event_category: :creation,
          actor_id: "board-chair@test.com",
          actor_type: :human_user,
          actor_session_id: "board-session-#{Ecto.UUID.generate()}",
          resource_type: "DecisionDraft",
          resource_id: resource_id,
          action_taken: "Created forensic-level decision draft with rejection",
          after_state: %{"recommendation" => "reject", "confidence" => 0.75},
          change_summary: "Forensic DD decision draft created with reject recommendation",
          event_timestamp: DateTime.utc_now()
        })

      assert audit_cs.valid?
      audit_event = Ecto.Changeset.apply_changes(audit_cs)
      assert AuditEvent.verify_integrity(audit_event)

      # Lock context for court admissibility
      completed_context = %{context | status: :completed,
        assumptions: ["All available evidence has been reviewed and cross-verified"]}

      lock_cs =
        DueDiligenceContext.lock_changeset(completed_context, %{
          locked_by: "board-chair@test.com",
          lock_reason: "Forensic investigation complete, locking for regulatory record"
        })

      assert lock_cs.valid?
      locked = Ecto.Changeset.apply_changes(lock_cs)
      assert DueDiligenceContext.immutable?(locked)
    end

    test "signal status transitions" do
      base_signal = build_signal(:financial)

      # active -> contradicted (valid)
      cs1 = Signal.status_changeset(base_signal, %{status: :contradicted})
      assert cs1.valid?

      # contradicted -> active (valid, un-contradicted)
      contradicted_signal = %{base_signal | status: :contradicted}
      cs2 = Signal.status_changeset(contradicted_signal, %{status: :active})
      assert cs2.valid?

      # active -> obsolete (valid)
      cs3 = Signal.status_changeset(base_signal, %{status: :obsolete})
      assert cs3.valid?

      # obsolete -> superseded (valid)
      obsolete_signal = %{base_signal | status: :obsolete}
      cs4 = Signal.status_changeset(obsolete_signal, %{status: :superseded})
      assert cs4.valid?

      # active -> invalid (valid)
      cs5 = Signal.status_changeset(base_signal, %{status: :invalid})
      assert cs5.valid?

      # Test invalid transitions fail
      # contradicted -> obsolete (invalid)
      cs_invalid1 = Signal.status_changeset(contradicted_signal, %{status: :obsolete})
      refute cs_invalid1.valid?

      # superseded -> active (invalid)
      superseded_signal = %{base_signal | status: :superseded}
      cs_invalid2 = Signal.status_changeset(superseded_signal, %{status: :active})
      refute cs_invalid2.valid?

      # invalid -> active (invalid)
      invalid_signal = %{base_signal | status: :invalid}
      cs_invalid3 = Signal.status_changeset(invalid_signal, %{status: :active})
      refute cs_invalid3.valid?
    end

    test "audit trail immutability and tamper detection" do
      resource_id = Ecto.UUID.generate()

      # Create audit event
      audit_cs =
        AuditEvent.changeset(%AuditEvent{}, %{
          event_type: :signal_created,
          event_category: :creation,
          actor_id: "test-actor",
          actor_type: :system_service,
          resource_type: "Signal",
          resource_id: resource_id,
          action_taken: "Created new financial signal",
          after_state: %{"domain" => "financial", "confidence" => 0.75},
          change_summary: "New financial signal created for investigation",
          event_timestamp: DateTime.utc_now()
        })

      assert audit_cs.valid?
      event = Ecto.Changeset.apply_changes(audit_cs)

      # Verify verify_integrity returns true
      assert AuditEvent.verify_integrity(event)

      # Manually modify a field and verify integrity fails
      tampered_event = %{event | action_taken: "TAMPERED action description"}
      refute AuditEvent.verify_integrity(tampered_event)

      # Verify loaded record immutability (simulating a loaded record)
      loaded_event = Ecto.put_meta(event, state: :loaded)

      immutable_cs =
        AuditEvent.changeset(loaded_event, %{
          action_taken: "Attempted modification"
        })

      refute immutable_cs.valid?
    end

    test "decision business rules validation" do
      base_attrs = %{
        context_id: Ecto.UUID.generate(),
        evaluation_id: Ecto.UUID.generate(),
        recommendation: :proceed,
        confidence: 0.8,
        rationale:
          "The risk and benefit analysis shows a favorable outcome for this engagement. We recommend " <>
            "to proceed based on comprehensive risk assessment across all evaluated domains with confidence.",
        decision_authority_level: :analyst_review,
        decision_maker_id: "analyst@test.com",
        supporting_evidence_ids: [Ecto.UUID.generate()],
        key_evidence_summary:
          "Comprehensive assessment across financial and operational domains shows acceptable risk levels."
      }

      # Build a valid decision first
      valid_cs = DecisionDraft.changeset(%DecisionDraft{}, base_attrs)
      assert valid_cs.valid?
      valid_decision = Ecto.Changeset.apply_changes(valid_cs)

      # Create expired decision -> validate_business_rules error
      expired_decision = %{valid_decision | expires_at: DateTime.add(DateTime.utc_now(), -1, :day)}
      assert {:error, "Decision has expired and cannot be executed"} =
               DecisionDraft.validate_business_rules(expired_decision)

      # Proceed with low confidence -> error
      low_conf_decision = %{valid_decision | confidence: 0.5}
      assert {:error, "Insufficient confidence for proceed recommendation"} =
               DecisionDraft.validate_business_rules(low_conf_decision)

      # Proceed_with_conditions without conditions -> error
      conditional_decision = %{valid_decision |
        recommendation: :proceed_with_conditions,
        conditions: []
      }
      assert {:error, "Conditional proceed requires explicit conditions"} =
               DecisionDraft.validate_business_rules(conditional_decision)
    end
  end

  # ============================================================================
  # Cross-Depth Invariants
  # ============================================================================

  describe "cross-depth invariants" do
    test "scope completeness escalates with depth" do
      depth_scope_pairs = [
        {:light, [:financial]},
        {:standard, [:financial, :legal]},
        {:deep, [:financial, :legal, :operational]},
        {:forensic, [:financial, :legal, :technical, :operational, :reputational, :regulatory]}
      ]

      for {depth, min_scope} <- depth_scope_pairs do
        authority = authority_for_depth(depth, min_scope)

        # Valid with full scope
        valid_cs =
          DueDiligenceContext.changeset(%DueDiligenceContext{}, %{
            entity_id: "test-#{depth}",
            entity_type: :company,
            entity_name: "Test #{depth}",
            scope: min_scope,
            timeframe: :standard,
            dd_depth: depth,
            created_by: "test@test.com",
            authority_level: authority
          })

        assert valid_cs.valid?,
               "Expected valid changeset for #{depth} with scope #{inspect(min_scope)}, " <>
                 "got errors: #{inspect(valid_cs.errors)}"

        # Invalid with insufficient scope (one less than required)
        if length(min_scope) > 1 do
          insufficient_scope = Enum.take(min_scope, length(min_scope) - 1)

          insufficient_cs =
            DueDiligenceContext.changeset(%DueDiligenceContext{}, %{
              entity_id: "test-insufficient-#{depth}",
              entity_type: :company,
              entity_name: "Test Insufficient #{depth}",
              scope: insufficient_scope,
              timeframe: :standard,
              dd_depth: depth,
              created_by: "test@test.com",
              authority_level: authority
            })

          refute insufficient_cs.valid?,
                 "Expected invalid changeset for #{depth} with insufficient scope #{inspect(insufficient_scope)}"
        end
      end
    end

    test "risk score monotonicity preserved" do
      levels = [:minimal, :low, :moderate, :high, :critical]
      scores = Enum.map(levels, &Evaluation.risk_score/1)
      assert scores == Enum.sort(scores)
      # All different (strict monotonicity)
      assert Enum.uniq(scores) == scores
    end

    test "entity-case-graph consistency" do
      # Create 3 entities, 2 relationships
      {:ok, e1} = PrismaticDd.create_person("Graph E1")
      {:ok, e2} = PrismaticDd.create_company("Graph E2")
      {:ok, e3} = PrismaticDd.create_person("Graph E3")

      {:ok, _r1} = PrismaticDd.create_relationship(e1.id, e2.id, :director_of)
      {:ok, _r2} = PrismaticDd.create_relationship(e2.id, e3.id, :employs)

      # Add 2 to case, verify case_graph filters correctly
      {:ok, case_data} = PrismaticDd.create_case("Graph Consistency Test")
      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, e1.id)
      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, e2.id)

      {:ok, rels_before} = PrismaticDd.case_graph(case_data.id)
      rel_pairs_before = Enum.map(rels_before, fn r -> {r.from_id, r.to_id} end) |> MapSet.new()

      # Only e1->e2 should be in graph (both in case)
      assert MapSet.member?(rel_pairs_before, {e1.id, e2.id})
      # e2->e3 should NOT be in graph (e3 not in case)
      refute MapSet.member?(rel_pairs_before, {e2.id, e3.id})

      # Add e3, now e2->e3 should appear
      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, e3.id)
      {:ok, rels_after} = PrismaticDd.case_graph(case_data.id)
      rel_pairs_after = Enum.map(rels_after, fn r -> {r.from_id, r.to_id} end) |> MapSet.new()

      assert MapSet.member?(rel_pairs_after, {e1.id, e2.id})
      assert MapSet.member?(rel_pairs_after, {e2.id, e3.id})

      # Remove e2, verify case_graph updates (no relationships should remain with both endpoints in case)
      {:ok, _} = PrismaticDd.remove_entity_from_case(case_data.id, e2.id)
      {:ok, rels_removed} = PrismaticDd.case_graph(case_data.id)
      # e1->e2 gone (e2 removed), e2->e3 gone (e2 removed)
      assert rels_removed == []
    end

    test "full investigation lifecycle" do
      # Create entities -> build graph -> create case
      {:ok, person} = PrismaticDd.create_person("Lifecycle Person")
      {:ok, company} = PrismaticDd.create_company("Lifecycle Corp")
      {:ok, _rel} = PrismaticDd.create_relationship(person.id, company.id, :director_of)

      {:ok, case_data} = PrismaticDd.create_case("Lifecycle Test")
      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, person.id)
      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, company.id)

      # Explore graph
      exploration = PrismaticDd.explore(person.id, depth: 1)
      assert exploration.center.id == person.id
      assert length(exploration.related) >= 1

      # set_case_status through lifecycle: draft -> active -> review -> closed
      {:ok, active} = PrismaticDd.set_case_status(case_data.id, :active)
      assert active.status == :active

      {:ok, review} = PrismaticDd.set_case_status(case_data.id, :review)
      assert review.status == :review

      {:ok, closed} = PrismaticDd.set_case_status(case_data.id, :closed)
      assert closed.status == :closed

      # Verify entity data persists through lifecycle
      {:ok, entities} = PrismaticDd.case_entities(case_data.id)
      entity_ids = Enum.map(entities, & &1.id) |> MapSet.new()
      assert MapSet.member?(entity_ids, person.id)
      assert MapSet.member?(entity_ids, company.id)
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp build_signal(domain) do
    observed = DateTime.add(DateTime.utc_now(), -3600, :second)

    cs =
      Signal.changeset(%Signal{}, %{
        context_id: Ecto.UUID.generate(),
        domain: domain,
        type: :document,
        source: "test_source.pdf",
        source_type: :primary,
        content: "Test signal content for #{domain} domain analysis.",
        confidence: 0.75,
        observed_at: observed,
        collector_id: "test-agent",
        source_reliability: :good,
        information_quality: :verified,
        collection_method: "manual",
        provenance: %{
          "source_url" => "https://test.com",
          "access_method" => "download",
          "jurisdiction" => "CZ"
        }
      })

    Ecto.Changeset.apply_changes(cs)
  end

  defp build_context(depth) do
    scope = scope_for_depth(depth)
    authority = authority_for_depth(depth, scope)

    cs =
      DueDiligenceContext.changeset(%DueDiligenceContext{}, %{
        entity_id: "test-entity",
        entity_type: :company,
        entity_name: "Test Company",
        scope: scope,
        timeframe: :standard,
        dd_depth: depth,
        created_by: "test@test.com",
        authority_level: authority
      })

    Ecto.Changeset.apply_changes(cs)
  end

  defp build_evaluation(depth, risk_level) do
    # Map evaluation depth to schema values
    eval_depth =
      case depth do
        :light -> :surface
        :standard -> :standard
        :deep -> :deep
        :forensic -> :exhaustive
      end

    min_uncertainties =
      case eval_depth do
        :surface -> 2
        :standard -> 3
        :deep -> 5
        :exhaustive -> 8
      end

    uncertainties =
      Enum.map(1..min_uncertainties, fn i ->
        "Uncertainty item #{i} identified during #{depth} evaluation"
      end)

    # Deep and exhaustive require bias_assessment, potential_biases, regulatory_framework
    extra_attrs =
      if eval_depth in [:deep, :exhaustive] do
        %{
          potential_biases: [
            "Source reliability bias from limited independent verification",
            "Temporal bias from snapshot-based assessment"
          ],
          bias_assessment: %{
            "methodology" => "Cross-verification applied",
            "identified_biases" => ["source_reliability", "temporal"],
            "mitigation_applied" => true
          },
          regulatory_framework: ["EU_DD", "Czech_Commercial_Code"]
        }
      else
        %{}
      end

    base_attrs = %{
      context_id: Ecto.UUID.generate(),
      overall_risk: risk_level,
      confidence: 0.7,
      confidence_interval: [0.55, 0.85],
      methodology:
        "This evaluation uses comprehensive signal collection with weighted average methodology. " <>
          "Each signal is assigned a weight based on source reliability. We then aggregate all " <>
          "weighted scores and derive a confidence level for the overall risk assessment.",
      aggregation_method: :weighted_average,
      evaluation_depth: eval_depth,
      evaluator_id: "test-evaluator",
      source_signal_ids: [Ecto.UUID.generate()],
      uncertainties: uncertainties,
      data_gaps: ["Identified data gap for #{depth} evaluation"]
    }

    cs = Evaluation.changeset(%Evaluation{}, Map.merge(base_attrs, extra_attrs))
    Ecto.Changeset.apply_changes(cs)
  end

  defp scope_for_depth(:light), do: [:financial]
  defp scope_for_depth(:standard), do: [:financial, :legal]
  defp scope_for_depth(:deep), do: [:financial, :legal, :operational]

  defp scope_for_depth(:forensic),
    do: [:financial, :legal, :technical, :operational, :reputational, :regulatory]

  defp authority_for_depth(:light, scope) do
    if :legal in scope or :regulatory in scope, do: :analyst_review, else: :system_recommendation
  end

  defp authority_for_depth(:standard, scope) do
    if :legal in scope or :regulatory in scope, do: :senior_approval, else: :analyst_review
  end

  defp authority_for_depth(:deep, _scope), do: :senior_approval
  defp authority_for_depth(:forensic, _scope), do: :board_decision
end
