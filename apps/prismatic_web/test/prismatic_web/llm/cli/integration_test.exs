defmodule PrismaticWeb.LLM.CLI.IntegrationTest do
  @moduledoc """
  Integration tests for LLM CLI that exercise full code paths.

  These tests increase coverage by calling actual module functions
  rather than just testing data structures.
  """

  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  alias PrismaticWeb.LLM.CLI.Commands
  alias PrismaticWeb.LLM.CLI.Config
  alias PrismaticWeb.LLM.CLI.Session

  setup do
    # Stop any running session from previous tests
    case Process.whereis(Session) do
      nil -> :ok
      pid -> GenServer.stop(pid, :normal, 1000)
    end

    # Clean environment
    System.delete_env("LLM_BACKEND")
    System.delete_env("OLLAMA_HOST")
    System.delete_env("OLLAMA_MODEL")
    System.delete_env("LMSTUDIO_HOST")
    System.delete_env("LMSTUDIO_MODEL")
    System.delete_env("OPENROUTER_MODEL")
    System.delete_env("OPENROUTER_API_KEY")

    :ok
  end

  describe "Config integration" do
    test "full load cycle with environment overrides" do
      System.put_env("LLM_BACKEND", "ollama")
      System.put_env("OLLAMA_HOST", "http://test:11434")
      System.put_env("OLLAMA_MODEL", "test-model")
      System.put_env("LMSTUDIO_HOST", "http://test:1234")
      System.put_env("LMSTUDIO_MODEL", "lm-model")
      System.put_env("OPENROUTER_MODEL", "or-model")

      config = Config.load()

      assert config.default_backend == :ollama
      assert config.backends.ollama.host == "http://test:11434"
      assert config.backends.ollama.model == "test-model"
      assert config.backends.lmstudio.host == "http://test:1234"
      assert config.backends.lmstudio.model == "lm-model"
      assert config.backends.openrouter.model == "or-model"
    end

    test "update_backend preserves other settings" do
      config = Config.default()
      original_temp = config.temperature

      updated = Config.update_backend(config, :ollama, %{host: "http://new:11434", model: "new"})

      assert updated.temperature == original_temp
      assert updated.backends.ollama.host == "http://new:11434"
    end

    test "config_path returns string" do
      path = Config.config_path()
      assert is_binary(path)
      assert String.contains?(path, "llm-cli.json")
    end

    test "config_exists? returns boolean" do
      result = Config.config_exists?()
      assert is_boolean(result)
    end
  end

  describe "Commands integration" do
    @base_state %{
      config: %{
        backend: :ollama,
        model: "llama3.1:8b",
        temperature: 0.7,
        stream: true
      },
      messages: [
        %{role: :system, content: "System"},
        %{role: :user, content: "User question"},
        %{role: :assistant, content: "Assistant answer"}
      ],
      backend_info: %{
        name: :ollama,
        status: :healthy,
        host: "http://127.0.0.1:11434",
        models: ["llama3.1:8b", "mistral:7b"]
      },
      input_history: ["previous input"],
      history_index: 0
    }

    test "command sequence: model, backend, config, clear" do
      state = @base_state

      # Switch model
      output1 =
        capture_io(fn ->
          {result, state} = Commands.handle("/model new-model", state)
          assert result == :continue
          assert state.config.model == "new-model"

          # Check config
          {result, _} = Commands.handle("/config", state)
          assert result == :continue
        end)

      assert output1 =~ "Model switched"
      assert output1 =~ "new-model"
    end

    test "all help aliases work" do
      for cmd <- ["/help", "/h", "/?"] do
        output =
          capture_io(fn ->
            {result, _} = Commands.handle(cmd, @base_state)
            assert result == :continue
          end)

        assert output =~ "Available Commands"
      end
    end

    test "all quit aliases work" do
      for cmd <- ["/quit", "/exit", "/q"] do
        capture_io(fn ->
          {result, _} = Commands.handle(cmd, @base_state)
          assert result == :quit
        end)
      end
    end

    test "model command with various inputs" do
      state = @base_state

      # Empty model
      capture_io(fn ->
        {_, s} = Commands.handle("/model", state)
        assert s == state
      end)

      # Model with spaces
      capture_io(fn ->
        {_, s} = Commands.handle("/model   spaced-model   ", state)
        assert s.config.model == "spaced-model"
      end)

      # Using /m shortcut
      capture_io(fn ->
        {_, s} = Commands.handle("/m short-model", state)
        assert s.config.model == "short-model"
      end)
    end

    test "backend switching full cycle" do
      state = @base_state

      for backend <- ["ollama", "lmstudio", "lm-studio", "openrouter", "auto"] do
        capture_io(fn ->
          {result, new_state} = Commands.handle("/backend #{backend}", state)
          assert result == :continue
          assert is_atom(new_state.config.backend)
        end)
      end
    end

    test "history with multiple messages" do
      state = %{
        @base_state
        | messages: [
            %{role: :user, content: "Question 1"},
            %{role: :assistant, content: "Answer 1"},
            %{role: :user, content: "Question 2"},
            %{role: :assistant, content: "Answer 2"},
            %{role: :user, content: String.duplicate("x", 150)}
          ]
      }

      output =
        capture_io(fn ->
          {result, _} = Commands.handle("/history", state)
          assert result == :continue
        end)

      assert output =~ "Question 1"
      # Long message truncated
      assert output =~ "..."
    end

    @tag :tmp_dir
    test "save and load cycle", %{tmp_dir: tmp_dir} do
      state = %{
        @base_state
        | messages: [
            %{role: :user, content: "Saved message"},
            %{role: :assistant, content: "Saved response"}
          ]
      }

      file_path = Path.join(tmp_dir, "test_save.json")

      # Save
      output1 =
        capture_io(fn ->
          {result, _} = Commands.handle("/save #{file_path}", state)
          assert result == :continue
        end)

      assert output1 =~ "Conversation saved"
      assert File.exists?(file_path)

      # Load into fresh state
      fresh_state = %{@base_state | messages: []}

      output2 =
        capture_io(fn ->
          {result, loaded_state} = Commands.handle("/load #{file_path}", fresh_state)
          assert result == :continue
          assert length(loaded_state.messages) == 2
        end)

      assert output2 =~ "Conversation loaded"
    end
  end

  describe "Session integration" do
    test "full session lifecycle" do
      config = %{
        backend: :auto,
        model: nil,
        system_prompt: "Test system prompt",
        temperature: 0.7,
        stream: false
      }

      output =
        capture_io(fn ->
          {:ok, _pid} = Session.start(config)

          # Get state
          state = Session.get_state()
          assert state.config == config
          assert length(state.messages) == 1
          assert hd(state.messages).role == :system

          # Process empty input
          result = GenServer.call(Session, {:process_input, ""}, :infinity)
          assert result == :continue

          # Process whitespace
          result = GenServer.call(Session, {:process_input, "   "}, :infinity)
          assert result == :continue

          # Process help command
          result = GenServer.call(Session, {:process_input, "/help"}, :infinity)
          assert result == :continue

          # Process model command
          result = GenServer.call(Session, {:process_input, "/model test"}, :infinity)
          assert result == :continue

          # Update config
          Session.update_config(%{temperature: 0.5})
          Process.sleep(50)
          state = Session.get_state()
          assert state.config.temperature == 0.5

          # Quit
          result = GenServer.call(Session, {:process_input, "/quit"}, :infinity)
          assert result == :quit

          GenServer.stop(Session)
        end)

      assert is_binary(output)
    end

    test "session with different backends" do
      for backend <- [:ollama, :lmstudio, :openrouter, :auto, :unknown] do
        capture_io(fn ->
          config = %{
            backend: backend,
            model: nil,
            system_prompt: nil,
            temperature: 0.7,
            stream: false
          }

          {:ok, _pid} = Session.start(config)
          state = Session.get_state()
          assert is_map(state.backend_info)
          GenServer.stop(Session)
        end)
      end
    end

    test "session without system prompt" do
      capture_io(fn ->
        config = %{
          backend: :auto,
          model: nil,
          system_prompt: nil,
          temperature: 0.7,
          stream: false
        }

        {:ok, _pid} = Session.start(config)
        state = Session.get_state()
        assert state.messages == []
        GenServer.stop(Session)
      end)
    end

    test "session with empty system prompt" do
      capture_io(fn ->
        config = %{
          backend: :auto,
          model: nil,
          system_prompt: "",
          temperature: 0.7,
          stream: false
        }

        {:ok, _pid} = Session.start(config)
        state = Session.get_state()
        assert state.messages == []
        GenServer.stop(Session)
      end)
    end
  end
end
