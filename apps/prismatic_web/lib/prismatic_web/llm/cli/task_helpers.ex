defmodule PrismaticWeb.LLM.CLI.TaskHelpers do
  @moduledoc """
  Helper functions for LLM CLI Mix task.

  Extracted from Mix.Tasks.Llm.Chat for testability.
  All functions are public and documented for easy testing.
  """

  @doc """
  Builds configuration map from parsed options.

  ## Examples

      iex> TaskHelpers.build_config([backend: "ollama", model: "test"])
      %{backend: :ollama, model: "test", ...}
  """
  @spec build_config(keyword()) :: map()
  def build_config(opts) do
    %{
      backend: determine_backend(Map.get(opts, :backend)),
      model: opts[:model] || get_default_model(Map.get(opts, :backend)),
      system_prompt: opts[:system] || default_system_prompt(),
      temperature: Map.get(opts, :temperature, 0.7),
      stream: Keyword.get(opts, :stream, true)
    }
  end

  @doc """
  Determines backend atom from string or environment variable.

  ## Examples

      iex> TaskHelpers.determine_backend("ollama")
      :ollama

      iex> TaskHelpers.determine_backend(nil)
      :auto  # or value from LLM_BACKEND env
  """
  @spec determine_backend(String.t() | nil) :: atom()
  def determine_backend(nil) do
    case System.get_env("LLM_BACKEND") do
      "ollama" -> :ollama
      "lmstudio" -> :lmstudio
      "openrouter" -> :openrouter
      _ -> :auto
    end
  end

  def determine_backend("ollama"), do: :ollama
  def determine_backend("lmstudio"), do: :lmstudio
  def determine_backend("openrouter"), do: :openrouter
  def determine_backend("auto"), do: :auto
  def determine_backend(_), do: :auto

  @doc """
  Gets default model from environment variable based on backend.

  ## Examples

      iex> System.put_env("OLLAMA_MODEL", "llama3")
      iex> TaskHelpers.get_default_model("ollama")
      "llama3"
  """
  @spec get_default_model(String.t() | nil) :: String.t() | nil
  def get_default_model(backend) do
    case backend do
      "ollama" -> System.get_env("OLLAMA_MODEL")
      "lmstudio" -> System.get_env("LMSTUDIO_MODEL")
      "openrouter" -> System.get_env("OPENROUTER_MODEL", "meta-llama/llama-3.1-8b-instruct")
      _ -> nil
    end
  end

  @doc """
  Returns default system prompt for chat.
  """
  @spec default_system_prompt() :: String.t()
  def default_system_prompt do
    """
    You are a helpful AI assistant. Be concise and direct in your responses.
    When asked about code, provide practical examples.
    """
  end

  @doc """
  Displays welcome screen with configuration info.
  """
  @spec display_welcome(map()) :: :ok
  def display_welcome(config) do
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
    :ok
  end

  @doc """
  Formats backend atom for display with ANSI colors.

  ## Examples

      iex> TaskHelpers.format_backend(:ollama)
      # Returns colored string "Ollama"
  """
  @spec format_backend(atom()) :: String.t()
  def format_backend(:auto), do: "#{IO.ANSI.blue()}auto#{IO.ANSI.reset()} (will detect first available)"
  def format_backend(:ollama), do: "#{IO.ANSI.green()}Ollama#{IO.ANSI.reset()}"
  def format_backend(:lmstudio), do: "#{IO.ANSI.green()}LM Studio#{IO.ANSI.reset()}"
  def format_backend(:openrouter), do: "#{IO.ANSI.green()}OpenRouter#{IO.ANSI.reset()}"
  def format_backend(other), do: "#{other}"

  @doc """
  Returns the CLI switches configuration.
  """
  @spec switches() :: keyword()
  def switches do
    [
      backend: :string,
      model: :string,
      system: :string,
      temperature: :float,
      stream: :boolean,
      help: :boolean
    ]
  end

  @doc """
  Returns the CLI aliases configuration.
  """
  @spec aliases() :: keyword()
  def aliases do
    [
      b: :backend,
      m: :model,
      s: :system,
      t: :temperature,
      h: :help
    ]
  end

  @doc """
  Parses command line arguments.
  """
  @spec parse_args(list()) :: {keyword(), list(), list()}
  def parse_args(args) do
    OptionParser.parse(args, switches: switches(), aliases: aliases())
  end
end
