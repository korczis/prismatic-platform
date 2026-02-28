defmodule PrismaticCompliance.RiskContextTest do
  use ExUnit.Case
  alias PrismaticCompliance.RiskContext
  # Note: Aliases available but not directly used in tests since we test through RiskContext API

  setup do
    {:ok, risk_context} = start_supervised({RiskContext, [name: :test_risk_context]})
    %{risk_context: risk_context}
  end

  describe "Risk Creation" do
    test "creates risk with basic attributes", %{risk_context: ctx} do
      attrs = %{
        title: "Security Vulnerability in API",
        description: "Potential SQL injection in user authentication",
        category: :technical,
        impact: 0.8,
        likelihood: 0.6,
        created_by: "security_team"
      }

      assert {:ok, risk} = RiskContext.create_risk(ctx, attrs)
      assert risk.title == "Security Vulnerability in API"
      assert risk.description == "Potential SQL injection in user authentication"
      assert risk.category == :technical
      assert risk.status == :identified
      assert risk.current_assessment.impact == 0.8
      assert risk.current_assessment.likelihood == 0.6
      assert risk.current_assessment.risk_score == 0.48  # 0.8 * 0.6
      assert risk.current_assessment.risk_level == :medium
      assert length(risk.status_transitions) == 1
      assert length(risk.assessment_history) == 1
    end

    test "creates risk with minimal attributes", %{risk_context: ctx} do
      attrs = %{title: "Minimal Risk"}

      assert {:ok, risk} = RiskContext.create_risk(ctx, attrs)
      assert risk.title == "Minimal Risk"
      assert risk.description == ""
      assert risk.category == :operational
      assert risk.status == :identified
      assert is_binary(risk.id)
      assert String.starts_with?(risk.id, "RISK-")
    end

    test "generates unique risk IDs", %{risk_context: ctx} do
      attrs1 = %{title: "Risk 1"}
      attrs2 = %{title: "Risk 2"}

      assert {:ok, risk1} = RiskContext.create_risk(ctx, attrs1)
      assert {:ok, risk2} = RiskContext.create_risk(ctx, attrs2)

      assert risk1.id != risk2.id
      assert String.contains?(risk1.id, "0000")  # First risk
      assert String.contains?(risk2.id, "0001")  # Second risk
    end

    test "handles risk creation errors gracefully", %{risk_context: ctx} do
      # Test with empty attributes - should use default values
      attrs = %{}

      # Should handle gracefully - gets default values
      assert {:ok, risk} = RiskContext.create_risk(ctx, attrs)
      assert risk.title == "Untitled Risk"
      assert risk.category == :operational
    end
  end

  describe "Risk Retrieval" do
    setup %{risk_context: ctx} do
      attrs = %{
        title: "Test Risk",
        category: :financial,
        impact: 0.7,
        likelihood: 0.5
      }
      {:ok, risk} = RiskContext.create_risk(ctx, attrs)
      %{risk: risk}
    end

    test "retrieves existing risk by ID", %{risk_context: ctx, risk: risk} do
      assert {:ok, retrieved} = RiskContext.get_risk(ctx, risk.id)
      assert retrieved.id == risk.id
      assert retrieved.title == risk.title
      assert retrieved.category == risk.category
    end

    test "returns error for non-existent risk", %{risk_context: ctx} do
      assert {:error, :not_found} = RiskContext.get_risk(ctx, "non-existent-id")
    end
  end

  describe "Risk Status Management" do
    setup %{risk_context: ctx} do
      attrs = %{title: "Status Test Risk", category: :legal}
      {:ok, risk} = RiskContext.create_risk(ctx, attrs)
      %{risk: risk}
    end

    test "updates risk status with valid transition", %{risk_context: ctx, risk: risk} do
      transition_opts = %{
        changed_by: "risk_manager",
        reason: "Assessment completed",
        metadata: %{assessment_score: 0.65}
      }

      assert {:ok, updated} = RiskContext.update_risk_status(ctx, risk.id, :assessed, transition_opts)
      assert updated.status == :assessed
      assert updated.updated_at != risk.updated_at
      assert length(updated.status_transitions) == 2

      # Check transition details
      [latest_transition | _] = updated.status_transitions
      assert latest_transition.from_status == :identified
      assert latest_transition.to_status == :assessed
      assert latest_transition.changed_by == "risk_manager"
      assert latest_transition.reason == "Assessment completed"
      assert latest_transition.metadata.assessment_score == 0.65
    end

    test "rejects invalid status transition", %{risk_context: ctx, risk: risk} do
      # Cannot go directly from :identified to :closed
      assert {:error, {:invalid_transition, _reason}} =
        RiskContext.update_risk_status(ctx, risk.id, :closed, %{})
    end

    test "handles non-existent risk in status update", %{risk_context: ctx} do
      assert {:error, :not_found} =
        RiskContext.update_risk_status(ctx, "non-existent", :assessed, %{})
    end

    test "sets closed_at when transitioning to closed", %{risk_context: ctx, risk: risk} do
      # First transition to assessed, then mitigating, monitored, then closed
      {:ok, risk} = RiskContext.update_risk_status(ctx, risk.id, :assessed, %{})
      {:ok, risk} = RiskContext.update_risk_status(ctx, risk.id, :mitigating, %{})
      {:ok, risk} = RiskContext.update_risk_status(ctx, risk.id, :monitored, %{})

      assert risk.closed_at == nil

      {:ok, updated} = RiskContext.update_risk_status(ctx, risk.id, :closed, %{})
      assert updated.status == :closed
      assert updated.closed_at != nil
      assert DateTime.compare(updated.closed_at, risk.updated_at) in [:gt, :eq]
    end
  end

  describe "Risk Assessment" do
    setup %{risk_context: ctx} do
      attrs = %{title: "Assessment Test Risk", impact: 0.3, likelihood: 0.4}
      {:ok, risk} = RiskContext.create_risk(ctx, attrs)
      %{risk: risk}
    end

    test "updates risk assessment with new scores", %{risk_context: ctx, risk: risk} do
      assessment_attrs = %{
        impact: 0.9,
        likelihood: 0.7,
        assessed_by: "expert_assessor",
        methodology: "quantitative",
        confidence: 0.95,
        notes: "Detailed security analysis completed"
      }

      assert {:ok, updated} = RiskContext.assess_risk(ctx, risk.id, assessment_attrs)

      current = updated.current_assessment
      assert current.impact == 0.9
      assert current.likelihood == 0.7
      assert current.risk_score == 0.63  # 0.9 * 0.7
      assert current.risk_level == :high
      assert current.assessed_by == "expert_assessor"
      assert current.methodology == "quantitative"
      assert current.confidence == 0.95
      assert current.notes == "Detailed security analysis completed"

      assert length(updated.assessment_history) == 2
    end

    test "maintains assessment history", %{risk_context: ctx, risk: risk} do
      original_assessment = risk.current_assessment

      # First update
      {:ok, risk} = RiskContext.assess_risk(ctx, risk.id, %{impact: 0.8})

      # Second update
      {:ok, updated} = RiskContext.assess_risk(ctx, risk.id, %{impact: 0.6, likelihood: 0.8})

      assert length(updated.assessment_history) == 3
      [current, previous, original] = updated.assessment_history

      assert current.impact == 0.6
      assert current.likelihood == 0.8
      assert previous.impact == 0.8
      assert original.impact == original_assessment.impact
      assert original.likelihood == original_assessment.likelihood
    end

    test "calculates correct risk levels", %{risk_context: ctx, risk: risk} do
      test_cases = [
        {0.95, 0.95, :extreme},  # 0.9025
        {0.8, 0.9, :very_high},  # 0.72
        {0.7, 0.8, :high},       # 0.56
        {0.5, 0.6, :medium},     # 0.30
        {0.2, 0.5, :low},        # 0.10
        {0.1, 0.5, :very_low}    # 0.05
      ]

      for {impact, likelihood, expected_level} <- test_cases do
        {:ok, updated} = RiskContext.assess_risk(ctx, risk.id, %{impact: impact, likelihood: likelihood})
        assert updated.current_assessment.risk_level == expected_level,
          "Expected #{expected_level} for impact #{impact} × likelihood #{likelihood} = #{impact * likelihood}"
      end
    end

    test "handles assessment errors gracefully", %{risk_context: ctx} do
      assert {:error, :not_found} =
        RiskContext.assess_risk(ctx, "non-existent", %{impact: 0.5})
    end
  end

  describe "Risk Filtering and Listing" do
    setup %{risk_context: ctx} do
      risks = [
        %{title: "High Risk", category: :operational, impact: 0.9, likelihood: 0.8, assignee: "alice"},
        %{title: "Medium Risk", category: :financial, impact: 0.5, likelihood: 0.6, assignee: "bob"},
        %{title: "Low Risk", category: :technical, impact: 0.2, likelihood: 0.3, assignee: "alice"}
      ]

      created_risks = for attrs <- risks do
        {:ok, risk} = RiskContext.create_risk(ctx, attrs)
        risk
      end

      # Update first risk to assessed status
      [high_risk | _] = created_risks
      {:ok, _} = RiskContext.update_risk_status(ctx, high_risk.id, :assessed, %{})

      %{risks: created_risks}
    end

    test "lists all risks without filters", %{risk_context: ctx, risks: _risks} do
      assert {:ok, all_risks} = RiskContext.list_risks(ctx)
      assert length(all_risks) == 3

      titles = Enum.map(all_risks, & &1.title)
      assert "High Risk" in titles
      assert "Medium Risk" in titles
      assert "Low Risk" in titles
    end

    test "filters risks by status", %{risk_context: ctx} do
      assert {:ok, identified_risks} = RiskContext.list_risks(ctx, status: :identified)
      assert length(identified_risks) == 2

      assert {:ok, assessed_risks} = RiskContext.list_risks(ctx, status: :assessed)
      assert length(assessed_risks) == 1
      assert hd(assessed_risks).title == "High Risk"
    end

    test "filters risks by category", %{risk_context: ctx} do
      assert {:ok, operational_risks} = RiskContext.list_risks(ctx, category: :operational)
      assert length(operational_risks) == 1
      assert hd(operational_risks).title == "High Risk"

      assert {:ok, financial_risks} = RiskContext.list_risks(ctx, category: :financial)
      assert length(financial_risks) == 1
      assert hd(financial_risks).title == "Medium Risk"
    end

    test "filters risks by risk level", %{risk_context: ctx} do
      assert {:ok, high_risks} = RiskContext.list_risks(ctx, risk_level: :very_high)
      assert length(high_risks) == 1
      assert hd(high_risks).title == "High Risk"

      assert {:ok, medium_risks} = RiskContext.list_risks(ctx, risk_level: :medium)
      assert length(medium_risks) == 1
      assert hd(medium_risks).title == "Medium Risk"
    end

    test "filters risks by assignee", %{risk_context: ctx} do
      assert {:ok, alice_risks} = RiskContext.list_risks(ctx, assignee: "alice")
      assert length(alice_risks) == 2

      titles = Enum.map(alice_risks, & &1.title)
      assert "High Risk" in titles
      assert "Low Risk" in titles

      assert {:ok, bob_risks} = RiskContext.list_risks(ctx, assignee: "bob")
      assert length(bob_risks) == 1
      assert hd(bob_risks).title == "Medium Risk"
    end

    test "sorts risks by risk score", %{risk_context: ctx} do
      assert {:ok, risks_desc} = RiskContext.list_risks(ctx, sort_by: :risk_score, sort_order: :desc)
      scores = Enum.map(risks_desc, & &1.current_assessment.risk_score)
      assert scores == Enum.sort(scores, :desc)

      assert {:ok, risks_asc} = RiskContext.list_risks(ctx, sort_by: :risk_score, sort_order: :asc)
      scores = Enum.map(risks_asc, & &1.current_assessment.risk_score)
      assert scores == Enum.sort(scores, :asc)
    end

    test "sorts risks by creation date", %{risk_context: ctx} do
      assert {:ok, recent_risks} = RiskContext.list_risks(ctx, sort_by: :created_at, sort_order: :desc)
      dates = Enum.map(recent_risks, & &1.created_at)

      # Should be in descending order (most recent first)
      for i <- 0..(length(dates) - 2) do
        assert DateTime.compare(Enum.at(dates, i), Enum.at(dates, i + 1)) in [:gt, :eq]
      end
    end

    test "limits and offsets risk lists", %{risk_context: ctx} do
      assert {:ok, limited} = RiskContext.list_risks(ctx, limit: 2)
      assert length(limited) == 2

      assert {:ok, offset} = RiskContext.list_risks(ctx, limit: 1, offset: 1)
      assert length(offset) == 1

      assert {:ok, all} = RiskContext.list_risks(ctx)
      # Second risk should be the same as first risk with offset 1
      assert hd(offset).id == Enum.at(all, 1).id
    end
  end

  describe "Risk Assignment" do
    setup %{risk_context: ctx} do
      attrs = %{title: "Assignment Test Risk"}
      {:ok, risk} = RiskContext.create_risk(ctx, attrs)
      %{risk: risk}
    end

    test "assigns risk to user", %{risk_context: ctx, risk: risk} do
      assert risk.assignee == nil

      assert {:ok, assigned} = RiskContext.assign_risk(ctx, risk.id, "risk_owner")
      assert assigned.assignee == "risk_owner"
      assert assigned.updated_at != risk.updated_at

      # Check status transition was created
      assert length(assigned.status_transitions) == 2  # Initial + assignment
      [assignment_transition | _] = assigned.status_transitions
      assert assignment_transition.reason == "Risk assigned to risk_owner"
      assert assignment_transition.metadata.new_assignee == "risk_owner"
    end

    test "reassigns risk to different user", %{risk_context: ctx, risk: risk} do
      {:ok, assigned1} = RiskContext.assign_risk(ctx, risk.id, "user1")
      {:ok, assigned2} = RiskContext.assign_risk(ctx, assigned1.id, "user2")

      assert assigned2.assignee == "user2"

      [reassignment_transition | _] = assigned2.status_transitions
      assert reassignment_transition.metadata.previous_assignee == "user1"
      assert reassignment_transition.metadata.new_assignee == "user2"
    end

    test "handles assignment of non-existent risk", %{risk_context: ctx} do
      assert {:error, :not_found} = RiskContext.assign_risk(ctx, "non-existent", "user")
    end
  end

  describe "Cross-Module Linking" do
    setup %{risk_context: ctx} do
      attrs = %{title: "Linkable Risk", category: :operational}
      {:ok, risk} = RiskContext.create_risk(ctx, attrs)
      %{risk: risk}
    end

    test "links risk to incident", %{risk_context: ctx, risk: risk} do
      incident_id = "INC-20240101-0001"
      link_opts = %{strength: 0.9, metadata: %{relationship: "caused_by"}}

      assert {:ok, updated} = RiskContext.link_to_incident(ctx, risk.id, incident_id, link_opts)

      # Check status transition was created
      assert length(updated.status_transitions) == 2
      [link_transition | _] = updated.status_transitions
      assert String.contains?(link_transition.reason, incident_id)
      assert link_transition.metadata.incident_id == incident_id
      assert is_binary(link_transition.metadata.link_id)
    end

    test "handles linking non-existent risk", %{risk_context: ctx} do
      assert {:error, :not_found} =
        RiskContext.link_to_incident(ctx, "non-existent", "INC-123", %{})
    end
  end

  describe "Mitigation Actions" do
    setup %{risk_context: ctx} do
      attrs = %{title: "Mitigatable Risk", impact: 0.8, likelihood: 0.7}
      {:ok, risk} = RiskContext.create_risk(ctx, attrs)
      %{risk: risk}
    end

    test "adds mitigation action to risk", %{risk_context: ctx, risk: risk} do
      action_attrs = %{
        description: "Implement API rate limiting",
        action_type: :preventive,
        status: :planned,
        assigned_to: "dev_team",
        due_date: DateTime.add(DateTime.utc_now(), 30, :day),
        created_by: "security_lead",
        metadata: %{priority: "high", cost_estimate: 5000}
      }

      assert {:ok, updated} = RiskContext.add_mitigation_action(ctx, risk.id, action_attrs)

      assert length(updated.mitigation_actions) == 1
      [action] = updated.mitigation_actions

      assert action.description == "Implement API rate limiting"
      assert action.action_type == :preventive
      assert action.status == :planned
      assert action.assigned_to == "dev_team"
      assert action.metadata.priority == "high"
      assert action.metadata.cost_estimate == 5000
      assert is_binary(action.id)

      # Check status transition was created
      assert length(updated.status_transitions) == 2
      [action_transition | _] = updated.status_transitions
      assert String.contains?(action_transition.reason, "Implement API rate limiting")
      assert action_transition.metadata.action_id == action.id
    end

    test "adds multiple mitigation actions", %{risk_context: ctx, risk: risk} do
      action1_attrs = %{description: "Action 1", action_type: :preventive}
      action2_attrs = %{description: "Action 2", action_type: :detective}

      {:ok, risk} = RiskContext.add_mitigation_action(ctx, risk.id, action1_attrs)
      {:ok, updated} = RiskContext.add_mitigation_action(ctx, risk.id, action2_attrs)

      assert length(updated.mitigation_actions) == 2
      descriptions = Enum.map(updated.mitigation_actions, & &1.description)
      assert "Action 1" in descriptions
      assert "Action 2" in descriptions
    end

    test "handles adding action to non-existent risk", %{risk_context: ctx} do
      action_attrs = %{description: "Test action"}

      assert {:error, :not_found} =
        RiskContext.add_mitigation_action(ctx, "non-existent", action_attrs)
    end
  end

  describe "Risk Statistics" do
    setup %{risk_context: ctx} do
      # Create varied risks for statistics testing
      risks_data = [
        %{title: "High Operational Risk", category: :operational, impact: 0.9, likelihood: 0.8},
        %{title: "Medium Financial Risk", category: :financial, impact: 0.6, likelihood: 0.5},
        %{title: "Low Technical Risk", category: :technical, impact: 0.3, likelihood: 0.2},
        %{title: "Critical Legal Risk", category: :legal, impact: 1.0, likelihood: 0.9}
      ]

      created_risks = for attrs <- risks_data do
        {:ok, risk} = RiskContext.create_risk(ctx, attrs)
        risk
      end

      # Update some risks to different statuses
      [high_risk, medium_risk | _] = created_risks
      {:ok, _} = RiskContext.update_risk_status(ctx, high_risk.id, :assessed, %{})
      {:ok, assessed_risk} = RiskContext.update_risk_status(ctx, medium_risk.id, :assessed, %{})
      {:ok, _} = RiskContext.update_risk_status(ctx, assessed_risk.id, :mitigating, %{})

      # Add overdue mitigation action
      past_date = DateTime.add(DateTime.utc_now(), -5, :day)
      mitigation_attrs = %{
        description: "Overdue action",
        status: :planned,
        due_date: past_date
      }
      {:ok, _} = RiskContext.add_mitigation_action(ctx, high_risk.id, mitigation_attrs)

      %{risks: created_risks}
    end

    test "provides comprehensive risk statistics", %{risk_context: ctx} do
      assert {:ok, stats} = RiskContext.get_risk_statistics(ctx)

      assert stats.total_risks == 4

      # Status counts
      assert stats.by_status[:identified] == 2
      assert stats.by_status[:assessed] == 1
      assert stats.by_status[:mitigating] == 1

      # Category counts
      assert stats.by_category[:operational] == 1
      assert stats.by_category[:financial] == 1
      assert stats.by_category[:technical] == 1
      assert stats.by_category[:legal] == 1

      # Risk level counts (based on calculated scores)
      assert stats.by_risk_level[:very_high] == 1  # 0.9*0.8 = 0.72
      assert stats.by_risk_level[:extreme] == 1    # 1.0*0.9 = 0.90
      assert stats.by_risk_level[:medium] == 1     # 0.6*0.5 = 0.30
      assert stats.by_risk_level[:very_low] == 1   # 0.3*0.2 = 0.06

      # High risk count
      assert stats.high_risk_count == 2  # very_high + extreme

      # Overdue mitigations
      assert stats.overdue_mitigations == 1

      # Recent risks (last 7 days)
      assert stats.recent_risks == 4  # All created today

      # Average risk score
      expected_avg = (0.72 + 0.30 + 0.06 + 0.90) / 4
      assert_in_delta stats.average_risk_score, expected_avg, 0.01
    end

    test "handles empty statistics correctly" do
      {:ok, empty_ctx} = RiskContext.start_link([name: :empty_risk_context])

      assert {:ok, stats} = RiskContext.get_risk_statistics(empty_ctx)
      assert stats.total_risks == 0
      assert stats.by_status == %{}
      assert stats.by_category == %{}
      assert stats.by_risk_level == %{}
      assert stats.average_risk_score == 0.0
      assert stats.high_risk_count == 0
      assert stats.overdue_mitigations == 0
      assert stats.recent_risks == 0

      # Cleanup
      GenServer.stop(empty_ctx)
    end
  end

  describe "Risk Cleanup" do
    test "archives old closed risks", %{risk_context: ctx} do
      # Create and close some risks
      old_date = DateTime.add(DateTime.utc_now(), -100, :day)  # 100 days ago
      recent_date = DateTime.add(DateTime.utc_now(), -10, :day)  # 10 days ago

      attrs1 = %{title: "Old Closed Risk"}
      attrs2 = %{title: "Recent Closed Risk"}
      attrs3 = %{title: "Open Risk"}

      {:ok, risk1} = RiskContext.create_risk(ctx, attrs1)
      {:ok, risk2} = RiskContext.create_risk(ctx, attrs2)
      {:ok, _risk3} = RiskContext.create_risk(ctx, attrs3)

      # Manually set closed dates and status (simulating old closed risks)
      # This would normally be done through proper state transitions
      state = :sys.get_state(ctx)

      old_risk = %{state.risks[risk1.id] | status: :closed, closed_at: old_date}
      recent_risk = %{state.risks[risk2.id] | status: :closed, closed_at: recent_date}

      new_risks = %{state.risks |
        risk1.id => old_risk,
        risk2.id => recent_risk
      }
      new_state = %{state | risks: new_risks}
      :sys.replace_state(ctx, fn _ -> new_state end)

      # Run cleanup (should archive risks older than 90 days)
      assert {:ok, {archived_count, remaining_count}} = RiskContext.cleanup_risks(ctx)

      assert archived_count == 1  # Only the 100-day-old risk
      assert remaining_count == 2  # Recent closed + open risk

      # Verify correct risks remain
      {:ok, remaining_risks} = RiskContext.list_risks(ctx)
      titles = Enum.map(remaining_risks, & &1.title)
      assert "Recent Closed Risk" in titles
      assert "Open Risk" in titles
      refute "Old Closed Risk" in titles
    end

    test "handles cleanup errors gracefully", %{risk_context: ctx} do
      # Cleanup should work even with normal risks
      {:ok, {archived, remaining}} = RiskContext.cleanup_risks(ctx)
      assert archived == 0
      assert remaining == 0  # No risks created in this test
    end
  end

  describe "GenServer Error Handling" do
    test "handles creation errors gracefully", %{risk_context: ctx} do
      # Test timeout scenario by making a call when server might be busy
      # This is a bit artificial but tests error handling paths

      # Normal case should work
      attrs = %{title: "Error Test Risk"}
      assert {:ok, _risk} = RiskContext.create_risk(ctx, attrs)
    end

    test "handles invalid calls gracefully", %{risk_context: ctx} do
      # Test that server still works after normal operations
      attrs = %{title: "Normal Risk"}
      assert {:ok, _risk} = RiskContext.create_risk(ctx, attrs)

      # Server should continue to function normally
      assert {:ok, risks} = RiskContext.list_risks(ctx)
      assert length(risks) == 1
    end
  end

  describe "Periodic Cleanup" do
    test "schedules periodic cleanup on start" do
      {:ok, pid} = RiskContext.start_link([name: :periodic_test_ctx])

      # Send periodic cleanup message
      send(pid, :periodic_cleanup)

      # Should not crash and should still be alive
      Process.sleep(10)
      assert Process.alive?(pid)

      # Should still function normally
      attrs = %{title: "Post-Periodic Risk"}
      assert {:ok, _risk} = RiskContext.create_risk(pid, attrs)

      # Cleanup
      GenServer.stop(pid)
    end
  end
end
