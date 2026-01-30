defmodule Mix.Tasks.Ollama.Chat do
  @moduledoc """
  Interactive CLI for Ollama local LLM conversations.

  ## Usage

      # Simple chat
      mix ollama.chat "Explain GenServer in Elixir"

      # With model selection
      mix ollama.chat --model llama3.1:8b "Write a haiku"

      # Interactive mode
      mix ollama.chat --interactive

      # Streaming mode
      mix ollama.chat --stream "Write a tutorial"

      # With system prompt
      mix ollama.chat --system "You are an Elixir expert" "How do I use ETS?"

      # List available models
      mix ollama.chat --list-models

  ## Options

      --model, -m      Model to use (default: qwen2.5:7b-instruct)
      --stream, -s     Enable streaming output
      --interactive, -i Enable interactive conversation mode
      --system         System prompt to use
      --temperature    Sampling temperature (default: 0.7)
      --list-models    List available Ollama models
      --verbose, -v    Show detailed response metadata
      --health         Check Ollama server health

  ## Available Models (common)

      - qwen2.5:7b-instruct (default, fast, good quality)
      - llama3.1:8b (good general purpose)
      - mistral:7b (fast, efficient)
      - codellama:7b (code-focused)
      - deepseek-coder:6.7b (code generation)

  """

  use Mix.Task

  @shortdoc "Interactive Ollama local LLM CLI"

  @switches [
    model: :string,
    stream: :boolean,
    interactive: :boolean,
    system: :string,
    temperature: :float,
    list_models: :boolean,
    verbose: :boolean,
    health: :boolean
  ]

  @aliases [
    m: :model,
    s: :stream,
    i: :interactive,
    v: :verbose,
    l: :list_models
  ]

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    {opts, remaining, _} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    prompt = Enum.join(remaining, " ")

    cond do
      opts[:health] ->
        check_health()

      opts[:list_models] ->
        list_models()

      opts[:interactive] ->
        run_interactive(opts)

      prompt != "" ->
        run_single(prompt, opts)

      true ->
        print_help()
    end
  end

  defp check_health do
    alias Prismatic.LLM.Bridges.OllamaBridge

    IO.puts("\n🔍 Checking Ollama server...")

    case OllamaBridge.health_check() do
      :ok ->
        IO.puts("#{IO.ANSI.green()}✓ Ollama is running#{IO.ANSI.reset()}")

      {:error, reason} ->
        IO.puts("#{IO.ANSI.red()}✗ Ollama is not available: #{inspect(reason)}#{IO.ANSI.reset()}")
        IO.puts("\nMake sure Ollama is running:")
        IO.puts("  ollama serve")
    end
  end

  defp list_models do
    alias Prismatic.LLM.Bridges.OllamaBridge

    IO.puts("\n📦 Available Ollama Models\n")

    case OllamaBridge.list_models() do
      {:ok, models} ->
        models
        |> Enum.sort_by(& &1["name"])
        |> Enum.each(fn model ->
          name = model["name"]
          size = format_size(model["size"])
          IO.puts("  #{IO.ANSI.cyan()}#{name}#{IO.ANSI.reset()} (#{size})")
        end)

        IO.puts("\nTotal: #{length(models)} models")

      {:error, reason} ->
        IO.puts("#{IO.ANSI.red()}Error listing models: #{inspect(reason)}#{IO.ANSI.reset()}")
    end
  end

  defp run_single(prompt, opts) do
    alias Prismatic.LLM.Bridges.OllamaBridge

    model = opts[:model] || "qwen2.5:7b-instruct"

    IO.puts("\n#{IO.ANSI.cyan()}🦙 Ollama#{IO.ANSI.reset()}")
    IO.puts("#{IO.ANSI.faint()}Model: #{model}#{IO.ANSI.reset()}\n")

    if opts[:stream] do
      run_streaming(prompt, opts)
    else
      run_normal(prompt, opts)
    end
  end

  defp run_normal(prompt, opts) do
    alias Prismatic.LLM.Bridges.OllamaBridge

    chat_opts = build_opts(opts)

    case OllamaBridge.chat(prompt, chat_opts) do
      {:ok, result} ->
        IO.puts(result.response)

        if opts[:verbose] do
          print_metadata(result)
        end

      {:error, reason} ->
        IO.puts("#{IO.ANSI.red()}Error: #{inspect(reason)}#{IO.ANSI.reset()}")
    end
  end

  defp run_streaming(prompt, opts) do
    alias Prismatic.LLM.Bridges.OllamaBridge

    chat_opts = build_opts(opts)

    callback = fn chunk ->
      IO.write(chunk)
    end

    case OllamaBridge.stream(prompt, callback, chat_opts) do
      {:ok, _text} ->
        IO.puts("\n")

      {:error, reason} ->
        IO.puts("\n#{IO.ANSI.red()}Error: #{inspect(reason)}#{IO.ANSI.reset()}")
    end
  end

  defp run_interactive(opts) do
    alias Prismatic.LLM.Bridges.OllamaBridge

    model = opts[:model] || "qwen2.5:7b-instruct"

    IO.puts("\n#{IO.ANSI.cyan()}🦙 Ollama Interactive Mode#{IO.ANSI.reset()}")
    IO.puts("#{IO.ANSI.faint()}Type 'exit' to quit, 'clear' to reset conversation#{IO.ANSI.reset()}")
    IO.puts("#{IO.ANSI.faint()}Model: #{model}#{IO.ANSI.reset()}\n")

    session_opts = build_opts(opts)
    session = OllamaBridge.new_session(session_opts)

    interactive_loop(session, opts)
  end

  defp interactive_loop(session, opts) do
    alias Prismatic.LLM.Bridges.OllamaBridge

    prompt = IO.gets("#{IO.ANSI.green()}You: #{IO.ANSI.reset()}") |> String.trim()

    case prompt do
      "exit" ->
        IO.puts("\n#{IO.ANSI.cyan()}Session ended.#{IO.ANSI.reset()}")

      "clear" ->
        IO.puts("#{IO.ANSI.yellow()}Conversation cleared.#{IO.ANSI.reset()}\n")
        new_session = OllamaBridge.new_session(build_opts(opts))
        interactive_loop(new_session, opts)

      "" ->
        interactive_loop(session, opts)

      user_input ->
        IO.write("#{IO.ANSI.cyan()}Assistant: #{IO.ANSI.reset()}")

        case OllamaBridge.continue(session, user_input) do
          {:ok, updated_session, response} ->
            IO.puts(response)
            IO.puts("")
            interactive_loop(updated_session, opts)

          {:error, reason} ->
            IO.puts("#{IO.ANSI.red()}Error: #{inspect(reason)}#{IO.ANSI.reset()}\n")
            interactive_loop(session, opts)
        end
    end
  end

  defp build_opts(opts) do
    Enum.reduce(opts, [], fn
      {:model, v}, acc -> [{:model, v} | acc]
      {:system, v}, acc -> [{:system, v} | acc]
      {:temperature, v}, acc -> [{:temperature, v} | acc]
      _, acc -> acc
    end)
  end

  defp print_metadata(result) do
    IO.puts("\n#{IO.ANSI.faint()}---#{IO.ANSI.reset()}")
    IO.puts("#{IO.ANSI.faint()}Model: #{result.model}#{IO.ANSI.reset()}")
    IO.puts("#{IO.ANSI.faint()}Eval tokens: #{result.eval_count}#{IO.ANSI.reset()}")

    if result.eval_duration > 0 do
      tokens_per_sec = result.eval_count / (result.eval_duration / 1_000_000_000)
      IO.puts("#{IO.ANSI.faint()}Speed: #{Float.round(tokens_per_sec, 1)} tokens/s#{IO.ANSI.reset()}")
    end

    IO.puts("#{IO.ANSI.faint()}Latency: #{result.latency_ms}ms#{IO.ANSI.reset()}")
    IO.puts("#{IO.ANSI.faint()}Cost: $0.00 (local)#{IO.ANSI.reset()}")
  end

  defp format_size(bytes) when is_integer(bytes) do
    cond do
      bytes >= 1_000_000_000 -> "#{Float.round(bytes / 1_000_000_000, 1)} GB"
      bytes >= 1_000_000 -> "#{Float.round(bytes / 1_000_000, 1)} MB"
      true -> "#{bytes} B"
    end
  end

  defp format_size(_), do: "unknown"

  defp print_help do
    IO.puts(@moduledoc)
  end
end
