defmodule Prismatic3NL.L3Language.IntentClassifier.PropertyTest do
  @moduledoc """
  Property-based tests for the L3 Language IntentClassifier using StreamData.

  Verifies invariants for the intent classification system:
  - Confidence bounds: all confidence scores are in [0.0, 1.0]
  - Case insensitivity: classification is case-independent
  - Determinism: same input produces same output
  - Slot filling: slots are properly filled from entities
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Prismatic3NL.L3Language.IntentClassifier

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    case GenServer.whereis(IntentClassifier) do
      nil ->
        {:ok, _pid} = IntentClassifier.start_link([])
        :ok

      _pid ->
        :ok
    end

    :ok
  end

  # ============================================================================
  # Generators
  # ============================================================================

  @doc """
  Generates random text input strings.
  """
  defp text_input_generator do
    gen all(
          words <- list_of(word_generator(), min_length: 1, max_length: 10),
          words != []
        ) do
      Enum.join(words, " ")
    end
  end

  @doc """
  Generates a single word.
  """
  defp word_generator do
    gen all(
          word <- string(:alphanumeric, min_length: 1, max_length: 15),
          word != ""
        ) do
      word
    end
  end

  @doc """
  Generates inputs that are known to match intent patterns.
  """
  defp known_intent_generator do
    one_of([
      # Greetings
      member_of(["hello", "hi", "hey", "good morning", "good afternoon", "howdy"]),
      # Farewells
      member_of(["goodbye", "bye", "see you", "farewell", "take care", "later"]),
      # Questions
      member_of([
        "what is AI?",
        "who is the president?",
        "where is the store?",
        "when is the meeting?",
        "why is the sky blue?",
        "how to cook pasta?"
      ]),
      # Commands
      member_of([
        "create a document",
        "delete this file",
        "update the settings",
        "show me the results"
      ]),
      # Confirmations
      member_of(["yes", "no", "yeah", "nope", "sure", "okay"]),
      # Social
      member_of(["thank you", "sorry", "help me", "cancel"])
    ])
  end

  @doc """
  Generates case variations of a string.
  """
  defp case_variation_generator(base_string) do
    one_of([
      constant(String.downcase(base_string)),
      constant(String.upcase(base_string)),
      constant(String.capitalize(base_string)),
      # Mixed case - capitalize each word
      constant(
        base_string
        |> String.split()
        |> Enum.map(&String.capitalize/1)
        |> Enum.join(" ")
      )
    ])
  end

  @doc """
  Generates entity maps for slot filling tests.
  """
  defp entity_generator do
    gen all(
          type <- member_of([:destination, :departure, :date, :time, :location]),
          value <- word_generator()
        ) do
      %{type: type, value: value, slot: type}
    end
  end

  @doc """
  Generates a list of entities.
  """
  defp entity_list_generator do
    list_of(entity_generator(), min_length: 0, max_length: 5)
  end

  @doc """
  Generates intent atoms from the known intent set.
  """
  defp intent_atom_generator do
    member_of([
      :travel_booking,
      :booking,
      :weather_query,
      :translation,
      :command_create,
      :command_delete,
      :command_show,
      :unknown_intent
    ])
  end

  # ============================================================================
  # Property Tests - Confidence Bounds
  # ============================================================================

  describe "Confidence Bounds Properties" do
    property "primary confidence is always in [0.0, 1.0]" do
      check all(input <- text_input_generator()) do
        {:ok, result} = IntentClassifier.classify(input)

        assert result.confidence >= 0.0
        assert result.confidence <= 1.0
      end
    end

    property "all alternative confidences are in [0.0, 1.0]" do
      check all(input <- text_input_generator()) do
        {:ok, result} = IntentClassifier.classify(input, top_k: 5, min_confidence: 0.0)

        for alt <- result.alternatives do
          assert alt.confidence >= 0.0
          assert alt.confidence <= 1.0
        end
      end
    end

    property "primary confidence >= all alternative confidences" do
      check all(input <- text_input_generator()) do
        {:ok, result} = IntentClassifier.classify(input, top_k: 5, min_confidence: 0.0)

        for alt <- result.alternatives do
          assert result.confidence >= alt.confidence
        end
      end
    end

    property "confidence is a float" do
      check all(input <- text_input_generator()) do
        {:ok, result} = IntentClassifier.classify(input)

        assert is_float(result.confidence) or is_integer(result.confidence)
      end
    end

    property "known intents have confidence >= 0.5" do
      check all(input <- known_intent_generator()) do
        {:ok, result} = IntentClassifier.classify(input)

        # Known patterns should have reasonable confidence
        assert result.confidence >= 0.5
      end
    end
  end

  # ============================================================================
  # Property Tests - Case Insensitivity
  # ============================================================================

  describe "Case Insensitivity Properties" do
    property "classification is case-insensitive for known patterns" do
      check all(base_input <- known_intent_generator()) do
        # Classify lowercase version
        {:ok, lower_result} = IntentClassifier.classify(String.downcase(base_input))

        # Classify uppercase version
        {:ok, upper_result} = IntentClassifier.classify(String.upcase(base_input))

        # Same intent regardless of case
        assert lower_result.intent == upper_result.intent
      end
    end

    property "mixed case produces same intent as lowercase" do
      check all(
              base <- known_intent_generator(),
              variation <- case_variation_generator(base)
            ) do
        {:ok, base_result} = IntentClassifier.classify(String.downcase(base))
        {:ok, variation_result} = IntentClassifier.classify(variation)

        assert base_result.intent == variation_result.intent
      end
    end

    property "whitespace normalization is applied" do
      check all(input <- known_intent_generator()) do
        # Add extra whitespace
        spaced_input = "  " <> input <> "  "
        multi_spaced = String.replace(input, " ", "   ")

        {:ok, base_result} = IntentClassifier.classify(input)
        {:ok, spaced_result} = IntentClassifier.classify(spaced_input)
        {:ok, multi_result} = IntentClassifier.classify(multi_spaced)

        # Intent should be same regardless of whitespace
        assert base_result.intent == spaced_result.intent
        assert base_result.intent == multi_result.intent
      end
    end
  end

  # ============================================================================
  # Property Tests - Determinism
  # ============================================================================

  describe "Determinism Properties" do
    property "same input produces same intent" do
      check all(input <- text_input_generator()) do
        {:ok, result1} = IntentClassifier.classify(input)
        {:ok, result2} = IntentClassifier.classify(input)

        assert result1.intent == result2.intent
      end
    end

    property "same input produces same confidence" do
      check all(input <- text_input_generator()) do
        {:ok, result1} = IntentClassifier.classify(input)
        {:ok, result2} = IntentClassifier.classify(input)

        assert_in_delta result1.confidence, result2.confidence, 0.0001
      end
    end

    property "classification is pure (no side effects on result)" do
      check all(input <- known_intent_generator()) do
        # Multiple classifications
        results =
          for _ <- 1..5 do
            {:ok, result} = IntentClassifier.classify(input)
            result.intent
          end

        # All should be identical
        assert Enum.uniq(results) |> length() == 1
      end
    end
  end

  # ============================================================================
  # Property Tests - Slot Filling
  # ============================================================================

  describe "Slot Filling Properties" do
    property "fill_slots returns map with all slot keys" do
      check all(
              intent <- intent_atom_generator(),
              entities <- entity_list_generator()
            ) do
        slots = IntentClassifier.fill_slots(intent, entities)

        assert is_map(slots)

        # All expected slots should be present (even if nil)
        expected_slots = IntentClassifier.get_slots(intent)

        for slot <- expected_slots do
          assert Map.has_key?(slots, slot)
        end
      end
    end

    property "fill_slots with matching entities fills correct values" do
      check all(
              value <- word_generator(),
              slot_type <- member_of([:destination, :date, :time, :location])
            ) do
        entity = %{type: slot_type, value: value, slot: slot_type}

        # Use travel_booking which has destination slot
        slots = IntentClassifier.fill_slots(:travel_booking, [entity])

        if slot_type in IntentClassifier.get_slots(:travel_booking) do
          assert slots[slot_type] == value
        end
      end
    end

    property "fill_slots with empty entities returns nil for all slots" do
      check all(intent <- intent_atom_generator()) do
        slots = IntentClassifier.fill_slots(intent, [])

        expected_slots = IntentClassifier.get_slots(intent)

        for slot <- expected_slots do
          assert slots[slot] == nil
        end
      end
    end

    property "get_slots returns list for any intent" do
      check all(intent <- intent_atom_generator()) do
        slots = IntentClassifier.get_slots(intent)

        assert is_list(slots)

        for slot <- slots do
          assert is_atom(slot)
        end
      end
    end

    property "unknown intents have empty slot list" do
      check all(
              random_atom <-
                map(string(:alphanumeric, min_length: 5, max_length: 15), &String.to_atom/1)
            ) do
        slots = IntentClassifier.get_slots(random_atom)

        assert slots == []
      end
    end
  end

  # ============================================================================
  # Property Tests - Result Structure
  # ============================================================================

  describe "Result Structure Properties" do
    property "classify returns well-formed result map" do
      check all(input <- text_input_generator()) do
        {:ok, result} = IntentClassifier.classify(input)

        # Required fields
        assert Map.has_key?(result, :intent)
        assert Map.has_key?(result, :confidence)
        assert Map.has_key?(result, :alternatives)
        assert Map.has_key?(result, :entities)
        assert Map.has_key?(result, :slots)

        # Types
        assert is_atom(result.intent)
        assert is_number(result.confidence)
        assert is_list(result.alternatives)
        assert is_list(result.entities)
        assert is_map(result.slots)
      end
    end

    property "classify_with_entities returns entities list" do
      check all(input <- text_input_generator()) do
        {:ok, result} = IntentClassifier.classify_with_entities(input)

        assert is_list(result.entities)

        for entity <- result.entities do
          assert is_map(entity)
        end
      end
    end

    property "alternatives are sorted by descending confidence" do
      check all(input <- text_input_generator()) do
        {:ok, result} = IntentClassifier.classify(input, top_k: 10, min_confidence: 0.0)

        confidences = Enum.map(result.alternatives, & &1.confidence)

        # Should be in descending order
        assert confidences == Enum.sort(confidences, :desc)
      end
    end

    property "alternatives count respects top_k limit" do
      check all(
              input <- text_input_generator(),
              top_k <- integer(1..10)
            ) do
        {:ok, result} = IntentClassifier.classify(input, top_k: top_k, min_confidence: 0.0)

        # Alternatives should be at most top_k - 1 (primary is not in alternatives)
        assert length(result.alternatives) <= top_k - 1
      end
    end

    property "alternatives respect min_confidence threshold" do
      check all(
              input <- text_input_generator(),
              min_confidence <- float(min: 0.0, max: 1.0)
            ) do
        {:ok, result} = IntentClassifier.classify(input, min_confidence: min_confidence)

        for alt <- result.alternatives do
          assert alt.confidence >= min_confidence
        end
      end
    end
  end

  # ============================================================================
  # Property Tests - Info Endpoint
  # ============================================================================

  describe "Info Endpoint Properties" do
    property "info returns consistent structure" do
      check all(_ <- constant(nil)) do
        info = IntentClassifier.info()

        assert Map.has_key?(info, :started_at)
        assert Map.has_key?(info, :pattern_count)
        assert Map.has_key?(info, :supported_domains)
        assert Map.has_key?(info, :classification_count)
        assert Map.has_key?(info, :intent_distribution)

        assert is_integer(info.started_at)
        assert is_integer(info.pattern_count)
        assert is_list(info.supported_domains)
        assert is_integer(info.classification_count)
        assert is_map(info.intent_distribution)
      end
    end

    property "classification count increases after classify" do
      check all(input <- known_intent_generator()) do
        info_before = IntentClassifier.info()
        count_before = info_before.classification_count

        {:ok, _} = IntentClassifier.classify(input)

        info_after = IntentClassifier.info()
        count_after = info_after.classification_count

        assert count_after > count_before
      end
    end

    property "pattern_count is positive" do
      check all(_ <- constant(nil)) do
        info = IntentClassifier.info()

        assert info.pattern_count > 0
      end
    end
  end

  # ============================================================================
  # Property Tests - Domain Boosting
  # ============================================================================

  describe "Domain Boosting Properties" do
    property "domain option does not break classification" do
      check all(
              input <- text_input_generator(),
              domain <- member_of([:travel, :ecommerce, :support, :finance, :healthcare, nil])
            ) do
        opts = if domain, do: [domain: domain], else: []

        {:ok, result} = IntentClassifier.classify(input, opts)

        # Should still return valid result
        assert is_atom(result.intent)
        assert result.confidence >= 0.0
        assert result.confidence <= 1.0
      end
    end

    property "domain boosting maintains confidence bounds" do
      check all(
              input <- known_intent_generator(),
              domain <- member_of([:travel, :ecommerce, :support])
            ) do
        {:ok, result} = IntentClassifier.classify(input, domain: domain)

        # Even with boosting, confidence stays in bounds
        assert result.confidence >= 0.0
        assert result.confidence <= 1.0
      end
    end
  end

  # ============================================================================
  # Property Tests - Edge Cases
  # ============================================================================

  describe "Edge Case Properties" do
    property "empty-like inputs are handled gracefully" do
      check all(
              whitespace <- member_of(["", " ", "  ", "\t", "\n", "   "])
            ) do
        {:ok, result} = IntentClassifier.classify(whitespace)

        # Should not crash, should return valid result
        assert is_atom(result.intent)
        assert result.confidence >= 0.0
      end
    end

    property "very long inputs are handled" do
      check all(
              word <- word_generator(),
              repeat_count <- integer(50..100)
            ) do
        long_input = String.duplicate(word <> " ", repeat_count)

        {:ok, result} = IntentClassifier.classify(long_input)

        assert is_atom(result.intent)
        assert result.confidence >= 0.0
        assert result.confidence <= 1.0
      end
    end

    property "special characters in input are handled" do
      check all(base <- known_intent_generator()) do
        inputs_with_special = [
          base <> "!",
          base <> "?",
          base <> "...",
          "\"" <> base <> "\"",
          "(" <> base <> ")",
          base <> " @#$%"
        ]

        for input <- inputs_with_special do
          {:ok, result} = IntentClassifier.classify(input)

          assert is_atom(result.intent)
          assert result.confidence >= 0.0
          assert result.confidence <= 1.0
        end
      end
    end

    property "numeric inputs are handled" do
      check all(number <- integer(1..10_000)) do
        input = Integer.to_string(number)

        {:ok, result} = IntentClassifier.classify(input)

        assert is_atom(result.intent)
        assert result.confidence >= 0.0
        assert result.confidence <= 1.0
      end
    end
  end

  # ============================================================================
  # Property Tests - Normalized Input
  # ============================================================================

  describe "Normalized Input Properties" do
    property "result contains normalized_input field" do
      check all(input <- text_input_generator()) do
        {:ok, result} = IntentClassifier.classify(input)

        assert Map.has_key?(result, :normalized_input)
        assert is_binary(result.normalized_input)
      end
    end

    property "normalized_input is lowercase" do
      check all(input <- text_input_generator()) do
        {:ok, result} = IntentClassifier.classify(input)

        assert result.normalized_input == String.downcase(result.normalized_input)
      end
    end

    property "normalized_input has no leading/trailing whitespace" do
      check all(input <- text_input_generator()) do
        {:ok, result} = IntentClassifier.classify(input)

        assert result.normalized_input == String.trim(result.normalized_input)
      end
    end

    property "result contains raw_input field" do
      check all(input <- text_input_generator()) do
        {:ok, result} = IntentClassifier.classify(input)

        assert Map.has_key?(result, :raw_input)
        assert result.raw_input == input
      end
    end
  end
end
