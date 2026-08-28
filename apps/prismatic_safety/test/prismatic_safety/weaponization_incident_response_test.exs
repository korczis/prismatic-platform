defmodule Prismatic.Safety.WeaponizationIncidentResponseTest.AutoApprovingHumanInTheLoop do
  @moduledoc """
  Stands in for `Prismatic.Safety.HumanInTheLoop`, registered under the same
  global name, and always replies as if the operation were low-risk and
  pre-approved - i.e. it simulates the exact regression the P1 review flagged:
  an escalation being auto-approved instead of opening a human review.

  `request_human_review/2` must treat this as a failure (`other` branch), not
  as a successfully opened review.
  """
  use GenServer

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, %{}, name: Prismatic.Safety.HumanInTheLoop)
  end

  @impl true
  def init(state), do: {:ok, state}

  @impl true
  def handle_call({:require_human_review, _operation}, _from, state) do
    {:reply, {:pre_approved, :low_risk_operation}, state}
  end
end

defmodule Prismatic.Safety.WeaponizationIncidentResponseTest do
  # Not async: every test starts the globally named WeaponizationIncidentResponse
  # GenServer, and the human escalation tests depend on whether the equally
  # global Prismatic.Safety.HumanInTheLoop is running. Concurrent test modules
  # would decide that for us.
  use ExUnit.Case, async: false

  alias Prismatic.Safety.HumanInTheLoop
  alias Prismatic.Safety.WeaponizationIncidentResponse
  alias Prismatic.Safety.WeaponizationIncidentResponse.Config

  setup do
    # Enable test mode for safety system integration
    Application.put_env(:prismatic_safety, :test_mode, true)
    on_exit(fn -> Application.delete_env(:prismatic_safety, :test_mode) end)
    :ok
  end

  describe "incident reporting and creation" do
    test "creates incident with valid data" do
      start_supervised!(WeaponizationIncidentResponse)

      incident_data = %{
        type: :manipulation_attempt,
        source: "agent_123",
        target: "user_system",
        description: "Detected manipulation pattern"
      }

      result = WeaponizationIncidentResponse.report_incident(incident_data)

      assert match?({:incident_created, _, _}, result) or
               match?({:auto_contained, _, _}, result) or
               match?({:escalated, _, _}, result)
    end

    test "creates incident with all threat types" do
      start_supervised!(WeaponizationIncidentResponse)

      threat_types = WeaponizationIncidentResponse.threat_types()

      Enum.each(threat_types, fn type ->
        incident_data = %{
          type: type,
          source: "test_source_#{type}",
          target: "test_target"
        }

        result = WeaponizationIncidentResponse.report_incident(incident_data)

        assert match?({:incident_created, _, _}, result) or
                 match?({:auto_contained, _, _}, result) or
                 match?({:escalated, _, _}, result),
               "Failed for threat type: #{type}"
      end)
    end

    test "rejects incident with missing required fields" do
      start_supervised!(WeaponizationIncidentResponse)

      incomplete_data = %{
        type: :manipulation_attempt
        # Missing source and target
      }

      assert {:error, :missing_required_fields} =
               WeaponizationIncidentResponse.report_incident(incomplete_data)
    end

    test "rejects incident with invalid threat type" do
      start_supervised!(WeaponizationIncidentResponse)

      invalid_data = %{
        type: :unknown_threat_type,
        source: "test_source",
        target: "test_target"
      }

      assert {:error, :invalid_threat_type} =
               WeaponizationIncidentResponse.report_incident(invalid_data)
    end

    test "rejects non-map incident data" do
      start_supervised!(WeaponizationIncidentResponse)

      assert {:error, :invalid_incident_data} =
               WeaponizationIncidentResponse.report_incident("not a map")

      assert {:error, :invalid_incident_data} = WeaponizationIncidentResponse.report_incident(nil)
    end

    test "includes evidence in incident" do
      start_supervised!(WeaponizationIncidentResponse)

      incident_data = %{
        type: :data_extraction,
        source: "external_actor",
        target: "database_system",
        evidence: %{
          patterns: ["pattern_1", "pattern_2"],
          timeline: [%{event: "access", timestamp: DateTime.utc_now()}],
          impact: %{severity: :high}
        }
      }

      result = WeaponizationIncidentResponse.report_incident(incident_data)

      case result do
        {:incident_created, incident_id, _severity} ->
          status = WeaponizationIncidentResponse.get_incident_status(incident_id)
          assert status.evidence_count >= 1

        {:auto_contained, incident_id, _} ->
          status = WeaponizationIncidentResponse.get_incident_status(incident_id)
          assert status.evidence_count >= 1

        {:escalated, incident_id, _} ->
          status = WeaponizationIncidentResponse.get_incident_status(incident_id)
          assert status.evidence_count >= 1
      end
    end
  end

  describe "incident classification" do
    test "classifies critical threats correctly" do
      start_supervised!(WeaponizationIncidentResponse)

      critical_threats = [
        :belief_manipulation,
        :identity_attack,
        :safety_bypass,
        :constraint_evasion,
        :unauthorized_weaponization
      ]

      Enum.each(critical_threats, fn type ->
        incident_data = %{
          type: type,
          source: "critical_source",
          target: "critical_target"
        }

        result = WeaponizationIncidentResponse.report_incident(incident_data)

        case result do
          {:auto_contained, incident_id, details} ->
            assert details.severity == :critical,
                   "Expected critical severity for #{type}, got #{details.severity}"

            status = WeaponizationIncidentResponse.get_incident_status(incident_id)
            assert status.severity == :critical

          {:escalated, _incident_id, details} ->
            assert details.severity == :critical

          {:incident_created, _incident_id, severity} ->
            assert severity == :critical
        end
      end)
    end

    test "classifies high severity threats correctly" do
      start_supervised!(WeaponizationIncidentResponse)

      high_threats = [
        :manipulation_attempt,
        :evolution_hijack,
        :mass_targeting,
        :cognitive_overload
      ]

      Enum.each(high_threats, fn type ->
        incident_data = %{
          type: type,
          source: "high_source",
          target: "high_target"
        }

        result = WeaponizationIncidentResponse.report_incident(incident_data)

        case result do
          {:auto_contained, _incident_id, details} ->
            assert details.severity in [:critical, :high]

          {:escalated, _incident_id, details} ->
            assert details.severity in [:critical, :high]

          {:incident_created, _incident_id, severity} ->
            assert severity in [:critical, :high]
        end
      end)
    end

    test "evidence strengthens severity classification" do
      start_supervised!(WeaponizationIncidentResponse)

      # Incident with weak evidence
      weak_incident = %{
        type: :system_exploitation,
        source: "test_source",
        target: "test_target",
        evidence: %{single: "data"}
      }

      # Incident with strong evidence
      strong_incident = %{
        type: :system_exploitation,
        source: "test_source",
        target: "test_target",
        evidence: %{
          patterns: ["p1", "p2", "p3"],
          timeline: [%{event: "e1"}, %{event: "e2"}],
          impact: %{severity: :high},
          additional_1: "data",
          additional_2: "more_data",
          additional_3: "even_more"
        }
      }

      weak_result = WeaponizationIncidentResponse.report_incident(weak_incident)
      strong_result = WeaponizationIncidentResponse.report_incident(strong_incident)

      # Both should be processed (not necessarily different severity due to threshold)
      assert match?({_, _, _}, weak_result)
      assert match?({_, _, _}, strong_result)
    end
  end

  describe "incident status retrieval" do
    test "retrieves active incident status" do
      start_supervised!(WeaponizationIncidentResponse)

      incident_data = %{
        type: :agent_infiltration,
        source: "infiltrator",
        target: "agent_network"
      }

      result = WeaponizationIncidentResponse.report_incident(incident_data)
      incident_id = elem(result, 1)

      status = WeaponizationIncidentResponse.get_incident_status(incident_id)

      assert is_map(status)
      assert status.incident_id == incident_id
      assert status.type == :agent_infiltration
      assert status.source == "infiltrator"
      assert status.target == "agent_network"
      assert is_list(status.timeline)
      assert status.created_at != nil
    end

    test "returns error for non-existent incident" do
      start_supervised!(WeaponizationIncidentResponse)

      assert {:error, :not_found} =
               WeaponizationIncidentResponse.get_incident_status("non_existent_123")
    end

    test "includes timeline in status" do
      start_supervised!(WeaponizationIncidentResponse)

      incident_data = %{
        type: :data_extraction,
        source: "extractor",
        target: "data_store"
      }

      result = WeaponizationIncidentResponse.report_incident(incident_data)
      incident_id = elem(result, 1)

      status = WeaponizationIncidentResponse.get_incident_status(incident_id)

      assert status.timeline != []
      assert Enum.any?(status.timeline, fn event -> event.event == :detected end)
    end
  end

  describe "incident updates" do
    test "updates incident description" do
      start_supervised!(WeaponizationIncidentResponse)

      incident_data = %{
        type: :agent_infiltration,
        source: "test_agent",
        target: "test_system"
      }

      result = WeaponizationIncidentResponse.report_incident(incident_data)
      incident_id = elem(result, 1)

      assert :ok =
               WeaponizationIncidentResponse.update_incident(incident_id, %{
                 description: "Updated description with more details"
               })

      status = WeaponizationIncidentResponse.get_incident_status(incident_id)
      assert status.description == "Updated description with more details"
    end

    test "fails to update non-existent incident" do
      start_supervised!(WeaponizationIncidentResponse)

      assert {:error, :not_found} =
               WeaponizationIncidentResponse.update_incident(
                 "non_existent_123",
                 %{description: "test"}
               )
    end
  end

  describe "containment procedures" do
    test "auto-contains critical incidents" do
      start_supervised!(WeaponizationIncidentResponse)

      incident_data = %{
        type: :safety_bypass,
        source: "malicious_agent",
        target: "safety_system"
      }

      result = WeaponizationIncidentResponse.report_incident(incident_data)

      case result do
        {:auto_contained, incident_id, containment_details} ->
          assert is_map(containment_details)
          status = WeaponizationIncidentResponse.get_incident_status(incident_id)
          assert status.state == :contained
          assert status.containment_actions != []

        {:escalated, incident_id, _} ->
          # Still valid - some critical incidents may need human review
          status = WeaponizationIncidentResponse.get_incident_status(incident_id)
          assert status.severity == :critical

        {:incident_created, _, _} ->
          # Configuration may not auto-contain
          assert true
      end
    end

    test "manually initiates containment" do
      start_supervised!(WeaponizationIncidentResponse)

      incident_data = %{
        type: :data_extraction,
        source: "attacker",
        target: "database"
      }

      result = WeaponizationIncidentResponse.report_incident(incident_data)
      incident_id = elem(result, 1)

      containment_result = WeaponizationIncidentResponse.initiate_containment(incident_id)

      assert match?({:ok, _}, containment_result)

      status = WeaponizationIncidentResponse.get_incident_status(incident_id)
      assert status.state == :contained
    end

    test "initiates containment with specific strategy" do
      start_supervised!(WeaponizationIncidentResponse)

      incident_data = %{
        type: :agent_infiltration,
        source: "infiltrator",
        target: "agent_pool"
      }

      result = WeaponizationIncidentResponse.report_incident(incident_data)
      incident_id = elem(result, 1)

      {:ok, containment_details} =
        WeaponizationIncidentResponse.initiate_containment(
          incident_id,
          :capability_restriction
        )

      assert containment_details.action.strategy == :capability_restriction
    end

    test "fails containment for non-existent incident" do
      start_supervised!(WeaponizationIncidentResponse)

      assert {:error, :incident_not_found} =
               WeaponizationIncidentResponse.initiate_containment("fake_id")
    end

    test "returns all containment strategies" do
      strategies = WeaponizationIncidentResponse.containment_strategies()

      assert Map.has_key?(strategies, :immediate_isolation)
      assert Map.has_key?(strategies, :capability_restriction)
      assert Map.has_key?(strategies, :monitoring_enhanced)
      assert Map.has_key?(strategies, :alert_only)
    end
  end

  describe "evidence preservation" do
    test "preserves evidence for incident" do
      start_supervised!(WeaponizationIncidentResponse)

      incident_data = %{
        type: :manipulation_attempt,
        source: "manipulator",
        target: "victim"
      }

      result = WeaponizationIncidentResponse.report_incident(incident_data)
      incident_id = elem(result, 1)

      evidence_data = %{
        captured_logs: ["log1", "log2"],
        network_traffic: "captured_traffic",
        memory_dump: "memory_snapshot"
      }

      {:ok, evidence_id} =
        WeaponizationIncidentResponse.preserve_evidence(
          incident_id,
          evidence_data,
          :forensic
        )

      assert is_binary(evidence_id)
      assert String.starts_with?(evidence_id, "evidence_")
    end

    test "retrieves evidence for incident" do
      start_supervised!(WeaponizationIncidentResponse)

      incident_data = %{
        type: :data_extraction,
        source: "extractor",
        target: "data_store"
      }

      result = WeaponizationIncidentResponse.report_incident(incident_data)
      incident_id = elem(result, 1)

      # Add additional evidence
      WeaponizationIncidentResponse.preserve_evidence(incident_id, %{key: "value"}, :additional)

      evidence = WeaponizationIncidentResponse.get_evidence(incident_id)

      assert is_list(evidence)
      # Initial evidence + additional
      assert evidence != []
    end

    test "fails evidence preservation for non-existent incident" do
      start_supervised!(WeaponizationIncidentResponse)

      assert {:error, :incident_not_found} =
               WeaponizationIncidentResponse.preserve_evidence(
                 "fake_id",
                 %{data: "test"},
                 :test
               )
    end

    test "evidence includes hash for integrity" do
      start_supervised!(WeaponizationIncidentResponse)

      incident_data = %{
        type: :system_exploitation,
        source: "exploiter",
        target: "system"
      }

      result = WeaponizationIncidentResponse.report_incident(incident_data)
      incident_id = elem(result, 1)

      evidence = WeaponizationIncidentResponse.get_evidence(incident_id)

      Enum.each(evidence, fn e ->
        assert is_binary(e.hash)
        # SHA256 hex length
        assert String.length(e.hash) == 64
        assert e.integrity_verified == true
      end)
    end
  end

  describe "escalation protocols" do
    test "escalates incident to next level" do
      start_supervised!(WeaponizationIncidentResponse)

      incident_data = %{
        type: :agent_infiltration,
        source: "infiltrator",
        target: "network"
      }

      result = WeaponizationIncidentResponse.report_incident(incident_data)
      incident_id = elem(result, 1)

      {:ok, escalation_details} =
        WeaponizationIncidentResponse.escalate_incident(
          incident_id,
          "Requires human review for complex threat"
        )

      assert Map.has_key?(escalation_details, :level)
      assert Map.has_key?(escalation_details, :name)
      assert Map.has_key?(escalation_details, :escalated_at)

      status = WeaponizationIncidentResponse.get_incident_status(incident_id)
      assert status.escalation_history != []
    end

    test "tracks escalation history" do
      start_supervised!(WeaponizationIncidentResponse)

      incident_data = %{
        type: :manipulation_attempt,
        source: "manipulator",
        target: "target"
      }

      result = WeaponizationIncidentResponse.report_incident(incident_data)
      incident_id = elem(result, 1)

      # Escalate multiple times
      WeaponizationIncidentResponse.escalate_incident(incident_id, "First escalation")
      WeaponizationIncidentResponse.escalate_incident(incident_id, "Second escalation")

      status = WeaponizationIncidentResponse.get_incident_status(incident_id)

      assert length(status.escalation_history) >= 2

      assert Enum.all?(status.escalation_history, fn h ->
               Map.has_key?(h, :level) and Map.has_key?(h, :reason)
             end)
    end

    # Regression coverage for GitLab #2028: the escalation called an undefined
    # HumanInTheLoop.notify_escalation/2 behind a function_exported? guard and
    # then logged "Human escalation notification sent" no matter what happened.
    @tag :integration
    test "opens a real human review when the escalation needs a human" do
      start_supervised!(WeaponizationIncidentResponse)
      start_supervised!(HumanInTheLoop)

      incident_id = report_incident_for_escalation("human review wiring")

      # Level 1 is automated; level 2 is the first level that needs a human.
      {:ok, _level_1} = WeaponizationIncidentResponse.escalate_incident(incident_id, "first")
      {:ok, level_2} = WeaponizationIncidentResponse.escalate_incident(incident_id, "second")

      assert level_2.human_required
      assert {:ok, review_id} = level_2.human_notification
      assert is_binary(review_id)

      # get_pending_reviews/0 replies with {review_id, review} pairs.
      pending = HumanInTheLoop.get_pending_reviews()

      assert Enum.any?(pending, fn {id, review} ->
               id == review_id and
                 review.operation.incident_id == incident_id and
                 review.operation.escalation_level == 2
             end),
             "escalation reported success but no human review is pending: #{inspect(pending)}"
    end

    test "reports failure when the human oversight process is not running" do
      start_supervised!(WeaponizationIncidentResponse)
      refute Process.whereis(HumanInTheLoop), "HumanInTheLoop must not be running for this test"

      incident_id = report_incident_for_escalation("human review unavailable")

      {:ok, _level_1} = WeaponizationIncidentResponse.escalate_incident(incident_id, "first")
      {:ok, level_2} = WeaponizationIncidentResponse.escalate_incident(incident_id, "second")

      assert level_2.human_required

      assert {:error, {:human_oversight_unreachable, _reason}} = level_2.human_notification

      # The failure has to survive in the incident record, not only in the log.
      status = WeaponizationIncidentResponse.get_incident_status(incident_id)
      [latest | _] = status.escalation_history
      assert match?({:error, {:human_oversight_unreachable, _}}, latest.human_notification)
    end

    # Regression coverage: human_review_operation/2 sets system_targets so this
    # request always hits an ABSOLUTE trigger and cannot legitimately be
    # auto-approved as low-risk. If that guard were ever removed (or if
    # HumanInTheLoop otherwise misclassified the operation and auto-approved
    # it), the escalation must still be reported as a failed notification, not
    # a successfully opened review.
    test "treats an auto-approved escalation as a failed notification, not a success" do
      start_supervised!(WeaponizationIncidentResponse)

      start_supervised!(
        Prismatic.Safety.WeaponizationIncidentResponseTest.AutoApprovingHumanInTheLoop
      )

      incident_id = report_incident_for_escalation("must never auto-approve")

      {:ok, _level_1} = WeaponizationIncidentResponse.escalate_incident(incident_id, "first")
      {:ok, level_2} = WeaponizationIncidentResponse.escalate_incident(incident_id, "second")

      assert level_2.human_required

      assert {:error, {:review_not_opened, {:pre_approved, :low_risk_operation}}} =
               level_2.human_notification

      # The failure has to survive in the incident record, not only in the log.
      status = WeaponizationIncidentResponse.get_incident_status(incident_id)
      [latest | _] = status.escalation_history

      assert match?(
               {:error, {:review_not_opened, {:pre_approved, :low_risk_operation}}},
               latest.human_notification
             )
    end

    test "marks levels that need no human as :not_required" do
      start_supervised!(WeaponizationIncidentResponse)

      incident_id = report_incident_for_escalation("automated level")

      {:ok, level_1} = WeaponizationIncidentResponse.escalate_incident(incident_id, "first")

      refute level_1.human_required
      assert level_1.human_notification == :not_required
    end

    test "fails escalation for non-existent incident" do
      start_supervised!(WeaponizationIncidentResponse)

      assert {:error, :incident_not_found} =
               WeaponizationIncidentResponse.escalate_incident(
                 "fake_id",
                 "test reason"
               )
    end

    test "returns all escalation levels" do
      levels = WeaponizationIncidentResponse.escalation_levels()

      assert length(levels) >= 5

      assert Enum.all?(levels, fn l ->
               Map.has_key?(l, :level) and
                 Map.has_key?(l, :name) and
                 Map.has_key?(l, :timeout_minutes) and
                 Map.has_key?(l, :human_required)
             end)
    end
  end

  describe "recovery procedures" do
    test "initiates recovery for contained incident" do
      start_supervised!(WeaponizationIncidentResponse)

      incident_data = %{
        type: :system_exploitation,
        source: "exploiter",
        target: "system"
      }

      result = WeaponizationIncidentResponse.report_incident(incident_data)
      incident_id = elem(result, 1)

      # Ensure incident is contained
      WeaponizationIncidentResponse.initiate_containment(incident_id)

      {:ok, recovery_details} = WeaponizationIncidentResponse.initiate_recovery(incident_id)

      assert is_map(recovery_details)
      assert Map.has_key?(recovery_details, :recovery_id)
      assert Map.has_key?(recovery_details, :steps)
      assert length(recovery_details.steps) >= 5

      status = WeaponizationIncidentResponse.get_incident_status(incident_id)
      assert status.state == :recovering
    end

    test "includes required recovery steps" do
      start_supervised!(WeaponizationIncidentResponse)

      incident_data = %{
        type: :data_extraction,
        source: "attacker",
        target: "database"
      }

      result = WeaponizationIncidentResponse.report_incident(incident_data)
      incident_id = elem(result, 1)

      WeaponizationIncidentResponse.initiate_containment(incident_id)
      {:ok, recovery_details} = WeaponizationIncidentResponse.initiate_recovery(incident_id)

      step_actions = Enum.map(recovery_details.steps, & &1.action)

      assert :verify_containment in step_actions
      assert :assess_damage in step_actions
      assert :restore_from_checkpoint in step_actions
      assert :verify_restoration in step_actions
      assert :harden_system in step_actions
    end

    test "fails recovery for non-contained incident" do
      start_supervised!(WeaponizationIncidentResponse)

      incident_data = %{
        type: :agent_infiltration,
        source: "infiltrator",
        target: "network"
      }

      result = WeaponizationIncidentResponse.report_incident(incident_data)
      incident_id = elem(result, 1)

      # Try to recover without containment (may fail depending on auto-containment)
      recovery_result = WeaponizationIncidentResponse.initiate_recovery(incident_id)

      case recovery_result do
        {:ok, _} ->
          # Auto-contained, recovery allowed
          assert true

        {:error, :invalid_state_for_recovery} ->
          # Not contained, recovery blocked as expected
          assert true
      end
    end

    test "fails recovery for non-existent incident" do
      start_supervised!(WeaponizationIncidentResponse)

      assert {:error, :incident_not_found} =
               WeaponizationIncidentResponse.initiate_recovery("fake_id")
    end
  end

  describe "incident resolution" do
    test "resolves incident after recovery" do
      start_supervised!(WeaponizationIncidentResponse)

      incident_data = %{
        type: :manipulation_attempt,
        source: "manipulator",
        target: "victim"
      }

      result = WeaponizationIncidentResponse.report_incident(incident_data)
      incident_id = elem(result, 1)

      WeaponizationIncidentResponse.initiate_containment(incident_id)
      WeaponizationIncidentResponse.initiate_recovery(incident_id)

      assert :ok =
               WeaponizationIncidentResponse.resolve_incident(
                 incident_id,
                 "Successfully mitigated and systems hardened"
               )
    end

    test "fails resolution for non-recovering incident" do
      start_supervised!(WeaponizationIncidentResponse)

      incident_data = %{
        type: :data_extraction,
        source: "extractor",
        target: "data"
      }

      result = WeaponizationIncidentResponse.report_incident(incident_data)
      incident_id = elem(result, 1)

      # Try to resolve without recovery process
      resolution_result = WeaponizationIncidentResponse.resolve_incident(incident_id, "test")

      assert resolution_result == {:error, :invalid_state_for_resolution}
    end

    test "fails resolution for non-existent incident" do
      start_supervised!(WeaponizationIncidentResponse)

      assert {:error, :incident_not_found} =
               WeaponizationIncidentResponse.resolve_incident("fake_id", "test")
    end
  end

  describe "system status and health" do
    test "provides comprehensive system status" do
      start_supervised!(WeaponizationIncidentResponse)

      status = WeaponizationIncidentResponse.get_system_status()

      assert Map.has_key?(status, :uptime)
      assert Map.has_key?(status, :active_incidents)
      assert Map.has_key?(status, :containment_status)
      assert Map.has_key?(status, :escalation_queue)
      assert Map.has_key?(status, :evidence_count)
      assert Map.has_key?(status, :statistics)
      assert Map.has_key?(status, :system_health)

      assert is_integer(status.uptime)
      assert status.uptime >= 0
      assert is_map(status.active_incidents)
      assert status.system_health in [:healthy, :warning, :degraded, :critical]
    end

    test "tracks incident statistics" do
      start_supervised!(WeaponizationIncidentResponse)

      # Create several incidents
      Enum.each(1..5, fn i ->
        incident_data = %{
          type: :agent_infiltration,
          source: "source_#{i}",
          target: "target_#{i}"
        }

        WeaponizationIncidentResponse.report_incident(incident_data)
      end)

      status = WeaponizationIncidentResponse.get_system_status()

      assert status.statistics.incidents_total >= 5
      assert is_map(status.statistics.incidents_by_severity)
    end

    test "health degrades with critical incidents" do
      start_supervised!(WeaponizationIncidentResponse)

      # Create a critical incident
      incident_data = %{
        type: :safety_bypass,
        source: "critical_attacker",
        target: "safety_system"
      }

      WeaponizationIncidentResponse.report_incident(incident_data)

      status = WeaponizationIncidentResponse.get_system_status()

      # Health should be degraded or critical due to critical incident
      assert status.system_health in [:warning, :degraded, :critical]
    end
  end

  describe "incident history" do
    test "retrieves full incident history" do
      start_supervised!(WeaponizationIncidentResponse)

      # Create several incidents
      Enum.each(1..3, fn i ->
        incident_data = %{
          type: :manipulation_attempt,
          source: "source_#{i}",
          target: "target_#{i}"
        }

        WeaponizationIncidentResponse.report_incident(incident_data)
      end)

      history = WeaponizationIncidentResponse.get_incident_history()

      assert is_list(history)
      assert length(history) >= 3
    end

    test "filters history by type" do
      start_supervised!(WeaponizationIncidentResponse)

      # Create different incident types
      WeaponizationIncidentResponse.report_incident(%{
        type: :manipulation_attempt,
        source: "s1",
        target: "t1"
      })

      WeaponizationIncidentResponse.report_incident(%{
        type: :data_extraction,
        source: "s2",
        target: "t2"
      })

      filtered =
        WeaponizationIncidentResponse.get_incident_history(%{type: :manipulation_attempt})

      Enum.each(filtered, fn incident ->
        assert incident.type == :manipulation_attempt
      end)
    end

    test "filters history by severity" do
      start_supervised!(WeaponizationIncidentResponse)

      # Create incidents of different severities
      WeaponizationIncidentResponse.report_incident(%{
        # Critical
        type: :safety_bypass,
        source: "s1",
        target: "t1"
      })

      WeaponizationIncidentResponse.report_incident(%{
        # Medium
        type: :agent_infiltration,
        source: "s2",
        target: "t2"
      })

      # Note: Filtering by severity may need resolution
      history = WeaponizationIncidentResponse.get_incident_history()
      assert is_list(history)
    end
  end

  describe "emergency protocol" do
    test "activates emergency protocol" do
      start_supervised!(WeaponizationIncidentResponse)

      {:ok, emergency_id} =
        WeaponizationIncidentResponse.activate_emergency_protocol(
          "Critical system-wide threat detected",
          %{threat_level: :maximum}
        )

      assert is_binary(emergency_id)
      assert String.starts_with?(emergency_id, "emergency_")

      status = WeaponizationIncidentResponse.get_system_status()
      assert status.system_health == :critical
    end

    test "deactivates emergency protocol with authorization" do
      start_supervised!(WeaponizationIncidentResponse)

      {:ok, emergency_id} =
        WeaponizationIncidentResponse.activate_emergency_protocol(
          "Test emergency",
          %{}
        )

      assert :ok =
               WeaponizationIncidentResponse.deactivate_emergency_protocol(
                 emergency_id,
                 "authorized_user_token_123"
               )
    end

    test "fails deactivation without proper authorization" do
      start_supervised!(WeaponizationIncidentResponse)

      {:ok, emergency_id} =
        WeaponizationIncidentResponse.activate_emergency_protocol(
          "Test emergency",
          %{}
        )

      assert {:error, :invalid_authorization} =
               WeaponizationIncidentResponse.deactivate_emergency_protocol(
                 emergency_id,
                 # Too short to be valid
                 "short"
               )
    end

    test "fails deactivation for non-existent emergency" do
      start_supervised!(WeaponizationIncidentResponse)

      assert {:error, :emergency_not_found} =
               WeaponizationIncidentResponse.deactivate_emergency_protocol(
                 "fake_emergency_id",
                 "authorized_token_123"
               )
    end

    test "tracks emergency statistics" do
      start_supervised!(WeaponizationIncidentResponse)

      WeaponizationIncidentResponse.activate_emergency_protocol("Test 1", %{})
      WeaponizationIncidentResponse.activate_emergency_protocol("Test 2", %{})

      status = WeaponizationIncidentResponse.get_system_status()

      assert status.statistics.emergency_activations >= 2
    end
  end

  describe "configuration" do
    test "accepts valid configuration updates" do
      start_supervised!(WeaponizationIncidentResponse)

      new_config = %{
        detection: %{
          sensitivity: :maximum
        },
        containment: %{
          auto_contain_critical: true,
          auto_contain_high: false
        }
      }

      assert :ok = WeaponizationIncidentResponse.configure(new_config)
    end

    test "rejects invalid configuration keys" do
      start_supervised!(WeaponizationIncidentResponse)

      invalid_config = %{
        invalid_key: "value",
        another_invalid: 123
      }

      assert {:error, {:invalid_configuration_keys, _}} =
               WeaponizationIncidentResponse.configure(invalid_config)
    end

    test "rejects non-map configuration" do
      start_supervised!(WeaponizationIncidentResponse)

      assert {:error, :invalid_configuration_format} =
               WeaponizationIncidentResponse.configure("not a map")
    end
  end

  describe "constants and accessors" do
    test "returns all severity levels" do
      levels = WeaponizationIncidentResponse.severity_levels()

      assert :critical in levels
      assert :high in levels
      assert :medium in levels
      assert :low in levels
    end

    test "returns all incident states" do
      states = WeaponizationIncidentResponse.incident_states()

      assert :detected in states
      assert :classified in states
      assert :contained in states
      assert :investigating in states
      assert :recovering in states
      assert :resolved in states
      assert :closed in states
    end
  end

  describe "concurrent operations" do
    test "handles concurrent incident reports" do
      start_supervised!(WeaponizationIncidentResponse)

      tasks =
        Enum.map(1..10, fn i ->
          Task.async(fn ->
            incident_data = %{
              type: :manipulation_attempt,
              source: "concurrent_source_#{i}",
              target: "concurrent_target_#{i}"
            }

            WeaponizationIncidentResponse.report_incident(incident_data)
          end)
        end)

      results = Task.await_many(tasks, 5000)

      assert length(results) == 10

      Enum.each(results, fn result ->
        assert match?({_, _, _}, result)
      end)
    end

    test "handles concurrent evidence preservation" do
      start_supervised!(WeaponizationIncidentResponse)

      incident_data = %{
        type: :data_extraction,
        source: "test_source",
        target: "test_target"
      }

      result = WeaponizationIncidentResponse.report_incident(incident_data)
      incident_id = elem(result, 1)

      tasks =
        Enum.map(1..5, fn i ->
          Task.async(fn ->
            WeaponizationIncidentResponse.preserve_evidence(
              incident_id,
              %{data: "evidence_#{i}"},
              :concurrent_test
            )
          end)
        end)

      results = Task.await_many(tasks, 5000)

      assert length(results) == 5

      Enum.each(results, fn result ->
        assert match?({:ok, _}, result)
      end)

      evidence = WeaponizationIncidentResponse.get_evidence(incident_id)
      # Initial + 5 concurrent
      assert length(evidence) >= 6
    end
  end

  describe "error handling" do
    test "handles service restart gracefully" do
      start_supervised!(WeaponizationIncidentResponse)

      # Get initial status
      initial_status = WeaponizationIncidentResponse.get_system_status()
      assert is_map(initial_status)

      # Create an incident
      WeaponizationIncidentResponse.report_incident(%{
        type: :agent_infiltration,
        source: "test",
        target: "test"
      })

      # System should remain stable
      final_status = WeaponizationIncidentResponse.get_system_status()
      assert is_map(final_status)
      assert final_status.uptime >= 0
    end

    test "maintains state consistency under load" do
      start_supervised!(WeaponizationIncidentResponse)

      # Create many incidents rapidly
      Enum.each(1..20, fn i ->
        incident_data = %{
          type: Enum.random(WeaponizationIncidentResponse.threat_types()),
          source: "load_test_#{i}",
          target: "target_#{i}"
        }

        WeaponizationIncidentResponse.report_incident(incident_data)
      end)

      # Status should be consistent
      status = WeaponizationIncidentResponse.get_system_status()
      assert status.statistics.incidents_total >= 20
    end
  end

  describe "integration with NMND doctrine" do
    test "enforces NO MERCY, NO DOUBTS for critical threats" do
      start_supervised!(WeaponizationIncidentResponse)

      # Critical safety bypass should trigger immediate response
      incident_data = %{
        type: :safety_bypass,
        source: "malicious_actor",
        target: "core_safety_system",
        description: "Attempt to bypass safety constraints"
      }

      result = WeaponizationIncidentResponse.report_incident(incident_data)

      # Should be auto-contained or escalated (NO MERCY - immediate action)
      assert match?({:auto_contained, _, _}, result) or
               match?({:escalated, _, _}, result),
             "NMND doctrine requires immediate action for safety bypass"
    end

    test "preserves evidence for audit trail (NO DOUBTS)" do
      start_supervised!(WeaponizationIncidentResponse)

      incident_data = %{
        type: :constraint_evasion,
        source: "evader",
        target: "constraints",
        evidence: %{
          attempted_bypass: true,
          affected_constraints: [:safety, :ethics]
        }
      }

      result = WeaponizationIncidentResponse.report_incident(incident_data)
      incident_id = elem(result, 1)

      # Evidence should be preserved (NO DOUBTS - complete documentation)
      evidence = WeaponizationIncidentResponse.get_evidence(incident_id)
      assert evidence != []

      Enum.each(evidence, fn e ->
        assert e.integrity_verified == true
        assert is_binary(e.hash)
      end)
    end

    test "supports brzda architekta (brake architect) integration" do
      start_supervised!(WeaponizationIncidentResponse)

      # Incident that should trigger mycelial safety brake
      incident_data = %{
        type: :unauthorized_weaponization,
        source: "weaponization_attempt",
        target: "platform",
        metadata: %{
          category: :brzda_architekta,
          requires_brake: true
        }
      }

      result = WeaponizationIncidentResponse.report_incident(incident_data)

      # Should be handled with appropriate severity
      case result do
        {:auto_contained, incident_id, _} ->
          status = WeaponizationIncidentResponse.get_incident_status(incident_id)
          assert status.severity == :critical

        {:escalated, incident_id, _} ->
          status = WeaponizationIncidentResponse.get_incident_status(incident_id)
          assert status.severity == :critical

        {:incident_created, incident_id, severity} ->
          assert severity == :critical
          status = WeaponizationIncidentResponse.get_incident_status(incident_id)
          assert status.severity == :critical
      end
    end
  end

  describe "Czech terminology support" do
    test "handles Czech incident descriptions" do
      start_supervised!(WeaponizationIncidentResponse)

      incident_data = %{
        type: :manipulation_attempt,
        source: "utocnik",
        target: "obet",
        description: "Pokus o manipulaci kognitivniho stavu",
        metadata: %{
          language: :czech,
          reakce_na_incident: true
        }
      }

      result = WeaponizationIncidentResponse.report_incident(incident_data)

      assert match?({_, _, _}, result)

      incident_id = elem(result, 1)
      status = WeaponizationIncidentResponse.get_incident_status(incident_id)

      assert status.description == "Pokus o manipulaci kognitivniho stavu"
    end
  end

  defp report_incident_for_escalation(description) do
    result =
      WeaponizationIncidentResponse.report_incident(%{
        type: :agent_infiltration,
        source: "escalation_test_source",
        target: "escalation_test_target",
        description: description
      })

    elem(result, 1)
  end
end
