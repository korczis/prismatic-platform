#!/usr/bin/env elixir

# Test script for validating the deduplication logic
# Run with: elixir test_deduplication.exs

defmodule DeduplicationTest do
  def generate_content_hash(item) when is_map(item) do
    # Normalize and combine key content fields for comparison
    content = String.downcase(item["content"] || "")
    explanation = String.downcase(item["explanation"] || "")
    signal_source = item["signal_source"] || ""
    tier = item["tier"] || ""

    # Create normalized key removing punctuation and extra whitespace
    normalized =
      "#{content}|#{explanation}|#{signal_source}|#{tier}"
      |> String.replace(~r/[^\w\s|]/, "")
      |> String.replace(~r/\s+/, " ")
      |> String.trim()

    # Use Erlang's phash2 for stable hashing
    :erlang.phash2(normalized)
  end

  def deduplicate_counterfactuals(items) when is_list(items) do
    items
    |> Enum.reduce({%{}, []}, fn item, {seen_hashes, unique_items} ->
      # Generate stable content hash for deduplication
      content_hash = generate_content_hash(item)

      case Map.get(seen_hashes, content_hash) do
        nil ->
          # First time seeing this content, add it
          {Map.put(seen_hashes, content_hash, item), [item | unique_items]}

        existing_item ->
          # Duplicate found - keep the one with higher confidence
          existing_confidence = existing_item["confidence"] || 0.0
          new_confidence = item["confidence"] || 0.0

          if new_confidence > existing_confidence do
            # Replace with higher confidence version
            updated_items = Enum.map(unique_items, fn i ->
              if generate_content_hash(i) == content_hash, do: item, else: i
            end)
            {Map.put(seen_hashes, content_hash, item), updated_items}
          else
            # Keep existing item
            {seen_hashes, unique_items}
          end
      end
    end)
    |> elem(1)
    |> Enum.reverse()
  end

  def run_tests() do
    IO.puts("Testing Deduplication Logic")
    IO.puts("=" |> String.duplicate(50))

    # Test 1: Exact duplicates
    test_exact_duplicates()

    # Test 2: Similar content with different confidence
    test_confidence_selection()

    # Test 3: Case-insensitive matching
    test_case_insensitive()

    # Test 4: Punctuation normalization
    test_punctuation_normalization()

    IO.puts("\nAll tests completed!")
  end

  def test_exact_duplicates() do
    items = [
      %{"content" => "Add more visuals", "tier" => "fundamentals", "confidence" => 0.8},
      %{"content" => "Add more visuals", "tier" => "fundamentals", "confidence" => 0.8},
      %{"content" => "Use shorter sentences", "tier" => "fundamentals", "confidence" => 0.7}
    ]

    result = deduplicate_counterfactuals(items)

    IO.puts("\nTest 1: Exact Duplicates")
    IO.puts("Input: 3 items (2 duplicates)")
    IO.puts("Output: #{length(result)} items")
    IO.puts("✓ Expected: 2 items")

    if length(result) == 2 do
      IO.puts("✅ PASS")
    else
      IO.puts("❌ FAIL")
    end
  end

  def test_confidence_selection() do
    items = [
      %{"content" => "Add more visuals", "tier" => "fundamentals", "confidence" => 0.6},
      %{"content" => "Add more visuals", "tier" => "fundamentals", "confidence" => 0.9},
      %{"content" => "Add more visuals", "tier" => "fundamentals", "confidence" => 0.7}
    ]

    result = deduplicate_counterfactuals(items)

    IO.puts("\nTest 2: Confidence Selection")
    IO.puts("Input: 3 duplicates with confidence [0.6, 0.9, 0.7]")
    IO.puts("Output: #{length(result)} item with confidence #{hd(result)["confidence"]}")
    IO.puts("✓ Expected: 1 item with confidence 0.9")

    if length(result) == 1 && hd(result)["confidence"] == 0.9 do
      IO.puts("✅ PASS")
    else
      IO.puts("❌ FAIL")
    end
  end

  def test_case_insensitive() do
    items = [
      %{"content" => "Add More VISUALS", "tier" => "fundamentals", "confidence" => 0.8},
      %{"content" => "add more visuals", "tier" => "fundamentals", "confidence" => 0.7}
    ]

    result = deduplicate_counterfactuals(items)

    IO.puts("\nTest 3: Case Insensitive")
    IO.puts("Input: 2 items with different casing")
    IO.puts("Output: #{length(result)} item")
    IO.puts("✓ Expected: 1 item (higher confidence kept)")

    if length(result) == 1 && hd(result)["confidence"] == 0.8 do
      IO.puts("✅ PASS")
    else
      IO.puts("❌ FAIL")
    end
  end

  def test_punctuation_normalization() do
    items = [
      %{"content" => "Add more visuals!", "tier" => "fundamentals", "confidence" => 0.8},
      %{"content" => "Add more visuals.", "tier" => "fundamentals", "confidence" => 0.7},
      %{"content" => "Add  more   visuals", "tier" => "fundamentals", "confidence" => 0.6}
    ]

    result = deduplicate_counterfactuals(items)

    IO.puts("\nTest 4: Punctuation Normalization")
    IO.puts("Input: 3 items with different punctuation/spacing")
    IO.puts("Output: #{length(result)} item")
    IO.puts("✓ Expected: 1 item (highest confidence 0.8)")

    if length(result) == 1 && hd(result)["confidence"] == 0.8 do
      IO.puts("✅ PASS")
    else
      IO.puts("❌ FAIL")
    end
  end
end

# Run the tests
DeduplicationTest.run_tests()