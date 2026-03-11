defmodule Mix.Tasks.Chatgpt.Chat do
  @moduledoc """
  Interactive CLI for ChatGPT conversations.

  ## Usage

      # Simple chat
      mix chatgpt.chat "Explain GenServer in Elixir"

      # With model selection
      mix chatgpt.chat --model gpt-4o-mini "Write a haiku"

      # Interactive mode
      mix chatgpt.chat --interactive

      # Streaming mode
      mix chatgpt.chat --stream "Write a tutorial"

      # With system prompt
      mix chatgpt.chat --system "You are a helpful Elixir expert" "How do I use ETS?"

      # Check cost estimate
      mix chatgpt.chat --estimate "Write a 1000 word essay"

  ## Options

      --model, -m      Model to use (default: gpt-4o)
      --stream, -s     Enable streaming output
      --interactive, -i Enable interactive conversation mode
      --system         System prompt to use
      --temperature    Sampling temperature 0.0-2.0 (default: 0.7)
      --max-tokens     Maximum response tokens (default: 4096)
      --estimate       Show cost estimate without sending
      --verbose, -v    Show detailed response metadata

  """

  use Mix.Task

  @shortdoc "Interactive ChatGPT CLI"

  @switches [
    model: :string,
    stream: :boolean,
    interactive: :boolean,
    system: :string,
    temperature: :float,
    max_tokens: :integer,
    estimate: :boolean,
    verbose: :boolean
  ]

  @aliases [
    m: :model,
    s: :stream,
    i: :interactive,
    v: :verbose
  ]

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    {opts, remaining, _} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    prompt = Enum.join(remaining, " ")

    cond do
      Map.get(opts, :interactive) ->
        run_interactive(opts)

      Map.get(opts, :estimate) && prompt != "" ->
        estimate_cost(prompt, opts)

      prompt != "" ->
        run_single(prompt, opts)

      true ->
        print_help()
    end
  end

  defp run_single(prompt, opts) do
    alias Prismatic.LLM.Bridges.ChatGPTBridge

    chat_opts = build_opts(opts)

    IO.puts("\n#{IO.ANSI.cyan()}🤖 ChatGPT#{IO.ANSI.reset()}")
    IO.puts("#{IO.ANSI.faint()}Model: #{opts[:model] || "gpt-4o"}#{IO.ANSI.reset()}\n")

    if Map.get(opts, :stream) do
      run_streaming(prompt, chat_opts, opts)
    else
      run_normal(prompt, chat_opts, opts)
    end
  end

  defp run_normal(prompt, chat_opts, opts) do
    alias Prismatic.LLM.Bridges.ChatGPTBridge

    case ChatGPTBridge.chat(prompt, chat_opts) do
      {:ok, result} ->
        IO.puts(result.response)

        if Map.get(opts, :verbose) do
          print_metadata(result)
        end

      {:error, reason} ->
        IO.puts("#{IO.ANSI.red()}Error: #{inspect(reason)}#{IO.ANSI.reset()}")
    end
  end

  defp run_streaming(prompt, chat_opts, opts) do
    alias Prismatic.LLM.Bridges.ChatGPTBridge

    callback = fn chunk ->
      IO.write(chunk)
    end

    case ChatGPTBridge.stream(prompt, callback, chat_opts) do
      {:ok, _text, usage} ->
        IO.puts("\n")

        if Map.get(opts, :verbose) do
          IO.puts("\n#{IO.ANSI.faint()}Tokens: #{usage.total_tokens}#{IO.ANSI.reset()}")
        end

      {:error, reason} ->
        IO.puts("\n#{IO.ANSI.red()}Error: #{inspect(reason)}#{IO.ANSI.reset()}")
    end
  end

  defp run_interactive(opts) do
    alias Prismatic.LLM.Bridges.ChatGPTBridge

    IO.puts("\n#{IO.ANSI.cyan()}🤖 ChatGPT Interactive Mode#{IO.ANSI.reset()}")

    IO.puts(
      "#{IO.ANSI.faint()}Type 'exit' to quit, 'clear' to reset conversation#{IO.ANSI.reset()}"
    )

    IO.puts("#{IO.ANSI.faint()}Model: #{opts[:model] || "gpt-4o"}#{IO.ANSI.reset()}\n")

    session_opts = build_opts(opts)
    session = ChatGPTBridge.new_session(session_opts)

    interactive_loop(session, opts)
  end

  defp interactive_loop(session, opts) do
    alias Prismatic.LLM.Bridges.ChatGPTBridge

    prompt = IO.gets("#{IO.ANSI.green()}You: #{IO.ANSI.reset()}") |> String.trim()

    case prompt do
      "exit" ->
        IO.puts(
          "\n#{IO.ANSI.cyan()}Session cost: $#{Float.round(session.total_cost, 4)}#{IO.ANSI.reset()}"
        )

        IO.puts("#{IO.ANSI.faint()}Total tokens: #{session.total_tokens}#{IO.ANSI.reset()}")

      "clear" ->
        IO.puts("#{IO.ANSI.yellow()}Conversation cleared.#{IO.ANSI.reset()}\n")
        new_session = ChatGPTBridge.new_session(build_opts(opts))
        interactive_loop(new_session, opts)

      "" ->
        interactive_loop(session, opts)

      user_input ->
        IO.write("#{IO.ANSI.cyan()}Assistant: #{IO.ANSI.reset()}")

        case ChatGPTBridge.continue(session, user_input) do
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

  defp estimate_cost(prompt, opts) do
    # Rough token estimation: ~4 chars per token
    estimated_input_tokens = div(String.length(prompt), 4)
    estimated_output_tokens = Map.get(opts, :max_tokens, 4096)

    model = opts[:model] || "gpt-4o"

    pricing = %{
      "gpt-4o" => %{input: 2.50, output: 10.00},
      "gpt-4o-mini" => %{input: 0.15, output: 0.60},
      "gpt-4-turbo" => %{input: 10.00, output: 30.00},
      "gpt-4" => %{input: 30.00, output: 60.00},
      "gpt-3.5-turbo" => %{input: 0.50, output: 1.50}
    }

    model_pricing = Map.get(pricing, model, %{input: 2.50, output: 10.00})

    min_cost = estimated_input_tokens * model_pricing.input / 1_000_000
    max_cost = min_cost + estimated_output_tokens * model_pricing.output / 1_000_000

    IO.puts("\n#{IO.ANSI.cyan()}📊 Cost Estimate#{IO.ANSI.reset()}")
    IO.puts("#{IO.ANSI.faint()}Model: #{model}#{IO.ANSI.reset()}")
    IO.puts("Estimated input tokens: ~#{estimated_input_tokens}")
    IO.puts("Max output tokens: #{estimated_output_tokens}")
    IO.puts("")
    IO.puts("#{IO.ANSI.green()}Minimum cost: $#{Float.round(min_cost, 6)}#{IO.ANSI.reset()}")
    IO.puts("#{IO.ANSI.yellow()}Maximum cost: $#{Float.round(max_cost, 6)}#{IO.ANSI.reset()}")
  end

  defp build_opts(opts) do
    Enum.reduce(opts, [], fn
      {:model, v}, acc -> [{:model, v} | acc]
      {:system, v}, acc -> [{:system, v} | acc]
      {:temperature, v}, acc -> [{:temperature, v} | acc]
      {:max_tokens, v}, acc -> [{:max_tokens, v} | acc]
      _, acc -> acc
    end)
  end

  defp print_metadata(result) do
    IO.puts("\n#{IO.ANSI.faint()}---#{IO.ANSI.reset()}")
    IO.puts("#{IO.ANSI.faint()}Model: #{result.model}#{IO.ANSI.reset()}")

    IO.puts(
      "#{IO.ANSI.faint()}Tokens: #{result.usage.total_tokens} (in: #{result.usage.input_tokens}, out: #{result.usage.output_tokens})#{IO.ANSI.reset()}"
    )

    IO.puts("#{IO.ANSI.faint()}Cost: $#{result.cost}#{IO.ANSI.reset()}")
    IO.puts("#{IO.ANSI.faint()}Latency: #{result.latency_ms}ms#{IO.ANSI.reset()}")
  end

  defp print_help do
    IO.puts(@moduledoc)
  end
end
