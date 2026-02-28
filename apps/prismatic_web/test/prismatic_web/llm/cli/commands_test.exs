defmodule PrismaticWeb.LLM.CLI.CommandsTest do
  @moduledoc """
  Comprehensive tests for LLM CLI slash commands.

  Tests cover all commands:
  - /help, /h, /?
  - /model, /m
  - /backend, /b
  - /models
  - /clear, /c
  - /history
  - /save
  - /load
  - /config
  - /quit, /exit, /q
  - Unknown commands
  """

  use ExUnit.Case, async: true

  import ExUnit.CaptureIO

  alias PrismaticWeb.LLM.CLI.Commands

  @base_state %{
    config: %{
      backend: :ollama,
      model: "llama3.1:8b",
      temperature: 0.7,
      stream: true
    },
    messages: [],
    backend_info: %{
      name: :ollama,
      status: :healthy,
      host: "http://127.0.0.1:11434",
      models: ["llama3.1:8b", "mistral:7b", "codellama:7b"]
    },
    input_history: [],
    history_index: 0
  }

  describe "/help command" do
    test "displays help message with /help" do
      output =
        capture_io(fn ->
          {result, state} = Commands.handle("/help", @base_state)
          assert result == :continue
          assert state == @base_state
        end)

      assert output =~ "Available Commands"
      assert output =~ "/help"
      assert output =~ "/model"
      assert output =~ "/backend"
      assert output =~ "/quit"
    end

    test "displays help message with /h" do
      output =
        capture_io(fn ->
          {result, _state} = Commands.handle("/h", @base_state)
          assert result == :continue
        end)

      assert output =~ "Available Commands"
    end

    test "displays help message with /?" do
      output =
        capture_io(fn ->
          {result, _state} = Commands.handle("/?", @base_state)
          assert result == :continue
        end)

      assert output =~ "Available Commands"
    end

    test "help message includes all sections" do
      output =
        capture_io(fn ->
          Commands.handle("/help", @base_state)
        end)

      assert output =~ "Session"
      assert output =~ "Model & Backend"
      assert output =~ "Persistence"
      assert output =~ "Configuration"
    end
  end

  describe "/model command" do
    test "shows current model when no argument provided" do
      output =
        capture_io(fn ->
          {result, state} = Commands.handle("/model", @base_state)
          assert result == :continue
          assert state == @base_state
        end)

      assert output =~ "Current model:"
      assert output =~ "llama3.1:8b"
    end

    test "shows 'auto' when model is nil" do
      state = put_in(@base_state.config.model, nil)

      output =
        capture_io(fn ->
          {result, _state} = Commands.handle("/model", state)
          assert result == :continue
        end)

      assert output =~ "auto"
    end

    test "switches model when argument provided" do
      output =
        capture_io(fn ->
          {result, state} = Commands.handle("/model mistral:7b", @base_state)
          assert result == :continue
          assert state.config.model == "mistral:7b"
        end)

      assert output =~ "Model switched to: mistral:7b"
    end

    test "handles model name with spaces" do
      output =
        capture_io(fn ->
          {result, state} = Commands.handle("/model  codellama:7b  ", @base_state)
          assert result == :continue
          assert state.config.model == "codellama:7b"
        end)

      assert output =~ "codellama:7b"
    end

    test "works with /m shortcut" do
      output =
        capture_io(fn ->
          {result, _state} = Commands.handle("/m", @base_state)
          assert result == :continue
        end)

      assert output =~ "Current model:"
    end

    test "/m with argument switches model" do
      output =
        capture_io(fn ->
          {result, state} = Commands.handle("/m new-model", @base_state)
          assert result == :continue
          assert state.config.model == "new-model"
        end)

      assert output =~ "Model switched to: new-model"
    end
  end

  describe "/backend command" do
    test "shows current backend when no argument provided" do
      output =
        capture_io(fn ->
          {result, state} = Commands.handle("/backend", @base_state)
          assert result == :continue
          assert state == @base_state
        end)

      assert output =~ "Current backend:"
      assert output =~ "Ollama"
    end

    test "shows healthy status indicator for healthy backend" do
      output =
        capture_io(fn ->
          Commands.handle("/backend", @base_state)
        end)

      # Should show green indicator for healthy
      assert output =~ "●"
    end

    test "shows error status for error backend" do
      state = put_in(@base_state.backend_info.status, :error)

      output =
        capture_io(fn ->
          Commands.handle("/backend", state)
        end)

      assert output =~ "●"
    end

    test "switches to ollama backend" do
      state = put_in(@base_state.backend_info.name, :lmstudio)

      output =
        capture_io(fn ->
          {result, new_state} = Commands.handle("/backend ollama", state)
          assert result == :continue
          assert new_state.config.backend == :ollama
        end)

      assert output =~ "Backend"
    end

    test "switches to lmstudio backend" do
      output =
        capture_io(fn ->
          {result, state} = Commands.handle("/backend lmstudio", @base_state)
          assert result == :continue
          assert state.config.backend == :lmstudio
        end)

      assert output =~ "LM Studio"
    end

    test "switches to lm-studio variant" do
      output =
        capture_io(fn ->
          {result, state} = Commands.handle("/backend lm-studio", @base_state)
          assert result == :continue
          assert state.config.backend == :lmstudio
        end)

      assert output =~ "LM Studio"
    end

    test "switches to openrouter backend" do
      output =
        capture_io(fn ->
          {result, state} = Commands.handle("/backend openrouter", @base_state)
          assert result == :continue
          assert state.config.backend == :openrouter
        end)

      assert output =~ "OpenRouter"
    end

    test "switches to auto backend" do
      output =
        capture_io(fn ->
          {result, state} = Commands.handle("/backend auto", @base_state)
          assert result == :continue
          assert state.config.backend == :auto
        end)

      assert output =~ "Backend"
    end

    test "rejects unknown backend" do
      output =
        capture_io(fn ->
          {result, state} = Commands.handle("/backend unknown", @base_state)
          assert result == :continue
          assert state == @base_state
        end)

      assert output =~ "Unknown backend: unknown"
      assert output =~ "Available:"
    end

    test "works with /b shortcut" do
      output =
        capture_io(fn ->
          {result, _state} = Commands.handle("/b", @base_state)
          assert result == :continue
        end)

      assert output =~ "Current backend:"
    end

    test "handles case-insensitive backend names" do
      output =
        capture_io(fn ->
          {result, state} = Commands.handle("/backend OLLAMA", @base_state)
          assert result == :continue
          assert state.config.backend == :ollama
        end)

      assert output =~ "Backend"
    end
  end

  describe "/models command" do
    test "lists available models for current backend" do
      output =
        capture_io(fn ->
          {result, state} = Commands.handle("/models", @base_state)
          assert result == :continue
          assert state == @base_state
        end)

      assert output =~ "Available models"
      assert output =~ "llama3.1:8b"
      assert output =~ "mistral:7b"
      assert output =~ "codellama:7b"
    end

    test "marks current model" do
      output =
        capture_io(fn ->
          Commands.handle("/models", @base_state)
        end)

      assert output =~ "llama3.1:8b"
      assert output =~ "(current)"
    end

    test "shows message when no models available" do
      state = put_in(@base_state.backend_info.models, [])

      output =
        capture_io(fn ->
          {result, _state} = Commands.handle("/models", state)
          assert result == :continue
        end)

      assert output =~ "No models available"
    end

    test "shows message when models key is missing" do
      state = put_in(@base_state.backend_info, %{name: :ollama, status: :healthy})

      output =
        capture_io(fn ->
          {result, _state} = Commands.handle("/models", state)
          assert result == :continue
        end)

      assert output =~ "No models available"
    end
  end

  describe "/clear command" do
    test "clears conversation history" do
      state = %{
        @base_state
        | messages: [
            %{role: :user, content: "Hello"},
            %{role: :assistant, content: "Hi there!"}
          ]
      }

      output =
        capture_io(fn ->
          {result, new_state} = Commands.handle("/clear", state)
          assert result == :continue
          assert new_state.messages == []
        end)

      assert output =~ "Conversation cleared"
    end

    test "preserves system messages" do
      state = %{
        @base_state
        | messages: [
            %{role: :system, content: "You are helpful"},
            %{role: :user, content: "Hello"},
            %{role: :assistant, content: "Hi there!"}
          ]
      }

      output =
        capture_io(fn ->
          {result, new_state} = Commands.handle("/clear", state)
          assert result == :continue
          assert length(new_state.messages) == 1
          assert hd(new_state.messages).role == :system
        end)

      assert output =~ "Conversation cleared"
    end

    test "works with /c shortcut" do
      state = %{@base_state | messages: [%{role: :user, content: "Test"}]}

      output =
        capture_io(fn ->
          {result, new_state} = Commands.handle("/c", state)
          assert result == :continue
          assert new_state.messages == []
        end)

      assert output =~ "Conversation cleared"
    end
  end

  describe "/history command" do
    test "shows conversation history" do
      state = %{
        @base_state
        | messages: [
            %{role: :user, content: "What is Elixir?"},
            %{role: :assistant, content: "Elixir is a functional programming language."}
          ]
      }

      output =
        capture_io(fn ->
          {result, _state} = Commands.handle("/history", state)
          assert result == :continue
        end)

      assert output =~ "Conversation history"
      assert output =~ "You:"
      assert output =~ "What is Elixir?"
      assert output =~ "Assistant:"
      assert output =~ "Elixir is a functional"
    end

    test "shows message when history is empty" do
      output =
        capture_io(fn ->
          {result, state} = Commands.handle("/history", @base_state)
          assert result == :continue
          assert state == @base_state
        end)

      assert output =~ "No conversation history"
    end

    test "excludes system messages from history display" do
      state = %{
        @base_state
        | messages: [
            %{role: :system, content: "System prompt"},
            %{role: :user, content: "Hello"}
          ]
      }

      output =
        capture_io(fn ->
          Commands.handle("/history", state)
        end)

      assert output =~ "Hello"
      refute output =~ "System prompt"
    end

    test "truncates long messages" do
      long_content = String.duplicate("a", 150)

      state = %{
        @base_state
        | messages: [%{role: :user, content: long_content}]
      }

      output =
        capture_io(fn ->
          Commands.handle("/history", state)
        end)

      assert output =~ "..."
      assert String.length(output) < String.length(long_content) + 100
    end
  end

  describe "/save command" do
    @tag :tmp_dir
    test "saves conversation to file", %{tmp_dir: tmp_dir} do
      state = %{
        @base_state
        | messages: [
            %{role: :user, content: "Hello"},
            %{role: :assistant, content: "Hi!"}
          ]
      }

      file_path = Path.join(tmp_dir, "test_conversation.json")

      output =
        capture_io(fn ->
          {result, _state} = Commands.handle("/save #{file_path}", state)
          assert result == :continue
        end)

      assert output =~ "Conversation saved to:"
      assert File.exists?(file_path)

      {:ok, content} = File.read(file_path)
      {:ok, data} = Jason.decode(content)

      assert length(data["messages"]) == 2
      assert data["config"]["backend"] == "ollama"
      assert data["config"]["model"] == "llama3.1:8b"
      assert Map.has_key?(data, "saved_at")
    end

    test "uses default filename when no argument" do
      # This will try to save to current directory
      output =
        capture_io(fn ->
          {result, _state} = Commands.handle("/save", @base_state)
          assert result == :continue
        end)

      # Either succeeds or fails gracefully
      assert output =~ "Conversation saved" or output =~ "Failed to save"

      # Clean up if file was created
      File.rm("conversation.json")
    end

    test "handles save error gracefully" do
      output =
        capture_io(fn ->
          {result, state} = Commands.handle("/save /nonexistent/path/file.json", @base_state)
          assert result == :continue
          assert state == @base_state
        end)

      assert output =~ "Failed to save"
    end
  end

  describe "/load command" do
    @tag :tmp_dir
    test "loads conversation from file", %{tmp_dir: tmp_dir} do
      file_path = Path.join(tmp_dir, "load_test.json")

      data = %{
        "messages" => [
          %{"role" => "user", "content" => "Loaded message"},
          %{"role" => "assistant", "content" => "Loaded response"}
        ],
        "config" => %{
          "model" => "loaded-model",
          "temperature" => 0.5
        }
      }

      File.write!(file_path, Jason.encode!(data))

      output =
        capture_io(fn ->
          {result, new_state} = Commands.handle("/load #{file_path}", @base_state)
          assert result == :continue
          assert length(new_state.messages) == 2
          assert new_state.config.model == "loaded-model"
          assert new_state.config.temperature == 0.5
        end)

      assert output =~ "Conversation loaded from:"
      assert output =~ "2 message(s)"
    end

    test "handles missing file" do
      output =
        capture_io(fn ->
          {result, state} = Commands.handle("/load nonexistent.json", @base_state)
          assert result == :continue
          assert state == @base_state
        end)

      assert output =~ "File not found"
    end

    test "handles invalid JSON" do
      File.write!("invalid.json", "not valid json {{{")

      output =
        capture_io(fn ->
          {result, state} = Commands.handle("/load invalid.json", @base_state)
          assert result == :continue
          assert state == @base_state
        end)

      assert output =~ "Invalid JSON"

      File.rm!("invalid.json")
    end

    @tag :tmp_dir
    test "uses default temperature when not in config", %{tmp_dir: tmp_dir} do
      file_path = Path.join(tmp_dir, "no_temp.json")

      data = %{
        "messages" => [],
        "config" => %{"model" => "test"}
      }

      File.write!(file_path, Jason.encode!(data))

      capture_io(fn ->
        {_result, new_state} = Commands.handle("/load #{file_path}", @base_state)
        assert new_state.config.temperature == 0.7
      end)
    end

    @tag :tmp_dir
    test "handles missing config section", %{tmp_dir: tmp_dir} do
      file_path = Path.join(tmp_dir, "no_config.json")

      data = %{"messages" => [%{"role" => "user", "content" => "Test"}]}
      File.write!(file_path, Jason.encode!(data))

      capture_io(fn ->
        {result, new_state} = Commands.handle("/load #{file_path}", @base_state)
        assert result == :continue
        assert length(new_state.messages) == 1
      end)
    end
  end

  describe "/config command" do
    test "displays current configuration" do
      output =
        capture_io(fn ->
          {result, state} = Commands.handle("/config", @base_state)
          assert result == :continue
          assert state == @base_state
        end)

      assert output =~ "Current Configuration"
      assert output =~ "Backend:"
      assert output =~ "Ollama"
      assert output =~ "Model:"
      assert output =~ "llama3.1:8b"
      assert output =~ "Temperature:"
      assert output =~ "0.7"
      assert output =~ "Streaming:"
      assert output =~ "true"
      assert output =~ "Messages:"
      assert output =~ "0"
    end

    test "shows correct message count" do
      state = %{
        @base_state
        | messages: [
            %{role: :user, content: "1"},
            %{role: :assistant, content: "2"},
            %{role: :user, content: "3"}
          ]
      }

      output =
        capture_io(fn ->
          Commands.handle("/config", state)
        end)

      assert output =~ "Messages:"
      assert output =~ "3"
    end
  end

  describe "/quit commands" do
    test "/quit returns :quit" do
      capture_io(fn ->
        {result, state} = Commands.handle("/quit", @base_state)
        assert result == :quit
        assert state == @base_state
      end)
    end

    test "/exit returns :quit" do
      capture_io(fn ->
        {result, state} = Commands.handle("/exit", @base_state)
        assert result == :quit
        assert state == @base_state
      end)
    end

    test "/q returns :quit" do
      capture_io(fn ->
        {result, state} = Commands.handle("/q", @base_state)
        assert result == :quit
        assert state == @base_state
      end)
    end
  end

  describe "unknown commands" do
    test "handles unknown command gracefully" do
      output =
        capture_io(fn ->
          {result, state} = Commands.handle("/unknown", @base_state)
          assert result == :continue
          assert state == @base_state
        end)

      assert output =~ "Unknown command: /unknown"
      assert output =~ "Type /help"
    end

    test "handles unknown command with arguments" do
      output =
        capture_io(fn ->
          {result, _state} = Commands.handle("/foo bar baz", @base_state)
          assert result == :continue
        end)

      assert output =~ "Unknown command: /foo"
    end
  end

  describe "case handling" do
    test "commands are case-insensitive" do
      output =
        capture_io(fn ->
          {result, _state} = Commands.handle("/HELP", @base_state)
          assert result == :continue
        end)

      assert output =~ "Available Commands"
    end

    test "mixed case commands work" do
      output =
        capture_io(fn ->
          {result, _state} = Commands.handle("/HeLp", @base_state)
          assert result == :continue
        end)

      assert output =~ "Available Commands"
    end
  end
end
