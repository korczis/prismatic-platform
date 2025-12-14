defmodule PrismaticWeb.LLM.CLI.TaskHelpersTest do
  @moduledoc """
  Comprehensive tests for LLM CLI TaskHelpers module.

  Tests all public functions with full coverage.
  """

  use ExUnit.Case, async: true

  import ExUnit.CaptureIO

  alias PrismaticWeb.LLM.CLI.TaskHelpers

  setup do
    # Clean up environment
    System.delete_env("LLM_BACKEND")
    System.delete_env("OLLAMA_MODEL")
    System.delete_env("LMSTUDIO_MODEL")
    System.delete_env("OPENROUTER_MODEL")

    on_exit(fn ->
      System.delete_env("LLM_BACKEND")
      System.delete_env("OLLAMA_MODEL")
      System.delete_env("LMSTUDIO_MODEL")
      System.delete_env("OPENROUTER_MODEL")
    end)

    :ok
  end

  describe "determine_backend/1" do
    test "returns :ollama for 'ollama'" do
      assert TaskHelpers.determine_backend("ollama") == :ollama
    end

    test "returns :lmstudio for 'lmstudio'" do
      assert TaskHelpers.determine_backend("lmstudio") == :lmstudio
    end

    test "returns :openrouter for 'openrouter'" do
      assert TaskHelpers.determine_backend("openrouter") == :openrouter
    end

    test "returns :auto for 'auto'" do
      assert TaskHelpers.determine_backend("auto") == :auto
    end

    test "returns :auto for unknown string" do
      assert TaskHelpers.determine_backend("unknown") == :auto
      assert TaskHelpers.determine_backend("something") == :auto
      assert TaskHelpers.determine_backend("") == :auto
    end

    test "returns :auto for nil when env not set" do
      System.delete_env("LLM_BACKEND")
      assert TaskHelpers.determine_backend(nil) == :auto
    end

    test "uses LLM_BACKEND env for nil - ollama" do
      System.put_env("LLM_BACKEND", "ollama")
      assert TaskHelpers.determine_backend(nil) == :ollama
    end

    test "uses LLM_BACKEND env for nil - lmstudio" do
      System.put_env("LLM_BACKEND", "lmstudio")
      assert TaskHelpers.determine_backend(nil) == :lmstudio
    end

    test "uses LLM_BACKEND env for nil - openrouter" do
      System.put_env("LLM_BACKEND", "openrouter")
      assert TaskHelpers.determine_backend(nil) == :openrouter
    end

    test "returns :auto for nil with unknown env value" do
      System.put_env("LLM_BACKEND", "unknown")
      assert TaskHelpers.determine_backend(nil) == :auto
    end
  end

  describe "get_default_model/1" do
    test "returns OLLAMA_MODEL for 'ollama'" do
      System.put_env("OLLAMA_MODEL", "llama3.1:8b")
      assert TaskHelpers.get_default_model("ollama") == "llama3.1:8b"
    end

    test "returns nil for 'ollama' when env not set" do
      System.delete_env("OLLAMA_MODEL")
      assert TaskHelpers.get_default_model("ollama") == nil
    end

    test "returns LMSTUDIO_MODEL for 'lmstudio'" do
      System.put_env("LMSTUDIO_MODEL", "local-model")
      assert TaskHelpers.get_default_model("lmstudio") == "local-model"
    end

    test "returns nil for 'lmstudio' when env not set" do
      System.delete_env("LMSTUDIO_MODEL")
      assert TaskHelpers.get_default_model("lmstudio") == nil
    end

    test "returns OPENROUTER_MODEL for 'openrouter'" do
      System.put_env("OPENROUTER_MODEL", "gpt-4")
      assert TaskHelpers.get_default_model("openrouter") == "gpt-4"
    end

    test "returns default for 'openrouter' when env not set" do
      System.delete_env("OPENROUTER_MODEL")
      assert TaskHelpers.get_default_model("openrouter") == "meta-llama/llama-3.1-8b-instruct"
    end

    test "returns nil for nil backend" do
      assert TaskHelpers.get_default_model(nil) == nil
    end

    test "returns nil for unknown backend" do
      assert TaskHelpers.get_default_model("unknown") == nil
      assert TaskHelpers.get_default_model("auto") == nil
    end
  end

  describe "default_system_prompt/0" do
    test "returns non-empty string" do
      prompt = TaskHelpers.default_system_prompt()
      assert is_binary(prompt)
      assert String.length(prompt) > 0
    end

    test "contains expected keywords" do
      prompt = TaskHelpers.default_system_prompt()
      assert prompt =~ "helpful"
      assert prompt =~ "AI"
      assert prompt =~ "code"
    end
  end

  describe "format_backend/1" do
    test "formats :auto with blue color" do
      result = TaskHelpers.format_backend(:auto)
      assert result =~ "auto"
      assert result =~ IO.ANSI.blue()
    end

    test "formats :ollama with green color" do
      result = TaskHelpers.format_backend(:ollama)
      assert result =~ "Ollama"
      assert result =~ IO.ANSI.green()
    end

    test "formats :lmstudio with green color" do
      result = TaskHelpers.format_backend(:lmstudio)
      assert result =~ "LM Studio"
      assert result =~ IO.ANSI.green()
    end

    test "formats :openrouter with green color" do
      result = TaskHelpers.format_backend(:openrouter)
      assert result =~ "OpenRouter"
      assert result =~ IO.ANSI.green()
    end

    test "formats unknown backend as string" do
      assert TaskHelpers.format_backend(:custom) == "custom"
      assert TaskHelpers.format_backend(:test) == "test"
    end
  end

  describe "build_config/1" do
    test "builds config with all options" do
      opts = [
        backend: "ollama",
        model: "test-model",
        system: "Custom prompt",
        temperature: 0.9,
        stream: false
      ]

      config = TaskHelpers.build_config(opts)

      assert config.backend == :ollama
      assert config.model == "test-model"
      assert config.system_prompt == "Custom prompt"
      assert config.temperature == 0.9
      assert config.stream == false
    end

    test "builds config with defaults for empty opts" do
      config = TaskHelpers.build_config([])

      assert config.backend == :auto
      assert config.model == nil
      assert is_binary(config.system_prompt)
      assert config.temperature == 0.7
      assert config.stream == true
    end

    test "uses env model when not specified" do
      System.put_env("OLLAMA_MODEL", "env-model")

      config = TaskHelpers.build_config([backend: "ollama"])

      assert config.model == "env-model"
    end

    test "option model overrides env model" do
      System.put_env("OLLAMA_MODEL", "env-model")

      config = TaskHelpers.build_config([backend: "ollama", model: "opt-model"])

      assert config.model == "opt-model"
    end

    test "handles partial options" do
      config = TaskHelpers.build_config([backend: "lmstudio"])

      assert config.backend == :lmstudio
      assert config.temperature == 0.7
      assert config.stream == true
    end
  end

  describe "display_welcome/1" do
    test "displays welcome screen" do
      config = %{
        backend: :ollama,
        model: "test-model",
        stream: true
      }

      output =
        capture_io(fn ->
          result = TaskHelpers.display_welcome(config)
          assert result == :ok
        end)

      assert output =~ "Prismatic LLM Chat"
      assert output =~ "Backend:"
      assert output =~ "Ollama"
      assert output =~ "Model:"
      assert output =~ "test-model"
      assert output =~ "Stream:"
      assert output =~ "enabled"
      assert output =~ "/help"
      assert output =~ "/quit"
    end

    test "shows auto-detect for nil model" do
      config = %{backend: :auto, model: nil, stream: true}

      output =
        capture_io(fn ->
          TaskHelpers.display_welcome(config)
        end)

      assert output =~ "auto-detect"
    end

    test "shows disabled for stream: false" do
      config = %{backend: :ollama, model: "test", stream: false}

      output =
        capture_io(fn ->
          TaskHelpers.display_welcome(config)
        end)

      assert output =~ "disabled"
    end

    test "shows each backend correctly" do
      for backend <- [:auto, :ollama, :lmstudio, :openrouter] do
        config = %{backend: backend, model: "test", stream: true}

        output =
          capture_io(fn ->
            TaskHelpers.display_welcome(config)
          end)

        assert output =~ "Prismatic LLM Chat"
      end
    end
  end

  describe "switches/0" do
    test "returns keyword list with expected keys" do
      switches = TaskHelpers.switches()

      assert Keyword.has_key?(switches, :backend)
      assert Keyword.has_key?(switches, :model)
      assert Keyword.has_key?(switches, :system)
      assert Keyword.has_key?(switches, :temperature)
      assert Keyword.has_key?(switches, :stream)
      assert Keyword.has_key?(switches, :help)
    end

    test "has correct types" do
      switches = TaskHelpers.switches()

      assert switches[:backend] == :string
      assert switches[:model] == :string
      assert switches[:system] == :string
      assert switches[:temperature] == :float
      assert switches[:stream] == :boolean
      assert switches[:help] == :boolean
    end
  end

  describe "aliases/0" do
    test "returns keyword list with expected aliases" do
      aliases = TaskHelpers.aliases()

      assert aliases[:b] == :backend
      assert aliases[:m] == :model
      assert aliases[:s] == :system
      assert aliases[:t] == :temperature
      assert aliases[:h] == :help
    end
  end

  describe "parse_args/1" do
    test "parses --backend option" do
      {opts, _, _} = TaskHelpers.parse_args(["--backend", "ollama"])
      assert opts[:backend] == "ollama"
    end

    test "parses -b shortcut" do
      {opts, _, _} = TaskHelpers.parse_args(["-b", "lmstudio"])
      assert opts[:backend] == "lmstudio"
    end

    test "parses --model option" do
      {opts, _, _} = TaskHelpers.parse_args(["--model", "llama3"])
      assert opts[:model] == "llama3"
    end

    test "parses -m shortcut" do
      {opts, _, _} = TaskHelpers.parse_args(["-m", "mistral"])
      assert opts[:model] == "mistral"
    end

    test "parses --system option" do
      {opts, _, _} = TaskHelpers.parse_args(["--system", "Be helpful"])
      assert opts[:system] == "Be helpful"
    end

    test "parses -s shortcut" do
      {opts, _, _} = TaskHelpers.parse_args(["-s", "Be concise"])
      assert opts[:system] == "Be concise"
    end

    test "parses --temperature option" do
      {opts, _, _} = TaskHelpers.parse_args(["--temperature", "0.9"])
      assert opts[:temperature] == 0.9
    end

    test "parses -t shortcut" do
      {opts, _, _} = TaskHelpers.parse_args(["-t", "0.5"])
      assert opts[:temperature] == 0.5
    end

    test "parses --no-stream option" do
      {opts, _, _} = TaskHelpers.parse_args(["--no-stream"])
      assert opts[:stream] == false
    end

    test "parses --help option" do
      {opts, _, _} = TaskHelpers.parse_args(["--help"])
      assert opts[:help] == true
    end

    test "parses -h shortcut" do
      {opts, _, _} = TaskHelpers.parse_args(["-h"])
      assert opts[:help] == true
    end

    test "parses multiple options" do
      args = ["-b", "openrouter", "-m", "gpt-4", "-t", "0.8", "--no-stream", "-s", "Be brief"]
      {opts, _, _} = TaskHelpers.parse_args(args)

      assert opts[:backend] == "openrouter"
      assert opts[:model] == "gpt-4"
      assert opts[:temperature] == 0.8
      assert opts[:stream] == false
      assert opts[:system] == "Be brief"
    end

    test "returns remaining args" do
      {_, remaining, _} = TaskHelpers.parse_args(["--help", "extra", "args"])
      assert remaining == ["extra", "args"]
    end

    test "handles unknown switches gracefully" do
      # OptionParser in lenient mode accepts unknown switches
      {opts, remaining, invalid} = TaskHelpers.parse_args(["--unknown", "value"])
      # Unknown switches are parsed as keywords in lenient mode
      assert opts[:unknown] == "value"
      assert remaining == []
      assert invalid == []
    end

    test "handles empty args" do
      {opts, remaining, invalid} = TaskHelpers.parse_args([])
      assert opts == []
      assert remaining == []
      assert invalid == []
    end
  end
end
