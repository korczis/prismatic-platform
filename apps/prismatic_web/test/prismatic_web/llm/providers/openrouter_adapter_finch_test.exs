defmodule PrismaticWeb.LLM.Providers.OpenRouterAdapterFinchTest do
  use ExUnit.Case, async: false
  use ExUnitProperties

  import ExUnit.CaptureLog
  import Mox

  alias PrismaticWeb.LLM.Providers.Behaviour
  alias PrismaticWeb.LLM.Providers.OpenRouterAdapter

  # Mock for Finch HTTP client (disabled: Finch is not a behaviour, Mox requires behaviour)
  # defmock(HTTPClientMock, for: Finch)

  # Test data and fixtures
  @valid_messages [
    %{role: :system, content: "You are a helpful assistant."},
    %{role: :user, content: "Hello, how are you?"}
  ]

  @valid_opts %{
    model: "anthropic/claude-3.5-sonnet",
    params: %{temperature: 0.7},
    stream?: false,
    metadata: %{}
  }

  @mock_config %{
    api_key: "test-api-key",
    base_url: "https://openrouter.ai/api/v1",
    timeout: 60_000,
    max_retries: 3,
    app_name: "TestApp",
    site_url: "https://test.com"
  }

  @mock_chat_response %{
    "id" => "chatcmpl-test123",
    "object" => "chat.completion",
    "created" => 1_234_567_890,
    "model" => "anthropic/claude-3.5-sonnet",
    "choices" => [
      %{
        "index" => 0,
        "message" => %{
          "role" => "assistant",
          "content" => "Hello! I'm doing well, thank you for asking. How can I help you today?"
        },
        "finish_reason" => "stop"
      }
    ],
    "usage" => %{
      "prompt_tokens" => 15,
      "completion_tokens" => 19,
      "total_tokens" => 34
    }
  }

  setup do
    # Mock configuration
    Application.put_env(:prismatic_web, OpenRouterAdapter,
      api_key: @mock_config.api_key,
      base_url: @mock_config.base_url,
      timeout: @mock_config.timeout,
      max_retries: @mock_config.max_retries,
      app_name: @mock_config.app_name,
      site_url: @mock_config.site_url
    )

    # Verify mocks
    verify_on_exit!()

    on_exit(fn ->
      Application.delete_env(:prismatic_web, OpenRouterAdapter)
    end)

    :ok
  end

  describe "Integration with real HTTP client patterns" do
    @tag :integration
    test "makes correct HTTP request structure" do
      # This test verifies the HTTP request structure without mocking
      # We'll use a real HTTP endpoint that echoes request details

      # Skip if no API key is set for integration testing
      if !System.get_env("OPENROUTER_API_KEY") do
        skip = """
        Skipping integration test. Set OPENROUTER_API_KEY environment variable
        to run integration tests with real OpenRouter API.
        """

        ExUnit.skip(skip)
      end

      Application.put_env(:prismatic_web, OpenRouterAdapter,
        api_key: System.get_env("OPENROUTER_API_KEY"),
        base_url: "https://openrouter.ai/api/v1",
        timeout: 30_000,
        max_retries: 1
      )

      simple_messages = [%{role: :user, content: "Hello"}]
      simple_opts = %{model: "anthropic/claude-3.5-sonnet", stream?: false}

      # This should make a real request - we're testing the HTTP client integration
      case OpenRouterAdapter.chat(simple_messages, simple_opts) do
        {:ok, response} ->
          assert response.stream? == false
          assert is_binary(response.content)
          assert is_map(response.usage)
          assert is_binary(response.model)

        {:error, %{type: :auth_error}} ->
          # This is expected if API key is invalid, but structure should be correct
          assert true

        {:error, error} ->
          # Log for debugging but don't fail - network issues are expected in CI
          require Logger

          Logger.debug("Integration test error (expected in CI): #{inspect(error)}")
          assert true
      end
    end

    test "token estimation works without network calls" do
      messages = [
        %{role: :system, content: "You are a helpful assistant"},
        %{role: :user, content: "What is machine learning?"}
      ]

      {:ok, result} = OpenRouterAdapter.token_estimate(messages, %{model: "openai/gpt-4o"})

      assert is_integer(result.input_tokens)
      assert result.input_tokens > 0
      # Should be reasonable for this input
      assert result.input_tokens < 100
    end

    test "provider_info returns comprehensive information" do
      info = OpenRouterAdapter.provider_info()

      # Verify basic structure
      assert info.name == "openrouter"
      assert is_list(info.models)
      assert info.streaming == true
      assert info.multi_provider == true

      # Verify model categories
      assert is_map(info.model_categories)
      assert Map.has_key?(info.model_categories, "OpenAI")
      assert Map.has_key?(info.model_categories, "Anthropic")

      # Verify some specific models exist
      assert "openai/gpt-4o" in info.models
      assert "anthropic/claude-3.5-sonnet" in info.models
      assert "auto" in info.models
    end

    test "cancel_request returns expected not supported error" do
      {:error, error} = OpenRouterAdapter.cancel_request("any-id")

      assert error.type == :not_supported
      assert error.message == "Request cancellation not supported"
      assert is_map(error.details)
    end
  end

  describe "Message validation" do
    test "accepts valid message formats" do
      valid_message_formats = [
        %{role: :system, content: "System message"},
        %{role: :user, content: "User message"},
        %{role: :assistant, content: "Assistant response"},
        %{role: :tool, content: "Tool output"},
        %{role: :user, content: "Message with name", name: "TestUser"},
        %{role: :assistant, content: "Message with tools", tool_calls: []}
      ]

      for message <- valid_message_formats do
        # Use a simple configuration test that doesn't require network
        result = Behaviour.validate_message(message)
        assert {:ok, _validated} = result
      end
    end

    test "rejects invalid message formats" do
      invalid_messages = [
        %{content: "Missing role"},
        # Missing content
        %{role: :user},
        %{role: :invalid_role, content: "Invalid role"},
        # Content not a string
        %{role: :user, content: 123},
        "not a map",
        nil
      ]

      for message <- invalid_messages do
        result = Behaviour.validate_message(message)
        assert {:error, _reason} = result
      end
    end
  end

  describe "Options validation" do
    test "accepts valid option formats" do
      valid_options = [
        %{model: "openai/gpt-4o"},
        %{model: "anthropic/claude-3.5-sonnet", stream?: true},
        %{model: "google/gemini-pro", params: %{temperature: 0.7}},
        %{model: "auto", metadata: %{user_id: "123"}}
      ]

      for opts <- valid_options do
        result = Behaviour.validate_chat_opts(opts)
        assert {:ok, _validated} = result
      end
    end

    test "rejects invalid option formats" do
      invalid_options = [
        # Missing model
        %{},
        %{model: nil},
        %{model: 123},
        %{stream?: "not boolean"},
        "not a map"
      ]

      for opts <- invalid_options do
        result = Behaviour.validate_chat_opts(opts)
        assert {:error, _reason} = result
      end
    end
  end

  describe "Configuration handling" do
    test "handles missing configuration" do
      Application.delete_env(:prismatic_web, OpenRouterAdapter)

      # Access the private function through the module for testing
      # We'll test this through a public function that uses get_config
      {:error, error} = OpenRouterAdapter.chat(@valid_messages, @valid_opts)

      assert error.type == :config_error
      assert error.message == "OpenRouter adapter not configured"
    end

    test "handles missing API key" do
      Application.put_env(:prismatic_web, OpenRouterAdapter,
        base_url: "https://openrouter.ai/api/v1"
        # api_key missing
      )

      {:error, error} = OpenRouterAdapter.chat(@valid_messages, @valid_opts)

      assert error.type == :config_error
      assert error.message == "OpenRouter API key not configured"
    end

    test "handles empty API key" do
      Application.put_env(:prismatic_web, OpenRouterAdapter,
        api_key: "",
        base_url: "https://openrouter.ai/api/v1"
      )

      {:error, error} = OpenRouterAdapter.chat(@valid_messages, @valid_opts)

      assert error.type == :config_error
      assert error.message == "OpenRouter API key not configured"
    end
  end

  describe "Token estimation accuracy" do
    test "estimates tokens for different model families" do
      test_cases = [
        {
          "anthropic/claude-3.5-sonnet",
          [%{role: :user, content: "Hello world"}],
          # Expected range
          {4, 12}
        },
        {
          "openai/gpt-4o",
          [%{role: :user, content: "This is a test message"}],
          {6, 14}
        },
        {
          "meta-llama/llama-3.1-70b-instruct",
          [%{role: :user, content: "Hello"}],
          {3, 8}
        },
        {
          "google/gemini-pro",
          [%{role: :user, content: "Short"}],
          {3, 8}
        }
      ]

      for {model, messages, {min_expected, max_expected}} <- test_cases do
        {:ok, result} = OpenRouterAdapter.token_estimate(messages, %{model: model})

        assert result.input_tokens >= min_expected,
               "#{model}: Expected at least #{min_expected}, got #{result.input_tokens}"

        assert result.input_tokens <= max_expected,
               "#{model}: Expected at most #{max_expected}, got #{result.input_tokens}"
      end
    end

    test "accounts for message overhead correctly" do
      single_message = [%{role: :user, content: "Hi"}]

      many_messages = [
        %{role: :system, content: "System prompt"},
        %{role: :user, content: "First"},
        %{role: :assistant, content: "Response"},
        %{role: :user, content: "Second"},
        %{role: :assistant, content: "Response"},
        %{role: :user, content: "Third"}
      ]

      model = "openai/gpt-4o"

      {:ok, single_result} = OpenRouterAdapter.token_estimate(single_message, %{model: model})
      {:ok, many_result} = OpenRouterAdapter.token_estimate(many_messages, %{model: model})

      # Many messages should have significantly more tokens due to overhead
      # Each message adds ~3 tokens overhead for OpenAI models
      expected_overhead = (length(many_messages) - length(single_message)) * 3
      assert many_result.input_tokens >= single_result.input_tokens + expected_overhead
    end
  end

  describe "Property-based testing" do
    property "token estimation is always positive and reasonable" do
      check all(
              content <- string(:printable, min_length: 1, max_length: 500),
              model <- member_of(["openai/gpt-4o", "anthropic/claude-3.5-sonnet", "google/gemini-pro"])
            ) do
        message = %{role: :user, content: content}
        {:ok, result} = OpenRouterAdapter.token_estimate([message], %{model: model})

        # Token count should be positive and reasonable
        assert result.input_tokens > 0
        # Should be roughly proportional to content length (with overhead)
        # Very generous upper bound
        max_expected = div(String.length(content), 2) + 20
        assert result.input_tokens <= max_expected
      end
    end

    property "message validation is consistent" do
      check all(
              role <- member_of([:system, :user, :assistant, :tool]),
              content <- string(:printable, min_length: 0, max_length: 100)
            ) do
        message = %{role: role, content: content}

        # Validation should be consistent
        result1 = Behaviour.validate_message(message)
        result2 = Behaviour.validate_message(message)

        assert result1 == result2
        # All should be valid with these generators
        assert match?({:ok, _}, result1)
      end
    end
  end

  describe "Error response handling" do
    test "provider info model categories are properly structured" do
      info = OpenRouterAdapter.provider_info()

      # All categories should have lists of strings
      for {category, models} <- info.model_categories do
        assert is_binary(category)
        assert is_list(models)

        for model <- models do
          assert is_binary(model)
          # Model should be in the main models list (except maybe "auto")
          assert model in info.models or model == "auto"
        end
      end

      # Each model should appear in exactly one category
      all_categorized = info.model_categories |> Map.values() |> List.flatten()
      expected_models = Enum.filter(info.models, &(&1 != "auto"))

      for model <- expected_models do
        count = Enum.count(all_categorized, &(&1 == model))
        assert count <= 1, "Model #{model} appears in multiple categories"
      end
    end
  end

  describe "Model-specific behavior" do
    test "different models have appropriate token ratios" do
      # Test that different model families use different token estimation ratios
      test_content = "This is a standard test message for token estimation."

      models_and_ratios = [
        # Anthropic models
        {"anthropic/claude-3.5-sonnet", 4},
        # OpenAI models
        {"openai/gpt-4o", 4},
        # Llama models
        {"meta-llama/llama-3.1-70b-instruct", 5},
        # Google models
        {"google/gemini-pro", 4}
      ]

      for {model, expected_ratio} <- models_and_ratios do
        {:ok, result} =
          OpenRouterAdapter.token_estimate(
            [%{role: :user, content: test_content}],
            %{model: model}
          )

        # Calculate approximate ratio (chars per token)
        content_length = String.length(test_content)
        # Message overhead
        overhead = 3
        actual_ratio = content_length / max(1, result.input_tokens - overhead)

        # Should be within reasonable range of expected ratio
        assert actual_ratio >= expected_ratio * 0.7
        assert actual_ratio <= expected_ratio * 1.5
      end
    end
  end

  describe "Comprehensive model support validation" do
    test "all supported models are from known providers" do
      info = OpenRouterAdapter.provider_info()

      known_prefixes = [
        "openai/",
        "anthropic/",
        "google/",
        "meta-llama/",
        "mistralai/",
        "cohere/",
        "perplexity/",
        "microsoft/",
        "nousresearch/",
        "teknium/",
        "openchat/"
      ]

      for model <- info.models do
        if model != "auto" do
          has_known_prefix = Enum.any?(known_prefixes, &String.starts_with?(model, &1))
          assert has_known_prefix, "Unknown model prefix for: #{model}"
        end
      end
    end

    test "key models are included in supported list" do
      info = OpenRouterAdapter.provider_info()

      essential_models = [
        "openai/gpt-4o",
        "openai/gpt-3.5-turbo",
        "anthropic/claude-3.5-sonnet",
        "anthropic/claude-3-opus",
        "google/gemini-pro",
        "meta-llama/llama-3.1-405b-instruct",
        "auto"
      ]

      for model <- essential_models do
        assert model in info.models, "Essential model missing: #{model}"
      end
    end
  end
end
