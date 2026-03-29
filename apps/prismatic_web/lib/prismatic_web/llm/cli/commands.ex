defmodule PrismaticWeb.LLM.CLI.Commands do
  @moduledoc """
  Slash command handling for LLM CLI chat.

  Provides interactive commands for managing the chat session,
  switching backends/models, and controlling conversation flow.

  ## Available Commands

  - `/help` - Display available commands
  - `/model [name]` - Show or switch model
  - `/backend [name]` - Show or switch backend
  - `/models` - List available models
  - `/clear` - Clear conversation history
  - `/history` - Show conversation history
  - `/save [file]` - Save conversation to file
  - `/load [file]` - Load conversation from file
  - `/config` - Show current configuration
  - `/quit`, `/exit`, `/q` - Exit the chat
  """

  @type command_result :: :continue | :quit
  @type state :: map()

  @doc """
  Handle a slash command and return updated state.
  """
  @spec handle(String.t(), state()) :: {command_result(), state()}
  def handle(input, state) do
    [command | args] = String.split(input, " ", parts: 2)
    args = if args == [], do: "", else: hd(args)

    case String.downcase(command) do
      "/help" -> {handle_help(state), state}
      "/h" -> {handle_help(state), state}
      "/?" -> {handle_help(state), state}
      "/model" -> handle_model(args, state)
      "/m" -> handle_model(args, state)
      "/backend" -> handle_backend(args, state)
      "/b" -> handle_backend(args, state)
      "/models" -> {handle_models(state), state}
      "/clear" -> handle_clear(state)
      "/c" -> handle_clear(state)
      "/history" -> {handle_history(state), state}
      "/save" -> {handle_save(args, state), state}
      "/load" -> handle_load(args, state)
      "/config" -> {handle_config(state), state}
      "/quit" -> {:quit, state}
      "/exit" -> {:quit, state}
      "/q" -> {:quit, state}
      _ -> {handle_unknown(command), state}
    end
  end

  # Command Implementations

  defp handle_help(_state) do
    help_text = """

    #{IO.ANSI.cyan()}#{IO.ANSI.bright()}Available Commands#{IO.ANSI.reset()}

    #{IO.ANSI.yellow()}Session#{IO.ANSI.reset()}
      /help, /h, /?       Show this help message
      /quit, /exit, /q    Exit the chat
      /clear, /c          Clear conversation history
      /history            Show conversation history

    #{IO.ANSI.yellow()}Model & Backend#{IO.ANSI.reset()}
      /model [name]       Show or switch current model
      /backend [name]     Show or switch backend (ollama, lmstudio, openrouter)
      /models             List available models for current backend

    #{IO.ANSI.yellow()}Persistence#{IO.ANSI.reset()}
      /save [file]        Save conversation to file (default: conversation.json)
      /load [file]        Load conversation from file

    #{IO.ANSI.yellow()}Configuration#{IO.ANSI.reset()}
      /config             Show current configuration

    #{IO.ANSI.faint()}Tip: Press Ctrl+C twice to force exit#{IO.ANSI.reset()}
    """

    IO.puts(help_text)
    :continue
  end

  defp handle_model("", state) do
    model = state.config.model || "auto"
    IO.puts("\n  #{IO.ANSI.yellow()}Current model:#{IO.ANSI.reset()} #{model}\n")
    {:continue, state}
  end

  defp handle_model(model_name, state) do
    model_name = String.trim(model_name)
    new_config = Map.put(state.config, :model, model_name)
    IO.puts("\n  #{IO.ANSI.green()}✓#{IO.ANSI.reset()} Model switched to: #{model_name}\n")
    {:continue, %{state | config: new_config}}
  end

  defp handle_backend("", state) do
    backend = state.backend_info.name
    status = Map.get(state.backend_info, :status) || :unknown

    status_indicator =
      case status do
        :healthy -> "#{IO.ANSI.green()}●#{IO.ANSI.reset()}"
        :configured -> "#{IO.ANSI.green()}●#{IO.ANSI.reset()}"
        :error -> "#{IO.ANSI.red()}●#{IO.ANSI.reset()}"
        _ -> "#{IO.ANSI.yellow()}●#{IO.ANSI.reset()}"
      end

    IO.puts(
      "\n  #{IO.ANSI.yellow()}Current backend:#{IO.ANSI.reset()} #{format_backend(backend)} #{status_indicator}\n"
    )

    {:continue, state}
  end

  defp handle_backend(backend_name, state) do
    backend_name = String.trim(backend_name)

    backend =
      case String.downcase(backend_name) do
        "ollama" -> :ollama
        "lmstudio" -> :lmstudio
        "lm-studio" -> :lmstudio
        "openrouter" -> :openrouter
        "auto" -> :auto
        _ -> nil
      end

    if backend do
      # Re-detect backend with new setting
      backend_info = detect_backend(backend)
      new_config = Map.put(state.config, :backend, backend)
      new_state = %{state | config: new_config, backend_info: backend_info}

      case Map.get(backend_info, :status) do
        status when status in [:healthy, :configured] ->
          IO.puts("\n  #{IO.ANSI.green()}✓#{IO.ANSI.reset()} Backend switched to: #{format_backend(backend)}\n")

        _ ->
          IO.puts(
            "\n  #{IO.ANSI.yellow()}!#{IO.ANSI.reset()} Backend set to #{format_backend(backend)} (#{Map.get(backend_info, :error) || "not available"})\n"
          )
      end

      {:continue, new_state}
    else
      IO.puts("\n  #{IO.ANSI.red()}✗#{IO.ANSI.reset()} Unknown backend: #{backend_name}")
      IO.puts("  #{IO.ANSI.faint()}Available: ollama, lmstudio, openrouter, auto#{IO.ANSI.reset()}\n")
      {:continue, state}
    end
  end

  defp handle_models(state) do
    models = Map.get(state.backend_info, :models) || []

    if Enum.empty?(models) do
      IO.puts("\n  #{IO.ANSI.faint()}No models available or backend not connected#{IO.ANSI.reset()}\n")
    else
      IO.puts(
        "\n  #{IO.ANSI.yellow()}Available models for #{format_backend(state.backend_info.name)}:#{IO.ANSI.reset()}"
      )

      Enum.each(models, fn model ->
        current = if model == state.config.model, do: " #{IO.ANSI.green()}(current)#{IO.ANSI.reset()}", else: ""
        IO.puts("    - #{model}#{current}")
      end)

      IO.puts("")
    end

    :continue
  end

  defp handle_clear(state) do
    # Keep system message if present
    system_messages = Enum.filter(state.messages, &(&1.role == :system))
    new_state = %{state | messages: system_messages}
    IO.puts("\n  #{IO.ANSI.green()}✓#{IO.ANSI.reset()} Conversation cleared\n")
    {:continue, new_state}
  end

  defp handle_history(state) do
    messages = Enum.reject(state.messages, &(&1.role == :system))

    if Enum.empty?(messages) do
      IO.puts("\n  #{IO.ANSI.faint()}No conversation history#{IO.ANSI.reset()}\n")
    else
      IO.puts("\n  #{IO.ANSI.yellow()}Conversation history:#{IO.ANSI.reset()}\n")

      Enum.each(messages, fn msg ->
        role_color = if msg.role == :user, do: IO.ANSI.green(), else: IO.ANSI.magenta()
        role_name = if msg.role == :user, do: "You", else: "Assistant"
        content_preview = String.slice(msg.content, 0, 100)
        ellipsis = if String.length(msg.content) > 100, do: "...", else: ""

        IO.puts("  #{role_color}#{role_name}:#{IO.ANSI.reset()} #{content_preview}#{ellipsis}")
      end)

      IO.puts("")
    end

    :continue
  end

  defp handle_save(args, state) do
    filename = if args == "", do: "conversation.json", else: String.trim(args)

    data = %{
      config: %{
        backend: state.backend_info.name,
        model: state.config.model,
        temperature: state.config.temperature
      },
      messages: state.messages,
      saved_at: DateTime.to_iso8601(DateTime.utc_now())
    }

    case File.write(filename, Jason.encode!(data, pretty: true)) do
      :ok ->
        IO.puts("\n  #{IO.ANSI.green()}✓#{IO.ANSI.reset()} Conversation saved to: #{filename}\n")

      {:error, reason} ->
        IO.puts("\n  #{IO.ANSI.red()}✗#{IO.ANSI.reset()} Failed to save: #{inspect(reason)}\n")
    end

    :continue
  end

  defp handle_load(args, state) do
    filename = if args == "", do: "conversation.json", else: String.trim(args)

    case File.read(filename) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, data} ->
            messages =
              Enum.map(data["messages"] || [], fn msg ->
                %{role: safe_role_atom(msg["role"]), content: msg["content"]}
              end)

            new_config =
              if data["config"] do
                state.config
                |> Map.put(:model, data["config"]["model"])
                |> Map.put(:temperature, data["config"]["temperature"] || 0.7)
              else
                state.config
              end

            new_state = %{state | messages: messages, config: new_config}
            IO.puts("\n  #{IO.ANSI.green()}✓#{IO.ANSI.reset()} Conversation loaded from: #{filename}")
            IO.puts("  #{IO.ANSI.faint()}#{length(messages)} message(s)#{IO.ANSI.reset()}\n")
            {:continue, new_state}

          {:error, _} ->
            IO.puts("\n  #{IO.ANSI.red()}✗#{IO.ANSI.reset()} Invalid JSON in file\n")
            {:continue, state}
        end

      {:error, :enoent} ->
        IO.puts("\n  #{IO.ANSI.red()}✗#{IO.ANSI.reset()} File not found: #{filename}\n")
        {:continue, state}

      {:error, reason} ->
        IO.puts("\n  #{IO.ANSI.red()}✗#{IO.ANSI.reset()} Failed to load: #{inspect(reason)}\n")
        {:continue, state}
    end
  end

  # Safe role atom conversion for LLM messages
  @valid_roles [:system, :user, :assistant, :tool]

  defp safe_role_atom(nil), do: :user

  defp safe_role_atom(role_str) when is_binary(role_str) do
    atom_role = String.to_existing_atom(role_str)

    if atom_role in @valid_roles do
      atom_role
    else
      # Default to :user for unknown roles
      :user
    end
  rescue
    # Default to :user for non-existent atoms
    ArgumentError -> :user
  end

  defp safe_role_atom(_), do: :user

  defp handle_config(state) do
    IO.puts("\n  #{IO.ANSI.yellow()}Current Configuration#{IO.ANSI.reset()}\n")
    IO.puts("  Backend:     #{format_backend(state.backend_info.name)}")
    IO.puts("  Model:       #{state.config.model || "auto"}")
    IO.puts("  Temperature: #{state.config.temperature}")
    IO.puts("  Streaming:   #{state.config.stream}")
    IO.puts("  Messages:    #{length(state.messages)}")
    IO.puts("")
    :continue
  end

  defp handle_unknown(command) do
    IO.puts("\n  #{IO.ANSI.red()}✗#{IO.ANSI.reset()} Unknown command: #{command}")
    IO.puts("  #{IO.ANSI.faint()}Type /help for available commands#{IO.ANSI.reset()}\n")
    :continue
  end

  # Helpers

  defp format_backend(:ollama), do: "Ollama"
  defp format_backend(:lmstudio), do: "LM Studio"
  defp format_backend(:openrouter), do: "OpenRouter"
  defp format_backend(:auto), do: "Auto"
  defp format_backend(other), do: to_string(other)

  defp detect_backend(:auto) do
    backends = [:ollama, :lmstudio, :openrouter]

    Enum.find_value(backends, fn backend ->
      case check_backend_health(backend) do
        {:ok, info} -> Map.put(info, :name, backend)
        _ -> nil
      end
    end) || %{name: :none, status: :unavailable, error: "No backend available"}
  end

  defp detect_backend(backend) when backend in [:ollama, :lmstudio, :openrouter] do
    case check_backend_health(backend) do
      {:ok, info} -> Map.put(info, :name, backend)
      {:error, reason} -> %{name: backend, status: :error, error: reason}
    end
  end

  defp detect_backend(backend) do
    %{name: backend, status: :unknown}
  end

  defp check_backend_health(:ollama) do
    host = System.get_env("OLLAMA_HOST", "http://127.0.0.1:11434")

    case Req.get("#{host}/v1/models", receive_timeout: 3_000) do
      {:ok, %{status: 200, body: body}} ->
        models = extract_models(body)
        {:ok, %{status: :healthy, host: host, models: models}}

      _ ->
        {:error, "Not available"}
    end
  rescue
    _e in [RuntimeError, ArgumentError, ErlangError] -> {:error, :connection_failed}
  end

  defp check_backend_health(:lmstudio) do
    host = System.get_env("LMSTUDIO_HOST", "http://127.0.0.1:1234")

    case Req.get("#{host}/v1/models", receive_timeout: 3_000) do
      {:ok, %{status: 200, body: body}} ->
        models = extract_models(body)
        {:ok, %{status: :healthy, host: host, models: models}}

      _ ->
        {:error, "Not available"}
    end
  rescue
    _e in [RuntimeError, ArgumentError, ErlangError] -> {:error, :connection_failed}
  end

  defp check_backend_health(:openrouter) do
    if System.get_env("OPENROUTER_API_KEY") do
      {:ok, %{status: :configured, host: "https://openrouter.ai/api/v1"}}
    else
      {:error, "API key not set"}
    end
  end

  defp extract_models(%{"data" => models}) when is_list(models) do
    Enum.map(models, & &1["id"])
  end

  defp extract_models(_), do: []
end
