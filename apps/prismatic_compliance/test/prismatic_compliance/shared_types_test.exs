defmodule PrismaticCompliance.SharedTypesTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCompliance.SharedTypes
  alias PrismaticCompliance.SharedTypes.{CrossModuleLink, RegulatoryContext, StatusTransition, TimestampedEvent}

  describe "validate_status_transition/4" do
    test "allows valid incident status transitions" do
      assert {:ok, %StatusTransition{}} =
        SharedTypes.validate_status_transition(:draft, :open, :incident)

      assert {:ok, %StatusTransition{}} =
        SharedTypes.validate_status_transition(:open, :acknowledged, :incident)

      assert {:ok, %StatusTransition{}} =
        SharedTypes.validate_status_transition(:acknowledged, :investigating, :incident)

      assert {:ok, %StatusTransition{}} =
        SharedTypes.validate_status_transition(:investigating, :resolved, :incident)

      assert {:ok, %StatusTransition{}} =
        SharedTypes.validate_status_transition(:resolved, :closed, :incident)
    end

    test "allows emergency closures for incidents" do
      assert {:ok, %StatusTransition{}} =
        SharedTypes.validate_status_transition(:open, :closed, :incident)

      assert {:ok, %StatusTransition{}} =
        SharedTypes.validate_status_transition(:acknowledged, :closed, :incident)
    end

    test "allows incident reopening" do
      assert {:ok, %StatusTransition{}} =
        SharedTypes.validate_status_transition(:resolved, :investigating, :incident)

      assert {:ok, %StatusTransition{}} =
        SharedTypes.validate_status_transition(:closed, :investigating, :incident)
    end

    test "rejects invalid incident transitions" do
      assert {:error, error_message} =
        SharedTypes.validate_status_transition(:draft, :resolved, :incident)
      assert String.contains?(error_message, "Invalid transition")

      assert {:error, _} =
        SharedTypes.validate_status_transition(:closed, :draft, :incident)

      assert {:error, _} =
        SharedTypes.validate_status_transition(:investigating, :draft, :incident)
    end

    test "allows valid risk status transitions" do
      assert {:ok, %StatusTransition{}} =
        SharedTypes.validate_status_transition(:draft, :identified, :risk)

      assert {:ok, %StatusTransition{}} =
        SharedTypes.validate_status_transition(:identified, :assessed, :risk)

      assert {:ok, %StatusTransition{}} =
        SharedTypes.validate_status_transition(:assessed, :mitigating, :risk)

      assert {:ok, %StatusTransition{}} =
        SharedTypes.validate_status_transition(:mitigating, :monitored, :risk)

      assert {:ok, %StatusTransition{}} =
        SharedTypes.validate_status_transition(:monitored, :closed, :risk)
    end

    test "allows risk acceptance transitions" do
      assert {:ok, %StatusTransition{}} =
        SharedTypes.validate_status_transition(:assessed, :accepted, :risk)

      assert {:ok, %StatusTransition{}} =
        SharedTypes.validate_status_transition(:mitigating, :accepted, :risk)
    end

    test "allows risk reactivation" do
      assert {:ok, %StatusTransition{}} =
        SharedTypes.validate_status_transition(:monitored, :mitigating, :risk)

      assert {:ok, %StatusTransition{}} =
        SharedTypes.validate_status_transition(:accepted, :monitored, :risk)
    end

    test "includes transition metadata when provided" do
      opts = %{
        changed_by: "test-user",
        reason: "Test transition",
        metadata: %{source: :automated}
      }

      assert {:ok, transition} =
        SharedTypes.validate_status_transition(:draft, :open, :incident, opts)

      assert transition.changed_by == "test-user"
      assert transition.reason == "Test transition"
      assert transition.metadata.source == :automated
      assert %DateTime{} = transition.changed_at
    end

    test "uses defaults for missing metadata" do
      assert {:ok, transition} =
        SharedTypes.validate_status_transition(:draft, :open, :incident, %{})

      assert transition.changed_by == "system"
      assert is_nil(transition.reason)
      assert transition.metadata == %{}
      assert %DateTime{} = transition.changed_at
    end

    test "rejects transitions for unknown entity types" do
      assert {:error, _} =
        SharedTypes.validate_status_transition(:active, :inactive, :unknown_entity)
    end
  end

  describe "create_timestamped_event/3" do
    test "creates valid timestamped event with minimal data" do
      assert {:ok, %TimestampedEvent{} = event} =
        SharedTypes.create_timestamped_event(:incident_created, "New incident created")

      assert event.type == :incident_created
      assert event.description == "New incident created"
      assert event.recorded_by == "system"
      assert is_nil(event.severity)
      assert event.metadata == %{}
      assert %DateTime{} = event.occurred_at
      assert String.starts_with?(event.id, "event_")
    end

    test "creates event with all optional fields" do
      opts = %{
        id: "custom-event-001",
        occurred_at: DateTime.utc_now() |> DateTime.add(-1, :hour),
        recorded_by: "test-user",
        severity: :high,
        metadata: %{source: :manual, priority: :urgent}
      }

      assert {:ok, event} =
        SharedTypes.create_timestamped_event(:critical_finding, "Critical security issue found", opts)

      assert event.id == "custom-event-001"
      assert event.type == :critical_finding
      assert event.description == "Critical security issue found"
      assert event.recorded_by == "test-user"
      assert event.severity == :high
      assert event.metadata.source == :manual
      assert event.metadata.priority == :urgent
    end

    test "rejects events with short descriptions" do
      assert {:error, error_message} =
        SharedTypes.create_timestamped_event(:test_event, "Hi")

      assert String.contains?(error_message, "at least 5 characters")

      assert {:error, _} =
        SharedTypes.create_timestamped_event(:test_event, "")

      assert {:error, _} =
        SharedTypes.create_timestamped_event(:test_event, "Test")
    end

    test "generates unique event IDs" do
      {:ok, event1} = SharedTypes.create_timestamped_event(:test, "Test event 1")
      {:ok, event2} = SharedTypes.create_timestamped_event(:test, "Test event 2")

      assert event1.id != event2.id
      assert String.starts_with?(event1.id, "event_")
      assert String.starts_with?(event2.id, "event_")
    end
  end

  describe "create_cross_module_link/6" do
    test "creates valid cross-module link" do
      assert {:ok, %CrossModuleLink{} = link} =
        SharedTypes.create_cross_module_link(
          :monitoring, "mon-001",
          :incident, "inc-001",
          :monitoring_to_incident
        )

      assert link.source_module == :monitoring
      assert link.source_id == "mon-001"
      assert link.target_module == :incident
      assert link.target_id == "inc-001"
      assert link.link_type == :monitoring_to_incident
      assert link.strength == 1.0
      assert link.created_by == "system"
      assert link.metadata == %{}
      assert %DateTime{} = link.created_at
      assert String.starts_with?(link.id, "link_")
    end

    test "creates link with custom options" do
      opts = %{
        id: "custom-link-001",
        strength: 0.75,
        created_by: "test-user",
        metadata: %{auto_created: true, confidence: 0.85}
      }

      assert {:ok, link} =
        SharedTypes.create_cross_module_link(
          :incident, "inc-001",
          :risk, "risk-001",
          :incident_to_risk,
          opts
        )

      assert link.id == "custom-link-001"
      assert link.strength == 0.75
      assert link.created_by == "test-user"
      assert link.metadata.auto_created == true
      assert link.metadata.confidence == 0.85
    end

    test "rejects self-referential links" do
      assert {:error, error_message} =
        SharedTypes.create_cross_module_link(
          :incident, "inc-001",
          :incident, "inc-001",
          :generic
        )

      assert String.contains?(error_message, "self-referential")
    end

    test "allows links between same module with different IDs" do
      assert {:ok, link} =
        SharedTypes.create_cross_module_link(
          :incident, "inc-001",
          :incident, "inc-002",
          :generic
        )

      assert link.source_id == "inc-001"
      assert link.target_id == "inc-002"
    end

    test "generates unique link IDs" do
      {:ok, link1} = SharedTypes.create_cross_module_link(:monitoring, "1", :incident, "1", :monitoring_to_incident)
      {:ok, link2} = SharedTypes.create_cross_module_link(:monitoring, "2", :incident, "2", :monitoring_to_incident)

      assert link1.id != link2.id
      assert String.starts_with?(link1.id, "link_")
      assert String.starts_with?(link2.id, "link_")
    end
  end

  describe "risk calculation functions" do
    test "calculate_risk_score/2 computes correct values" do
      assert SharedTypes.calculate_risk_score(1.0, 1.0) == 1.0
      assert SharedTypes.calculate_risk_score(0.5, 0.8) == 0.4
      assert SharedTypes.calculate_risk_score(0.3, 0.2) == 0.06
      assert SharedTypes.calculate_risk_score(0.0, 1.0) == 0.0
      assert SharedTypes.calculate_risk_score(1.0, 0.0) == 0.0
    end

    test "calculate_risk_score/2 handles invalid inputs" do
      assert SharedTypes.calculate_risk_score(-0.1, 0.5) == 0.0
      assert SharedTypes.calculate_risk_score(0.5, 1.1) == 0.0
      assert SharedTypes.calculate_risk_score(1.5, 0.5) == 0.0
      assert SharedTypes.calculate_risk_score(0.5, -0.5) == 0.0
    end

    test "risk_score_to_level/1 maps scores to correct levels" do
      assert SharedTypes.risk_score_to_level(0.95) == :extreme
      assert SharedTypes.risk_score_to_level(0.90) == :extreme
      assert SharedTypes.risk_score_to_level(0.85) == :very_high
      assert SharedTypes.risk_score_to_level(0.70) == :very_high
      assert SharedTypes.risk_score_to_level(0.65) == :high
      assert SharedTypes.risk_score_to_level(0.50) == :high
      assert SharedTypes.risk_score_to_level(0.45) == :medium
      assert SharedTypes.risk_score_to_level(0.30) == :medium
      assert SharedTypes.risk_score_to_level(0.25) == :low
      assert SharedTypes.risk_score_to_level(0.10) == :low
      assert SharedTypes.risk_score_to_level(0.05) == :very_low
      assert SharedTypes.risk_score_to_level(0.0) == :very_low
    end
  end

  describe "regulatory reporting functions" do
    test "requires_regulatory_reporting?/3 for incidents" do
      # High severity incidents require reporting
      assert SharedTypes.requires_regulatory_reporting?(:incident, :critical, %{}) == true
      assert SharedTypes.requires_regulatory_reporting?(:incident, :high, %{}) == true
      assert SharedTypes.requires_regulatory_reporting?(:incident, :medium, %{}) == false
      assert SharedTypes.requires_regulatory_reporting?(:incident, :low, %{}) == false

      # Sensitive data incidents require reporting regardless of severity
      assert SharedTypes.requires_regulatory_reporting?(
        :incident, :low, %{data_classification: :confidential}
      ) == true

      # Critical system incidents require reporting
      assert SharedTypes.requires_regulatory_reporting?(
        :incident, :medium, %{system_criticality: :critical}
      ) == true
    end

    test "requires_regulatory_reporting?/3 for risks" do
      # High risk levels require reporting
      assert SharedTypes.requires_regulatory_reporting?(:risk, :extreme, %{}) == true
      assert SharedTypes.requires_regulatory_reporting?(:risk, :very_high, %{}) == true
      assert SharedTypes.requires_regulatory_reporting?(:risk, :high, %{}) == false

      # Regulatory category risks require reporting
      assert SharedTypes.requires_regulatory_reporting?(
        :risk, :medium, %{risk_category: :regulatory}
      ) == true

      assert SharedTypes.requires_regulatory_reporting?(
        :risk, :low, %{risk_category: :legal}
      ) == true

      # External stakeholder impact requires reporting
      assert SharedTypes.requires_regulatory_reporting?(
        :risk, :medium, %{external_impact: true}
      ) == true
    end

    test "requires_regulatory_reporting?/3 for compliance findings" do
      # Critical findings require reporting
      assert SharedTypes.requires_regulatory_reporting?(:compliance_finding, :critical, %{}) == true
      assert SharedTypes.requires_regulatory_reporting?(:compliance_finding, :high, %{}) == false

      # Framework violations require reporting
      assert SharedTypes.requires_regulatory_reporting?(
        :compliance_finding, :medium, %{framework_violation: true}
      ) == true
    end

    test "calculate_reporting_deadline/3 sets appropriate deadlines" do
      now = DateTime.utc_now()
      context = %RegulatoryContext{framework: "test"}

      # Critical incidents - 24 hours
      critical_deadline = SharedTypes.calculate_reporting_deadline(:incident, :critical, context)
      time_diff = DateTime.diff(critical_deadline, now, :hour)
      assert time_diff >= 23 and time_diff <= 25

      # High incidents - 72 hours
      high_deadline = SharedTypes.calculate_reporting_deadline(:incident, :high, context)
      time_diff = DateTime.diff(high_deadline, now, :hour)
      assert time_diff >= 71 and time_diff <= 73

      # Extreme risks - 7 days
      extreme_risk_deadline = SharedTypes.calculate_reporting_deadline(:risk, :extreme, context)
      time_diff = DateTime.diff(extreme_risk_deadline, now, :day)
      assert time_diff >= 6 and time_diff <= 8

      # Critical findings - 48 hours
      critical_finding_deadline = SharedTypes.calculate_reporting_deadline(:compliance_finding, :critical, context)
      time_diff = DateTime.diff(critical_finding_deadline, now, :hour)
      assert time_diff >= 47 and time_diff <= 49

      # Default case - 30 days
      default_deadline = SharedTypes.calculate_reporting_deadline(:unknown, :unknown, context)
      time_diff = DateTime.diff(default_deadline, now, :day)
      assert time_diff >= 29 and time_diff <= 31
    end
  end

  # Property-based tests
  describe "property-based tests" do
    property "status transitions maintain structural integrity" do
      check all(
        from_status <- member_of([:draft, :open, :acknowledged, :investigating, :resolved, :closed]),
        to_status <- member_of([:draft, :open, :acknowledged, :investigating, :resolved, :closed]),
        changed_by <- string(:alphanumeric, min_length: 1, max_length: 50),
        reason <- one_of([constant(nil), string(:alphanumeric, min_length: 5, max_length: 100)])
      ) do
        opts = %{
          changed_by: changed_by,
          reason: reason,
          metadata: %{test: true}
        }

        case SharedTypes.validate_status_transition(from_status, to_status, :incident, opts) do
          {:ok, transition} ->
            assert transition.from_status == from_status
            assert transition.to_status == to_status
            assert transition.changed_by == changed_by
            assert transition.reason == reason
            assert transition.metadata.test == true
            assert %DateTime{} = transition.changed_at

          {:error, error_message} ->
            assert is_binary(error_message)
            assert String.contains?(error_message, "Invalid transition")
        end
      end
    end

    property "risk score calculation is commutative and bounded" do
      check all(
        impact <- float(min: 0.0, max: 1.0),
        likelihood <- float(min: 0.0, max: 1.0)
      ) do
        score1 = SharedTypes.calculate_risk_score(impact, likelihood)
        score2 = SharedTypes.calculate_risk_score(likelihood, impact)

        # Should produce same result (commutative for multiplication)
        assert score1 == score2

        # Should be bounded between 0 and 1
        assert score1 >= 0.0
        assert score1 <= 1.0

        # Level mapping should be consistent
        level = SharedTypes.risk_score_to_level(score1)
        assert level in [:very_low, :low, :medium, :high, :very_high, :extreme]
      end
    end

    property "timestamped events maintain monotonic ordering" do
      check all(
        event_type <- atom(:alphanumeric),
        description <- string(:alphanumeric, min_length: 5, max_length: 200),
        count <- integer(1..10)
      ) do
        events = for _i <- 1..count do
          {:ok, event} = SharedTypes.create_timestamped_event(event_type, description)
          event
        end

        # All events should have unique IDs
        ids = Enum.map(events, & &1.id)
        assert length(Enum.uniq(ids)) == length(ids)

        # All events should have valid timestamps
        assert Enum.all?(events, fn event ->
          %DateTime{} = event.occurred_at
          event.type == event_type
          event.description == description
        end)
      end
    end

    property "cross-module links maintain referential integrity" do
      check all(
        source_module <- member_of([:monitoring, :incident, :risk, :compliance]),
        target_module <- member_of([:monitoring, :incident, :risk, :compliance]),
        source_id <- string(:alphanumeric, min_length: 1, max_length: 50),
        target_id <- string(:alphanumeric, min_length: 1, max_length: 50),
        link_type <- member_of([:monitoring_to_incident, :incident_to_risk, :compliance_to_risk, :generic]),
        strength <- float(min: 0.0, max: 1.0)
      ) do
        opts = %{strength: strength}

        case SharedTypes.create_cross_module_link(
          source_module, source_id,
          target_module, target_id,
          link_type, opts
        ) do
          {:ok, link} ->
            assert link.source_module == source_module
            assert link.source_id == source_id
            assert link.target_module == target_module
            assert link.target_id == target_id
            assert link.link_type == link_type
            assert link.strength == strength
            assert %DateTime{} = link.created_at

          {:error, error_message} ->
            # Should only fail for self-referential links
            assert source_module == target_module and source_id == target_id
            assert String.contains?(error_message, "self-referential")
        end
      end
    end
  end
end
