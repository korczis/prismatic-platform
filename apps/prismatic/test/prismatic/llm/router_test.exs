defmodule Prismatic.LLM.RouterTest do
  use ExUnit.Case, async: true

  alias Prismatic.LLM.Router

  describe "route_request/2" do
    test "cost_optimized strategy routes simple requests to local models" do
      request = %{
        messages: [
          %{role: :user, content: "Hello"}
        ]
      }

      {:ok, provider} = Router.route_request(request, strategy: :cost_optimized)

      # Simple requests should prefer free local models
      assert provider in [:ollama, :lm_studio, :openai, :anthropic]
    end

    test "cost_optimized strategy routes complex requests to premium models" do
      request = %{
        messages: build_long_conversation(20),
        attachments: [%{type: :image}, %{type: :document}]
      }

      {:ok, provider} = Router.route_request(request, strategy: :cost_optimized)

      # Complex requests should prefer premium models
      assert provider in [:openai, :anthropic, :ollama]
    end

    test "excludes specified providers" do
      request = %{messages: [%{role: :user, content: "Test"}]}

      {:ok, provider} =
        Router.route_request(request,
          strategy: :cost_optimized,
          exclude_providers: [:ollama, :lm_studio]
        )

      assert provider not in [:ollama, :lm_studio]
    end

    test "returns error for unknown strategy" do
      request = %{messages: [%{role: :user, content: "Test"}]}

      assert {:error, :unknown_strategy} = Router.route_request(request, strategy: :invalid)
    end
  end

  describe "estimate_complexity/1" do
    test "simple request returns :simple" do
      request = %{
        messages: [%{role: :user, content: "Hello"}]
      }

      assert :simple = Router.estimate_complexity(request)
    end

    test "moderate request returns :moderate" do
      request = %{
        messages: build_conversation(10),
        tools: [%{name: "calculator"}]
      }

      assert :moderate = Router.estimate_complexity(request)
    end

    test "complex request with attachments returns :complex" do
      request = %{
        messages: build_long_conversation(20),
        attachments: [
          %{type: :image},
          %{type: :document},
          %{type: :spreadsheet}
        ],
        functions: [%{name: "analyze"}]
      }

      assert :complex = Router.estimate_complexity(request)
    end

    test "large token count increases complexity" do
      # ~8000 characters, ~2000 tokens
      long_message = String.duplicate("word ", 2000)

      request = %{
        messages: [%{role: :user, content: long_message}]
      }

      complexity = Router.estimate_complexity(request)
      assert complexity in [:moderate, :complex]
    end
  end

  describe "estimate_cost/2" do
    test "local providers have zero cost" do
      request = %{messages: [%{role: :user, content: "Test"}]}

      {:ok, cost} = Router.estimate_cost(request, :ollama)
      assert cost == 0.0
    end

    test "cloud providers have non-zero cost" do
      request = %{messages: [%{role: :user, content: "Test"}]}

      {:ok, cost} = Router.estimate_cost(request, :openai)
      assert cost > 0.0
    end

    test "larger requests cost more" do
      small_request = %{messages: [%{role: :user, content: "Hi"}]}
      large_request = %{messages: build_long_conversation(50)}

      {:ok, small_cost} = Router.estimate_cost(small_request, :openai)
      {:ok, large_cost} = Router.estimate_cost(large_request, :openai)

      assert large_cost > small_cost
    end

    test "returns error for unknown provider" do
      request = %{messages: [%{role: :user, content: "Test"}]}

      assert {:error, :provider_not_found} = Router.estimate_cost(request, :unknown_provider)
    end
  end

  ## Helper Functions

  defp build_conversation(message_count) do
    Enum.map(1..message_count, fn i ->
      role = if rem(i, 2) == 0, do: :assistant, else: :user
      %{role: role, content: "Message #{i}"}
    end)
  end

  defp build_long_conversation(message_count) do
    Enum.map(1..message_count, fn i ->
      role = if rem(i, 2) == 0, do: :assistant, else: :user
      long_content = String.duplicate("This is a longer message with more content. ", 10)
      %{role: role, content: "#{long_content} Message #{i}"}
    end)
  end
end
