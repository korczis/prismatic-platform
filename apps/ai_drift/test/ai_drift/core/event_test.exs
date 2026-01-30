defmodule AiDrift.Core.EventTest do
  use ExUnit.Case, async: true

  alias AiDrift.Core.Event

  describe "changeset/2" do
    test "creates valid changeset with all required fields" do
      attrs = %{
        tenant_id: Ecto.UUID.generate(),
        decision_id: Ecto.UUID.generate(),
        decision_type: "hiring",
        timestamp: DateTime.utc_now()
      }

      changeset = Event.changeset(%Event{}, attrs)

      assert changeset.valid?
    end

    test "creates valid changeset with optional fields" do
      attrs = %{
        tenant_id: Ecto.UUID.generate(),
        decision_id: Ecto.UUID.generate(),
        decision_type: "promotion",
        timestamp: DateTime.utc_now(),
        ai_confidence: 0.92,
        ai_recommendation: "approve",
        final_decision: "approve",
        features: %{score: 85, risk: "low"},
        raw_data: %{source: "api", version: "2.0"},
        archived_at: DateTime.utc_now()
      }

      changeset = Event.changeset(%Event{}, attrs)

      assert changeset.valid?
    end

    test "requires tenant_id" do
      attrs = %{
        decision_id: Ecto.UUID.generate(),
        decision_type: "hiring",
        timestamp: DateTime.utc_now()
      }

      changeset = Event.changeset(%Event{}, attrs)

      refute changeset.valid?
      assert {:tenant_id, {"can't be blank", [validation: :required]}} in changeset.errors
    end

    test "requires decision_id" do
      attrs = %{
        tenant_id: Ecto.UUID.generate(),
        decision_type: "hiring",
        timestamp: DateTime.utc_now()
      }

      changeset = Event.changeset(%Event{}, attrs)

      refute changeset.valid?
      assert {:decision_id, {"can't be blank", [validation: :required]}} in changeset.errors
    end

    test "requires decision_type" do
      attrs = %{
        tenant_id: Ecto.UUID.generate(),
        decision_id: Ecto.UUID.generate(),
        timestamp: DateTime.utc_now()
      }

      changeset = Event.changeset(%Event{}, attrs)

      refute changeset.valid?
      assert {:decision_type, {"can't be blank", [validation: :required]}} in changeset.errors
    end

    test "requires timestamp" do
      attrs = %{
        tenant_id: Ecto.UUID.generate(),
        decision_id: Ecto.UUID.generate(),
        decision_type: "hiring"
      }

      changeset = Event.changeset(%Event{}, attrs)

      refute changeset.valid?
      assert {:timestamp, {"can't be blank", [validation: :required]}} in changeset.errors
    end

    test "validates ai_confidence between 0.0 and 1.0" do
      base = %{
        tenant_id: Ecto.UUID.generate(),
        decision_id: Ecto.UUID.generate(),
        decision_type: "hiring",
        timestamp: DateTime.utc_now()
      }

      # Valid values
      for confidence <- [0.0, 0.5, 1.0] do
        changeset = Event.changeset(%Event{}, Map.put(base, :ai_confidence, confidence))
        assert changeset.valid?, "Expected confidence #{confidence} to be valid"
      end

      # Invalid values
      for confidence <- [-0.1, 1.1, 2.0] do
        changeset = Event.changeset(%Event{}, Map.put(base, :ai_confidence, confidence))
        refute changeset.valid?, "Expected confidence #{confidence} to be invalid"
      end
    end

    test "handles nil optional fields" do
      attrs = %{
        tenant_id: Ecto.UUID.generate(),
        decision_id: Ecto.UUID.generate(),
        decision_type: "hiring",
        timestamp: DateTime.utc_now(),
        ai_confidence: nil,
        features: nil,
        raw_data: nil
      }

      changeset = Event.changeset(%Event{}, attrs)

      assert changeset.valid?
    end

    test "accepts complex features map" do
      attrs = %{
        tenant_id: Ecto.UUID.generate(),
        decision_id: Ecto.UUID.generate(),
        decision_type: "hiring",
        timestamp: DateTime.utc_now(),
        features: %{
          numerical: %{score: 85, years: 5},
          categorical: %{department: "engineering"},
          nested: %{level1: %{level2: "deep"}}
        }
      }

      changeset = Event.changeset(%Event{}, attrs)

      assert changeset.valid?
    end
  end

  describe "schema" do
    test "has correct schema source" do
      assert Event.__schema__(:source) == "events"
    end

    test "has all expected fields" do
      fields = Event.__schema__(:fields)

      assert :id in fields
      assert :tenant_id in fields
      assert :decision_id in fields
      assert :decision_type in fields
      assert :timestamp in fields
      assert :ai_confidence in fields
      assert :ai_recommendation in fields
      assert :final_decision in fields
      assert :features in fields
      assert :raw_data in fields
      assert :archived_at in fields
      assert :inserted_at in fields
      assert :updated_at in fields
    end

    test "uses UUID primary key" do
      assert {:id, Ecto.UUID} == Event.__schema__(:type, :id) |> then(&{:id, &1})
    end
  end
end
