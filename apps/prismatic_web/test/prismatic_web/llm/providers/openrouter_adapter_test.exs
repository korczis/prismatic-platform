defmodule PrismaticWeb.LLM.Providers.OpenRouterAdapterTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  import ExUnit.CaptureLog
  import Tesla.Mock

  alias PrismaticWeb.LLM.Providers.Behaviour
  alias PrismaticWeb.LLM.Providers.OpenRouterAdapter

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

  @mock_models_response %{
    "data" => [
      %{
        "id" => "anthropic/claude-3.5-sonnet",
        "name" => "Anthropic: Claude 3.5 Sonnet",
        "context_length" => 200_000,
        "pricing" => %{
          "prompt" => "0.000003",
          "completion" => "0.000015"
        },
        "top_provider" => %{
          "context_length" => 200_000,
          "max_completion_tokens" => 8192
        }
      },
      %{
        "id" => "openai/gpt-4o",
        "name" => "OpenAI: GPT-4 Omni",
        "context_length" => 128_000,
        "pricing" => %{
          "prompt" => "0.000005",
          "completion" => "0.000015"
        },
        "top_provider" => %{
          "context_length" => 128_000,
          "max_completion_tokens" => 4096
        }
      }
    ]
  }

  @mock_error_response %{
    "error" => %{
      "message" => "Invalid API key",
      "type" => "authentication_error",
      "code" => "invalid_api_key"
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

    on_exit(fn ->
      Application.delete_env(:prismatic_web, OpenRouterAdapter)
    end)

    :ok
  end

  describe "chat/2 - non-streaming" do
    test "returns successful response for valid input" do
      mock_fn = fn
        %{method: :post, url: "https://openrouter.ai/api/v1/chat/completions"} = env ->
          assert_valid_request_headers(env.headers)
          assert_valid_chat_request_body(env.body, false)

          {:ok,
           %Tesla.Env{
             status: 200,
             body: Jason.encode!(@mock_chat_response),
             headers: [{"content-type", "application/json"}]
           }}
      end

      mock(mock_fn)

      {:ok, response} = OpenRouterAdapter.chat(@valid_messages, @valid_opts)

      assert response.stream? == false
      assert response.content == "Hello! I'm doing well, thank you for asking. How can I help you today?"
      assert response.chunks == nil
      assert response.usage == %{input_tokens: 15, output_tokens: 19}
      assert response.model == "anthropic/claude-3.5-sonnet"
    end

    test "handles API errors gracefully" do
      mock(fn
        %{method: :post, url: "https://openrouter.ai/api/v1/chat/completions"} ->
          {:ok,
           %Tesla.Env{
             status: 401,
             body: Jason.encode!(@mock_error_response)
           }}
      end)

      {:error, error} = OpenRouterAdapter.chat(@valid_messages, @valid_opts)

      assert error.type == :auth_error
      assert error.message == "Invalid API key"
      assert error.details["type"] == "authentication_error"
    end

    test "handles network errors" do
      mock(fn
        %{method: :post, url: "https://openrouter.ai/api/v1/chat/completions"} ->
          {:error, :timeout}
      end)

      {:error, error} = OpenRouterAdapter.chat(@valid_messages, @valid_opts)

      assert error.type == :network_error
      assert error.message =~ "Request failed"
    end

    test "validates messages format" do
      invalid_messages = [%{invalid: "message"}]

      {:error, error} = OpenRouterAdapter.chat(invalid_messages, @valid_opts)

      assert error.type == :validation_error
      assert error.message == "Invalid message format"
    end

    test "validates options format" do
      # Missing required model
      invalid_opts = %{stream?: false}

      {:error, error} = OpenRouterAdapter.chat(@valid_messages, invalid_opts)

      assert error.type == :validation_error
      assert error.message == "Invalid chat options - model is required"
    end

    test "includes OpenRouter-specific headers" do
      expected_headers_check = fn headers ->
        header_map = Map.new(headers)

        assert header_map["authorization"] == "Bearer #{@mock_config.api_key}"
        assert header_map["content-type"] == "application/json"
        assert header_map["x-title"] == @mock_config.app_name
        assert header_map["http-referer"] == @mock_config.site_url
        assert header_map["user-agent"] =~ "PrismaticPlatform"
      end

      mock(fn
        %{method: :post, headers: headers} ->
          expected_headers_check.(headers)

          {:ok,
           %Tesla.Env{
             status: 200,
             body: Jason.encode!(@mock_chat_response)
           }}
      end)

      {:ok, _} = OpenRouterAdapter.chat(@valid_messages, @valid_opts)
    end

    test "supports custom parameters and OpenRouter features" do
      custom_opts = %{
        model: "anthropic/claude-3.5-sonnet",
        params: %{
          temperature: 0.8,
          max_tokens: 1000,
          top_p: 0.9,
          route: "fastest",
          fallback_models: ["openai/gpt-4o", "google/gemini-pro"]
        },
        stream?: false
      }

      mock(fn
        %{method: :post, body: body} ->
          request = Jason.decode!(body)

          assert request["temperature"] == 0.8
          assert request["max_tokens"] == 1000
          assert request["top_p"] == 0.9
          assert request["route"] == "fastest"

          assert request["models"] == [
                   "anthropic/claude-3.5-sonnet",
                   "openai/gpt-4o",
                   "google/gemini-pro"
                 ]

          {:ok,
           %Tesla.Env{
             status: 200,
             body: Jason.encode!(@mock_chat_response)
           }}
      end)

      {:ok, _} = OpenRouterAdapter.chat(@valid_messages, custom_opts)
    end

    test "handles rate limiting with exponential backoff" do
      call_count = Agent.start_link(fn -> 0 end)

      mock(fn
        %{method: :post} ->
          Agent.update(call_count, &(&1 + 1))
          current_count = Agent.get(call_count, & &1)

          if current_count < 3 do
            {:ok,
             %Tesla.Env{
               status: 429,
               body: Jason.encode!(%{"error" => %{"message" => "Rate limit exceeded"}})
             }}
          else
            {:ok,
             %Tesla.Env{
               status: 200,
               body: Jason.encode!(@mock_chat_response)
             }}
          end
      end)

      start_time = System.monotonic_time(:millisecond)
      {:ok, _} = OpenRouterAdapter.chat(@valid_messages, @valid_opts)
      elapsed = System.monotonic_time(:millisecond) - start_time

      # Should have waited for exponential backoff (at least 1s + 2s = 3s)
      assert elapsed > 3000

      Agent.stop(call_count)
    end
  end

  describe "chat/2 - streaming" do
    test "returns streaming response" do
      streaming_opts = Map.put(@valid_opts, :stream?, true)

      mock_streaming_data = [
        ~s(data: {"choices":[{"delta":{"content":"Hello"}}]}\n\n),
        ~s(data: {"choices":[{"delta":{"content":" there!"}}]}\n\n),
        "data: [DONE]\n\n"
      ]

      mock(fn
        %{method: :post, url: "https://openrouter.ai/api/v1/chat/completions"} = env ->
          assert_valid_request_headers(env.headers)
          assert_valid_chat_request_body(env.body, true)

          # Mock streaming response
          {:ok,
           %Tesla.Env{
             status: 200,
             body: Enum.join(mock_streaming_data),
             headers: [{"content-type", "text/event-stream"}]
           }}
      end)

      {:ok, response} = OpenRouterAdapter.chat(@valid_messages, streaming_opts)

      assert response.stream? == true
      assert response.content == nil
      assert response.chunks
      assert response.model == streaming_opts.model

      # Test streaming chunks
      chunks = Enum.to_list(response.chunks)
      assert "Hello" in chunks
      assert " there!" in chunks
    end
  end

  describe "token_estimate/2" do
    test "estimates tokens correctly for different models" do
      test_cases = [
        %{
          model: "anthropic/claude-3.5-sonnet",
          messages: [%{role: :user, content: "Hello world"}],
          # Should be around 8-10 tokens
          expected_range: {5, 15}
        },
        %{
          model: "openai/gpt-4o",
          messages: [%{role: :user, content: "This is a longer message with more words"}],
          # Should be around 18-20 tokens
          expected_range: {15, 25}
        },
        %{
          model: "meta-llama/llama-3.1-70b-instruct",
          messages: [%{role: :user, content: "Hello"}],
          # Should be around 5-6 tokens
          expected_range: {3, 8}
        }
      ]

      for test_case <- test_cases do
        {:ok, result} = OpenRouterAdapter.token_estimate(test_case.messages, %{model: test_case.model})
        {min_tokens, max_tokens} = test_case.expected_range

        assert result.input_tokens >= min_tokens
        assert result.input_tokens <= max_tokens
      end
    end

    test "includes message overhead in estimation" do
      single_message = [%{role: :user, content: "Hi"}]

      multiple_messages = [
        %{role: :system, content: "You are helpful"},
        %{role: :user, content: "Hi"},
        %{role: :assistant, content: "Hello"},
        %{role: :user, content: "Thanks"}
      ]

      {:ok, single_result} = OpenRouterAdapter.token_estimate(single_message, %{model: "openai/gpt-4o"})
      {:ok, multiple_result} = OpenRouterAdapter.token_estimate(multiple_messages, %{model: "openai/gpt-4o"})

      # Multiple messages should have significantly higher token count due to overhead
      # 3 extra messages * 3 overhead each
      assert multiple_result.input_tokens > single_result.input_tokens + 6
    end
  end

  describe "cancel_request/1" do
    test "returns not supported error" do
      {:error, error} = OpenRouterAdapter.cancel_request("test-request-id")

      assert error.type == :not_supported
      assert error.message == "Request cancellation not supported"
    end
  end

  describe "provider_info/0" do
    test "returns correct provider information" do
      info = OpenRouterAdapter.provider_info()

      assert info.name == "openrouter"
      assert info.streaming == true
      assert info.function_calling == true
      assert info.multi_provider == true
      assert info.auto_selection == true
      assert info.max_context == 2_000_000

      # Test model categories
      assert is_list(info.model_categories["OpenAI"])
      assert is_list(info.model_categories["Anthropic"])
      assert is_list(info.model_categories["Google"])
      assert is_list(info.model_categories["Meta"])

      # Test that auto is in Other category
      assert "auto" in info.model_categories["Other"]

      # Verify some key models
      assert "openai/gpt-4o" in info.models
      assert "anthropic/claude-3.5-sonnet" in info.models
      assert "google/gemini-pro" in info.models
      assert "meta-llama/llama-3.1-405b-instruct" in info.models
    end
  end

  describe "list_models/0" do
    test "returns list of available models" do
      mock(fn
        %{method: :get, url: "https://openrouter.ai/api/v1/models"} ->
          {:ok,
           %Tesla.Env{
             status: 200,
             body: Jason.encode!(@mock_models_response),
             headers: [{"content-type", "application/json"}]
           }}
      end)

      {:ok, models} = OpenRouterAdapter.list_models()

      assert length(models) == 2
      assert List.first(models)["id"] == "anthropic/claude-3.5-sonnet"
      assert List.first(models)["context_length"] == 200_000
    end

    test "handles API errors when listing models" do
      mock(fn
        %{method: :get, url: "https://openrouter.ai/api/v1/models"} ->
          {:ok,
           %Tesla.Env{
             status: 401,
             body: Jason.encode!(@mock_error_response)
           }}
      end)

      {:error, error} = OpenRouterAdapter.list_models()

      assert error.type == :auth_error
      assert error.message == "Invalid API key"
    end
  end

  describe "get_model_info/1" do
    test "returns specific model information" do
      mock(fn
        %{method: :get, url: "https://openrouter.ai/api/v1/models"} ->
          {:ok,
           %Tesla.Env{
             status: 200,
             body: Jason.encode!(@mock_models_response)
           }}
      end)

      {:ok, model_info} = OpenRouterAdapter.get_model_info("anthropic/claude-3.5-sonnet")

      assert model_info["id"] == "anthropic/claude-3.5-sonnet"
      assert model_info["name"] == "Anthropic: Claude 3.5 Sonnet"
      assert model_info["context_length"] == 200_000
    end

    test "returns error for unknown model" do
      mock(fn
        %{method: :get, url: "https://openrouter.ai/api/v1/models"} ->
          {:ok,
           %Tesla.Env{
             status: 200,
             body: Jason.encode!(@mock_models_response)
           }}
      end)

      {:error, error} = OpenRouterAdapter.get_model_info("unknown/model")

      assert error.type == :model_error
      assert error.message == "Model not found: unknown/model"
    end
  end

  describe "error handling and edge cases" do
    test "handles missing configuration gracefully" do
      Application.delete_env(:prismatic_web, OpenRouterAdapter)

      {:error, error} = OpenRouterAdapter.chat(@valid_messages, @valid_opts)

      assert error.type == :config_error
      assert error.message == "OpenRouter adapter not configured"
    end

    test "handles missing API key" do
      Application.put_env(:prismatic_web, OpenRouterAdapter, api_key: nil)

      {:error, error} = OpenRouterAdapter.chat(@valid_messages, @valid_opts)

      assert error.type == :config_error
      assert error.message == "OpenRouter API key not configured"
    end

    test "handles empty API key" do
      Application.put_env(:prismatic_web, OpenRouterAdapter, api_key: "")

      {:error, error} = OpenRouterAdapter.chat(@valid_messages, @valid_opts)

      assert error.type == :config_error
      assert error.message == "OpenRouter API key not configured"
    end

    test "handles malformed JSON response" do
      mock(fn
        %{method: :post} ->
          {:ok,
           %Tesla.Env{
             status: 200,
             body: "{invalid json"
           }}
      end)

      {:error, error} = OpenRouterAdapter.chat(@valid_messages, @valid_opts)

      assert error.type == :parse_error
      assert error.message =~ "Failed to parse response"
    end

    test "handles server errors with retry" do
      call_count = Agent.start_link(fn -> 0 end)

      mock(fn
        %{method: :post} ->
          Agent.update(call_count, &(&1 + 1))
          current_count = Agent.get(call_count, & &1)

          if current_count <= 2 do
            {:ok, %Tesla.Env{status: 500, body: "Internal Server Error"}}
          else
            {:ok,
             %Tesla.Env{
               status: 200,
               body: Jason.encode!(@mock_chat_response)
             }}
          end
      end)

      {:ok, _} = OpenRouterAdapter.chat(@valid_messages, @valid_opts)

      final_count = Agent.get(call_count, & &1)
      # 2 retries + 1 success
      assert final_count == 3

      Agent.stop(call_count)
    end

    test "fails after max retries" do
      mock(fn
        %{method: :post} ->
          {:ok, %Tesla.Env{status: 500, body: "Internal Server Error"}}
      end)

      {:error, error} = OpenRouterAdapter.chat(@valid_messages, @valid_opts)

      assert error == :max_retries_exceeded
    end

    test "logs appropriate debug messages" do
      mock(fn
        %{method: :post} ->
          {:ok,
           %Tesla.Env{
             status: 200,
             body: Jason.encode!(@mock_chat_response)
           }}
      end)

      log_output =
        capture_log(fn ->
          {:ok, _} = OpenRouterAdapter.token_estimate(@valid_messages, @valid_opts)
        end)

      assert log_output =~ "Token estimate for anthropic/claude-3.5-sonnet"
    end
  end

  describe "property-based testing" do
    property "handles various message combinations" do
      check all(
              roles <- list_of(member_of([:system, :user, :assistant, :tool]), min_length: 1, max_length: 10),
              contents <- list_of(string(:printable), min_length: 1, max_length: 10)
            ) do
        messages =
          Enum.zip_with(roles, contents, fn role, content ->
            %{role: role, content: content}
          end)

        # Mock successful response for any valid input
        mock(fn
          %{method: :post} ->
            {:ok,
             %Tesla.Env{
               status: 200,
               body: Jason.encode!(@mock_chat_response)
             }}
        end)

        # Should either succeed or fail with validation error (not crash)
        result = OpenRouterAdapter.chat(messages, @valid_opts)

        assert match?({:ok, _}, result) or match?({:error, %{type: :validation_error}}, result)
      end
    end

    property "token estimation scales with content length" do
      check all(
              content <- string(:printable, min_length: 1, max_length: 1000),
              model <- member_of(["openai/gpt-4o", "anthropic/claude-3.5-sonnet", "google/gemini-pro"])
            ) do
        message = %{role: :user, content: content}
        {:ok, result} = OpenRouterAdapter.token_estimate([message], %{model: model})

        # Token count should be roughly proportional to content length
        # Rough estimation
        expected_tokens = div(String.length(content), 4) + 3
        assert result.input_tokens > 0
        # Allow for variation
        assert result.input_tokens <= expected_tokens * 2
      end
    end
  end

  # Helper functions for test assertions

  defp assert_valid_request_headers(headers) do
    header_map = headers |> Map.new() |> Map.new(fn {k, v} -> {String.downcase(k), v} end)

    assert header_map["authorization"] == "Bearer #{@mock_config.api_key}"
    assert header_map["content-type"] == "application/json"
    assert header_map["accept"] == "application/json"
    assert header_map["user-agent"] =~ "PrismaticPlatform"
  end

  defp assert_valid_chat_request_body(body, stream?) do
    request = Jason.decode!(body)

    assert request["model"] == @valid_opts.model
    assert request["stream"] == stream?
    assert is_list(request["messages"])
    assert length(request["messages"]) == 2

    first_message = List.first(request["messages"])
    assert first_message["role"] == "system"
    assert first_message["content"] == "You are a helpful assistant."
  end
end
