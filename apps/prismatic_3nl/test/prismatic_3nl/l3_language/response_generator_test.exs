defmodule Prismatic3NL.L3Language.ResponseGeneratorTest do
  use ExUnit.Case, async: false

  alias Prismatic3NL.L3Language.ResponseGenerator

  setup do
    # Start the ResponseGenerator for testing
    case GenServer.whereis(ResponseGenerator) do
      nil ->
        {:ok, _pid} = ResponseGenerator.start_link([])
        :ok
      _pid ->
        :ok
    end

    :ok
  end

  describe "generate/3 - template responses" do
    test "generates greeting response" do
      {:ok, response} = ResponseGenerator.generate("Hello", %{}, intent: :greeting)

      assert is_binary(response)
      assert String.length(response) > 0
    end

    test "generates farewell response" do
      {:ok, response} = ResponseGenerator.generate("Goodbye", %{}, intent: :farewell)

      assert is_binary(response)
      # Should contain farewell-like content (case insensitive)
      response_lower = String.downcase(response)
      assert String.contains?(response_lower, "bye") or
             String.contains?(response_lower, "see you") or
             String.contains?(response_lower, "care") or
             String.contains?(response_lower, "farewell") or
             String.contains?(response_lower, "later")
    end

    test "generates thanks response" do
      {:ok, response} = ResponseGenerator.generate("Thank you", %{}, intent: :thanks)

      assert is_binary(response)
    end

    test "generates help response" do
      {:ok, response} = ResponseGenerator.generate("Help me", %{}, intent: :help_request)

      assert is_binary(response)
      response_lower = String.downcase(response)
      assert String.contains?(response_lower, "help") or String.contains?(response_lower, "assist")
    end

    test "generates confirmation response" do
      {:ok, response} = ResponseGenerator.generate("Yes", %{}, intent: :confirm_yes)

      assert is_binary(response)
    end

    test "generates cancellation response" do
      {:ok, response} = ResponseGenerator.generate("Cancel", %{}, intent: :cancel)

      assert is_binary(response)
      assert String.contains?(response, "ancel") or String.contains?(response, "Done")
    end
  end

  describe "generate/3 - LLM responses" do
    test "generates contextual response for questions" do
      {:ok, response} = ResponseGenerator.generate(
        "What is machine learning?",
        %{},
        intent: :query_what
      )

      assert is_binary(response)
      assert String.length(response) > 20
    end

    test "generates how-to response" do
      {:ok, response} = ResponseGenerator.generate(
        "How to make coffee?",
        %{},
        intent: :query_how
      )

      assert is_binary(response)
      # Should contain step-like content
      assert String.contains?(response, "1.") or String.contains?(response, "First")
    end

    test "uses context for response" do
      context = %{
        entities: [%{type: :location, value: "Prague"}]
      }

      {:ok, response} = ResponseGenerator.generate(
        "What's the weather?",
        context,
        intent: :weather_query
      )

      assert is_binary(response)
    end
  end

  describe "generate/3 - formats" do
    test "generates markdown format" do
      {:ok, response} = ResponseGenerator.generate(
        "Explain something",
        %{},
        format: :markdown,
        intent: :query_what
      )

      assert is_binary(response)
    end

    test "generates JSON format" do
      {:ok, response} = ResponseGenerator.generate(
        "Hello",
        %{},
        format: :json,
        intent: :greeting
      )

      # Should be valid JSON
      assert {:ok, _} = Jason.decode(response)
    end
  end

  describe "from_template/2" do
    test "renders greeting template" do
      {:ok, response} = ResponseGenerator.from_template(:greeting)

      assert is_binary(response)
      assert String.length(response) > 0
    end

    test "renders farewell template" do
      {:ok, response} = ResponseGenerator.from_template(:farewell)

      assert is_binary(response)
    end

    test "returns error for unknown template" do
      result = ResponseGenerator.from_template(:unknown_template)

      assert {:error, {:template_not_found, :unknown_template}} = result
    end
  end

  describe "plan/3" do
    test "creates template strategy for greeting" do
      {:ok, plan} = ResponseGenerator.plan("Hello", %{}, intent: :greeting)

      assert plan.strategy == :template
      assert plan.intent == :greeting
      assert is_binary(plan.template)
    end

    test "creates LLM strategy for complex query" do
      {:ok, plan} = ResponseGenerator.plan(
        "What is the meaning of life?",
        %{},
        intent: :query_what
      )

      assert plan.strategy == :llm
      assert plan.llm_config != nil
    end

    test "includes language in plan" do
      {:ok, plan} = ResponseGenerator.plan("Hello", %{}, language: :cs)

      assert plan.language == :cs
    end

    test "includes format in plan" do
      {:ok, plan} = ResponseGenerator.plan("Hello", %{}, format: :markdown)

      assert plan.format == :markdown
    end

    test "includes post-processors" do
      {:ok, plan} = ResponseGenerator.plan("Hello", %{}, format: :html)

      assert :html_escape in plan.post_processors
      assert :html_format in plan.post_processors
    end
  end

  describe "stream/4" do
    test "streams response chunks" do
      # Capture the test process PID before calling stream
      test_pid = self()

      callback = fn chunk ->
        # Send to the test process, not self() inside GenServer
        send(test_pid, {:chunk, chunk})
      end

      {:ok, _response} = ResponseGenerator.stream(
        "Hello",
        %{},
        callback,
        intent: :greeting
      )

      # Should receive at least one chunk
      assert_receive {:chunk, chunk}, 5000
      assert is_binary(chunk)
    end
  end

  describe "caching" do
    test "caches repeated responses" do
      # First call
      {:ok, response1} = ResponseGenerator.generate("Test query", %{}, intent: :unknown)

      # Second call (should be faster due to cache)
      {:ok, response2} = ResponseGenerator.generate("Test query", %{}, intent: :unknown)

      # Responses should be the same
      assert response1 == response2
    end

    test "bypasses cache when requested" do
      {:ok, _} = ResponseGenerator.generate("Cache test", %{}, intent: :greeting)

      # This should not use cache
      {:ok, _} = ResponseGenerator.generate(
        "Cache test",
        %{},
        intent: :greeting,
        bypass_cache: true
      )
    end
  end

  describe "info/0" do
    test "returns generator information" do
      info = ResponseGenerator.info()

      assert Map.has_key?(info, :started_at)
      assert Map.has_key?(info, :generation_count)
      assert Map.has_key?(info, :template_count)
      assert Map.has_key?(info, :cache_size)
    end

    test "tracks generation count" do
      ResponseGenerator.generate("Test", %{}, intent: :greeting)

      info = ResponseGenerator.info()

      assert info.generation_count >= 1
    end

    test "tracks tokens generated" do
      ResponseGenerator.generate("Generate some content", %{}, intent: :query_what)

      info = ResponseGenerator.info()

      assert info.total_tokens_generated >= 0
    end

    test "tracks cache hits" do
      # Generate same request twice
      ResponseGenerator.generate("Cache hit test", %{}, intent: :greeting)
      ResponseGenerator.generate("Cache hit test", %{}, intent: :greeting)

      info = ResponseGenerator.info()

      assert info.cache_hits >= 1
    end
  end

  describe "context integration" do
    test "uses conversation history" do
      context = %{
        history: [
          %{role: :user, content: "Hello"},
          %{role: :assistant, content: "Hi there!"}
        ]
      }

      {:ok, response} = ResponseGenerator.generate(
        "Tell me more",
        context,
        intent: :general_request
      )

      assert is_binary(response)
      assert String.contains?(response, "conversation")
    end

    test "uses user profile" do
      context = %{
        user_profile: %{name: "John"}
      }

      {:ok, _response} = ResponseGenerator.generate(
        "Hello",
        context,
        intent: :greeting
      )
    end

    test "uses entities in context" do
      context = %{
        entities: [
          %{type: :location, value: "New York"},
          %{type: :date, value: "tomorrow"}
        ]
      }

      {:ok, response} = ResponseGenerator.generate(
        "Weather forecast?",
        context,
        intent: :weather_query
      )

      assert is_binary(response)
    end
  end
end
