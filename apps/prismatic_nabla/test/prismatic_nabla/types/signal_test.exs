defmodule PrismaticNabla.Types.SignalTest do
  @moduledoc """
  Comprehensive tests for PrismaticNabla.Types.Signal module.

  Tests all public functions including:
  - Signal.new/1 - Signal creation
  - Signal.current_confidence/1 - Confidence extraction
  """

  use ExUnit.Case, async: true

  alias PrismaticNabla.Types.Signal

  describe "new/1" do
    test "creates a signal with all required fields" do
      timestamp = DateTime.utc_now()

      signal =
        Signal.new(
          modality: :textual,
          content: "test content",
          confidence: 0.85,
          source: :raw_perception,
          timestamp: timestamp
        )

      assert %Signal{} = signal
      assert signal.modality == :textual
      assert signal.content == "test content"
      assert signal.confidence == 0.85
      assert signal.source == :raw_perception
      assert signal.timestamp == timestamp
      assert signal.metadata == %{}
    end

    test "creates a signal with custom metadata" do
      timestamp = DateTime.utc_now()

      signal =
        Signal.new(
          modality: :visual,
          content: %{type: :image, data: <<1, 2, 3>>},
          confidence: 0.72,
          source: :sensor,
          timestamp: timestamp,
          metadata: %{format: :png, resolution: "1920x1080"}
        )

      assert signal.metadata == %{format: :png, resolution: "1920x1080"}
    end

    test "creates signal with minimum confidence (0.0)" do
      signal =
        Signal.new(
          modality: :unknown,
          content: "uncertain data",
          confidence: 0.0,
          source: :external,
          timestamp: DateTime.utc_now()
        )

      assert signal.confidence == 0.0
    end

    test "creates signal with maximum confidence (1.0)" do
      signal =
        Signal.new(
          modality: :structured,
          content: %{verified: true},
          confidence: 1.0,
          source: :trusted_source,
          timestamp: DateTime.utc_now()
        )

      assert signal.confidence == 1.0
    end

    test "creates signal with visual modality" do
      signal =
        Signal.new(
          modality: :visual,
          content: "visual data",
          confidence: 0.9,
          source: :camera,
          timestamp: DateTime.utc_now()
        )

      assert signal.modality == :visual
    end

    test "creates signal with auditory modality" do
      signal =
        Signal.new(
          modality: :auditory,
          content: "audio data",
          confidence: 0.75,
          source: :microphone,
          timestamp: DateTime.utc_now()
        )

      assert signal.modality == :auditory
    end

    test "creates signal with temporal modality" do
      signal =
        Signal.new(
          modality: :temporal,
          content: %{sequence: [1, 2, 3]},
          confidence: 0.65,
          source: :time_series,
          timestamp: DateTime.utc_now()
        )

      assert signal.modality == :temporal
    end

    test "creates signal with structured data content" do
      complex_content = %{
        type: :entity,
        attributes: %{name: "test", value: 42},
        relations: [:parent, :child]
      }

      signal =
        Signal.new(
          modality: :structured,
          content: complex_content,
          confidence: 0.88,
          source: :parser,
          timestamp: DateTime.utc_now()
        )

      assert signal.content == complex_content
    end

    test "raises error when missing required modality" do
      assert_raise KeyError, fn ->
        Signal.new(
          content: "test",
          confidence: 0.5,
          source: :test,
          timestamp: DateTime.utc_now()
        )
      end
    end

    test "raises error when missing required content" do
      assert_raise KeyError, fn ->
        Signal.new(
          modality: :textual,
          confidence: 0.5,
          source: :test,
          timestamp: DateTime.utc_now()
        )
      end
    end

    test "raises error when missing required confidence" do
      assert_raise KeyError, fn ->
        Signal.new(
          modality: :textual,
          content: "test",
          source: :test,
          timestamp: DateTime.utc_now()
        )
      end
    end

    test "raises error when missing required source" do
      assert_raise KeyError, fn ->
        Signal.new(
          modality: :textual,
          content: "test",
          confidence: 0.5,
          timestamp: DateTime.utc_now()
        )
      end
    end

    test "raises error when missing required timestamp" do
      assert_raise KeyError, fn ->
        Signal.new(
          modality: :textual,
          content: "test",
          confidence: 0.5,
          source: :test
        )
      end
    end

    test "creates signals with different source atoms" do
      sources = [:raw_perception, :sensor, :parser, :external, :internal, :cached]

      for source <- sources do
        signal =
          Signal.new(
            modality: :textual,
            content: "test",
            confidence: 0.5,
            source: source,
            timestamp: DateTime.utc_now()
          )

        assert signal.source == source
      end
    end

    test "preserves timestamp precision" do
      timestamp = ~U[2025-12-17 12:34:56.123456Z]

      signal =
        Signal.new(
          modality: :textual,
          content: "test",
          confidence: 0.5,
          source: :test,
          timestamp: timestamp
        )

      assert signal.timestamp == timestamp
      assert signal.timestamp.microsecond == {123_456, 6}
    end

    test "creates signal with empty string content" do
      signal =
        Signal.new(
          modality: :textual,
          content: "",
          confidence: 0.5,
          source: :test,
          timestamp: DateTime.utc_now()
        )

      assert signal.content == ""
    end

    test "creates signal with nil content" do
      signal =
        Signal.new(
          modality: :unknown,
          content: nil,
          confidence: 0.1,
          source: :test,
          timestamp: DateTime.utc_now()
        )

      assert signal.content == nil
    end

    test "creates signal with list content" do
      signal =
        Signal.new(
          modality: :structured,
          content: [1, 2, 3, "four", :five],
          confidence: 0.7,
          source: :test,
          timestamp: DateTime.utc_now()
        )

      assert signal.content == [1, 2, 3, "four", :five]
    end
  end

  describe "current_confidence/1" do
    test "returns the confidence value from signal" do
      signal =
        Signal.new(
          modality: :textual,
          content: "test",
          confidence: 0.75,
          source: :test,
          timestamp: DateTime.utc_now()
        )

      assert Signal.current_confidence(signal) == 0.75
    end

    test "returns 0.0 for zero confidence signal" do
      signal =
        Signal.new(
          modality: :textual,
          content: "uncertain",
          confidence: 0.0,
          source: :test,
          timestamp: DateTime.utc_now()
        )

      assert Signal.current_confidence(signal) == 0.0
    end

    test "returns 1.0 for maximum confidence signal" do
      signal =
        Signal.new(
          modality: :textual,
          content: "certain",
          confidence: 1.0,
          source: :test,
          timestamp: DateTime.utc_now()
        )

      assert Signal.current_confidence(signal) == 1.0
    end

    test "returns precise decimal confidence values" do
      signal =
        Signal.new(
          modality: :textual,
          content: "test",
          confidence: 0.123456789,
          source: :test,
          timestamp: DateTime.utc_now()
        )

      assert Signal.current_confidence(signal) == 0.123456789
    end

    test "returns confidence for multiple signals independently" do
      signals =
        for conf <- [0.1, 0.3, 0.5, 0.7, 0.9] do
          Signal.new(
            modality: :textual,
            content: "test",
            confidence: conf,
            source: :test,
            timestamp: DateTime.utc_now()
          )
        end

      confidences = Enum.map(signals, &Signal.current_confidence/1)
      assert confidences == [0.1, 0.3, 0.5, 0.7, 0.9]
    end
  end

  describe "signal struct properties" do
    test "signal is a map with __struct__ key" do
      signal =
        Signal.new(
          modality: :textual,
          content: "test",
          confidence: 0.5,
          source: :test,
          timestamp: DateTime.utc_now()
        )

      assert is_struct(signal, Signal)
    end

    test "signal can be pattern matched" do
      signal =
        Signal.new(
          modality: :textual,
          content: "test content",
          confidence: 0.5,
          source: :test,
          timestamp: DateTime.utc_now()
        )

      assert %Signal{content: content, modality: modality} = signal
      assert content == "test content"
      assert modality == :textual
    end

    test "signal fields can be updated using struct syntax" do
      signal =
        Signal.new(
          modality: :textual,
          content: "original",
          confidence: 0.5,
          source: :test,
          timestamp: DateTime.utc_now()
        )

      updated_signal = %{signal | confidence: 0.9, content: "updated"}

      assert updated_signal.confidence == 0.9
      assert updated_signal.content == "updated"
      assert updated_signal.modality == :textual
    end
  end
end
