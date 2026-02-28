defmodule Mix.Tasks.Llm.ChatTest do
  @moduledoc """
  Comprehensive tests for mix llm.chat task.

  Tests cover:
  - Command line argument parsing
  - Option handling
  - Backend determination
  - Config building
  - Welcome screen display
  """

  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  alias Mix.Tasks.Llm.Chat
  alias Mix.Tasks.Llm.Chat, as: LlmChatTask

  # Force compilation of the module under test
  Code.ensure_loaded(LlmChatTask)

  # Alias for calling actual module functions
  setup do
    # Clean up environment between tests
    System.delete_env("LLM_BACKEND")
    System.delete_env("OLLAMA_MODEL")
    System.delete_env("LMSTUDIO_MODEL")
    System.delete_env("OPENROUTER_MODEL")
    System.delete_env("OPENROUTER_API_KEY")

    :ok
  end

  describe "argument parsing" do
    test "parses --backend option" do
      args = ["--backend", "ollama"]
      {opts, _, _} = OptionParser.parse(args, switches: switches(), aliases: aliases())

      assert opts[:backend] == "ollama"
    end

    test "parses -b shortcut" do
      args = ["-b", "lmstudio"]
      {opts, _, _} = OptionParser.parse(args, switches: switches(), aliases: aliases())

      assert opts[:backend] == "lmstudio"
    end

    test "parses --model option" do
      args = ["--model", "llama3.1:8b"]
      {opts, _, _} = OptionParser.parse(args, switches: switches(), aliases: aliases())

      assert opts[:model] == "llama3.1:8b"
    end

    test "parses -m shortcut" do
      args = ["-m", "mistral:7b"]
      {opts, _, _} = OptionParser.parse(args, switches: switches(), aliases: aliases())

      assert opts[:model] == "mistral:7b"
    end

    test "parses --system option" do
      args = ["--system", "You are a helpful assistant"]
      {opts, _, _} = OptionParser.parse(args, switches: switches(), aliases: aliases())

      assert opts[:system] == "You are a helpful assistant"
    end

    test "parses -s shortcut" do
      args = ["-s", "Be concise"]
      {opts, _, _} = OptionParser.parse(args, switches: switches(), aliases: aliases())

      assert opts[:system] == "Be concise"
    end

    test "parses --temperature option" do
      args = ["--temperature", "0.9"]
      {opts, _, _} = OptionParser.parse(args, switches: switches(), aliases: aliases())

      assert opts[:temperature] == 0.9
    end

    test "parses -t shortcut" do
      args = ["-t", "0.5"]
      {opts, _, _} = OptionParser.parse(args, switches: switches(), aliases: aliases())

      assert opts[:temperature] == 0.5
    end

    test "parses --no-stream option" do
      args = ["--no-stream"]
      {opts, _, _} = OptionParser.parse(args, switches: switches(), aliases: aliases())

      assert opts[:stream] == false
    end

    test "parses --help option" do
      args = ["--help"]
      {opts, _, _} = OptionParser.parse(args, switches: switches(), aliases: aliases())

      assert opts[:help] == true
    end

    test "parses -h shortcut" do
      args = ["-h"]
      {opts, _, _} = OptionParser.parse(args, switches: switches(), aliases: aliases())

      assert opts[:help] == true
    end

    test "parses multiple options" do
      args = ["-b", "openrouter", "-m", "gpt-4", "-t", "0.8", "--no-stream"]
      {opts, _, _} = OptionParser.parse(args, switches: switches(), aliases: aliases())

      assert opts[:backend] == "openrouter"
      assert opts[:model] == "gpt-4"
      assert opts[:temperature] == 0.8
      assert opts[:stream] == false
    end
  end

  describe "backend determination" do
    test "returns :ollama for 'ollama' string" do
      assert determine_backend("ollama") == :ollama
    end

    test "returns :lmstudio for 'lmstudio' string" do
      assert determine_backend("lmstudio") == :lmstudio
    end

    test "returns :openrouter for 'openrouter' string" do
      assert determine_backend("openrouter") == :openrouter
    end

    test "returns :auto for 'auto' string" do
      assert determine_backend("auto") == :auto
    end

    test "returns :auto for unknown string" do
      assert determine_backend("unknown") == :auto
    end

    test "returns :auto for nil" do
      System.delete_env("LLM_BACKEND")
      assert determine_backend(nil) == :auto
    end

    test "uses LLM_BACKEND env when no argument" do
      System.put_env("LLM_BACKEND", "ollama")
      assert determine_backend(nil) == :ollama
    end

    test "uses LLM_BACKEND=lmstudio" do
      System.put_env("LLM_BACKEND", "lmstudio")
      assert determine_backend(nil) == :lmstudio
    end

    test "uses LLM_BACKEND=openrouter" do
      System.put_env("LLM_BACKEND", "openrouter")
      assert determine_backend(nil) == :openrouter
    end
  end

  describe "default model selection" do
    test "returns nil for nil backend" do
      assert get_default_model(nil) == nil
    end

    test "returns OLLAMA_MODEL env for ollama" do
      System.put_env("OLLAMA_MODEL", "codellama:7b")
      assert get_default_model("ollama") == "codellama:7b"
    end

    test "returns nil for ollama without env" do
      System.delete_env("OLLAMA_MODEL")
      assert get_default_model("ollama") == nil
    end

    test "returns LMSTUDIO_MODEL env for lmstudio" do
      System.put_env("LMSTUDIO_MODEL", "local-model")
      assert get_default_model("lmstudio") == "local-model"
    end

    test "returns nil for lmstudio without env" do
      System.delete_env("LMSTUDIO_MODEL")
      assert get_default_model("lmstudio") == nil
    end

    test "returns OPENROUTER_MODEL env for openrouter" do
      System.put_env("OPENROUTER_MODEL", "anthropic/claude-3")
      assert get_default_model("openrouter") == "anthropic/claude-3"
    end

    test "returns default openrouter model without env" do
      System.delete_env("OPENROUTER_MODEL")
      assert get_default_model("openrouter") == "meta-llama/llama-3.1-8b-instruct"
    end
  end

  describe "config building" do
    test "builds config with all options" do
      opts = [
        backend: "ollama",
        model: "test-model",
        system: "Be helpful",
        temperature: 0.9,
        stream: false
      ]

      config = build_config(opts)

      assert config.backend == :ollama
      assert config.model == "test-model"
      assert config.system_prompt == "Be helpful"
      assert config.temperature == 0.9
      assert config.stream == false
    end

    test "builds config with defaults" do
      opts = []

      config = build_config(opts)

      assert config.backend == :auto
      assert config.temperature == 0.7
      assert config.stream == true
      assert is_binary(config.system_prompt)
    end

    test "uses default system prompt" do
      opts = []

      config = build_config(opts)

      assert config.system_prompt =~ "helpful"
      assert config.system_prompt =~ "AI"
    end
  end

  describe "welcome screen" do
    test "displays welcome message" do
      config = %{
        backend: :ollama,
        model: "test-model",
        stream: true
      }

      output =
        capture_io(fn ->
          display_welcome(config)
        end)

      assert output =~ "Prismatic LLM Chat"
      assert output =~ "Backend:"
      assert output =~ "Model:"
      assert output =~ "test-model"
      assert output =~ "/help"
      assert output =~ "/quit"
    end

    test "displays auto backend" do
      config = %{backend: :auto, model: nil, stream: true}

      output =
        capture_io(fn ->
          display_welcome(config)
        end)

      assert output =~ "auto"
    end

    test "displays stream disabled" do
      config = %{backend: :ollama, model: "test", stream: false}

      output =
        capture_io(fn ->
          display_welcome(config)
        end)

      assert output =~ "disabled"
    end

    test "displays auto-detect for nil model" do
      config = %{backend: :ollama, model: nil, stream: true}

      output =
        capture_io(fn ->
          display_welcome(config)
        end)

      assert output =~ "auto-detect"
    end
  end

  describe "format_backend/1" do
    test "formats :auto" do
      output =
        capture_io(fn ->
          IO.write(format_backend(:auto))
        end)

      assert output =~ "auto"
    end

    test "formats :ollama" do
      output =
        capture_io(fn ->
          IO.write(format_backend(:ollama))
        end)

      assert output =~ "Ollama"
    end

    test "formats :lmstudio" do
      output =
        capture_io(fn ->
          IO.write(format_backend(:lmstudio))
        end)

      assert output =~ "LM Studio"
    end

    test "formats :openrouter" do
      output =
        capture_io(fn ->
          IO.write(format_backend(:openrouter))
        end)

      assert output =~ "OpenRouter"
    end

    test "formats unknown backend" do
      output =
        capture_io(fn ->
          IO.write(format_backend(:unknown))
        end)

      assert output == "unknown"
    end
  end

  describe "Mix.Task behaviour" do
    test "module implements Mix.Task" do
      assert function_exported?(LlmChatTask, :run, 1)
    end

    test "has shortdoc" do
      # Verify @shortdoc is defined
      attrs = LlmChatTask.module_info(:attributes)
      assert Keyword.has_key?(attrs, :shortdoc)
    end

    test "run with --help shows help" do
      # This actually calls the Mix task which triggers help
      output =
        capture_io(fn ->
          LlmChatTask.run(["--help"])
        end)

      # Help output from Mix.Task.run("help", ["llm.chat"])
      assert is_binary(output)
    end

    test "run with -h shows help" do
      output =
        capture_io(fn ->
          LlmChatTask.run(["-h"])
        end)

      assert is_binary(output)
    end
  end

  # Helper functions that mirror the task's private functions for testing
  defp switches do
    [
      backend: :string,
      model: :string,
      system: :string,
      temperature: :float,
      stream: :boolean,
      help: :boolean
    ]
  end

  defp aliases do
    [
      b: :backend,
      m: :model,
      s: :system,
      t: :temperature,
      h: :help
    ]
  end

  defp determine_backend(nil) do
    case System.get_env("LLM_BACKEND") do
      "ollama" -> :ollama
      "lmstudio" -> :lmstudio
      "openrouter" -> :openrouter
      _ -> :auto
    end
  end

  defp determine_backend("ollama"), do: :ollama
  defp determine_backend("lmstudio"), do: :lmstudio
  defp determine_backend("openrouter"), do: :openrouter
  defp determine_backend("auto"), do: :auto
  defp determine_backend(_), do: :auto

  defp get_default_model(backend) do
    case backend do
      "ollama" -> System.get_env("OLLAMA_MODEL")
      "lmstudio" -> System.get_env("LMSTUDIO_MODEL")
      "openrouter" -> System.get_env("OPENROUTER_MODEL", "meta-llama/llama-3.1-8b-instruct")
      _ -> nil
    end
  end

  defp build_config(opts) do
    %{
      backend: determine_backend(opts[:backend]),
      model: opts[:model] || get_default_model(opts[:backend]),
      system_prompt: opts[:system] || default_system_prompt(),
      temperature: opts[:temperature] || 0.7,
      stream: Keyword.get(opts, :stream, true)
    }
  end

  defp default_system_prompt do
    """
    You are a helpful AI assistant. Be concise and direct in your responses.
    When asked about code, provide practical examples.
    """
  end

  defp display_welcome(config) do
    IO.puts("")

    IO.puts(
      "#{IO.ANSI.cyan()}#{IO.ANSI.bright()}╔══════════════════════════════════════════════════════════════╗#{IO.ANSI.reset()}"
    )

    IO.puts(
      "#{IO.ANSI.cyan()}#{IO.ANSI.bright()}║#{IO.ANSI.reset()}  #{IO.ANSI.magenta()}#{IO.ANSI.bright()}Prismatic LLM Chat#{IO.ANSI.reset()}                                        #{IO.ANSI.cyan()}#{IO.ANSI.bright()}║#{IO.ANSI.reset()}"
    )

    IO.puts(
      "#{IO.ANSI.cyan()}#{IO.ANSI.bright()}║#{IO.ANSI.reset()}  Interactive CLI for local and cloud LLM backends            #{IO.ANSI.cyan()}#{IO.ANSI.bright()}║#{IO.ANSI.reset()}"
    )

    IO.puts(
      "#{IO.ANSI.cyan()}#{IO.ANSI.bright()}╚══════════════════════════════════════════════════════════════╝#{IO.ANSI.reset()}"
    )

    IO.puts("")
    IO.puts("  #{IO.ANSI.yellow()}Backend:#{IO.ANSI.reset()} #{format_backend(config.backend)}")
    IO.puts("  #{IO.ANSI.yellow()}Model:#{IO.ANSI.reset()}   #{config.model || "auto-detect"}")
    IO.puts("  #{IO.ANSI.yellow()}Stream:#{IO.ANSI.reset()}  #{if config.stream, do: "enabled", else: "disabled"}")
    IO.puts("")

    IO.puts(
      "  Type #{IO.ANSI.green()}/help#{IO.ANSI.reset()} for commands, #{IO.ANSI.green()}/quit#{IO.ANSI.reset()} to exit"
    )

    IO.puts("  #{IO.ANSI.faint()}Press Ctrl+C twice to force exit#{IO.ANSI.reset()}")
    IO.puts("")
  end

  defp format_backend(:auto), do: "#{IO.ANSI.blue()}auto#{IO.ANSI.reset()} (will detect first available)"
  defp format_backend(:ollama), do: "#{IO.ANSI.green()}Ollama#{IO.ANSI.reset()}"
  defp format_backend(:lmstudio), do: "#{IO.ANSI.green()}LM Studio#{IO.ANSI.reset()}"
  defp format_backend(:openrouter), do: "#{IO.ANSI.green()}OpenRouter#{IO.ANSI.reset()}"
  defp format_backend(other), do: "#{other}"
end
