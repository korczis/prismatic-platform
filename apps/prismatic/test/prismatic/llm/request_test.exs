defmodule Prismatic.LLM.RequestTest do
  use ExUnit.Case, async: true

  alias Prismatic.LLM.Request

  describe "new/3" do
    test "creates a request with generated ID and timestamp" do
      req = Request.new(:chat, "Hello world")

      assert %Request{} = req
      assert req.type == :chat
      assert req.prompt == "Hello world"
      assert is_binary(req.id)
      assert String.length(req.id) > 0
      assert is_integer(req.created_at)
      assert req.created_at != 0
    end

    test "generates unique IDs for each request" do
      req1 = Request.new(:chat, "prompt 1")
      req2 = Request.new(:chat, "prompt 2")

      assert req1.id != req2.id
    end

    test "sets default values correctly" do
      req = Request.new(:chat, "test")

      assert req.stream == false
      assert req.metadata == %{}
      assert req.messages == nil
      assert req.system == nil
      assert req.model == nil
      assert req.provider == nil
      assert req.task_profile == nil
      assert req.temperature == nil
      assert req.max_tokens == nil
      assert req.top_p == nil
      assert req.stop == nil
      assert req.timeout == nil
    end

    test "accepts system option" do
      req = Request.new(:chat, "Hello", system: "You are helpful")

      assert req.system == "You are helpful"
    end

    test "accepts all keyword options" do
      req =
        Request.new(:chat, "test",
          system: "sys",
          messages: [%{role: "user", content: "hi"}],
          model: "gpt-4",
          provider: :openai,
          task_profile: :review,
          temperature: 0.7,
          max_tokens: 1024,
          top_p: 0.9,
          stop: ["END"],
          stream: true,
          timeout: 30_000,
          metadata: %{source: "test"}
        )

      assert req.system == "sys"
      assert req.messages == [%{role: "user", content: "hi"}]
      assert req.model == "gpt-4"
      assert req.provider == :openai
      assert req.task_profile == :review
      assert req.temperature == 0.7
      assert req.max_tokens == 1024
      assert req.top_p == 0.9
      assert req.stop == ["END"]
      assert req.stream == true
      assert req.timeout == 30_000
      assert req.metadata == %{source: "test"}
    end

    test "supports different request types" do
      for type <- [:chat, :stream, :embed, :complete, :list_models, :health_check] do
        req = Request.new(type, "test")
        assert req.type == type
      end
    end

    test "allows nil prompt" do
      req = Request.new(:list_models)

      assert req.prompt == nil
      assert req.type == :list_models
    end
  end

  describe "to_messages/1" do
    test "builds messages from prompt and system" do
      req = Request.new(:chat, "What is Elixir?", system: "You are a tutor")

      messages = Request.to_messages(req)

      assert messages == [
               %{role: "system", content: "You are a tutor"},
               %{role: "user", content: "What is Elixir?"}
             ]
    end

    test "builds messages from prompt only when no system" do
      req = Request.new(:chat, "Hello")

      messages = Request.to_messages(req)

      assert messages == [%{role: "user", content: "Hello"}]
    end

    test "returns empty list when no prompt and no system" do
      req = Request.new(:list_models)

      messages = Request.to_messages(req)

      assert messages == []
    end

    test "returns system only when no prompt but system given" do
      req = Request.new(:chat, nil, system: "Be concise")

      messages = Request.to_messages(req)

      assert messages == [%{role: "system", content: "Be concise"}]
    end

    test "uses pre-built messages when provided" do
      custom_messages = [
        %{role: "system", content: "Custom system"},
        %{role: "user", content: "First message"},
        %{role: "assistant", content: "First reply"},
        %{role: "user", content: "Second message"}
      ]

      req =
        Request.new(:chat, "ignored prompt",
          messages: custom_messages,
          system: "ignored system"
        )

      messages = Request.to_messages(req)

      assert messages == custom_messages
    end
  end

  describe "estimate_tokens/1" do
    test "returns approximate token count based on character length" do
      req = Request.new(:chat, String.duplicate("abcd", 100))

      tokens = Request.estimate_tokens(req)

      # 400 chars / 4 = 100 tokens
      assert tokens == 100
    end

    test "includes system prompt in token count" do
      req = Request.new(:chat, String.duplicate("a", 40), system: String.duplicate("b", 40))

      tokens = Request.estimate_tokens(req)

      # (40 + 1 space + 40) / 4 = 20 (with integer division)
      assert tokens > 0
      assert is_integer(tokens)
    end

    test "returns zero for empty request" do
      req = Request.new(:list_models)

      tokens = Request.estimate_tokens(req)

      assert tokens == 0
    end

    test "handles request with messages" do
      req =
        Request.new(:chat, nil,
          messages: [
            %{role: "user", content: String.duplicate("x", 80)},
            %{role: "assistant", content: String.duplicate("y", 80)}
          ]
        )

      tokens = Request.estimate_tokens(req)

      # 80 + 80 = 160 chars in messages, plus separator
      assert tokens >= 40
    end
  end
end
