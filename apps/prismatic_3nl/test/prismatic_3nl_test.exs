defmodule Prismatic3NLTest do
  @moduledoc """
  Integration tests for the Prismatic 3NL system.

  Tests the complete L3 Language Layer pipeline from input
  to response generation.
  """

  use ExUnit.Case, async: true

  alias Prismatic3NL
  alias Prismatic3NL.L3Language.{ContextManager, IntentClassifier, NLPEngine, ResponseGenerator}

  describe "full pipeline integration" do
    setup do
      context_id = "integration_test_#{:erlang.unique_integer([:positive])}"
      {:ok, _} = ContextManager.create(context_id)
      {:ok, context_id: context_id}
    end

    test "processes greeting through full pipeline", %{context_id: context_id} do
      {:ok, context} = ContextManager.get(context_id)

      {:ok, result} = Prismatic3NL.process("Hello, how are you?", context)

      assert result.language == :en
      assert result.tokens != []
      assert result.intent.intent == :greeting
      assert is_binary(result.response)
    end

    test "processes question through full pipeline", %{context_id: context_id} do
      {:ok, context} = ContextManager.get(context_id)

      {:ok, result} = Prismatic3NL.process("What is machine learning?", context)

      assert result.intent.intent in [:query_what, :general_question]
      assert is_binary(result.response)
      assert result.processing_time_ms > 0
    end

    test "maintains conversation context across turns", %{context_id: context_id} do
      {:ok, context} = ContextManager.get(context_id)

      # First turn
      {:ok, result1} = Prismatic3NL.process("Hello", context)
      ContextManager.add_turn(context_id, :user, "Hello")
      ContextManager.add_turn(context_id, :assistant, result1.response)

      # Second turn
      {:ok, updated_context} = ContextManager.get(context_id)
      {:ok, result2} = Prismatic3NL.process("What can you help me with?", updated_context)

      assert length(updated_context.history) >= 2
      assert is_binary(result2.response)
    end

    test "extracts and stores entities", %{context_id: context_id} do
      {:ok, context} = ContextManager.get(context_id)

      # Process input with entities
      {:ok, result} =
        Prismatic3NL.process(
          "Contact me at test@example.com about the meeting on 2024-01-15",
          context
        )

      # Entities should be extracted
      assert result.entities != []
      assert Enum.any?(result.entities, &(&1.type == :email))
    end
  end

  describe "Prismatic3NL module API" do
    test "process/3 returns complete result" do
      {:ok, result} = Prismatic3NL.process("Hello world")

      assert Map.has_key?(result, :input)
      assert Map.has_key?(result, :language)
      assert Map.has_key?(result, :tokens)
      assert Map.has_key?(result, :pos_tags)
      assert Map.has_key?(result, :entities)
      assert Map.has_key?(result, :intent)
      assert Map.has_key?(result, :sentiment)
      assert Map.has_key?(result, :response)
      assert Map.has_key?(result, :processing_time_ms)
    end

    test "classify_intent/2 returns intent classification" do
      {:ok, result} = Prismatic3NL.classify_intent("Book a flight to Paris")

      assert Map.has_key?(result, :intent)
      assert Map.has_key?(result, :confidence)
      assert is_float(result.confidence)
    end

    test "extract_entities/2 returns entity list" do
      {:ok, entities} = Prismatic3NL.extract_entities("Email john@example.com today")

      assert is_list(entities)
      assert Enum.any?(entities, &(&1.type == :email))
    end

    test "analyze_sentiment/2 returns sentiment analysis" do
      {:ok, result} = Prismatic3NL.analyze_sentiment("I love this!")

      assert result.sentiment == :positive
      assert is_float(result.score)
      assert result.score > 0
    end

    test "detect_language/1 detects language" do
      {:ok, lang} = Prismatic3NL.detect_language("Bonjour le monde")

      assert lang == :fr
    end

    test "translate/3 translates text" do
      {:ok, result} = Prismatic3NL.translate("Hello", :en, :cs)

      assert is_binary(result)
    end
  end

  describe "context management API" do
    test "create_context/2 creates new context" do
      context_id = "api_test_#{:erlang.unique_integer([:positive])}"
      {:ok, context} = Prismatic3NL.create_context(context_id, language: :de)

      assert context.id == context_id
      assert context.language == :de
    end

    test "get_context/1 retrieves context" do
      context_id = "get_test_#{:erlang.unique_integer([:positive])}"
      {:ok, _} = Prismatic3NL.create_context(context_id)
      {:ok, context} = Prismatic3NL.get_context(context_id)

      assert context.id == context_id
    end

    test "update_context/2 updates context" do
      context_id = "update_test_#{:erlang.unique_integer([:positive])}"
      {:ok, _} = Prismatic3NL.create_context(context_id)
      {:ok, updated} = Prismatic3NL.update_context(context_id, %{domain: :travel})

      assert updated.domain == :travel
    end
  end

  describe "response generation API" do
    test "generate_response/3 generates response" do
      {:ok, response} = Prismatic3NL.generate_response("Hello", %{})

      assert is_binary(response)
      assert String.response() != []
    end

    test "stream/4 streams response" do
      chunks_received = :erlang.make_ref()
      parent = self()

      callback = fn chunk ->
        send(parent, {chunks_received, chunk})
      end

      {:ok, _} = Prismatic3NL.stream("Hello", %{}, callback)

      assert_receive {^chunks_received, chunk}, 5000
      assert is_binary(chunk)
    end
  end

  describe "info/0" do
    test "returns system information" do
      info = Prismatic3NL.info()

      assert Map.has_key?(info, :version)
      assert Map.has_key?(info, :supported_languages)
      assert Map.has_key?(info, :max_context_tokens)
      assert Map.has_key?(info, :components)

      assert :en in info.supported_languages
      assert :cs in info.supported_languages
      assert :de in info.supported_languages
      assert :fr in info.supported_languages
    end

    test "components have their own info" do
      info = Prismatic3NL.info()

      assert Map.has_key?(info.components, :nlp_engine)
      assert Map.has_key?(info.components, :context_manager)
      assert Map.has_key?(info.components, :intent_classifier)
      assert Map.has_key?(info.components, :response_generator)
    end
  end

  describe "multi-language support" do
    test "processes Czech text" do
      {:ok, result} = Prismatic3NL.process("Dobrý den, jak se máte?")

      assert result.language == :cs
    end

    test "processes German text" do
      {:ok, result} = Prismatic3NL.process("Guten Tag, wie geht es Ihnen?")

      assert result.language == :de
    end

    test "processes French text" do
      {:ok, result} = Prismatic3NL.process("Bonjour, comment allez-vous?")

      assert result.language == :fr
    end
  end

  describe "performance requirements" do
    test "processes within 200ms for typical input" do
      start_time = System.monotonic_time(:millisecond)
      {:ok, _result} = Prismatic3NL.process("Hello, how can I help you today?")
      duration = System.monotonic_time(:millisecond) - start_time

      # Should complete within 200ms
      assert duration < 200, "Processing took #{duration}ms, expected < 200ms"
    end

    test "handles concurrent requests" do
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            Prismatic3NL.process("Concurrent request #{i}")
          end)
        end

      results = Task.await_many(tasks, 5000)

      assert Enum.all?(results, fn
               {:ok, _} -> true
               _ -> false
             end)
    end

    test "tokenizes large text efficiently" do
      large_text = String.duplicate("This is a test sentence. ", 100)

      start_time = System.monotonic_time(:millisecond)
      {:ok, tokens} = NLPEngine.tokenize(large_text)
      duration = System.monotonic_time(:millisecond) - start_time

      assert length(tokens) > 500
      assert duration < 100, "Tokenization took #{duration}ms, expected < 100ms"
    end
  end

  describe "error handling" do
    test "handles empty input gracefully" do
      {:ok, result} = Prismatic3NL.process("")

      assert result.tokens == []
    end

    test "handles non-existent context" do
      result = Prismatic3NL.get_context("non_existent_context_id")

      assert result == {:error, :not_found}
    end

    test "handles malformed input" do
      # Input with only special characters
      {:ok, result} = Prismatic3NL.process("!@#$%^&*()")

      assert is_map(result)
    end
  end

  describe "telemetry integration" do
    test "emits telemetry events" do
      ref = make_ref()
      parent = self()

      :telemetry.attach(
        "test-handler-#{inspect(ref)}",
        [:prismatic_3nl, :nlp_engine, :process],
        fn _event, measurements, _metadata, _config ->
          send(parent, {:telemetry, measurements})
        end,
        nil
      )

      Prismatic3NL.process("Test telemetry")

      assert_receive {:telemetry, measurements}, 1000
      assert Map.has_key?(measurements, :duration_ms)

      :telemetry.detach("test-handler-#{inspect(ref)}")
    end
  end
end
