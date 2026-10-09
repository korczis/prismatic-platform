defmodule PrismaticOllama.ChatTest do
  use ExUnit.Case, async: true

  alias PrismaticOllama.Chat

  doctest PrismaticOllama.Chat

  # ── chat/2 ───────────────────────────────────────────────────────────

  describe "chat/2" do
    test "returns {:ok, response} with content from mock" do
      {:ok, response} = Chat.chat("Hello")
      assert response.content == "Hello! I'm a local AI assistant."
    end

    test "returns model name in response" do
      {:ok, response} = Chat.chat("Hello")
      assert response.model == "qwen2.5-coder:7b"
    end

    test "returns latency_ms as non-negative integer" do
      {:ok, response} = Chat.chat("Hello")
      assert is_integer(response.latency_ms)
      assert response.latency_ms >= 0
    end

    test "includes context from response" do
      {:ok, response} = Chat.chat("Hello")
      assert response.context == [1, 2, 3]
    end

    test "includes eval_count from response" do
      {:ok, response} = Chat.chat("Hello")
      assert response.eval_count == 42
    end

    test "includes eval_duration from response" do
      {:ok, response} = Chat.chat("Hello")
      assert response.eval_duration == 500_000_000
    end

    test "accepts :model option" do
      {:ok, response} = Chat.chat("Hello", model: "llama3")
      assert response.model == "llama3"
    end

    test "accepts :system option without error" do
      {:ok, response} = Chat.chat("Hello", system: "Be concise")
      assert is_binary(response.content)
    end

    test "accepts :temperature option without error" do
      {:ok, response} = Chat.chat("Hello", temperature: 0.2)
      assert is_binary(response.content)
    end

    test "accepts :context option without error" do
      {:ok, response} = Chat.chat("Hello", context: [10, 20, 30])
      assert is_binary(response.content)
    end

    test "accepts multiple options combined" do
      {:ok, response} =
        Chat.chat("Hello",
          model: "llama3",
          system: "You are helpful",
          temperature: 0.5,
          context: [1, 2]
        )

      assert response.model == "llama3"
      assert is_binary(response.content)
    end

    test "raises FunctionClauseError for non-binary prompt" do
      assert_raise FunctionClauseError, fn ->
        Chat.chat(123)
      end
    end

    test "returns {:error, reason} when HTTP client returns error" do
      {:error, reason} = Chat.chat("Hello", model: "__error__")
      assert reason == "mock_error"
    end

    test "returns {:error, {:unexpected_response, _}} for unexpected response format" do
      {:error, {:unexpected_response, unexpected}} =
        Chat.chat("Hello", model: "__unexpected__")

      assert is_map(unexpected)
      assert Map.has_key?(unexpected, "wrong_key")
    end
  end

  # ── generate/2 ───────────────────────────────────────────────────────

  describe "generate/2" do
    test "returns {:ok, response} with text field" do
      {:ok, response} = Chat.generate("Once upon a time")
      assert response.text == "Generated text response from local model."
    end

    test "returns model name in response" do
      {:ok, response} = Chat.generate("Once upon a time")
      assert response.model == "qwen2.5-coder:7b"
    end

    test "returns latency_ms as non-negative integer" do
      {:ok, response} = Chat.generate("Hello")
      assert is_integer(response.latency_ms)
      assert response.latency_ms >= 0
    end

    test "includes context from response" do
      {:ok, response} = Chat.generate("Hello")
      assert response.context == [1, 2, 3]
    end

    test "includes eval_count and eval_duration" do
      {:ok, response} = Chat.generate("Hello")
      assert response.eval_count == 35
      assert response.eval_duration == 400_000_000
    end

    test "accepts :model option" do
      {:ok, response} = Chat.generate("Hello", model: "llama3")
      assert response.model == "llama3"
    end

    test "accepts :temperature option without error" do
      {:ok, response} = Chat.generate("Hello", temperature: 1.5)
      assert is_binary(response.text)
    end

    test "raises FunctionClauseError for non-binary prompt" do
      assert_raise FunctionClauseError, fn ->
        Chat.generate(nil)
      end
    end

    test "returns {:error, reason} when HTTP client returns error" do
      {:error, reason} = Chat.generate("Hello", model: "__error__")
      assert reason == "mock_error"
    end

    test "returns {:error, {:unexpected_response, _}} for unexpected response format" do
      {:error, {:unexpected_response, unexpected}} =
        Chat.generate("Hello", model: "__unexpected__")

      assert is_map(unexpected)
      assert Map.has_key?(unexpected, "wrong_key")
    end
  end

  # ── build_chat_body/3: temperature precedence ───────────────────────

  describe "build_chat_body/3 temperature precedence" do
    test "explicit :temperature wins over options.temperature (atom key)" do
      body = Chat.build_chat_body("hi", "m", temperature: 0.1, options: %{temperature: 0.9})
      assert body.options == %{temperature: 0.1}
    end

    test "explicit :temperature replaces a string-keyed options temperature" do
      body = Chat.build_chat_body("hi", "m", temperature: 0.2, options: %{"temperature" => 0.9})
      assert body.options == %{temperature: 0.2}
    end

    test "options.temperature is kept when no explicit :temperature is given" do
      assert Chat.build_chat_body("hi", "m", options: %{temperature: 0.9}).options ==
               %{temperature: 0.9}

      assert Chat.build_chat_body("hi", "m", options: %{"temperature" => 0.9}).options ==
               %{"temperature" => 0.9}
    end

    test "default temperature applies only when neither layer sets one" do
      assert Chat.build_chat_body("hi", "m", []).options == %{temperature: 0.7}

      assert Chat.build_chat_body("hi", "m", options: %{num_ctx: 16_384}).options ==
               %{temperature: 0.7, num_ctx: 16_384}
    end

    test "other caller options survive alongside an explicit temperature" do
      body = Chat.build_chat_body("hi", "m", temperature: 0.0, options: %{seed: 1, num_ctx: 8})
      assert body.options == %{temperature: 0.0, seed: 1, num_ctx: 8}
    end

    test "format and context are included only when given" do
      bare = Chat.build_chat_body("hi", "m", [])
      refute Map.has_key?(bare, :format)
      refute Map.has_key?(bare, :context)

      full = Chat.build_chat_body("hi", "m", format: "json", context: [1, 2])
      assert full.format == "json"
      assert full.context == [1, 2]
    end
  end

  # ── chat/2 request wiring ───────────────────────────────────────────

  describe "chat/2 request wiring" do
    setup do
      Process.put(:mock_capture_posts, true)
      on_exit(fn -> Process.delete(:mock_capture_posts) end)
      :ok
    end

    test "sends the explicit temperature over options.temperature" do
      {:ok, _} = Chat.chat("Hello", temperature: 0.1, options: %{temperature: 0.9, seed: 3})
      assert_received {:mock_post, "/api/chat", body, _opts}
      assert body.options == %{temperature: 0.1, seed: 3}
    end

    test "forwards :timeout to the HTTP client as post/3 opts" do
      {:ok, _} = Chat.chat("Hello", timeout: 1_234)
      assert_received {:mock_post, "/api/chat", _body, [timeout: 1_234]}
    end

    test "omits HTTP opts when no :timeout is given" do
      {:ok, _} = Chat.chat("Hello")
      assert_received {:mock_post, "/api/chat", _body, []}
    end
  end

  # ── HttpClient implementations ──────────────────────────────────────

  describe "HttpClient implementations" do
    test "every implementation accepts post/3 with opts" do
      for mod <- [PrismaticOllama.HttpClient.Default, PrismaticOllama.HttpClient.Mock] do
        Code.ensure_loaded!(mod)
        assert function_exported?(mod, :post, 3), "#{inspect(mod)} lacks post/3"
        assert function_exported?(mod, :get, 2), "#{inspect(mod)} lacks get/2"
      end
    end
  end

  # ── build_messages/2 ────────────────────────────────────────────────

  describe "build_messages/2" do
    test "returns user-only message when system is nil" do
      messages = Chat.build_messages("hello", nil)
      assert messages == [%{role: "user", content: "hello"}]
    end

    test "returns system + user messages when system is provided" do
      messages = Chat.build_messages("hello", "Be concise")

      assert messages == [
               %{role: "system", content: "Be concise"},
               %{role: "user", content: "hello"}
             ]
    end

    test "preserves exact prompt content" do
      prompt = "What is 2 + 2?"
      [%{content: content}] = Chat.build_messages(prompt, nil)
      assert content == prompt
    end

    test "preserves exact system content" do
      system = "You are a math tutor"
      [%{content: sys_content}, _] = Chat.build_messages("Question", system)
      assert sys_content == system
    end

    test "returns correct roles" do
      [system_msg, user_msg] = Chat.build_messages("Hi", "System")
      assert system_msg.role == "system"
      assert user_msg.role == "user"
    end

    test "handles empty strings" do
      messages = Chat.build_messages("", nil)
      assert messages == [%{role: "user", content: ""}]
    end

    test "handles empty system string" do
      messages = Chat.build_messages("hello", "")

      assert messages == [
               %{role: "system", content: ""},
               %{role: "user", content: "hello"}
             ]
    end
  end
end
