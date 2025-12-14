defmodule Mix.Tasks.Llm.Chat do
  @shortdoc "Interactive CLI/TUI chat with LLM backends (Ollama, LM Studio, OpenRouter)"

  @moduledoc """
  Interactive CLI/TUI chat interface for LLM backends.

  Similar to Claude Code, but works with local LLM backends like Ollama,
  LM Studio, or cloud services like OpenRouter.

  ## Usage

      mix llm.chat                      # Auto-select first available backend
      mix llm.chat --backend ollama     # Use Ollama specifically
      mix llm.chat --backend lmstudio   # Use LM Studio
      mix llm.chat --backend openrouter # Use OpenRouter (requires API key)
      mix llm.chat --model llama3.1:8b  # Use specific model
      mix llm.chat --system "You are a helpful Elixir expert"

  ## Options

      --backend, -b   LLM backend to use (ollama, lmstudio, openrouter, auto)
      --model, -m     Model to use (backend-specific)
      --system, -s    System prompt for the conversation
      --temperature   Sampling temperature (0.0-2.0, default: 0.7)
      --no-stream     Disable streaming output

  ## Interactive Commands

  Once in the chat, you can use these commands:

      /help           Show available commands
      /model [name]   Switch or show current model
      /backend [name] Switch or show current backend
      /models         List available models
      /clear          Clear conversation history
      /history        Show conversation history
      /save [file]    Save conversation to file
      /load [file]    Load conversation from file
      /config         Show current configuration
      /quit, /exit    Exit the chat

  ## Environment Variables

      LLM_BACKEND       Default backend (ollama, lmstudio, openrouter)
      OLLAMA_HOST       Ollama server URL (default: http://127.0.0.1:11434)
      OLLAMA_MODEL      Default Ollama model
      LMSTUDIO_HOST     LM Studio server URL (default: http://127.0.0.1:1234)
      LMSTUDIO_MODEL    Default LM Studio model
      OPENROUTER_API_KEY  OpenRouter API key
      OPENROUTER_MODEL    Default OpenRouter model

  ## Examples

      # Start chat with auto-detected backend
      $ mix llm.chat

      # Chat with Ollama using llama3.1
      $ mix llm.chat -b ollama -m llama3.1:8b

      # Chat with custom system prompt
      $ mix llm.chat -s "You are a senior Elixir developer. Be concise."

  ## Related

      mix llm.health  # Check LLM backend health and configuration
  """

  use Mix.Task

  alias PrismaticWeb.LLM.CLI.Session

  @switches [
    backend: :string,
    model: :string,
    system: :string,
    temperature: :float,
    stream: :boolean,
    help: :boolean
  ]

  @aliases [
    b: :backend,
    m: :model,
    s: :system,
    t: :temperature,
    h: :help
  ]

  @impl Mix.Task
  @spec run(list()) :: :ok
  def run(args) do
    {opts, _remaining, _invalid} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    if opts[:help] do
      Mix.Task.run("help", ["llm.chat"])
    else
      # Start required applications
      {:ok, _} = Application.ensure_all_started(:req)
      Mix.Task.run("app.start")

      # Parse options with defaults
      config = build_config(opts)

      # Display welcome screen
      display_welcome(config)

      # Start interactive session
      case Session.start(config) do
        {:ok, _pid} ->
          Session.run_loop()

        {:error, reason} ->
          IO.puts("\n#{IO.ANSI.red()}Error starting chat session: #{inspect(reason)}#{IO.ANSI.reset()}")
          System.halt(1)
      end
    end

    :ok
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

  defp default_system_prompt do
    """
    You are a helpful AI assistant. Be concise and direct in your responses.
    When asked about code, provide practical examples.
    """
  end

  defp display_welcome(config) do
    IO.puts("")
    IO.puts("#{IO.ANSI.cyan()}#{IO.ANSI.bright()}╔══════════════════════════════════════════════════════════════╗#{IO.ANSI.reset()}")
    IO.puts("#{IO.ANSI.cyan()}#{IO.ANSI.bright()}║#{IO.ANSI.reset()}  #{IO.ANSI.magenta()}#{IO.ANSI.bright()}Prismatic LLM Chat#{IO.ANSI.reset()}                                        #{IO.ANSI.cyan()}#{IO.ANSI.bright()}║#{IO.ANSI.reset()}")
    IO.puts("#{IO.ANSI.cyan()}#{IO.ANSI.bright()}║#{IO.ANSI.reset()}  Interactive CLI for local and cloud LLM backends            #{IO.ANSI.cyan()}#{IO.ANSI.bright()}║#{IO.ANSI.reset()}")
    IO.puts("#{IO.ANSI.cyan()}#{IO.ANSI.bright()}╚══════════════════════════════════════════════════════════════╝#{IO.ANSI.reset()}")
    IO.puts("")
    IO.puts("  #{IO.ANSI.yellow()}Backend:#{IO.ANSI.reset()} #{format_backend(config.backend)}")
    IO.puts("  #{IO.ANSI.yellow()}Model:#{IO.ANSI.reset()}   #{config.model || "auto-detect"}")
    IO.puts("  #{IO.ANSI.yellow()}Stream:#{IO.ANSI.reset()}  #{if config.stream, do: "enabled", else: "disabled"}")
    IO.puts("")
    IO.puts("  Type #{IO.ANSI.green()}/help#{IO.ANSI.reset()} for commands, #{IO.ANSI.green()}/quit#{IO.ANSI.reset()} to exit")
    IO.puts("  #{IO.ANSI.faint()}Press Ctrl+C twice to force exit#{IO.ANSI.reset()}")
    IO.puts("")
  end

  defp format_backend(:auto), do: "#{IO.ANSI.blue()}auto#{IO.ANSI.reset()} (will detect first available)"
  defp format_backend(:ollama), do: "#{IO.ANSI.green()}Ollama#{IO.ANSI.reset()}"
  defp format_backend(:lmstudio), do: "#{IO.ANSI.green()}LM Studio#{IO.ANSI.reset()}"
  defp format_backend(:openrouter), do: "#{IO.ANSI.green()}OpenRouter#{IO.ANSI.reset()}"
  defp format_backend(other), do: "#{other}"
end
