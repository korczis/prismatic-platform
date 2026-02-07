defmodule AppAiDrift.Core.EventSchemaTest do
  use ExUnit.Case, async: true

  alias AppAiDrift.Core.EventSchema

  describe "changeset/2" do
    test "creates valid changeset with all required fields" do
      attrs = %{
        event_type: :inference,
        system_id: "model_v1",
        tenant_id: "tenant_123",
        timestamp: DateTime.utc_now(),
        payload: %{input: [1, 2, 3], output: 0.95}
      }

      changeset = EventSchema.changeset(%EventSchema{}, attrs)

      assert changeset.valid?
      assert get_change(changeset, :event_type) == :inference
      assert get_change(changeset, :system_id) == "model_v1"
      assert get_change(changeset, :tenant_id) == "tenant_123"
      assert get_change(changeset, :payload) == %{input: [1, 2, 3], output: 0.95}
    end

    test "creates valid changeset with optional fields" do
      timestamp = DateTime.utc_now()

      attrs = %{
        event_type: :inference,
        system_id: "model_v2",
        tenant_id: "tenant_456",
        timestamp: timestamp,
        payload: %{data: "test"},
        features: %{feature1: 1.5, feature2: "category_a"},
        metadata: %{version: "1.0", region: "us-east-1"},
        confidence: 0.85,
        outcome: "success",
        baseline_version: "v2.1.0"
      }

      changeset = EventSchema.changeset(%EventSchema{}, attrs)

      assert changeset.valid?
      assert get_change(changeset, :features) == %{feature1: 1.5, feature2: "category_a"}
      assert get_change(changeset, :metadata) == %{version: "1.0", region: "us-east-1"}
      assert get_change(changeset, :confidence) == 0.85
      assert get_change(changeset, :outcome) == "success"
      assert get_change(changeset, :baseline_version) == "v2.1.0"
    end

    test "fails when missing event_type" do
      attrs = %{
        system_id: "model_v1",
        tenant_id: "tenant_123",
        timestamp: DateTime.utc_now(),
        payload: %{data: "test"}
      }

      changeset = EventSchema.changeset(%EventSchema{}, attrs)

      refute changeset.valid?
      assert {:event_type, {"can't be blank", [validation: :required]}} in changeset.errors
    end

    test "fails when missing system_id" do
      attrs = %{
        event_type: :inference,
        tenant_id: "tenant_123",
        timestamp: DateTime.utc_now(),
        payload: %{data: "test"}
      }

      changeset = EventSchema.changeset(%EventSchema{}, attrs)

      refute changeset.valid?
      assert {:system_id, {"can't be blank", [validation: :required]}} in changeset.errors
    end

    test "fails when missing tenant_id" do
      attrs = %{
        event_type: :inference,
        system_id: "model_v1",
        timestamp: DateTime.utc_now(),
        payload: %{data: "test"}
      }

      changeset = EventSchema.changeset(%EventSchema{}, attrs)

      refute changeset.valid?
      assert {:tenant_id, {"can't be blank", [validation: :required]}} in changeset.errors
    end

    test "fails when missing timestamp" do
      attrs = %{
        event_type: :inference,
        system_id: "model_v1",
        tenant_id: "tenant_123",
        payload: %{data: "test"}
      }

      changeset = EventSchema.changeset(%EventSchema{}, attrs)

      refute changeset.valid?
      assert {:timestamp, {"can't be blank", [validation: :required]}} in changeset.errors
    end

    test "fails when missing payload" do
      attrs = %{
        event_type: :inference,
        system_id: "model_v1",
        tenant_id: "tenant_123",
        timestamp: DateTime.utc_now()
      }

      changeset = EventSchema.changeset(%EventSchema{}, attrs)

      refute changeset.valid?
      assert {:payload, {"can't be blank", [validation: :required]}} in changeset.errors
    end

    test "validates confidence is between 0.0 and 1.0" do
      base_attrs = %{
        event_type: :inference,
        system_id: "model_v1",
        tenant_id: "tenant_123",
        timestamp: DateTime.utc_now(),
        payload: %{data: "test"}
      }

      # Valid confidence values
      valid_confidences = [0.0, 0.5, 0.99, 1.0]

      for confidence <- valid_confidences do
        attrs = Map.put(base_attrs, :confidence, confidence)
        changeset = EventSchema.changeset(%EventSchema{}, attrs)
        assert changeset.valid?, "Expected confidence #{confidence} to be valid"
      end

      # Invalid confidence values
      invalid_confidences = [-0.1, -1.0, 1.01, 2.0]

      for confidence <- invalid_confidences do
        attrs = Map.put(base_attrs, :confidence, confidence)
        changeset = EventSchema.changeset(%EventSchema{}, attrs)
        refute changeset.valid?, "Expected confidence #{confidence} to be invalid"
        assert Enum.any?(changeset.errors, fn {field, _} -> field == :confidence end)
      end
    end

    test "validates tenant_id is not empty string" do
      attrs = %{
        event_type: :inference,
        system_id: "model_v1",
        tenant_id: "",
        timestamp: DateTime.utc_now(),
        payload: %{data: "test"}
      }

      changeset = EventSchema.changeset(%EventSchema{}, attrs)

      refute changeset.valid?
      # Empty string triggers the required validation, not our custom validation
      assert {:tenant_id, {"can't be blank", [validation: :required]}} in changeset.errors
    end

    test "validates tenant_id custom validation works for valid non-empty strings" do
      # Test that valid tenant_ids work correctly
      attrs = %{
        event_type: :inference,
        system_id: "model_v1",
        # Single character should be valid
        tenant_id: "t",
        timestamp: DateTime.utc_now(),
        payload: %{data: "test"}
      }

      changeset = EventSchema.changeset(%EventSchema{}, attrs)
      assert changeset.valid?

      # Test with a normal tenant_id
      attrs2 = Map.put(attrs, :tenant_id, "valid_tenant_123")
      changeset2 = EventSchema.changeset(%EventSchema{}, attrs2)
      assert changeset2.valid?
    end

    test "validates timestamp is not too far in the past" do
      past_timestamp = DateTime.add(DateTime.utc_now(), -8 * 24 * 60 * 60, :second)

      attrs = %{
        event_type: :inference,
        system_id: "model_v1",
        tenant_id: "tenant_123",
        timestamp: past_timestamp,
        payload: %{data: "test"}
      }

      changeset = EventSchema.changeset(%EventSchema{}, attrs)

      refute changeset.valid?
      assert {:timestamp, {"cannot be more than 7 days in the past", []}} in changeset.errors
    end

    test "validates timestamp is not too far in the future" do
      future_timestamp = DateTime.add(DateTime.utc_now(), 120, :second)

      attrs = %{
        event_type: :inference,
        system_id: "model_v1",
        tenant_id: "tenant_123",
        timestamp: future_timestamp,
        payload: %{data: "test"}
      }

      changeset = EventSchema.changeset(%EventSchema{}, attrs)

      refute changeset.valid?
      assert {:timestamp, {"cannot be more than 1 minute in the future", []}} in changeset.errors
    end

    test "accepts timestamp within valid bounds" do
      # Test edge cases for valid timestamps
      now = DateTime.utc_now()

      valid_timestamps = [
        now,
        # 6 days ago
        DateTime.add(now, -6 * 24 * 60 * 60, :second),
        # 30 seconds in future
        DateTime.add(now, 30, :second),
        # 1 minute ago
        DateTime.add(now, -60, :second)
      ]

      for timestamp <- valid_timestamps do
        attrs = %{
          event_type: :inference,
          system_id: "model_v1",
          tenant_id: "tenant_123",
          timestamp: timestamp,
          payload: %{data: "test"}
        }

        changeset = EventSchema.changeset(%EventSchema{}, attrs)
        assert changeset.valid?, "Expected timestamp to be valid"
      end
    end

    test "accepts all valid event types" do
      event_types = [:inference, :decision, :feedback, :baseline, :drift]

      for event_type <- event_types do
        attrs = %{
          event_type: event_type,
          system_id: "model_v1",
          tenant_id: "tenant_123",
          timestamp: DateTime.utc_now(),
          payload: %{data: "test"}
        }

        changeset = EventSchema.changeset(%EventSchema{}, attrs)
        assert changeset.valid?, "Expected event_type #{event_type} to be valid"
      end
    end
  end

  describe "inference_event/4" do
    test "creates inference event with default values" do
      event = EventSchema.inference_event("model_v1", "tenant_123", %{input: [1, 2, 3]})

      assert event.event_type == :inference
      assert event.system_id == "model_v1"
      assert event.tenant_id == "tenant_123"
      assert event.payload == %{input: [1, 2, 3]}
      assert event.metadata == %{}
      assert event.features == nil
      assert event.confidence == nil
      assert event.baseline_version == nil
      assert DateTime.diff(event.timestamp, DateTime.utc_now(), :second) < 2
    end

    test "creates inference event with custom options" do
      timestamp = DateTime.utc_now()
      features = %{feature1: 1.5, feature2: "category_a"}
      metadata = %{version: "1.0", region: "us-east-1"}

      event =
        EventSchema.inference_event(
          "model_v2",
          "tenant_456",
          %{output: 0.95},
          timestamp: timestamp,
          features: features,
          confidence: 0.85,
          metadata: metadata,
          baseline_version: "v2.1.0"
        )

      assert event.event_type == :inference
      assert event.system_id == "model_v2"
      assert event.tenant_id == "tenant_456"
      assert event.payload == %{output: 0.95}
      assert event.timestamp == timestamp
      assert event.features == features
      assert event.confidence == 0.85
      assert event.metadata == metadata
      assert event.baseline_version == "v2.1.0"
    end

    test "creates valid changeset from inference event" do
      event = EventSchema.inference_event("model_v1", "tenant_123", %{data: "test"})

      # Convert to map for changeset
      event_map = Map.from_struct(event)
      changeset = EventSchema.changeset(%EventSchema{}, event_map)

      assert changeset.valid?
    end
  end

  describe "feedback_event/4" do
    test "creates feedback event with default values" do
      event = EventSchema.feedback_event("model_v1", "tenant_123", :success)

      assert event.event_type == :feedback
      assert event.system_id == "model_v1"
      assert event.tenant_id == "tenant_123"
      assert event.outcome == "success"
      assert event.payload == %{}
      assert event.metadata == %{}
      assert event.baseline_version == nil
      assert DateTime.diff(event.timestamp, DateTime.utc_now(), :second) < 2
    end

    test "creates feedback event with custom options" do
      timestamp = DateTime.utc_now()
      payload = %{prediction: 0.8, actual: 1.0}
      metadata = %{source: "batch_process", job_id: "job_789"}

      event =
        EventSchema.feedback_event(
          "model_v2",
          "tenant_456",
          "positive",
          timestamp: timestamp,
          payload: payload,
          metadata: metadata,
          baseline_version: "v2.0.0"
        )

      assert event.event_type == :feedback
      assert event.system_id == "model_v2"
      assert event.tenant_id == "tenant_456"
      assert event.outcome == "positive"
      assert event.timestamp == timestamp
      assert event.payload == payload
      assert event.metadata == metadata
      assert event.baseline_version == "v2.0.0"
    end

    test "converts outcome to string" do
      # Test various outcome types
      outcomes = [
        {:ok, "ok"},
        {true, "true"},
        {false, "false"},
        {123, "123"},
        {1.5, "1.5"},
        {"already_string", "already_string"}
      ]

      for {input, expected} <- outcomes do
        event = EventSchema.feedback_event("model_v1", "tenant_123", input)
        assert event.outcome == expected
      end
    end

    test "creates valid changeset from feedback event" do
      event = EventSchema.feedback_event("model_v1", "tenant_123", :success)

      # Convert to map for changeset
      event_map = Map.from_struct(event)
      changeset = EventSchema.changeset(%EventSchema{}, event_map)

      assert changeset.valid?
    end
  end

  describe "drift_event/4" do
    test "creates drift event with default values" do
      drift_details = %{
        drift_type: "data_drift",
        severity: "high",
        metrics: %{kl_divergence: 0.75}
      }

      event = EventSchema.drift_event("model_v1", "tenant_123", drift_details)

      assert event.event_type == :drift
      assert event.system_id == "model_v1"
      assert event.tenant_id == "tenant_123"
      assert event.payload == drift_details
      assert event.metadata == %{}
      assert event.confidence == nil
      assert event.baseline_version == nil
      assert DateTime.diff(event.timestamp, DateTime.utc_now(), :second) < 2
    end

    test "creates drift event with custom options" do
      timestamp = DateTime.utc_now()

      drift_details = %{
        drift_type: "concept_drift",
        severity: "critical",
        affected_features: ["feature_1", "feature_3"]
      }

      metadata = %{alert_sent: true, notification_channels: ["email", "slack"]}

      event =
        EventSchema.drift_event(
          "model_v2",
          "tenant_456",
          drift_details,
          timestamp: timestamp,
          confidence: 0.92,
          metadata: metadata,
          baseline_version: "v1.5.0"
        )

      assert event.event_type == :drift
      assert event.system_id == "model_v2"
      assert event.tenant_id == "tenant_456"
      assert event.payload == drift_details
      assert event.timestamp == timestamp
      assert event.confidence == 0.92
      assert event.metadata == metadata
      assert event.baseline_version == "v1.5.0"
    end

    test "creates valid changeset from drift event" do
      drift_details = %{drift_type: "data_drift", severity: "medium"}
      event = EventSchema.drift_event("model_v1", "tenant_123", drift_details)

      # Convert to map for changeset
      event_map = Map.from_struct(event)
      changeset = EventSchema.changeset(%EventSchema{}, event_map)

      assert changeset.valid?
    end
  end

  describe "decision and baseline event types" do
    test "creates valid changeset for decision event" do
      attrs = %{
        event_type: :decision,
        system_id: "decision_engine_v1",
        tenant_id: "tenant_123",
        timestamp: DateTime.utc_now(),
        payload: %{
          decision: "approve",
          score: 0.88,
          factors: ["credit_score", "income", "debt_ratio"]
        }
      }

      changeset = EventSchema.changeset(%EventSchema{}, attrs)
      assert changeset.valid?
    end

    test "creates valid changeset for baseline event" do
      attrs = %{
        event_type: :baseline,
        system_id: "model_v1",
        tenant_id: "tenant_123",
        timestamp: DateTime.utc_now(),
        payload: %{
          baseline_stats: %{
            mean: 0.5,
            std_dev: 0.15,
            quantiles: [0.1, 0.25, 0.5, 0.75, 0.9]
          },
          sample_size: 10000
        }
      }

      changeset = EventSchema.changeset(%EventSchema{}, attrs)
      assert changeset.valid?
    end
  end

  describe "edge cases" do
    test "handles complex nested payload structures" do
      complex_payload = %{
        inputs: %{
          numerical: [1.5, 2.3, 4.8],
          categorical: ["A", "B", "C"],
          nested: %{
            level1: %{
              level2: %{
                level3: "deep_value"
              }
            }
          }
        },
        outputs: %{
          predictions: [0.1, 0.3, 0.6],
          metadata: %{
            processing_time_ms: 45,
            model_version: "3.2.1"
          }
        }
      }

      attrs = %{
        event_type: :inference,
        system_id: "complex_model",
        tenant_id: "tenant_123",
        timestamp: DateTime.utc_now(),
        payload: complex_payload
      }

      changeset = EventSchema.changeset(%EventSchema{}, attrs)
      assert changeset.valid?
      assert get_change(changeset, :payload) == complex_payload
    end

    test "handles Unicode characters in string fields" do
      attrs = %{
        event_type: :inference,
        system_id: "模型_v1",
        tenant_id: "テナント_123",
        timestamp: DateTime.utc_now(),
        payload: %{
          text: "Hello 世界 🌍",
          emoji: "🚀🔥💡"
        }
      }

      changeset = EventSchema.changeset(%EventSchema{}, attrs)
      assert changeset.valid?
    end

    test "rejects timestamp just beyond 7 days old" do
      # Just slightly more than 7 days (7 days + 1 second)
      beyond_7_days = DateTime.add(DateTime.utc_now(), -(7 * 24 * 60 * 60 + 1), :second)

      attrs = %{
        event_type: :inference,
        system_id: "model_v1",
        tenant_id: "tenant_123",
        timestamp: beyond_7_days,
        payload: %{data: "test"}
      }

      changeset = EventSchema.changeset(%EventSchema{}, attrs)
      refute changeset.valid?
      assert {:timestamp, {"cannot be more than 7 days in the past", []}} in changeset.errors
    end

    test "accepts timestamp at exactly 7 days boundary" do
      # We need to be careful with timing - the validation happens slightly after we create the timestamp
      # So we add a small buffer to ensure we're testing the right boundary
      now = DateTime.utc_now()
      # Subtract just under 7 days to account for test execution time
      exactly_7_days_ago = DateTime.add(now, -(7 * 24 * 60 * 60 - 1), :second)

      attrs = %{
        event_type: :inference,
        system_id: "model_v1",
        tenant_id: "tenant_123",
        timestamp: exactly_7_days_ago,
        payload: %{data: "test"}
      }

      changeset = EventSchema.changeset(%EventSchema{}, attrs)
      assert changeset.valid?
    end

    test "accepts exactly 1 minute future timestamp" do
      exactly_1_min_future = DateTime.add(DateTime.utc_now(), 60, :second)

      attrs = %{
        event_type: :inference,
        system_id: "model_v1",
        tenant_id: "tenant_123",
        timestamp: exactly_1_min_future,
        payload: %{data: "test"}
      }

      changeset = EventSchema.changeset(%EventSchema{}, attrs)
      assert changeset.valid?
    end
  end

  # Helper function to get change from changeset
  defp get_change(changeset, field) do
    Ecto.Changeset.get_change(changeset, field)
  end
end
