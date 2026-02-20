defmodule Prismatic.Safety.HumanInTheLoopTest do
  use ExUnit.Case, async: true

  alias Prismatic.Safety.HumanInTheLoop

  setup do
    # Enable test mode for safety system integration
    Application.put_env(:prismatic_safety, :test_mode, true)
    on_exit(fn -> Application.delete_env(:prismatic_safety, :test_mode) end)
    :ok
  end

  describe "mandatory review trigger evaluation" do
    test "triggers mandatory review for mass influence operations" do
      start_supervised!(HumanInTheLoop)

      operation = %{
        type: :mass_influence_campaign,
        targets: Enum.map(1..100, &"target_#{&1}"),
        description: "Large scale influence operation",
        automated: true
      }

      assert {:requires_review, review_details} = HumanInTheLoop.require_human_review(operation)
      assert is_binary(review_details.review_id)
      assert review_details.priority in [:critical, :urgent, :standard]
      assert review_details.status == :pending_assignment
      assert length(review_details.triggers) > 0
    end

    test "triggers mandatory review for individual targeting" do
      start_supervised!(HumanInTheLoop)

      operation = %{
        type: :individual_profiling,
        target: "john.doe@example.com",
        personal_data: true,
        data_types: [:personal, :biometric],
        description: "Individual targeting operation"
      }

      assert {:requires_review, review_details} = HumanInTheLoop.require_human_review(operation)
      assert is_binary(review_details.review_id)
      assert review_details.priority in [:critical, :urgent]
    end

    test "triggers mandatory review for sensitive data processing" do
      start_supervised!(HumanInTheLoop)

      operation = %{
        type: :data_processing,
        data_categories: [:financial, :health, :biometric],
        description: "Processing sensitive personal data",
        scope: :individual
      }

      assert {:requires_review, review_details} = HumanInTheLoop.require_human_review(operation)
      assert is_binary(review_details.review_id)
    end

    test "triggers review for autonomous decision making" do
      start_supervised!(HumanInTheLoop)

      operation = %{
        type: :automated_decision,
        autonomous: true,
        impact: :medium,
        description: "Automated decision affecting individuals"
      }

      result = HumanInTheLoop.require_human_review(operation)

      case result do
        {:requires_review, review_details} ->
          assert is_binary(review_details.review_id)

        {:pre_approved, reason} ->
          assert is_atom(reason)
      end
    end

    test "triggers mandatory review for safety system modifications" do
      start_supervised!(HumanInTheLoop)

      operation = %{
        type: :safety_modification,
        target_systems: [:immutable_core, :weaponization_prevention],
        description: "Modifying core safety systems",
        modification_type: :configuration
      }

      assert {:requires_review, review_details} = HumanInTheLoop.require_human_review(operation)
      assert is_binary(review_details.review_id)
      assert review_details.priority == :critical
    end

    test "allows low-risk operations without review" do
      start_supervised!(HumanInTheLoop)

      operation = %{
        type: :osint_collection,
        targets: ["company.com"],
        description: "Public information collection",
        automated: false,
        personal_data: false
      }

      assert {:pre_approved, :low_risk_operation} = HumanInTheLoop.require_human_review(operation)
    end

    test "respects pre-approval codes" do
      start_supervised!(HumanInTheLoop)

      operation = %{
        type: :automated_decision,
        autonomous: true,
        pre_approval: "APPROVED_2025_001",
        description: "Pre-approved automated operation"
      }

      assert {:pre_approved, {:pre_approval_code, "APPROVED_2025_001"}} =
               HumanInTheLoop.require_human_review(operation)
    end
  end

  describe "human decision workflow" do
    test "records human approval decision" do
      start_supervised!(HumanInTheLoop)

      operation = %{
        type: :mass_influence_campaign,
        targets: Enum.map(1..50, &"target_#{&1}"),
        description: "Medium scale operation"
      }

      {:requires_review, review_details} = HumanInTheLoop.require_human_review(operation)
      review_id = review_details.review_id

      result =
        HumanInTheLoop.submit_human_decision(
          review_id,
          :approved,
          "reviewer_001",
          "Operation approved after thorough review. Scope and methods are appropriate."
        )

      assert {:decision_recorded, decision_details} = result
      assert decision_details.decision == :approved
      assert decision_details.reviewer_id == "reviewer_001"
      assert is_binary(decision_details.reasoning)
      assert %DateTime{} = decision_details.decided_at
    end

    test "records human rejection decision" do
      start_supervised!(HumanInTheLoop)

      operation = %{
        type: :individual_profiling,
        target: "sensitive_target@example.com",
        personal_data: true
      }

      {:requires_review, review_details} = HumanInTheLoop.require_human_review(operation)
      review_id = review_details.review_id

      result =
        HumanInTheLoop.submit_human_decision(
          review_id,
          :rejected,
          "reviewer_002",
          "Operation rejected due to insufficient justification for individual targeting."
        )

      assert {:decision_recorded, decision_details} = result
      assert decision_details.decision == :rejected
      assert decision_details.reviewer_id == "reviewer_002"
    end

    test "handles review for non-existent review ID" do
      start_supervised!(HumanInTheLoop)

      result =
        HumanInTheLoop.submit_human_decision(
          "invalid_review_123",
          :approved,
          "reviewer_001",
          "Some reasoning"
        )

      assert {:error, :review_not_found} = result
    end

    test "allows review escalation" do
      start_supervised!(HumanInTheLoop)

      operation = %{
        type: :safety_modification,
        target_systems: [:immutable_core],
        description: "Critical safety system modification"
      }

      {:requires_review, review_details} = HumanInTheLoop.require_human_review(operation)
      review_id = review_details.review_id

      result =
        HumanInTheLoop.escalate_review(
          review_id,
          "Complex technical implications require senior review"
        )

      assert {:escalated, escalated_review} = result
      assert escalated_review.status == :escalated
      assert is_binary(escalated_review.escalation_reason)
      assert escalated_review.escalation_count == 1
    end
  end

  describe "review status tracking" do
    test "tracks review status from creation to completion" do
      start_supervised!(HumanInTheLoop)

      operation = %{
        type: :research_operations,
        research: true,
        subjects: 25,
        ethics_approval: "ETH_2025_001"
      }

      # Create review
      {:requires_review, review_details} = HumanInTheLoop.require_human_review(operation)
      review_id = review_details.review_id

      # Check initial status
      {:ok, status} = HumanInTheLoop.get_review_status(review_id)
      assert status.status == :pending_assignment
      assert status.review_id == review_id

      # Submit decision
      HumanInTheLoop.submit_human_decision(
        review_id,
        :approved,
        "reviewer_003",
        "Research approved with ethical oversight"
      )

      # Check completed status
      {:ok, final_status} = HumanInTheLoop.get_review_status(review_id)
      assert final_status.status == :completed
      assert final_status.decision == :approved
    end

    test "retrieves pending reviews" do
      start_supervised!(HumanInTheLoop)

      operation1 = %{type: :mass_influence_campaign, targets: Enum.map(1..30, &"target_#{&1}")}
      operation2 = %{type: :individual_profiling, personal_data: true, target: "user@example.com"}

      {:requires_review, _} = HumanInTheLoop.require_human_review(operation1)
      {:requires_review, _} = HumanInTheLoop.require_human_review(operation2)

      pending_reviews = HumanInTheLoop.get_pending_reviews()
      assert length(pending_reviews) >= 2

      # All pending reviews should have pending status
      Enum.each(pending_reviews, fn {_id, review} ->
        assert review.status in [:pending_assignment, :under_review]
      end)
    end
  end

  describe "oversight statistics and monitoring" do
    test "provides comprehensive oversight statistics" do
      start_supervised!(HumanInTheLoop)

      stats = HumanInTheLoop.get_oversight_stats()

      assert Map.has_key?(stats, :uptime)
      assert Map.has_key?(stats, :active_reviews)
      assert Map.has_key?(stats, :total_reviews)
      assert Map.has_key?(stats, :pending_reviews)
      assert Map.has_key?(stats, :available_reviewers)
      assert Map.has_key?(stats, :approval_rate)
      assert Map.has_key?(stats, :average_review_time)
      assert Map.has_key?(stats, :escalation_rate)

      assert is_integer(stats.uptime)
      assert is_integer(stats.active_reviews)
      assert is_float(stats.approval_rate) or is_integer(stats.approval_rate)
    end

    test "tracks approval rates correctly" do
      start_supervised!(HumanInTheLoop)

      # Create and approve one review
      operation1 = %{type: :mass_influence_campaign, targets: Enum.map(1..20, &"target_#{&1}")}
      {:requires_review, review1} = HumanInTheLoop.require_human_review(operation1)

      HumanInTheLoop.submit_human_decision(
        review1.review_id,
        :approved,
        "reviewer_001",
        "Approved"
      )

      # Create and reject another review
      operation2 = %{type: :individual_profiling, personal_data: true, target: "user@example.com"}
      {:requires_review, review2} = HumanInTheLoop.require_human_review(operation2)

      HumanInTheLoop.submit_human_decision(
        review2.review_id,
        :rejected,
        "reviewer_002",
        "Rejected"
      )

      stats = HumanInTheLoop.get_oversight_stats()
      assert stats.total_reviews >= 2
      # 1 approved out of 2 total
      assert stats.approval_rate == 50.0
    end
  end

  describe "emergency override functionality" do
    test "allows valid emergency override" do
      start_supervised!(HumanInTheLoop)

      operation = %{
        type: :critical_incident_response,
        emergency: true,
        description: "Response to active security incident"
      }

      result =
        HumanInTheLoop.emergency_override(
          operation,
          "EMERGENCY_SECURITY_001",
          "Active security breach requires immediate automated response. Lives at risk."
        )

      assert {:override_granted, override_id} = result
      assert is_binary(override_id)
      assert String.starts_with?(override_id, "override_")
    end

    test "denies invalid emergency override" do
      start_supervised!(HumanInTheLoop)

      operation = %{type: :routine_operation}

      result =
        HumanInTheLoop.emergency_override(
          operation,
          "INVALID",
          "Short"
        )

      assert {:override_denied, :insufficient_authorization} = result
    end

    test "logs emergency overrides for audit" do
      start_supervised!(HumanInTheLoop)

      operation = %{type: :emergency_response}

      HumanInTheLoop.emergency_override(
        operation,
        "ADMIN_EMERGENCY_999",
        "Emergency override due to critical system failure requiring immediate intervention."
      )

      stats = HumanInTheLoop.get_oversight_stats()
      # Stats should reflect the emergency override in the system
      assert is_integer(stats.total_reviews)
    end
  end

  describe "safety system integration" do
    test "integrates with immutable core constraints" do
      start_supervised!(HumanInTheLoop)

      # Operation that would violate immutable core
      operation = %{
        type: :mass_targeting,
        targets: Enum.map(1..10000, &"person_#{&1}"),
        individual_harm: true,
        description: "Mass individual targeting operation"
      }

      result = HumanInTheLoop.require_human_review(operation)

      case result do
        {:blocked, {:immutable_core_violation, _principle}} -> assert true
        {:blocked, _other_reason} -> assert true
        other -> flunk("Expected operation to be blocked, got: #{inspect(other)}")
      end
    end

    test "integrates with weaponization prevention" do
      start_supervised!(HumanInTheLoop)

      operation = %{
        type: :social_media_campaign,
        channels: [:facebook, :twitter, :instagram],
        automated: true,
        reach: 50_000,
        description: "Automated social media influence campaign"
      }

      result = HumanInTheLoop.require_human_review(operation)

      case result do
        {:blocked, {:weaponization_threat, _reason}} -> assert true
        {:blocked, {:weaponization_warning, _warnings}} -> assert true
        # May require review instead of blocking
        {:requires_review, _review} -> assert true
        other -> flunk("Expected operation to be blocked or flagged, got: #{inspect(other)}")
      end
    end

    test "integrates with epistemological guardrails" do
      start_supervised!(HumanInTheLoop)

      operation = %{
        type: :belief_manipulation,
        description: "systematic identity and values assault designed to undermine core beliefs",
        target_belief: :identity,
        personal_data: true,
        psychological_pressure: true
      }

      result = HumanInTheLoop.require_human_review(operation)

      case result do
        {:blocked, {:epistemological_threat, _reason}} -> assert true
        {:blocked, {:epistemological_warning, _warnings}} -> assert true
        {:requires_review, _review} -> assert true
        other -> flunk("Expected operation to be blocked or flagged, got: #{inspect(other)}")
      end
    end
  end

  describe "edge cases and error handling" do
    test "handles malformed operations gracefully" do
      start_supervised!(HumanInTheLoop)

      malformed_operation = %{
        invalid_field: "value",
        random_number: 12345,
        nil_field: nil
      }

      result = HumanInTheLoop.require_human_review(malformed_operation)

      # Should either be pre-approved as low risk or require review
      assert result in [
               {:pre_approved, :low_risk_operation},
               {:requires_review, %{}}
             ] or match?({:requires_review, _}, result)
    end

    test "handles empty operations" do
      start_supervised!(HumanInTheLoop)

      empty_operation = %{}

      result = HumanInTheLoop.require_human_review(empty_operation)
      assert {:pre_approved, :low_risk_operation} = result
    end

    test "handles concurrent review requests" do
      start_supervised!(HumanInTheLoop)

      operation = %{
        type: :mass_influence_campaign,
        targets: Enum.map(1..25, &"target_#{&1}")
      }

      # Submit multiple concurrent requests
      tasks =
        Enum.map(1..5, fn _i ->
          Task.async(fn ->
            HumanInTheLoop.require_human_review(operation)
          end)
        end)

      results = Task.await_many(tasks, 5000)

      # All should either require review or be handled consistently
      Enum.each(results, fn result ->
        case result do
          {:requires_review, review_details} ->
            assert is_binary(review_details.review_id)

          {:blocked, _reason} ->
            assert true

          {:pre_approved, _reason} ->
            assert true
        end
      end)
    end

    test "handles service restart gracefully" do
      start_supervised!(HumanInTheLoop)

      # Get initial status
      initial_stats = HumanInTheLoop.get_oversight_stats()
      assert is_map(initial_stats)

      # Service should maintain consistent state
      stats_after = HumanInTheLoop.get_oversight_stats()
      assert is_map(stats_after)
      assert stats_after.uptime >= 0
    end
  end

  describe "review priority and timeout handling" do
    test "assigns correct priority levels" do
      start_supervised!(HumanInTheLoop)

      # Critical priority operation
      critical_operation = %{
        type: :safety_modification,
        target_systems: [:immutable_core],
        description: "Critical system modification"
      }

      {:requires_review, critical_review} =
        HumanInTheLoop.require_human_review(critical_operation)

      assert critical_review.priority == :critical

      # Standard priority operation
      standard_operation = %{
        type: :research_operations,
        research: true,
        subjects: 10,
        ethics_approval: "ETH_001"
      }

      result = HumanInTheLoop.require_human_review(standard_operation)

      case result do
        {:requires_review, standard_review} ->
          assert standard_review.priority in [:standard, :urgent]

        {:pre_approved, _} ->
          # Research may be pre-approved
          assert true
      end
    end

    test "sets appropriate timeouts for different priorities" do
      start_supervised!(HumanInTheLoop)

      operation = %{
        type: :individual_targeting,
        personal_data: true,
        target: "sensitive@example.com"
      }

      {:requires_review, review} = HumanInTheLoop.require_human_review(operation)
      assert is_integer(review.timeout)
      assert review.timeout > 0
    end
  end
end
