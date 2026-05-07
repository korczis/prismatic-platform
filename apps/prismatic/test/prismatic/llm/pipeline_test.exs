defmodule Prismatic.LLM.PipelineTest do
  @moduledoc """
  Comprehensive test suite for Prismatic.LLM.Pipeline.

  Tests all pipeline functionality including:
  - Prompt processing and normalization
  - Template processing
  - Context assembly
  - Memory retrieval
  - Quality validation
  - Token management
  - Provider-specific formatting
  """

  use ExUnit.Case, async: true
  use Prismatic.DataCase

  alias Prismatic.Blackboard
  alias Prismatic.LLM.Pipeline

  import ExUnit.CaptureLog
  import Mox

  setup :verify_on_exit!

  describe "process_prompt/1" do
    test "successfully processes simple prompt" do
      opts = [
        prompt: "What is Elixir?",
        session_id: "test_session",
        provider: :ollama
      ]

      assert {:ok, pipeline} = Pipeline.process_prompt(opts)
      assert pipeline.session_id == "test_session"
      assert pipeline.provider == :ollama
      assert pipeline.original_prompt == "What is Elixir?"
      assert pipeline.processed_prompt == "What is Elixir?"
      assert is_list(pipeline.processing_steps)
      assert :input_validation in pipeline.processing_steps
      assert is_number(pipeline.token_count)
      assert is_float(pipeline.quality_score)
    end

    test "processes prompt with template variables" do
      opts = [
        prompt: "Explain {{topic}} in {{style}} style",
        template_variables: %{"topic" => "machine learning", "style" => "simple"},
        session_id: "template_session",
        provider: :openai
      ]

      assert {:ok, pipeline} = Pipeline.process_prompt(opts)
      assert pipeline.processed_prompt == "Explain machine learning in simple style"
      assert :template_processing in pipeline.processing_steps
      assert Map.get(pipeline.template_variables, "topic") == "machine learning"
      assert Map.get(pipeline.template_variables, "style") == "simple"
    end

    test "handles missing template variables gracefully" do
      opts = [
        prompt: "Explain {{topic}} and {{missing_var}}",
        template_variables: %{"topic" => "AI"},
        session_id: "missing_var_session",
        provider: :anthropic
      ]

      assert {:ok, pipeline} = Pipeline.process_prompt(opts)
      assert pipeline.processed_prompt == "Explain AI and {{missing_var}}"
      assert :template_processing in pipeline.processing_steps
    end

    test "validates required parameters" do
      # Missing prompt
      assert {:error, :prompt_required} =
               Pipeline.process_prompt(
                 session_id: "test",
                 provider: :ollama
               )

      # Missing session_id
      assert {:error, :session_id_required} =
               Pipeline.process_prompt(
                 prompt: "test",
                 provider: :ollama
               )

      # Missing provider
      assert {:error, :provider_required} =
               Pipeline.process_prompt(
                 prompt: "test",
                 session_id: "test"
               )

      # Empty prompt
      assert {:error, :prompt_required} =
               Pipeline.process_prompt(
                 prompt: "",
                 session_id: "test",
                 provider: :ollama
               )
    end

    test "processes context when session_id provided" do
      opts = [
        prompt: "What is the weather?",
        session_id: "context_session",
        provider: :ollama,
        context: %{location: "Prague"}
      ]

      # Mock Blackboard.search_frames to return relevant frames
      expect(Blackboard, :search_frames, fn _predicate ->
        [
          %{
            id: "frame1",
            type: :data,
            content: %{session_id: "context_session", data: "previous conversation"},
            timestamp: DateTime.utc_now()
          }
        ]
      end)

      assert {:ok, pipeline} = Pipeline.process_prompt(opts)
      assert :context_assembly in pipeline.processing_steps
      assert Map.has_key?(pipeline.context, :session_id)
      assert pipeline.context.session_id == "context_session"
    end

    test "handles context assembly failures gracefully" do
      opts = [
        prompt: "Test prompt",
        session_id: "failing_context_session",
        provider: :ollama
      ]

      # Mock Blackboard.search_frames to fail
      expect(Blackboard, :search_frames, fn _predicate ->
        raise "Blackboard error"
      end)

      # Should still succeed despite context assembly failure
      log =
        capture_log(fn ->
          assert {:ok, pipeline} = Pipeline.process_prompt(opts)
          assert pipeline.processed_prompt == "Test prompt"
        end)

      assert log =~ "Context assembly failed"
    end

    test "estimates token counts correctly" do
      opts = [
        prompt: "This is a test prompt with multiple words for token estimation.",
        session_id: "token_session",
        provider: :ollama
      ]

      assert {:ok, pipeline} = Pipeline.process_prompt(opts)
      assert pipeline.token_count > 0
      assert :token_management in pipeline.processing_steps

      # Longer prompts should have more tokens
      long_opts = [
        prompt: String.duplicate("word ", 100),
        session_id: "long_token_session",
        provider: :ollama
      ]

      assert {:ok, long_pipeline} = Pipeline.process_prompt(long_opts)
      assert long_pipeline.token_count > pipeline.token_count
    end

    test "performs quality validation" do
      # Good quality prompt
      good_opts = [
        prompt: "Please explain the principles of quantum computing in detail.",
        session_id: "quality_session",
        provider: :ollama
      ]

      assert {:ok, good_pipeline} = Pipeline.process_prompt(good_opts)
      assert good_pipeline.quality_score > 0.5
      assert :quality_validation in good_pipeline.processing_steps

      # Poor quality prompt
      poor_opts = [
        prompt: "hi",
        session_id: "poor_quality_session",
        provider: :ollama
      ]

      assert {:ok, poor_pipeline} = Pipeline.process_prompt(poor_opts)
      assert poor_pipeline.quality_score < good_pipeline.quality_score
    end

    test "normalizes prompts for different providers" do
      base_prompt = "Explain AI"
      context = %{previous: "We were discussing technology"}

      # OpenAI format
      openai_opts = [
        prompt: base_prompt,
        session_id: "openai_session",
        provider: :openai,
        context: context
      ]

      assert {:ok, openai_pipeline} = Pipeline.process_prompt(openai_opts)
      assert String.contains?(openai_pipeline.processed_prompt, "Context:")

      # Anthropic format
      anthropic_opts = [
        prompt: base_prompt,
        session_id: "anthropic_session",
        provider: :anthropic,
        context: context
      ]

      assert {:ok, anthropic_pipeline} = Pipeline.process_prompt(anthropic_opts)
      assert String.contains?(anthropic_pipeline.processed_prompt, "Human:")
      assert String.contains?(anthropic_pipeline.processed_prompt, "Assistant:")

      # Ollama format (should be unchanged)
      ollama_opts = [
        prompt: base_prompt,
        session_id: "ollama_session",
        provider: :ollama,
        context: context
      ]

      assert {:ok, ollama_pipeline} = Pipeline.process_prompt(ollama_opts)
      assert ollama_pipeline.processed_prompt == base_prompt
    end

    test "emits telemetry events" do
      :telemetry.attach_many(
        "test_pipeline",
        [
          [:prismatic, :pipeline, :prompt, :processed],
          [:prismatic, :pipeline, :context, :assembled],
          [:prismatic, :pipeline, :template, :processed]
        ],
        fn event, measurements, metadata, _config ->
          send(self(), {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      opts = [
        prompt: "Test telemetry",
        session_id: "telemetry_session",
        provider: :ollama
      ]

      assert {:ok, _pipeline} = Pipeline.process_prompt(opts)

      assert_receive {:telemetry, [:prismatic, :pipeline, :prompt, :processed], measurements,
                      metadata}

      assert measurements.token_count > 0
      assert measurements.quality_score >= 0
      assert metadata.session_id == "telemetry_session"
      assert metadata.provider == :ollama

      :telemetry.detach("test_pipeline")
    end
  end

  describe "process_template/2" do
    test "substitutes variables correctly" do
      template = "Hello {{name}}, the weather is {{weather}}"
      variables = %{"name" => "Alice", "weather" => "sunny"}

      assert {:ok, result} = Pipeline.process_template(template, variables)
      assert result == "Hello Alice, the weather is sunny"
    end

    test "handles missing variables" do
      template = "Hello {{name}}, the weather is {{missing}}"
      variables = %{"name" => "Bob"}

      log =
        capture_log(fn ->
          assert {:ok, result} = Pipeline.process_template(template, variables)
          assert result == "Hello Bob, the weather is {{missing}}"
        end)

      assert log =~ "Template variable not found: missing"
    end

    test "handles various data types" do
      template = "Count: {{count}}, Active: {{active}}, Items: {{items}}"

      variables = %{
        "count" => 42,
        "active" => true,
        "items" => ["a", "b", "c"]
      }

      assert {:ok, result} = Pipeline.process_template(template, variables)
      assert result == "Count: 42, Active: true, Items: [\"a\", \"b\", \"c\"]"
    end

    test "handles empty template" do
      assert {:ok, ""} = Pipeline.process_template("", %{})
    end

    test "handles template with no variables" do
      template = "This is a plain template with no variables"
      assert {:ok, ^template} = Pipeline.process_template(template, %{})
    end

    test "emits telemetry for template processing" do
      :telemetry.attach(
        "test_template",
        [:prismatic, :pipeline, :template, :processed],
        fn event, measurements, metadata, _config ->
          send(self(), {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      template = "Hello {{name}}"
      variables = %{"name" => "World"}

      assert {:ok, _result} = Pipeline.process_template(template, variables)

      assert_receive {:telemetry, [:prismatic, :pipeline, :template, :processed], measurements,
                      metadata}

      assert measurements.variables_count == 1
      assert metadata.template_length == String.length(template)

      :telemetry.detach("test_template")
    end
  end

  describe "assemble_context/2" do
    test "assembles context from multiple sources" do
      session_id = "context_assembly_session"

      # Mock Blackboard for frames
      expect(Blackboard, :search_frames, fn predicate ->
        # Simulate finding relevant frames
        frame = %{
          id: "frame1",
          content: %{session_id: session_id, type: "test_frame"},
          timestamp: DateTime.utc_now()
        }

        if predicate.(frame) do
          [frame]
        else
          []
        end
      end)

      opts = [
        include: [:blackboard_frames, :system_context],
        max_tokens: 2000
      ]

      assert {:ok, context} = Pipeline.assemble_context(session_id, opts)
      assert context.session_id == session_id
      assert is_list(context.sources)
      assert :blackboard_frames in context.sources
      assert :system_context in context.sources
      assert Map.has_key?(context, :blackboard_frames)
      assert Map.has_key?(context, :system_context)
    end

    test "respects token limits" do
      session_id = "token_limit_session"

      # Mock Blackboard to return large frames
      expect(Blackboard, :search_frames, fn _predicate ->
        # Very large content
        large_content = String.duplicate("word ", 1000)

        [
          %{id: "large_frame", content: large_content, timestamp: DateTime.utc_now()},
          %{id: "another_large", content: large_content, timestamp: DateTime.utc_now()}
        ]
      end)

      opts = [
        include: [:blackboard_frames],
        # Very small limit
        max_tokens: 100
      ]

      assert {:ok, context} = Pipeline.assemble_context(session_id, opts)
      # Should truncate to fit within token limit
      assert Map.has_key?(context, :blackboard_frames)
    end

    test "handles empty sources gracefully" do
      session_id = "empty_sources_session"

      expect(Blackboard, :search_frames, fn _predicate -> [] end)

      opts = [
        include: [:blackboard_frames],
        max_tokens: 1000
      ]

      assert {:ok, context} = Pipeline.assemble_context(session_id, opts)
      assert context.session_id == session_id
      assert context.blackboard_frames == []
    end

    test "handles source errors gracefully" do
      session_id = "error_sources_session"

      expect(Blackboard, :search_frames, fn _predicate ->
        raise "Blackboard connection error"
      end)

      opts = [
        include: [:blackboard_frames, :system_context],
        max_tokens: 1000
      ]

      log =
        capture_log(fn ->
          assert {:ok, context} = Pipeline.assemble_context(session_id, opts)
          # Should still include system_context despite blackboard error
          assert Map.has_key?(context, :system_context)
        end)

      assert log =~ "Failed to fetch context source"
    end

    test "emits telemetry for context assembly" do
      :telemetry.attach(
        "test_context",
        [:prismatic, :pipeline, :context, :assembled],
        fn event, measurements, metadata, _config ->
          send(self(), {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      session_id = "telemetry_context_session"

      expect(Blackboard, :search_frames, fn _predicate -> [] end)

      opts = [include: [:system_context]]

      assert {:ok, _context} = Pipeline.assemble_context(session_id, opts)

      assert_receive {:telemetry, [:prismatic, :pipeline, :context, :assembled], measurements,
                      metadata}

      assert measurements.token_count >= 0
      assert measurements.sources_count >= 0
      assert metadata.session_id == session_id

      :telemetry.detach("test_context")
    end
  end

  describe "process_response/2" do
    test "normalizes response with metadata" do
      response = "This is a test response from the LLM."
      provider = :ollama

      opts = [
        session_id: "response_session",
        request_id: "req_123"
      ]

      assert {:ok, normalized} = Pipeline.process_response(response, provider, opts)
      assert normalized.content == response
      assert normalized.provider == provider
      assert normalized.session_id == "response_session"
      assert normalized.request_id == "req_123"
      assert normalized.length == String.length(response)
      assert is_map(normalized.quality_metrics)
      assert is_number(normalized.quality_metrics.word_count)
      assert is_number(normalized.quality_metrics.sentence_count)
      assert is_number(normalized.quality_metrics.readability_score)
    end

    test "calculates quality metrics correctly" do
      # Simple response
      simple_response = "Yes."
      assert {:ok, simple} = Pipeline.process_response(simple_response, :ollama)
      assert simple.quality_metrics.word_count == 1
      assert simple.quality_metrics.sentence_count >= 1

      # Complex response
      complex_response =
        "This is a detailed explanation. It contains multiple sentences. Each sentence provides valuable information."

      assert {:ok, complex} = Pipeline.process_response(complex_response, :ollama)
      assert complex.quality_metrics.word_count > simple.quality_metrics.word_count
      assert complex.quality_metrics.sentence_count > simple.quality_metrics.sentence_count
    end

    test "emits telemetry for response processing" do
      :telemetry.attach(
        "test_response",
        [:prismatic, :pipeline, :response, :normalized],
        fn event, measurements, metadata, _config ->
          send(self(), {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      response = "Test response"
      provider = :openai
      opts = [session_id: "telemetry_response_session"]

      assert {:ok, _normalized} = Pipeline.process_response(response, provider, opts)

      assert_receive {:telemetry, [:prismatic, :pipeline, :response, :normalized], measurements,
                      metadata}

      assert measurements.response_length == String.length(response)
      assert metadata.provider == provider
      assert metadata.session_id == "telemetry_response_session"

      :telemetry.detach("test_response")
    end
  end

  describe "retrieve_memories/3" do
    test "retrieves relevant memories from blackboard" do
      query = "machine learning"
      session_id = "memory_session"

      # Mock Blackboard.search_frames to return relevant memories
      expect(Blackboard, :search_frames, fn predicate ->
        memories = [
          %{
            id: "memory1",
            content: "Machine learning is a subset of artificial intelligence",
            timestamp: DateTime.utc_now()
          },
          %{
            id: "memory2",
            content: "Deep learning uses neural networks",
            timestamp: DateTime.utc_now()
          },
          %{
            id: "memory3",
            # Not relevant
            content: "Cats are cute animals",
            timestamp: DateTime.utc_now()
          }
        ]

        # Simulate predicate filtering
        Enum.filter(memories, predicate)
      end)

      opts = [
        max_memories: 5,
        # Low threshold for testing
        similarity_threshold: 0.1
      ]

      assert {:ok, memories} = Pipeline.retrieve_memories(query, session_id, opts)
      assert is_list(memories)
      # Should return memories sorted by relevance
      assert length(memories) <= 5
    end

    test "respects memory limits" do
      query = "test query"
      session_id = "limit_memory_session"

      # Mock many memories
      many_memories =
        1..20
        |> Enum.map(fn i ->
          %{
            id: "memory#{i}",
            content: "This is test memory number #{i} about the query",
            timestamp: DateTime.utc_now()
          }
        end)

      expect(Blackboard, :search_frames, fn _predicate -> many_memories end)

      opts = [max_memories: 3]

      assert {:ok, memories} = Pipeline.retrieve_memories(query, session_id, opts)
      assert length(memories) == 3
    end

    test "handles memory retrieval errors gracefully" do
      query = "error query"
      session_id = "error_memory_session"

      expect(Blackboard, :search_frames, fn _predicate ->
        raise "Memory retrieval error"
      end)

      log =
        capture_log(fn ->
          assert {:error, {:memory_retrieval_failed, _}} =
                   Pipeline.retrieve_memories(query, session_id)
        end)

      assert log =~ "Memory retrieval failed"
    end

    test "emits telemetry for memory retrieval" do
      :telemetry.attach(
        "test_memory",
        [:prismatic, :pipeline, :memory, :retrieved],
        fn event, measurements, metadata, _config ->
          send(self(), {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      query = "telemetry test"
      session_id = "telemetry_memory_session"

      expect(Blackboard, :search_frames, fn _predicate -> [] end)

      assert {:ok, _memories} = Pipeline.retrieve_memories(query, session_id)

      assert_receive {:telemetry, [:prismatic, :pipeline, :memory, :retrieved], measurements,
                      metadata}

      assert measurements.memories_count == 0
      assert metadata.session_id == session_id
      assert metadata.query_length == String.length(query)

      :telemetry.detach("test_memory")
    end
  end

  describe "estimate_tokens/1" do
    test "estimates tokens for various text lengths" do
      # Empty string
      # minimum 1
      assert Pipeline.estimate_tokens("") == 1

      # Short text
      short_text = "Hello world"
      short_tokens = Pipeline.estimate_tokens(short_text)
      assert short_tokens > 0

      # Long text
      long_text = String.duplicate("word ", 100)
      long_tokens = Pipeline.estimate_tokens(long_text)
      assert long_tokens > short_tokens

      # Very long text
      very_long_text = String.duplicate("word ", 1000)
      very_long_tokens = Pipeline.estimate_tokens(very_long_text)
      assert very_long_tokens > long_tokens
    end

    test "handles non-string input gracefully" do
      # Should handle any binary input
      assert is_number(Pipeline.estimate_tokens("test"))
    end
  end

  describe "validate_prompt_quality/2" do
    test "validates good quality prompts" do
      good_prompt = "Please provide a detailed explanation of quantum computing principles."

      assert {:ok, score} = Pipeline.validate_prompt_quality(good_prompt)
      assert score > 0.5
      assert score <= 1.0
    end

    test "detects quality issues" do
      # Too short
      short_prompt = "hi"
      assert {:ok, score} = Pipeline.validate_prompt_quality(short_prompt)
      # Should have lower score
      assert score < 0.8

      # Empty
      empty_prompt = ""
      assert {:ok, score} = Pipeline.validate_prompt_quality(empty_prompt)
      assert score < 0.5
    end

    test "applies custom quality rules" do
      prompt = "Test prompt"
      rules = [:min_length_check, :coherence_check]

      assert {:ok, score} = Pipeline.validate_prompt_quality(prompt, rules: rules)
      assert is_float(score)
      assert score >= 0.0
      assert score <= 1.0
    end

    test "handles strict mode" do
      empty_prompt = ""
      rules = [:min_length_check]

      # Non-strict mode (default)
      assert {:ok, _score} = Pipeline.validate_prompt_quality(empty_prompt, rules: rules)

      # Strict mode
      assert {:error, violations} =
               Pipeline.validate_prompt_quality(empty_prompt, rules: rules, strict: true)

      assert :too_short in violations
    end

    test "handles unknown quality rules gracefully" do
      prompt = "Test prompt"
      rules = [:unknown_rule, :min_length_check]

      log =
        capture_log(fn ->
          assert {:ok, _score} = Pipeline.validate_prompt_quality(prompt, rules: rules)
        end)

      assert log =~ "Unknown quality rule: :unknown_rule"
    end
  end

  describe "error handling" do
    test "handles pipeline failures gracefully" do
      # Test with malformed options
      opts = [
        # Invalid prompt
        prompt: nil,
        session_id: "error_session",
        provider: :ollama
      ]

      assert {:error, reason} = Pipeline.process_prompt(opts)
      assert reason == :prompt_required
    end

    test "continues processing despite non-critical failures" do
      opts = [
        prompt: "Test prompt",
        session_id: "partial_failure_session",
        provider: :ollama
      ]

      # Mock Blackboard to fail context assembly
      expect(Blackboard, :search_frames, fn _predicate ->
        raise "Context assembly failure"
      end)

      log =
        capture_log(fn ->
          # Should still succeed despite context assembly failure
          assert {:ok, pipeline} = Pipeline.process_prompt(opts)
          assert pipeline.processed_prompt == "Test prompt"
        end)

      assert log =~ "Context assembly failed"
    end
  end

  describe "edge cases" do
    test "handles very long prompts" do
      very_long_prompt = String.duplicate("word ", 10_000)

      opts = [
        prompt: very_long_prompt,
        session_id: "long_prompt_session",
        provider: :ollama
      ]

      assert {:ok, pipeline} = Pipeline.process_prompt(opts)
      assert pipeline.processed_prompt == very_long_prompt
      # Should be a lot of tokens
      assert pipeline.token_count > 2000
    end

    test "handles unicode and special characters" do
      unicode_prompt = "Explain AI in Chinese: 人工智能 and emojis: 🤖🚀"

      opts = [
        prompt: unicode_prompt,
        session_id: "unicode_session",
        provider: :ollama
      ]

      assert {:ok, pipeline} = Pipeline.process_prompt(opts)
      assert pipeline.processed_prompt == unicode_prompt
      assert pipeline.token_count > 0
    end

    test "handles concurrent processing" do
      # Test multiple simultaneous pipeline operations
      tasks =
        1..5
        |> Enum.map(fn i ->
          Task.async(fn ->
            opts = [
              prompt: "Concurrent prompt #{i}",
              session_id: "concurrent_session_#{i}",
              provider: :ollama
            ]

            Pipeline.process_prompt(opts)
          end)
        end)

      results = Task.await_many(tasks, 5000)

      # All should succeed
      assert Enum.all?(results, fn result ->
               match?({:ok, _}, result)
             end)

      # Each should have unique session_id
      session_ids =
        results
        |> Enum.map(fn {:ok, pipeline} -> pipeline.session_id end)
        |> Enum.uniq()

      assert length(session_ids) == 5
    end
  end
end
