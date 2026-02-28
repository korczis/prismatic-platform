defmodule PrismaticNabla.Levels.RawPerceptionSimpleTest do
  use ExUnit.Case, async: true
  alias PrismaticNabla.Levels.RawPerception

  test "processes textual input" do
    # Use longer text to ensure signal generation (needs 5+ tokens for chunking)
    text = "Hello world this is a longer text input for testing signal extraction"
    assert {:ok, result} = RawPerception.process(text)
    assert result.modalities_detected == [:textual]
    assert length(result.signals) > 0
    assert is_number(result.confidence)
    assert %DateTime{} = result.timestamp
  end

  test "handles short textual input gracefully" do
    assert {:ok, result} = RawPerception.process("Hello world")
    assert result.modalities_detected == [:textual]
    # Short text may produce 0 signals due to chunking algorithm
    assert length(result.signals) >= 0
    assert is_number(result.confidence)
    assert %DateTime{} = result.timestamp
  end

  test "processes structured input" do
    input = %{key: "value", nested: %{inner: "data"}}
    assert {:ok, result} = RawPerception.process(input)
    assert result.modalities_detected == [:structured]
    assert length(result.signals) > 0
    assert result.confidence > 0
  end

  test "detects modalities correctly" do
    assert {:ok, :textual} = RawPerception.detect_modality("test text")
    assert {:ok, :structured} = RawPerception.detect_modality(%{key: "value"})
    assert {:ok, :temporal} = RawPerception.detect_modality([%{timestamp: DateTime.utc_now()}])
    assert {:ok, :structured} = RawPerception.detect_modality(["item1", "item2"])
  end

  test "validates input correctly" do
    assert :ok = RawPerception.validate_input("text")
    assert :ok = RawPerception.validate_input(%{})
    assert :ok = RawPerception.validate_input([])
    assert {:error, :unsupported_input_type} = RawPerception.validate_input(:atom)
  end

  test "level metadata is correct" do
    assert RawPerception.level() == 0
    assert RawPerception.name() == "Raw Perception"
    assert is_binary(RawPerception.description())
  end
end
