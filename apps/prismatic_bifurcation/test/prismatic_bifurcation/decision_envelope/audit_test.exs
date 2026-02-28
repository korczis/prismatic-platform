defmodule PrismaticBifurcation.DecisionEnvelope.AuditTest do
  @moduledoc """
  Unit tests for DecisionEnvelope.Audit module.

  Tests comprehensive audit trail creation, event recording, retrieval,
  filtering, and immutability verification for the Decision Integrity Layer.
  """

  use ExUnit.Case, async: true

  alias PrismaticBifurcation.DecisionEnvelope
  alias PrismaticBifurcation.DecisionEnvelope.Audit

  # Helper to create a fresh envelope for testing
  defp create_test_envelope(opts \\ []) do
    defaults = [
      decision_type: :bifurcation_detected,
      confidence: 0.85,
      uncertainty: 0.10,
      source: "Test.Module"
    ]

    DecisionEnvelope.new(Keyword.merge(defaults, opts))
  end

  describe "record/3" do
    test "records an event with correct type" do
      envelope = create_test_envelope()
      updated = Audit.record(envelope, :validated, %{level: :l2})

      [event | _] = updated.audit_events
      assert event.type == :validated
    end

    test "records event with timestamp" do
      envelope = create_test_envelope()
      before_time = DateTime.utc_now()
      updated = Audit.record(envelope, :payload_updated, %{})
      after_time = DateTime.utc_now()

      [event | _] = updated.audit_events
      assert DateTime.compare(event.timestamp, before_time) in [:gt, :eq]
      assert DateTime.compare(event.timestamp, after_time) in [:lt, :eq]
    end

    test "records event with context map" do
      envelope = create_test_envelope()
      context = %{level: :l2, strict: true, custom_data: [1, 2, 3]}
      updated = Audit.record(envelope, :validated, context)

      [event | _] = updated.audit_events
      assert event.context == context
    end

    test "records event with current envelope version" do
      envelope = create_test_envelope()
      assert envelope.version == 1

      updated = Audit.record(envelope, :evidence_added, %{key: :eigenvalues})
      [event | _] = updated.audit_events
      assert event.envelope_version == 1
    end

    test "records event with empty context when not provided" do
      envelope = create_test_envelope()
      updated = Audit.record(envelope, :sealed)

      [event | _] = updated.audit_events
      assert event.context == %{}
    end

    test "prepends events maintaining order" do
      envelope = create_test_envelope()

      # Record multiple events
      envelope = Audit.record(envelope, :validated, %{order: 1})
      envelope = Audit.record(envelope, :payload_updated, %{order: 2})
      envelope = Audit.record(envelope, :sealed, %{order: 3})

      # Events are stored in reverse chronological order (newest first)
      [third, second, first | _] = envelope.audit_events
      assert third.type == :sealed
      assert second.type == :payload_updated
      assert first.type == :validated
    end

    test "records all supported event types" do
      event_types = [
        :created,
        :validated,
        :validation_failed,
        :payload_updated,
        :confidence_updated,
        :evidence_added,
        :uncertainty_source_added,
        :version_incremented,
        :sealed,
        :signature_verified
      ]

      envelope = create_test_envelope()

      for event_type <- event_types do
        updated = Audit.record(envelope, event_type, %{})
        [event | _] = updated.audit_events
        assert event.type == event_type
      end
    end
  end

  describe "get_events/2" do
    test "returns empty list for envelope with no events" do
      envelope = %DecisionEnvelope{
        id: "test_id",
        decision_type: :bifurcation_detected,
        confidence: 0.5,
        uncertainty: 0.3,
        source: "Test.Module",
        created_at: DateTime.utc_now(),
        audit_events: []
      }

      assert Audit.get_events(envelope) == []
    end

    test "returns events in chronological order" do
      envelope = create_test_envelope()

      # Add events
      envelope = Audit.record(envelope, :validated, %{order: 1})
      envelope = Audit.record(envelope, :payload_updated, %{order: 2})
      envelope = Audit.record(envelope, :sealed, %{order: 3})

      events = Audit.get_events(envelope)

      # Verify chronological order (oldest first)
      assert length(events) >= 3
      event_types = Enum.map(events, & &1.type)
      created_idx = Enum.find_index(event_types, &(&1 == :created))
      validated_idx = Enum.find_index(event_types, &(&1 == :validated))
      payload_idx = Enum.find_index(event_types, &(&1 == :payload_updated))
      sealed_idx = Enum.find_index(event_types, &(&1 == :sealed))

      assert created_idx < validated_idx
      assert validated_idx < payload_idx
      assert payload_idx < sealed_idx
    end

    test "filters events by type" do
      envelope = create_test_envelope()
      envelope = Audit.record(envelope, :validated, %{})
      envelope = Audit.record(envelope, :payload_updated, %{})
      envelope = Audit.record(envelope, :validated, %{})

      validated_events = Audit.get_events(envelope, type: :validated)
      assert length(validated_events) == 2
      assert Enum.all?(validated_events, &(&1.type == :validated))
    end

    test "filters events by since timestamp" do
      envelope = create_test_envelope()

      # Add events with some time gap
      envelope = Audit.record(envelope, :validated, %{})
      Process.sleep(10)
      midpoint = DateTime.utc_now()
      Process.sleep(10)
      envelope = Audit.record(envelope, :payload_updated, %{})
      envelope = Audit.record(envelope, :sealed, %{})

      events_after = Audit.get_events(envelope, since: midpoint)

      # Should only include events after midpoint
      assert length(events_after) >= 2
      assert Enum.all?(events_after, fn e ->
        DateTime.compare(e.timestamp, midpoint) in [:gt, :eq]
      end)
    end

    test "filters events by until timestamp" do
      envelope = create_test_envelope()

      envelope = Audit.record(envelope, :validated, %{})
      Process.sleep(10)
      midpoint = DateTime.utc_now()
      Process.sleep(10)
      envelope = Audit.record(envelope, :payload_updated, %{})

      events_before = Audit.get_events(envelope, until: midpoint)

      assert Enum.all?(events_before, fn e ->
        DateTime.compare(e.timestamp, midpoint) in [:lt, :eq]
      end)
    end

    test "filters events by both since and until timestamps" do
      envelope = create_test_envelope()

      envelope = Audit.record(envelope, :validated, %{})
      Process.sleep(10)
      start_time = DateTime.utc_now()
      Process.sleep(10)
      envelope = Audit.record(envelope, :payload_updated, %{})
      Process.sleep(10)
      end_time = DateTime.utc_now()
      Process.sleep(10)
      envelope = Audit.record(envelope, :sealed, %{})

      events_in_range = Audit.get_events(envelope, since: start_time, until: end_time)

      assert Enum.all?(events_in_range, fn e ->
        DateTime.compare(e.timestamp, start_time) in [:gt, :eq] and
          DateTime.compare(e.timestamp, end_time) in [:lt, :eq]
      end)
    end

    test "limits number of events returned" do
      envelope = create_test_envelope()

      # Add several events
      envelope = Audit.record(envelope, :validated, %{})
      envelope = Audit.record(envelope, :payload_updated, %{})
      envelope = Audit.record(envelope, :evidence_added, %{})
      envelope = Audit.record(envelope, :confidence_updated, %{})
      envelope = Audit.record(envelope, :sealed, %{})

      limited_events = Audit.get_events(envelope, limit: 3)
      assert length(limited_events) == 3
    end

    test "combines type filter with limit" do
      envelope = create_test_envelope()

      # Add multiple validation events
      envelope = Audit.record(envelope, :validated, %{attempt: 1})
      envelope = Audit.record(envelope, :validation_failed, %{})
      envelope = Audit.record(envelope, :validated, %{attempt: 2})
      envelope = Audit.record(envelope, :validated, %{attempt: 3})

      events = Audit.get_events(envelope, type: :validated, limit: 2)
      assert length(events) == 2
      assert Enum.all?(events, &(&1.type == :validated))
    end
  end

  describe "last_event/2" do
    test "returns most recent event of specified type" do
      envelope = create_test_envelope()

      envelope = Audit.record(envelope, :validated, %{attempt: 1})
      envelope = Audit.record(envelope, :payload_updated, %{})
      envelope = Audit.record(envelope, :validated, %{attempt: 2})

      last_validated = Audit.last_event(envelope, :validated)
      assert last_validated.type == :validated
      assert last_validated.context.attempt == 2
    end

    test "returns nil when no events of type exist" do
      envelope = create_test_envelope()
      envelope = Audit.record(envelope, :validated, %{})

      assert Audit.last_event(envelope, :sealed) == nil
    end

    test "returns created event from new envelope" do
      envelope = create_test_envelope()

      created_event = Audit.last_event(envelope, :created)
      assert created_event != nil
      assert created_event.type == :created
    end
  end

  describe "validated?/1" do
    test "returns false for new envelope" do
      envelope = create_test_envelope()
      refute Audit.validated?(envelope)
    end

    test "returns true after validation event recorded" do
      envelope = create_test_envelope()
      envelope = Audit.record(envelope, :validated, %{level: :l2})
      assert Audit.validated?(envelope)
    end

    test "returns true even with validation_failed events present" do
      envelope = create_test_envelope()

      envelope = Audit.record(envelope, :validation_failed, %{})
      envelope = Audit.record(envelope, :validated, %{})

      assert Audit.validated?(envelope)
    end

    test "returns false when only validation_failed events exist" do
      envelope = create_test_envelope()
      envelope = Audit.record(envelope, :validation_failed, %{reason: :invariant_violation})
      refute Audit.validated?(envelope)
    end
  end

  describe "validation_history/1" do
    test "returns empty list when no validation events" do
      envelope = create_test_envelope()
      assert Audit.validation_history(envelope) == []
    end

    test "returns both validated and validation_failed events" do
      envelope = create_test_envelope()

      envelope = Audit.record(envelope, :validation_failed, %{attempt: 1})
      envelope = Audit.record(envelope, :validated, %{attempt: 2})
      envelope = Audit.record(envelope, :payload_updated, %{})
      envelope = Audit.record(envelope, :validation_failed, %{attempt: 3})

      history = Audit.validation_history(envelope)

      assert length(history) == 3
      assert Enum.all?(history, &(&1.type in [:validated, :validation_failed]))
    end

    test "returns events in chronological order" do
      envelope = create_test_envelope()

      envelope = Audit.record(envelope, :validation_failed, %{order: 1})
      envelope = Audit.record(envelope, :validated, %{order: 2})
      envelope = Audit.record(envelope, :validation_failed, %{order: 3})

      history = Audit.validation_history(envelope)

      orders = Enum.map(history, & &1.context.order)
      assert orders == [1, 2, 3]
    end
  end

  describe "mutation_history/1" do
    test "returns empty list when no mutation events" do
      envelope = create_test_envelope()
      envelope = Audit.record(envelope, :validated, %{})
      envelope = Audit.record(envelope, :sealed, %{})

      assert Audit.mutation_history(envelope) == []
    end

    test "returns all mutation type events" do
      envelope = create_test_envelope()

      envelope = Audit.record(envelope, :payload_updated, %{})
      envelope = Audit.record(envelope, :confidence_updated, %{})
      envelope = Audit.record(envelope, :evidence_added, %{})
      envelope = Audit.record(envelope, :uncertainty_source_added, %{})
      envelope = Audit.record(envelope, :version_incremented, %{})

      history = Audit.mutation_history(envelope)

      assert length(history) == 5

      mutation_types = [
        :payload_updated,
        :confidence_updated,
        :evidence_added,
        :uncertainty_source_added,
        :version_incremented
      ]

      assert Enum.all?(history, &(&1.type in mutation_types))
    end

    test "excludes non-mutation events" do
      envelope = create_test_envelope()

      envelope = Audit.record(envelope, :validated, %{})
      envelope = Audit.record(envelope, :payload_updated, %{})
      envelope = Audit.record(envelope, :sealed, %{})

      history = Audit.mutation_history(envelope)

      assert length(history) == 1
      assert hd(history).type == :payload_updated
    end

    test "returns events in chronological order" do
      envelope = create_test_envelope()

      envelope = Audit.record(envelope, :payload_updated, %{order: 1})
      envelope = Audit.record(envelope, :evidence_added, %{order: 2})
      envelope = Audit.record(envelope, :confidence_updated, %{order: 3})

      history = Audit.mutation_history(envelope)

      orders = Enum.map(history, & &1.context.order)
      assert orders == [1, 2, 3]
    end
  end

  describe "summary/1" do
    test "returns correct summary structure" do
      envelope = create_test_envelope()

      summary = Audit.summary(envelope)

      assert Map.has_key?(summary, :envelope_id)
      assert Map.has_key?(summary, :total_events)
      assert Map.has_key?(summary, :event_counts)
      assert Map.has_key?(summary, :first_event_at)
      assert Map.has_key?(summary, :last_event_at)
      assert Map.has_key?(summary, :validated)
      assert Map.has_key?(summary, :sealed)
      assert Map.has_key?(summary, :mutations)
    end

    test "returns correct envelope_id" do
      envelope = create_test_envelope()
      summary = Audit.summary(envelope)
      assert summary.envelope_id == envelope.id
    end

    test "returns correct total event count" do
      envelope = create_test_envelope()
      envelope = Audit.record(envelope, :validated, %{})
      envelope = Audit.record(envelope, :payload_updated, %{})
      envelope = Audit.record(envelope, :sealed, %{})

      summary = Audit.summary(envelope)
      assert summary.total_events == 4  # created + 3 added
    end

    test "returns correct event counts by type" do
      envelope = create_test_envelope()
      envelope = Audit.record(envelope, :validated, %{})
      envelope = Audit.record(envelope, :validated, %{})
      envelope = Audit.record(envelope, :payload_updated, %{})

      summary = Audit.summary(envelope)

      assert summary.event_counts[:created] == 1
      assert summary.event_counts[:validated] == 2
      assert summary.event_counts[:payload_updated] == 1
    end

    test "returns correct first and last event timestamps" do
      envelope = create_test_envelope()
      first_timestamp = hd(envelope.audit_events).timestamp

      Process.sleep(10)
      envelope = Audit.record(envelope, :sealed, %{})
      last_timestamp = hd(envelope.audit_events).timestamp

      summary = Audit.summary(envelope)

      assert summary.first_event_at == first_timestamp
      assert summary.last_event_at == last_timestamp
    end

    test "returns correct validated status" do
      envelope = create_test_envelope()
      assert Audit.summary(envelope).validated == false

      envelope = Audit.record(envelope, :validated, %{})
      assert Audit.summary(envelope).validated == true
    end

    test "returns correct sealed status" do
      envelope = create_test_envelope()
      assert Audit.summary(envelope).sealed == false

      {:ok, sealed} = DecisionEnvelope.seal(envelope)
      assert Audit.summary(sealed).sealed == true
    end

    test "returns correct mutation count" do
      envelope = create_test_envelope()
      envelope = Audit.record(envelope, :payload_updated, %{})
      envelope = Audit.record(envelope, :evidence_added, %{})
      envelope = Audit.record(envelope, :validated, %{})  # Not a mutation

      summary = Audit.summary(envelope)
      assert summary.mutations == 2
    end

    test "handles envelope with no events" do
      envelope = %DecisionEnvelope{
        id: "test_id",
        decision_type: :bifurcation_detected,
        confidence: 0.5,
        uncertainty: 0.3,
        source: "Test.Module",
        created_at: DateTime.utc_now(),
        audit_events: []
      }

      summary = Audit.summary(envelope)

      assert summary.total_events == 0
      assert summary.event_counts == %{}
      assert summary.first_event_at == nil
      assert summary.last_event_at == nil
    end
  end

  describe "export/1" do
    test "returns list of maps" do
      envelope = create_test_envelope()
      envelope = Audit.record(envelope, :validated, %{})

      exported = Audit.export(envelope)

      assert is_list(exported)
      assert Enum.all?(exported, &is_map/1)
    end

    test "exports events in chronological order" do
      envelope = create_test_envelope()
      envelope = Audit.record(envelope, :validated, %{order: 1})
      envelope = Audit.record(envelope, :sealed, %{order: 2})

      exported = Audit.export(envelope)

      first_event = hd(exported)
      assert first_event.type == :created
    end

    test "converts timestamp to ISO8601 string" do
      envelope = create_test_envelope()
      exported = Audit.export(envelope)

      [event | _] = exported
      assert is_binary(event.timestamp)
      assert {:ok, _, _} = DateTime.from_iso8601(event.timestamp)
    end

    test "preserves event type as atom" do
      envelope = create_test_envelope()
      envelope = Audit.record(envelope, :validated, %{})

      exported = Audit.export(envelope)

      event_types = Enum.map(exported, & &1.type)
      assert :created in event_types
      assert :validated in event_types
    end

    test "preserves context map" do
      envelope = create_test_envelope()
      context = %{level: :l2, data: [1, 2, 3]}
      envelope = Audit.record(envelope, :validated, context)

      exported = Audit.export(envelope)

      validated_event = Enum.find(exported, &(&1.type == :validated))
      assert validated_event.context == context
    end

    test "preserves envelope_version" do
      envelope = create_test_envelope()
      envelope = Audit.record(envelope, :validated, %{})

      exported = Audit.export(envelope)

      assert Enum.all?(exported, &Map.has_key?(&1, :envelope_version))
      assert Enum.all?(exported, &(&1.envelope_version >= 1))
    end

    test "returns empty list for envelope with no events" do
      envelope = %DecisionEnvelope{
        id: "test_id",
        decision_type: :bifurcation_detected,
        confidence: 0.5,
        uncertainty: 0.3,
        source: "Test.Module",
        created_at: DateTime.utc_now(),
        audit_events: []
      }

      assert Audit.export(envelope) == []
    end
  end

  describe "report/1" do
    test "returns string" do
      envelope = create_test_envelope()
      report = Audit.report(envelope)
      assert is_binary(report)
    end

    test "includes header with envelope details" do
      envelope = create_test_envelope()
      report = Audit.report(envelope)

      assert report =~ "DECISION ENVELOPE AUDIT REPORT"
      assert report =~ "Envelope ID: #{envelope.id}"
      assert report =~ "Version: #{envelope.version}"
    end

    test "includes sealed status" do
      envelope = create_test_envelope()
      report = Audit.report(envelope)
      assert report =~ "Sealed: false"

      {:ok, sealed} = DecisionEnvelope.seal(envelope)
      sealed_report = Audit.report(sealed)
      assert sealed_report =~ "Sealed: true"
    end

    test "includes total event count" do
      envelope = create_test_envelope()
      envelope = Audit.record(envelope, :validated, %{})

      report = Audit.report(envelope)
      assert report =~ "Total Events: 2"
    end

    test "includes event entries with types" do
      envelope = create_test_envelope()
      envelope = Audit.record(envelope, :validated, %{})

      report = Audit.report(envelope)

      assert report =~ "[created]"
      assert report =~ "[validated]"
    end

    test "includes timestamps in ISO8601 format" do
      envelope = create_test_envelope()
      report = Audit.report(envelope)

      # Check for ISO8601 timestamp pattern
      assert report =~ ~r/\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}/
    end

    test "includes version information for each event" do
      envelope = create_test_envelope()
      report = Audit.report(envelope)

      assert report =~ "Version: 1"
    end

    test "includes context information" do
      envelope = create_test_envelope()
      envelope = Audit.record(envelope, :validated, %{level: :l2})

      report = Audit.report(envelope)
      assert report =~ "Context:"
    end
  end

  describe "audit trail immutability" do
    test "recording events creates new envelope struct" do
      original = create_test_envelope()
      updated = Audit.record(original, :validated, %{})

      # Original is unchanged
      refute :validated in Enum.map(original.audit_events, & &1.type)
      # Updated has new event
      assert :validated in Enum.map(updated.audit_events, & &1.type)
    end

    test "multiple records preserve all previous events" do
      envelope = create_test_envelope()
      initial_count = length(envelope.audit_events)

      envelope = Audit.record(envelope, :validated, %{})
      envelope = Audit.record(envelope, :payload_updated, %{})
      envelope = Audit.record(envelope, :sealed, %{})

      assert length(envelope.audit_events) == initial_count + 3
    end

    test "events maintain temporal ordering invariant" do
      envelope = create_test_envelope()

      envelope = Audit.record(envelope, :validated, %{})
      Process.sleep(5)
      envelope = Audit.record(envelope, :payload_updated, %{})
      Process.sleep(5)
      envelope = Audit.record(envelope, :sealed, %{})

      events = Audit.get_events(envelope)

      # Verify chronological ordering
      timestamps = Enum.map(events, & &1.timestamp)

      Enum.reduce(timestamps, fn current, previous ->
        assert DateTime.compare(current, previous) in [:gt, :eq],
               "Events should be in chronological order"

        current
      end)
    end
  end

  describe "edge cases" do
    test "handles large number of events" do
      envelope = create_test_envelope()

      # Add many events
      envelope =
        Enum.reduce(1..1000, envelope, fn i, acc ->
          Audit.record(acc, :payload_updated, %{iteration: i})
        end)

      # Should handle retrieval efficiently
      events = Audit.get_events(envelope)
      assert length(events) > 1000

      # Summary should work
      summary = Audit.summary(envelope)
      assert summary.total_events > 1000
      assert summary.mutations == 1000
    end

    test "handles empty context maps" do
      envelope = create_test_envelope()
      envelope = Audit.record(envelope, :validated, %{})

      events = Audit.get_events(envelope, type: :validated)
      assert hd(events).context == %{}
    end

    test "handles complex nested context" do
      envelope = create_test_envelope()

      complex_context = %{
        level: :l3,
        nested: %{
          data: [1, 2, 3],
          metadata: %{
            source: "test",
            tags: ["a", "b"]
          }
        },
        tuple_as_list: [1, 2]
      }

      envelope = Audit.record(envelope, :validated, complex_context)
      events = Audit.get_events(envelope, type: :validated)

      assert hd(events).context == complex_context
    end

    test "get_events with non-existent type returns empty list" do
      envelope = create_test_envelope()
      events = Audit.get_events(envelope, type: :nonexistent_type)
      assert events == []
    end

    test "handles limit of zero" do
      envelope = create_test_envelope()
      envelope = Audit.record(envelope, :validated, %{})

      events = Audit.get_events(envelope, limit: 0)
      assert events == []
    end

    test "handles limit greater than event count" do
      envelope = create_test_envelope()
      envelope = Audit.record(envelope, :validated, %{})

      events = Audit.get_events(envelope, limit: 1000)
      assert length(events) == 2  # created + validated
    end

    test "filtering with future since timestamp returns empty" do
      envelope = create_test_envelope()
      future = DateTime.add(DateTime.utc_now(), 3600, :second)

      events = Audit.get_events(envelope, since: future)
      assert events == []
    end

    test "filtering with past until timestamp returns empty" do
      past = DateTime.add(DateTime.utc_now(), -3600, :second)
      envelope = create_test_envelope()

      events = Audit.get_events(envelope, until: past)
      assert events == []
    end
  end

  describe "integration with DecisionEnvelope lifecycle" do
    test "records audit events through envelope operations" do
      envelope = create_test_envelope()

      # Version increment records event
      {:ok, envelope} = DecisionEnvelope.increment_version(envelope)
      assert Audit.last_event(envelope, :version_incremented) != nil

      # Payload update records event
      {:ok, envelope} = DecisionEnvelope.update_payload(envelope, %{test: true})
      assert Audit.last_event(envelope, :payload_updated) != nil

      # Confidence update records event
      {:ok, envelope} = DecisionEnvelope.update_confidence(envelope, 0.9, 0.05)
      assert Audit.last_event(envelope, :confidence_updated) != nil

      # Evidence addition records event
      {:ok, envelope} = DecisionEnvelope.add_evidence(envelope, :test_evidence, [1, 2, 3])
      assert Audit.last_event(envelope, :evidence_added) != nil

      # Uncertainty source addition records event
      {:ok, envelope} = DecisionEnvelope.add_uncertainty_source(envelope, "test_source")
      assert Audit.last_event(envelope, :uncertainty_source_added) != nil

      # Sealing records event
      {:ok, sealed} = DecisionEnvelope.seal(envelope)
      assert Audit.last_event(sealed, :sealed) != nil
    end

    test "audit trail reflects complete envelope history" do
      envelope = create_test_envelope()

      # Perform various operations
      {:ok, envelope} = DecisionEnvelope.update_payload(envelope, %{initial: true})
      {:ok, envelope} = DecisionEnvelope.update_confidence(envelope, 0.7, 0.2)
      {:ok, envelope} = DecisionEnvelope.add_evidence(envelope, :data, [1, 2, 3])
      {:ok, envelope} = DecisionEnvelope.increment_version(envelope)
      {:ok, sealed} = DecisionEnvelope.seal(envelope)

      summary = Audit.summary(sealed)

      # Verify all operations are tracked
      assert summary.total_events >= 6  # created + 4 operations + sealed
      assert summary.mutations >= 4  # payload, confidence, evidence, version
      assert summary.sealed == true
    end

    test "export provides serializable audit trail" do
      envelope = create_test_envelope()
      {:ok, envelope} = DecisionEnvelope.update_payload(envelope, %{test: true})
      {:ok, sealed} = DecisionEnvelope.seal(envelope)

      exported = Audit.export(sealed)

      # Verify JSON-serializable structure
      assert {:ok, _} = Jason.encode(exported)

      # Verify all timestamps are strings
      assert Enum.all?(exported, &is_binary(&1.timestamp))
    end
  end
end
