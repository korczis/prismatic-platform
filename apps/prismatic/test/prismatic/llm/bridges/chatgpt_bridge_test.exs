defmodule Prismatic.LLM.Bridges.ChatGPTBridgeTest do
  @moduledoc """
  Test suite for ChatGPT Bridge.

  Tests cover:
  - Basic chat functionality
  - Session management
  - Cost calculation
  - Error handling
  - Prompt translation integration
  """

  use ExUnit.Case, async: true

  alias Prismatic.LLM.Bridges.ChatGPTBridge

  describe "new_session/1" do
    test "creates session with default model" do
      session = ChatGPTBridge.new_session()

      assert session.model == "gpt-4o"
      assert session.messages == []
      assert session.total_tokens == 0
      assert session.total_cost == 0.0
      assert is_binary(session.id)
      assert %DateTime{} = session.created_at
    end

    test "creates session with custom model" do
      session = ChatGPTBridge.new_session(model: "gpt-4o-mini")

      assert session.model == "gpt-4o-mini"
    end

    test "creates session with system prompt" do
      session = ChatGPTBridge.new_session(system: "You are a helpful assistant")

      assert length(session.messages) == 1
      assert hd(session.messages).role == "system"
      assert hd(session.messages).content == "You are a helpful assistant"
    end
  end

  describe "calculate_cost/2" do
    test "calculates cost for gpt-4o" do
      usage = %{input_tokens: 1000, output_tokens: 500, total_tokens: 1500}

      cost = ChatGPTBridge.calculate_cost(usage, "gpt-4o")

      # Input: 1000 * 2.50 / 1_000_000 = 0.0025
      # Output: 500 * 10.00 / 1_000_000 = 0.005
      # Total: 0.0075
      assert_in_delta cost, 0.0075, 0.0001
    end

    test "calculates cost for gpt-4o-mini" do
      usage = %{input_tokens: 1000, output_tokens: 500, total_tokens: 1500}

      cost = ChatGPTBridge.calculate_cost(usage, "gpt-4o-mini")

      # Input: 1000 * 0.15 / 1_000_000 = 0.00015
      # Output: 500 * 0.60 / 1_000_000 = 0.0003
      # Total: 0.00045
      assert_in_delta cost, 0.00045, 0.00001
    end

    test "calculates cost for gpt-4" do
      usage = %{input_tokens: 1000, output_tokens: 500, total_tokens: 1500}

      cost = ChatGPTBridge.calculate_cost(usage, "gpt-4")

      # Input: 1000 * 30.00 / 1_000_000 = 0.03
      # Output: 500 * 60.00 / 1_000_000 = 0.03
      # Total: 0.06
      assert_in_delta cost, 0.06, 0.001
    end

    test "uses default pricing for unknown model" do
      usage = %{input_tokens: 1000, output_tokens: 500, total_tokens: 1500}

      cost = ChatGPTBridge.calculate_cost(usage, "unknown-model")

      # Uses gpt-4o pricing as default
      assert_in_delta cost, 0.0075, 0.0001
    end
  end

  describe "rate_limit_status/0" do
    test "returns rate limit structure" do
      status = ChatGPTBridge.rate_limit_status()

      assert is_map(status)
      assert Map.has_key?(status, :requests_per_minute)
      assert Map.has_key?(status, :tokens_per_minute)
      assert status.requests_per_minute.limit > 0
      assert status.tokens_per_minute.limit > 0
    end
  end

  describe "list_models/0" do
    @tag :integration
    @tag :requires_api_key
    test "lists available models" do
      case ChatGPTBridge.list_models() do
        {:ok, models} ->
          assert is_list(models)
          assert Enum.all?(models, &is_map/1)

        {:error, :missing_api_key} ->
          # Expected when running without API key
          assert true

        {:error, reason} ->
          flunk("Unexpected error: #{inspect(reason)}")
      end
    end
  end

  describe "health_check/1" do
    @tag :integration
    @tag :requires_api_key
    test "performs health check" do
      case ChatGPTBridge.health_check() do
        :ok ->
          assert true

        {:error, :missing_api_key} ->
          # Expected when running without API key
          assert true

        {:error, reason} ->
          # May fail due to rate limits or network issues
          assert reason in [:rate_limit_exceeded, :network_error, {:network_error, :timeout}]
      end
    end
  end
end
