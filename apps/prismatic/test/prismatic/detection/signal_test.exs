defmodule Prismatic.Detection.SignalTest do
  use ExUnit.Case, async: true

  alias Prismatic.Detection.Signal

  describe "new/1" do
    test "creates a valid signal with required fields" do
      assert {:ok, signal} =
               Signal.new(
                 score: 0.85,
                 category: :threat,
                 severity: :high,
                 source: "test_detector"
               )

      assert signal.score == 0.85
      assert signal.category == :threat
      assert signal.severity == :high
      assert signal.source == "test_detector"
      assert signal.labels == []
      assert signal.evidence == []
      assert signal.metadata == %{}
      assert %DateTime{} = signal.created_at
      assert is_binary(signal.id)
      assert String.starts_with?(signal.id, "signal_")
    end

    test "creates signal with optional fields" do
      evidence = [%{type: "test", data: "example"}]
      labels = [:malicious, :email]
      metadata = %{origin: "test"}

      assert {:ok, signal} =
               Signal.new(
                 score: 0.75,
                 category: :anomaly,
                 severity: :medium,
                 source: "test_detector",
                 evidence: evidence,
                 labels: labels,
                 metadata: metadata
               )

      assert signal.evidence == evidence
      assert signal.labels == labels
      assert signal.metadata == metadata
    end

    test "accepts all valid categories" do
      categories = [:threat, :anomaly, :pattern, :correlation, :indicator]

      for category <- categories do
        assert {:ok, signal} =
                 Signal.new(
                   score: 0.5,
                   category: category,
                   severity: :low,
                   source: "test"
                 )

        assert signal.category == category
      end
    end

    test "accepts all valid severity levels" do
      severities = [:low, :medium, :high, :critical]

      for severity <- severities do
        assert {:ok, signal} =
                 Signal.new(
                   score: 0.5,
                   category: :threat,
                   severity: severity,
                   source: "test"
                 )

        assert signal.severity == severity
      end
    end

    test "returns error for missing required fields" do
      assert {:error, "missing required field"} = Signal.new([])
      assert {:error, "missing required field"} = Signal.new(score: 0.5)
      assert {:error, "missing required field"} = Signal.new(score: 0.5, category: :threat)

      assert {:error, "missing required field"} =
               Signal.new(score: 0.5, category: :threat, severity: :low)
    end

    test "validates score range" do
      assert {:error, "score must be between 0.0 and 1.0"} =
               Signal.new(
                 score: -0.1,
                 category: :threat,
                 severity: :high,
                 source: "test"
               )

      assert {:error, "score must be between 0.0 and 1.0"} =
               Signal.new(
                 score: 1.1,
                 category: :threat,
                 severity: :high,
                 source: "test"
               )

      assert {:ok, _} = Signal.new(score: 0.0, category: :threat, severity: :low, source: "test")

      assert {:ok, _} =
               Signal.new(score: 1.0, category: :threat, severity: :critical, source: "test")
    end

    test "validates score type (must be float)" do
      assert {:error, "score must be float, got integer"} =
               Signal.new(
                 score: 1,
                 category: :threat,
                 severity: :high,
                 source: "test"
               )
    end

    test "validates category" do
      assert {:error, "invalid category: :invalid"} =
               Signal.new(
                 score: 0.5,
                 category: :invalid,
                 severity: :medium,
                 source: "test"
               )
    end

    test "validates severity" do
      assert {:error, "invalid severity: :invalid"} =
               Signal.new(
                 score: 0.5,
                 category: :threat,
                 severity: :invalid,
                 source: "test"
               )
    end

    test "validates labels must be atoms" do
      assert {:error, "all labels must be atoms"} =
               Signal.new(
                 score: 0.5,
                 category: :threat,
                 severity: :medium,
                 source: "test",
                 labels: ["string", "labels"]
               )

      assert {:error, "labels must be a list"} =
               Signal.new(
                 score: 0.5,
                 category: :threat,
                 severity: :medium,
                 source: "test",
                 labels: "not a list"
               )
    end

    test "validates evidence must be list of maps with type" do
      assert {:error, "all evidence items must be maps with :type key"} =
               Signal.new(
                 score: 0.5,
                 category: :threat,
                 severity: :medium,
                 source: "test",
                 evidence: [%{missing_type: true}]
               )

      assert {:error, "evidence must be a list"} =
               Signal.new(
                 score: 0.5,
                 category: :threat,
                 severity: :medium,
                 source: "test",
                 evidence: "not a list"
               )

      # Should accept maps with :type key
      assert {:ok, _} =
               Signal.new(
                 score: 0.5,
                 category: :threat,
                 severity: :medium,
                 source: "test",
                 evidence: [%{type: "breach", name: "Test Breach"}]
               )

      # Should accept maps with "type" key (string)
      assert {:ok, _} =
               Signal.new(
                 score: 0.5,
                 category: :threat,
                 severity: :medium,
                 source: "test",
                 evidence: [%{"type" => "breach", "name" => "Test Breach"}]
               )
    end

    test "validates source must be non-empty string" do
      assert {:error, "source must be non-empty string"} =
               Signal.new(
                 score: 0.5,
                 category: :threat,
                 severity: :medium,
                 source: ""
               )

      assert {:error, "source must be non-empty string"} =
               Signal.new(
                 score: 0.5,
                 category: :threat,
                 severity: :medium,
                 source: nil
               )
    end

    test "generates unique IDs" do
      {:ok, signal1} =
        Signal.new(score: 0.5, category: :threat, severity: :medium, source: "test")

      {:ok, signal2} =
        Signal.new(score: 0.5, category: :threat, severity: :medium, source: "test")

      assert signal1.id != signal2.id
      assert String.starts_with?(signal1.id, "signal_")
      assert String.starts_with?(signal2.id, "signal_")
    end

    test "allows custom ID" do
      custom_id = "custom_signal_123"

      assert {:ok, signal} =
               Signal.new(
                 id: custom_id,
                 score: 0.5,
                 category: :threat,
                 severity: :medium,
                 source: "test"
               )

      assert signal.id == custom_id
    end

    test "allows custom created_at" do
      custom_time = DateTime.utc_now() |> DateTime.add(-3600, :second)

      assert {:ok, signal} =
               Signal.new(
                 score: 0.5,
                 category: :threat,
                 severity: :medium,
                 source: "test",
                 created_at: custom_time
               )

      assert DateTime.compare(signal.created_at, custom_time) == :eq
    end
  end

  describe "new!/1" do
    test "returns signal struct on success" do
      signal =
        Signal.new!(
          score: 0.85,
          category: :threat,
          severity: :high,
          source: "test_detector"
        )

      assert %Signal{} = signal
      assert signal.score == 0.85
    end

    test "raises ArgumentError on validation failure" do
      assert_raise ArgumentError, "score must be between 0.0 and 1.0", fn ->
        Signal.new!(
          score: 1.5,
          category: :threat,
          severity: :high,
          source: "test"
        )
      end
    end
  end

  describe "validate/1" do
    test "validates a valid signal" do
      {:ok, signal} =
        Signal.new(score: 0.75, category: :anomaly, severity: :medium, source: "test")

      assert {:ok, ^signal} = Signal.validate(signal)
    end

    test "catches validation errors in struct" do
      # Create signal bypassing validation then validate
      signal = %Signal{
        id: "test",
        # Invalid score
        score: 1.5,
        category: :threat,
        severity: :high,
        source: "test",
        labels: [],
        evidence: [],
        metadata: %{},
        created_at: DateTime.utc_now()
      }

      assert {:error, "score must be between 0.0 and 1.0"} = Signal.validate(signal)
    end
  end

  describe "to_map/1" do
    test "converts signal to map" do
      {:ok, signal} =
        Signal.new(
          score: 0.85,
          category: :threat,
          severity: :high,
          source: "test_detector",
          labels: [:malicious, :email],
          evidence: [%{type: "breach", name: "Test"}],
          metadata: %{source_id: "123"}
        )

      map = Signal.to_map(signal)

      assert map.id == signal.id
      assert map.score == 0.85
      assert map.category == :threat
      assert map.severity == :high
      assert map.source == "test_detector"
      assert map.labels == [:malicious, :email]
      assert map.evidence == [%{type: "breach", name: "Test"}]
      assert map.metadata == %{source_id: "123"}
      assert map.created_at == signal.created_at
    end
  end

  describe "from_map/1" do
    test "creates signal from valid map with atom keys" do
      map = %{
        id: "signal_123",
        score: 0.75,
        category: :anomaly,
        severity: :medium,
        source: "test_source",
        labels: [:test, :anomaly],
        evidence: [%{type: "pattern", data: "test"}],
        metadata: %{version: "1.0"},
        created_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      assert {:ok, signal} = Signal.from_map(map)
      assert signal.id == "signal_123"
      assert signal.score == 0.75
      assert signal.category == :anomaly
      assert signal.severity == :medium
      assert signal.source == "test_source"
      assert signal.labels == [:test, :anomaly]
      assert signal.evidence == [%{type: "pattern", data: "test"}]
      assert signal.metadata == %{version: "1.0"}
      assert signal.created_at == map.created_at
    end

    test "creates signal from map with string keys" do
      map = %{
        "id" => "signal_123",
        "score" => 0.75,
        "category" => "anomaly",
        "severity" => "medium",
        "source" => "test_source",
        "labels" => ["test", "anomaly"],
        "evidence" => [%{"type" => "pattern", "data" => "test"}],
        "metadata" => %{"version" => "1.0"}
      }

      assert {:ok, signal} = Signal.from_map(map)
      assert signal.id == "signal_123"
      assert signal.score == 0.75
      assert signal.category == :anomaly
      assert signal.severity == :medium
      assert signal.source == "test_source"
      assert signal.labels == [:test, :anomaly]
      assert signal.evidence == [%{"type" => "pattern", "data" => "test"}]
      assert signal.metadata == %{"version" => "1.0"}
    end

    test "creates signal from map with ISO datetime string" do
      datetime_str = "2025-11-18T12:30:00Z"

      map = %{
        score: 0.75,
        category: :anomaly,
        severity: :medium,
        source: "test",
        created_at: datetime_str
      }

      assert {:ok, signal} = Signal.from_map(map)
      assert %DateTime{} = signal.created_at
    end

    test "handles missing optional fields with defaults" do
      minimal_map = %{
        score: 0.5,
        category: :threat,
        severity: :low,
        source: "test"
      }

      assert {:ok, signal} = Signal.from_map(minimal_map)
      assert signal.labels == []
      assert signal.evidence == []
      assert signal.metadata == %{}
      assert is_binary(signal.id)
      assert %DateTime{} = signal.created_at
    end

    test "returns error for missing required fields" do
      invalid_map = %{
        score: 0.5,
        category: :threat
        # Missing severity and source
      }

      assert {:error, "missing required field in map"} = Signal.from_map(invalid_map)
    end

    test "validates converted signal" do
      invalid_map = %{
        # Invalid score
        score: 1.5,
        category: :threat,
        severity: :high,
        source: "test"
      }

      assert {:error, "score must be between 0.0 and 1.0"} = Signal.from_map(invalid_map)
    end

    test "handles conversion errors gracefully" do
      map_with_invalid_atoms = %{
        score: 0.5,
        category: "nonexistent_category_atom",
        severity: "medium",
        source: "test"
      }

      # Should still work for valid existing atoms
      assert {:ok, _signal} =
               Signal.from_map(%{
                 score: 0.5,
                 # Existing atom
                 category: "threat",
                 # Existing atom
                 severity: "medium",
                 source: "test"
               })
    end
  end

  describe "aggregate_signals/1" do
    test "aggregates empty signal list" do
      result = Signal.aggregate_signals([])
      assert result == %{signal_count: 0}
    end

    test "aggregates single signal" do
      {:ok, signal} =
        Signal.new(
          score: 0.85,
          category: :threat,
          severity: :high,
          source: "test",
          labels: [:malicious, :email]
        )

      result = Signal.aggregate_signals([signal])

      assert result.signal_count == 1
      assert result.max_score == 0.85
      assert result.avg_score == 0.85
      assert result.categories == %{threat: 1}
      assert result.severities == %{high: 1}
      assert result.unique_labels == [:malicious, :email]
      assert %DateTime{} = result.created_at
    end

    test "aggregates multiple signals" do
      {:ok, signal1} =
        Signal.new(
          score: 0.9,
          category: :threat,
          severity: :critical,
          source: "test1",
          labels: [:malicious]
        )

      {:ok, signal2} =
        Signal.new(
          score: 0.6,
          category: :anomaly,
          severity: :medium,
          source: "test2",
          labels: [:suspicious]
        )

      {:ok, signal3} =
        Signal.new(
          score: 0.8,
          category: :threat,
          severity: :high,
          source: "test3",
          labels: [:malicious, :phishing]
        )

      result = Signal.aggregate_signals([signal1, signal2, signal3])

      assert result.signal_count == 3
      assert result.max_score == 0.9
      assert result.avg_score == (0.9 + 0.6 + 0.8) / 3
      assert result.categories == %{threat: 2, anomaly: 1}
      assert result.severities == %{critical: 1, medium: 1, high: 1}
      assert result.unique_labels == [:malicious, :suspicious, :phishing]
    end
  end

  describe "to_detection_state/1" do
    test "converts signals to detection state format" do
      {:ok, signal1} =
        Signal.new(score: 0.9, category: :threat, severity: :critical, source: "test1")

      {:ok, signal2} =
        Signal.new(score: 0.6, category: :anomaly, severity: :medium, source: "test2")

      state = Signal.to_detection_state([signal1, signal2])

      assert length(state.signals) == 2
      assert state.summary.signal_count == 2
      assert state.summary.max_score == 0.9
      assert %DateTime{} = state.updated_at

      # Verify signals are converted to maps
      assert is_map(hd(state.signals))
      signal_map = hd(state.signals)
      assert Map.has_key?(signal_map, :id)
      assert Map.has_key?(signal_map, :score)
      assert Map.has_key?(signal_map, :category)
    end

    test "handles empty signal list for detection state" do
      state = Signal.to_detection_state([])

      assert state.signals == []
      assert state.summary.signal_count == 0
      assert %DateTime{} = state.updated_at
    end
  end

  describe "correlate_signals/2" do
    test "correlates signals with shared labels" do
      {:ok, signal1} =
        Signal.new(
          score: 0.8,
          category: :threat,
          severity: :high,
          source: "test1",
          labels: [:malicious, :email, :phishing]
        )

      {:ok, signal2} =
        Signal.new(
          score: 0.7,
          category: :threat,
          severity: :medium,
          source: "test2",
          labels: [:malicious, :phishing, :domain]
        )

      correlation = Signal.correlate_signals(signal1, signal2)

      # Should be high correlation due to:
      # - Shared labels: [:malicious, :phishing] (2/4 = 0.5 * 0.5)
      # - Same category: 1.0 * 0.3
      # - Close scores: 1.0 - |0.8 - 0.7| = 0.9 * 0.2
      # Total: 0.25 + 0.3 + 0.18 = 0.73
      expected = 2.0 / 4.0 * 0.5 + 1.0 * 0.3 + (1.0 - 0.1) * 0.2
      assert_in_delta correlation, expected, 0.01
    end

    test "correlates signals with no shared attributes" do
      {:ok, signal1} =
        Signal.new(
          score: 0.9,
          category: :threat,
          severity: :high,
          source: "test1",
          labels: [:malicious]
        )

      {:ok, signal2} =
        Signal.new(
          score: 0.1,
          category: :anomaly,
          severity: :low,
          source: "test2",
          labels: [:suspicious]
        )

      correlation = Signal.correlate_signals(signal1, signal2)

      # Should be low correlation:
      # - No shared labels: 0/2 = 0.0 * 0.5 = 0.0
      # - Different categories: 0.0 * 0.3 = 0.0
      # - Very different scores: 1.0 - |0.9 - 0.1| = 0.2 * 0.2 = 0.04
      expected = 0.0 * 0.5 + 0.0 * 0.3 + 0.2 * 0.2
      assert_in_delta correlation, expected, 0.01
    end

    test "correlates identical signals" do
      {:ok, signal1} =
        Signal.new(
          score: 0.8,
          category: :threat,
          severity: :high,
          source: "test",
          labels: [:malicious, :email]
        )

      {:ok, signal2} =
        Signal.new(
          score: 0.8,
          category: :threat,
          severity: :high,
          source: "test",
          labels: [:malicious, :email]
        )

      correlation = Signal.correlate_signals(signal1, signal2)

      # Should be perfect correlation:
      # - All shared labels: 2/2 = 1.0 * 0.5 = 0.5
      # - Same category: 1.0 * 0.3 = 0.3
      # - Same score: 1.0 - |0.8 - 0.8| = 1.0 * 0.2 = 0.2
      expected = 1.0 * 0.5 + 1.0 * 0.3 + 1.0 * 0.2
      assert correlation == expected
      assert correlation == 1.0
    end

    test "correlates signals with no labels" do
      {:ok, signal1} =
        Signal.new(score: 0.5, category: :threat, severity: :medium, source: "test1", labels: [])

      {:ok, signal2} =
        Signal.new(score: 0.6, category: :threat, severity: :medium, source: "test2", labels: [])

      correlation = Signal.correlate_signals(signal1, signal2)

      # With no labels, label similarity is 0/0 = 0.0
      # Same category: 1.0 * 0.3 = 0.3
      # Close scores: 1.0 - |0.5 - 0.6| = 0.9 * 0.2 = 0.18
      expected = 0.0 * 0.5 + 1.0 * 0.3 + 0.9 * 0.2
      assert_in_delta correlation, expected, 0.01
    end
  end

  describe "signal integration with SessionContext detection_state" do
    test "signal maps are suitable for JSONB storage" do
      {:ok, signal} =
        Signal.new(
          score: 0.85,
          category: :threat,
          severity: :high,
          source: "test_detector",
          labels: [:malicious, :email],
          evidence: [%{type: "breach", name: "LinkedIn", year: 2021}],
          metadata: %{confidence: 0.9, source_version: "1.2"}
        )

      # Convert to map for JSONB storage
      signal_map = Signal.to_map(signal)

      # Verify it can be JSON encoded (required for JSONB)
      assert {:ok, json} = Jason.encode(signal_map)
      assert is_binary(json)

      # Verify it can be decoded back
      assert {:ok, decoded_map} = Jason.decode(json, keys: :atoms)

      # Convert back to signal
      assert {:ok, restored_signal} = Signal.from_map(decoded_map)

      # Verify data integrity
      assert restored_signal.score == signal.score
      assert restored_signal.category == signal.category
      assert restored_signal.severity == signal.severity
      assert restored_signal.source == signal.source
      assert restored_signal.labels == signal.labels
      assert restored_signal.evidence == signal.evidence
      assert restored_signal.metadata == signal.metadata
    end

    test "detection_state format is suitable for SessionContext" do
      {:ok, signal1} =
        Signal.new(score: 0.9, category: :threat, severity: :critical, source: "detector1")

      {:ok, signal2} =
        Signal.new(score: 0.6, category: :anomaly, severity: :medium, source: "detector2")

      detection_state = Signal.to_detection_state([signal1, signal2])

      # Verify structure matches SessionContext expectations
      assert Map.has_key?(detection_state, :signals)
      assert Map.has_key?(detection_state, :summary)
      assert Map.has_key?(detection_state, :updated_at)

      # Verify it can be JSON encoded for JSONB
      assert {:ok, _json} = Jason.encode(detection_state)

      # Verify summary has expected aggregation fields
      summary = detection_state.summary
      assert summary.signal_count == 2
      assert is_float(summary.max_score)
      assert is_float(summary.avg_score)
      assert is_map(summary.categories)
      assert is_map(summary.severities)
      assert is_list(summary.unique_labels)
    end
  end

  describe "real-world signal examples" do
    test "breach detection signal" do
      assert {:ok, signal} =
               Signal.new(
                 score: 0.95,
                 category: :threat,
                 severity: :critical,
                 labels: [:breach, :email, :haveibeenpwned],
                 source: "haveibeenpwned_api",
                 evidence: [
                   %{
                     type: "breach",
                     name: "LinkedIn 2021",
                     records_exposed: 700_000_000,
                     data_classes: ["emails", "passwords", "names"]
                   }
                 ],
                 metadata: %{
                   email: "user@example.com",
                   breach_date: "2021-06-22",
                   verified: true
                 }
               )

      assert signal.category == :threat
      assert signal.severity == :critical
      assert :breach in signal.labels
    end

    test "DNS anomaly signal" do
      assert {:ok, signal} =
               Signal.new(
                 score: 0.72,
                 category: :anomaly,
                 severity: :medium,
                 labels: [:dns, :subdomain, :unusual_pattern],
                 source: "dns_analyzer",
                 evidence: [
                   %{
                     type: "dns_record",
                     record_type: "A",
                     subdomain: "suspicious-login.example.com",
                     ip: "192.0.2.1",
                     created_recently: true
                   }
                 ]
               )

      assert signal.category == :anomaly
      assert signal.severity == :medium
      assert :dns in signal.labels
    end

    test "correlation signal" do
      assert {:ok, signal} =
               Signal.new(
                 score: 0.83,
                 category: :correlation,
                 severity: :high,
                 labels: [:pattern_match, :behavioral],
                 source: "correlation_engine",
                 evidence: [
                   %{
                     type: "pattern",
                     pattern_name: "unusual_access_times",
                     correlation_score: 0.91,
                     entities_involved: ["user@example.com", "192.168.1.100"]
                   }
                 ]
               )

      assert signal.category == :correlation
      assert :pattern_match in signal.labels
    end
  end
end
