defmodule AppAiDrift.Core.EventTest do
  use ExUnit.Case, async: true

  alias AppAiDrift.Core.Event

  describe "changeset/2" do
    test "creates valid changeset with all required fields" do
      attrs = %{
        tenant_id: "tenant-123",
        system_id: "model-v2",
        event_type: "inference",
        timestamp: DateTime.utc_now(),
        payload: %{prediction: 0.85}
      }

      changeset = Event.changeset(%Event{}, attrs)

      assert changeset.valid?
    end

    test "creates valid changeset with optional fields" do
      attrs = %{
        tenant_id: "tenant-123",
        system_id: "model-v2",
        event_type: "decision",
        timestamp: DateTime.utc_now(),
        payload: %{prediction: 0.85},
        confidence: 0.92,
        features: %{score: 85, risk: "low"},
        metadata: %{source: "api", version: "2.0"},
        outcome: "approved",
        baseline_version: "v1.0"
      }

      changeset = Event.changeset(%Event{}, attrs)

      assert changeset.valid?
    end

    test "requires tenant_id" do
      attrs = %{
        system_id: "model-v2",
        event_type: "inference",
        timestamp: DateTime.utc_now(),
        payload: %{}
      }

      changeset = Event.changeset(%Event{}, attrs)

      refute changeset.valid?
      assert {:tenant_id, {"can't be blank", [validation: :required]}} in changeset.errors
    end

    test "requires system_id" do
      attrs = %{
        tenant_id: "tenant-123",
        event_type: "inference",
        timestamp: DateTime.utc_now(),
        payload: %{}
      }

      changeset = Event.changeset(%Event{}, attrs)

      refute changeset.valid?
      assert {:system_id, {"can't be blank", [validation: :required]}} in changeset.errors
    end

    test "requires event_type" do
      attrs = %{
        tenant_id: "tenant-123",
        system_id: "model-v2",
        timestamp: DateTime.utc_now(),
        payload: %{}
      }

      changeset = Event.changeset(%Event{}, attrs)

      refute changeset.valid?
      assert {:event_type, {"can't be blank", [validation: :required]}} in changeset.errors
    end

    test "requires timestamp" do
      attrs = %{
        tenant_id: "tenant-123",
        system_id: "model-v2",
        event_type: "inference",
        payload: %{}
      }

      changeset = Event.changeset(%Event{}, attrs)

      refute changeset.valid?
      assert {:timestamp, {"can't be blank", [validation: :required]}} in changeset.errors
    end

    test "requires payload" do
      attrs = %{
        tenant_id: "tenant-123",
        system_id: "model-v2",
        event_type: "inference",
        timestamp: DateTime.utc_now()
      }

      changeset = Event.changeset(%Event{}, attrs)

      refute changeset.valid?
      assert {:payload, {"can't be blank", [validation: :required]}} in changeset.errors
    end

    test "validates confidence between 0.0 and 1.0" do
      base = %{
        tenant_id: "tenant-123",
        system_id: "model-v2",
        event_type: "inference",
        timestamp: DateTime.utc_now(),
        payload: %{}
      }

      # Valid values
      for confidence <- [0.0, 0.5, 1.0] do
        changeset = Event.changeset(%Event{}, Map.put(base, :confidence, confidence))
        assert changeset.valid?, "Expected confidence #{confidence} to be valid"
      end

      # Invalid values
      for confidence <- [-0.1, 1.1, 2.0] do
        changeset = Event.changeset(%Event{}, Map.put(base, :confidence, confidence))
        refute changeset.valid?, "Expected confidence #{confidence} to be invalid"
      end
    end

    test "validates event_type inclusion" do
      base = %{
        tenant_id: "tenant-123",
        system_id: "model-v2",
        timestamp: DateTime.utc_now(),
        payload: %{}
      }

      # Valid types
      for type <- ~w(inference decision feedback baseline drift) do
        changeset = Event.changeset(%Event{}, Map.put(base, :event_type, type))
        assert changeset.valid?, "Expected event_type #{type} to be valid"
      end

      # Invalid type
      changeset = Event.changeset(%Event{}, Map.put(base, :event_type, "invalid"))
      refute changeset.valid?
    end

    test "handles nil optional fields" do
      attrs = %{
        tenant_id: "tenant-123",
        system_id: "model-v2",
        event_type: "inference",
        timestamp: DateTime.utc_now(),
        payload: %{},
        confidence: nil,
        features: nil,
        metadata: nil
      }

      changeset = Event.changeset(%Event{}, attrs)

      assert changeset.valid?
    end

    test "accepts complex features map" do
      attrs = %{
        tenant_id: "tenant-123",
        system_id: "model-v2",
        event_type: "inference",
        timestamp: DateTime.utc_now(),
        payload: %{prediction: 0.9},
        features: %{
          numerical: %{score: 85, years: 5},
          categorical: %{department: "engineering"},
          nested: %{level1: %{level2: "deep"}}
        }
      }

      changeset = Event.changeset(%Event{}, attrs)

      assert changeset.valid?
    end

    test "legacy field mapping works" do
      attrs = %{
        tenant_id: "tenant-123",
        decision_id: "model-v2",
        decision_type: "inference",
        timestamp: DateTime.utc_now(),
        raw_data: %{prediction: 0.85},
        ai_confidence: 0.92
      }

      changeset = Event.changeset(%Event{}, attrs)

      assert changeset.valid?
      assert Ecto.Changeset.get_change(changeset, :system_id) == "model-v2"
      assert Ecto.Changeset.get_change(changeset, :event_type) == "inference"
      assert Ecto.Changeset.get_change(changeset, :confidence) == 0.92
    end
  end

  describe "schema" do
    test "has correct schema source" do
      assert Event.__schema__(:source) == "ai_drift_events"
    end

    test "has all expected fields" do
      fields = Event.__schema__(:fields)

      assert :id in fields
      assert :tenant_id in fields
      assert :system_id in fields
      assert :event_type in fields
      assert :timestamp in fields
      assert :confidence in fields
      assert :payload in fields
      assert :features in fields
      assert :metadata in fields
      assert :inserted_at in fields
    end

    test "uses UUID primary key" do
      assert {:id, Ecto.UUID} == Event.__schema__(:type, :id) |> then(&{:id, &1})
    end
  end
end
