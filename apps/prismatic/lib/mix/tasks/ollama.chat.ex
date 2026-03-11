defmodule Mix.Tasks.Ollama.Chat do
  @moduledoc """
  Interactive CLI for Ollama local LLM conversations.

  This is a lightweight, standalone CLI that doesn't require the full Prismatic
  application to be running. It uses the `req` library for HTTP requests.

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

  @base_url "http://localhost:11434"
  @default_model "qwen2.5:7b-instruct"
  @default_temperature 0.7
  @chat_models ~w(qwen2.5 qwen2.5-coder mistral llama3 llama3.1 gemma gemma2 phi phi3 codellama deepseek-v3)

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
    # Only start required applications - not the full app
    Application.ensure_all_started(:req)

    {opts, remaining, _} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    prompt = Enum.join(remaining, " ")

    cond do
      Map.get(opts, :health) ->
        check_health()

      Map.get(opts, :list_models) ->
        list_models()

      Map.get(opts, :interactive) ->
        run_interactive(opts)

      prompt != "" ->
        run_single(prompt, opts)

      true ->
        print_help()
    end
  end

  defp check_health do
    IO.puts("\n🔍 Checking Ollama server...")

    case Req.get("#{@base_url}/api/tags", receive_timeout: 5_000) do
      {:ok, %{status: 200}} ->
        IO.puts("#{IO.ANSI.green()}✓ Ollama is running#{IO.ANSI.reset()}")

      {:ok, %{status: status}} ->
        IO.puts("#{IO.ANSI.red()}✗ Ollama returned status #{status}#{IO.ANSI.reset()}")

      {:error, reason} ->
        IO.puts("#{IO.ANSI.red()}✗ Ollama is not available: #{inspect(reason)}#{IO.ANSI.reset()}")
        IO.puts("\nMake sure Ollama is running:")
        IO.puts("  ollama serve")
    end
  end

  defp list_models do
    IO.puts("\n📦 Available Ollama Models\n")

    case Req.get("#{@base_url}/api/tags", receive_timeout: 10_000) do
      {:ok, %{status: 200, body: %{"models" => models}}} ->
        models
        |> Enum.sort_by(& &1["name"])
        |> Enum.each(fn model ->
          name = model["name"]
          size = format_size(model["size"])
          IO.puts("  #{IO.ANSI.cyan()}#{name}#{IO.ANSI.reset()} (#{size})")
        end)

        IO.puts("\nTotal: #{length(models)} models")

      {:ok, %{status: status}} ->
        IO.puts("#{IO.ANSI.red()}Error: API returned status #{status}#{IO.ANSI.reset()}")

      {:error, reason} ->
        IO.puts("#{IO.ANSI.red()}Error listing models: #{inspect(reason)}#{IO.ANSI.reset()}")
    end
  end

  defp run_single(prompt, opts) do
    model = opts[:model] || @default_model

    IO.puts("\n#{IO.ANSI.cyan()}🦙 Ollama#{IO.ANSI.reset()}")
    IO.puts("#{IO.ANSI.faint()}Model: #{model}#{IO.ANSI.reset()}\n")

    if Map.get(opts, :stream) do
      run_streaming(prompt, opts)
    else
      run_normal(prompt, opts)
    end
  end

  defp run_normal(prompt, opts) do
    model = opts[:model] || @default_model
    temperature = opts[:temperature] || @default_temperature
    start_time = System.monotonic_time(:millisecond)

    {url, body} = build_request(prompt, model, temperature, opts, false)

    case Req.post(url, json: body, receive_timeout: 120_000) do
      {:ok, %{status: 200, body: response_body}} ->
        latency_ms = System.monotonic_time(:millisecond) - start_time
        content = extract_content(response_body)
        IO.puts(content)

        if Map.get(opts, :verbose) do
          print_metadata(response_body, model, latency_ms)
        end

      {:ok, %{status: status, body: body}} ->
        IO.puts(
          "#{IO.ANSI.red()}Error: API returned status #{status}: #{inspect(body)}#{IO.ANSI.reset()}"
        )

      {:error, reason} ->
        IO.puts("#{IO.ANSI.red()}Error: #{inspect(reason)}#{IO.ANSI.reset()}")
    end
  end

  defp run_streaming(prompt, opts) do
    model = opts[:model] || @default_model
    temperature = opts[:temperature] || @default_temperature

    {url, body} = build_request(prompt, model, temperature, opts, true)

    # Use Req with streaming
    case Req.post(url,
           json: body,
           receive_timeout: 300_000,
           into: fn {:data, data}, acc ->
             # Parse streaming response (newline-delimited JSON)
             data
             |> String.split("\n", trim: true)
             |> Enum.each(fn line ->
               case Jason.decode(line) do
                 {:ok, %{"message" => %{"content" => content}}} ->
                   IO.write(content)

                 {:ok, %{"response" => content}} ->
                   IO.write(content)

                 {:ok, %{"done" => true}} ->
                   :ok

                 _ ->
                   :ok
               end
             end)

             {:cont, acc}
           end
         ) do
      {:ok, _} ->
        IO.puts("\n")

      {:error, reason} ->
        IO.puts("\n#{IO.ANSI.red()}Error: #{inspect(reason)}#{IO.ANSI.reset()}")
    end
  end

  defp run_interactive(opts) do
    model = opts[:model] || @default_model

    IO.puts("\n#{IO.ANSI.cyan()}🦙 Ollama Interactive Mode#{IO.ANSI.reset()}")

    IO.puts(
      "#{IO.ANSI.faint()}Type 'exit' to quit, 'clear' to reset conversation#{IO.ANSI.reset()}"
    )

    IO.puts("#{IO.ANSI.faint()}Model: #{model}#{IO.ANSI.reset()}\n")

    system_prompt = Map.get(opts, :system)
    initial_messages = if system_prompt, do: [%{role: "system", content: system_prompt}], else: []

    interactive_loop(initial_messages, opts)
  end

  defp interactive_loop(messages, opts) do
    prompt = IO.gets("#{IO.ANSI.green()}You: #{IO.ANSI.reset()}") |> String.trim()

    case prompt do
      "exit" ->
        IO.puts("\n#{IO.ANSI.cyan()}Session ended.#{IO.ANSI.reset()}")

      "clear" ->
        IO.puts("#{IO.ANSI.yellow()}Conversation cleared.#{IO.ANSI.reset()}\n")
        system_prompt = Map.get(opts, :system)

        initial_messages =
          if system_prompt, do: [%{role: "system", content: system_prompt}], else: []

        interactive_loop(initial_messages, opts)

      "" ->
        interactive_loop(messages, opts)

      user_input ->
        IO.write("#{IO.ANSI.cyan()}Assistant: #{IO.ANSI.reset()}")

        model = opts[:model] || @default_model
        temperature = opts[:temperature] || @default_temperature
        updated_messages = messages ++ [%{role: "user", content: user_input}]

        url = "#{@base_url}/api/chat"

        body = %{
          model: model,
          messages: updated_messages,
          stream: false,
          options: %{temperature: temperature}
        }

        case Req.post(url, json: body, receive_timeout: 120_000) do
          {:ok, %{status: 200, body: %{"message" => %{"content" => content}}}} ->
            IO.puts(content)
            IO.puts("")
            final_messages = updated_messages ++ [%{role: "assistant", content: content}]
            interactive_loop(final_messages, opts)

          {:ok, %{status: status, body: error_body}} ->
            IO.puts(
              "#{IO.ANSI.red()}Error: API returned #{status}: #{inspect(error_body)}#{IO.ANSI.reset()}\n"
            )

            interactive_loop(messages, opts)

          {:error, reason} ->
            IO.puts("#{IO.ANSI.red()}Error: #{inspect(reason)}#{IO.ANSI.reset()}\n")
            interactive_loop(messages, opts)
        end
    end
  end

  defp build_request(prompt, model, temperature, opts, stream) do
    if supports_chat?(model) do
      messages = prepare_messages(prompt, opts)

      body = %{
        model: model,
        messages: messages,
        stream: stream,
        options: %{temperature: temperature}
      }

      {"#{@base_url}/api/chat", body}
    else
      prompt_text = prepare_prompt_text(prompt, opts)

      body = %{
        model: model,
        prompt: prompt_text,
        stream: stream,
        options: %{temperature: temperature}
      }

      {"#{@base_url}/api/generate", body}
    end
  end

  defp supports_chat?(model) do
    model_base = model |> String.split(":") |> List.first() |> String.downcase()
    Enum.any?(@chat_models, &String.contains?(model_base, &1))
  end

  defp prepare_messages(prompt, opts) do
    system_prompt = Map.get(opts, :system)

    if system_prompt do
      [
        %{role: "system", content: system_prompt},
        %{role: "user", content: prompt}
      ]
    else
      [%{role: "user", content: prompt}]
    end
  end

  defp prepare_prompt_text(prompt, opts) do
    system_prompt = Map.get(opts, :system)

    if system_prompt do
      "#{system_prompt}\n\nUser: #{prompt}\n\nAssistant:"
    else
      prompt
    end
  end

  defp extract_content(%{"message" => %{"content" => content}}), do: content
  defp extract_content(%{"response" => response}), do: response
  defp extract_content(_), do: ""

  defp print_metadata(response, model, latency_ms) do
    IO.puts("\n#{IO.ANSI.faint()}---#{IO.ANSI.reset()}")
    IO.puts("#{IO.ANSI.faint()}Model: #{model}#{IO.ANSI.reset()}")

    eval_count = Map.get(response, "eval_count", 0)
    eval_duration = Map.get(response, "eval_duration", 0)

    IO.puts("#{IO.ANSI.faint()}Eval tokens: #{eval_count}#{IO.ANSI.reset()}")

    if eval_duration > 0 do
      tokens_per_sec = eval_count / (eval_duration / 1_000_000_000)

      IO.puts(
        "#{IO.ANSI.faint()}Speed: #{Float.round(tokens_per_sec, 1)} tokens/s#{IO.ANSI.reset()}"
      )
    end

    IO.puts("#{IO.ANSI.faint()}Latency: #{latency_ms}ms#{IO.ANSI.reset()}")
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
