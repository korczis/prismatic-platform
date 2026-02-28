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
  alias PrismaticWeb.LLM.CLI.TaskHelpers

  @impl Mix.Task
  @spec run(list()) :: :ok
  def run(args) do
    {opts, _remaining, _invalid} = TaskHelpers.parse_args(args)

    if Map.get(opts, :help) do
      Mix.Task.run("help", ["llm.chat"])
    else
      # Start required applications
      {:ok, _} = Application.ensure_all_started(:req)
      Mix.Task.run("app.start")

      # Parse options with defaults
      config = TaskHelpers.build_config(opts)

      # Display welcome screen
      TaskHelpers.display_welcome(config)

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
end
