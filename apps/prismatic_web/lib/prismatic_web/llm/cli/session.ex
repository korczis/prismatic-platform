defmodule PrismaticWeb.LLM.CLI.Session do
  @moduledoc """
  Interactive CLI session manager for LLM chat.

  Manages conversation state, handles user input, dispatches to backends,
  and renders streaming responses.

  ## Architecture

  - GenServer-based session for clean state management
  - Integrates with PrismaticWeb.LLM.Gateway for backend communication
  - Supports streaming and non-streaming responses
  - Maintains conversation history for context

  ## Related

  - `PrismaticWeb.LLM.CLI.Commands` - Slash command handling
  - `PrismaticWeb.LLM.CLI.Streamer` - Response streaming
  - `PrismaticWeb.LLM.Gateway` - Backend coordination
  """

  use GenServer

  alias PrismaticWeb.LLM.CLI.Commands
  alias PrismaticWeb.LLM.CLI.Streamer

  require Logger

  @type message :: %{role: :user | :assistant | :system, content: String.t()}
  @type session_state :: %{
          config: map(),
          messages: [message()],
          backend_info: map() | nil,
          input_history: [String.t()],
          history_index: non_neg_integer()
        }

  # Client API

  @doc """
  Starts the CLI session GenServer.
  """
  @spec start(map()) :: {:ok, pid()} | {:error, term()}
  def start(config) do
    GenServer.start_link(__MODULE__, config, name: __MODULE__)
  end

  @doc """
  Main interactive loop - reads input and processes it.
  """
  @spec run_loop() :: :ok
  def run_loop do
    case read_input() do
      {:ok, input} ->
        case GenServer.call(__MODULE__, {:process_input, input}, :infinity) do
          :continue -> run_loop()
          :quit -> IO.puts("\n#{IO.ANSI.cyan()}Goodbye!#{IO.ANSI.reset()}\n")
        end

      :eof ->
        IO.puts("\n#{IO.ANSI.cyan()}Goodbye!#{IO.ANSI.reset()}\n")

      {:error, reason} ->
        IO.puts("\n#{IO.ANSI.red()}Input error: #{inspect(reason)}#{IO.ANSI.reset()}")
        run_loop()
    end
  end

  @doc """
  Get current session state.
  """
  @spec get_state() :: session_state()
  def get_state do
    GenServer.call(__MODULE__, :get_state)
  end

  @doc """
  Update session configuration.
  """
  @spec update_config(map()) :: :ok
  def update_config(new_config) do
    GenServer.cast(__MODULE__, {:update_config, new_config})
  end

  # GenServer Callbacks

  @impl GenServer
  def init(config) do
    # Initialize backend connection
    backend_info = detect_backend(config.backend)

    state = %{
      config: config,
      messages: init_messages(config.system_prompt),
      backend_info: backend_info,
      input_history: [],
      history_index: 0
    }

    # Display backend status
    display_backend_status(backend_info)

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:process_input, input}, _from, state) do
    input = String.trim(input)

    cond do
      input == "" ->
        {:reply, :continue, state}

      String.starts_with?(input, "/") ->
        {result, new_state} = Commands.handle(input, state)
        {:reply, result, new_state}

      true ->
        new_state = process_user_message(input, state)
        {:reply, :continue, new_state}
    end
  end

  @impl GenServer
  def handle_call(:get_state, _from, state) do
    {:reply, state, state}
  end

  @impl GenServer
  def handle_cast({:update_config, new_config}, state) do
    {:noreply, %{state | config: Map.merge(state.config, new_config)}}
  end

  # Private Functions

  defp read_input do
    IO.write("#{IO.ANSI.green()}#{IO.ANSI.bright()}You#{IO.ANSI.reset()}#{IO.ANSI.faint()} > #{IO.ANSI.reset()}")

    case IO.gets("") do
      :eof -> :eof
      {:error, reason} -> {:error, reason}
      data when is_binary(data) -> {:ok, data}
    end
  end

  defp init_messages(system_prompt) when is_binary(system_prompt) and system_prompt != "" do
    [%{role: :system, content: system_prompt}]
  end

  defp init_messages(_), do: []

  defp detect_backend(:auto) do
    # Try backends in priority order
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

    case Req.get("#{host}/v1/models", receive_timeout: 5_000) do
      {:ok, %{status: 200, body: body}} ->
        models = extract_models(body)
        {:ok, %{status: :healthy, host: host, models: models}}

      {:ok, %{status: status}} ->
        {:error, "HTTP #{status}"}

      {:error, %{reason: reason}} ->
        {:error, reason}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    _ -> {:error, :connection_failed}
  end

  defp check_backend_health(:lmstudio) do
    host = System.get_env("LMSTUDIO_HOST", "http://127.0.0.1:1234")

    case Req.get("#{host}/v1/models", receive_timeout: 5_000) do
      {:ok, %{status: 200, body: body}} ->
        models = extract_models(body)
        {:ok, %{status: :healthy, host: host, models: models}}

      {:ok, %{status: status}} ->
        {:error, "HTTP #{status}"}

      {:error, %{reason: reason}} ->
        {:error, reason}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    _ -> {:error, :connection_failed}
  end

  defp check_backend_health(:openrouter) do
    api_key = System.get_env("OPENROUTER_API_KEY")

    if api_key do
      {:ok, %{status: :configured, host: "https://openrouter.ai/api/v1"}}
    else
      {:error, "OPENROUTER_API_KEY not set"}
    end
  end

  defp extract_models(%{"data" => models}) when is_list(models) do
    Enum.map(models, & &1["id"])
  end

  defp extract_models(_), do: []

  defp display_backend_status(%{name: :none, error: error}) do
    IO.puts("  #{IO.ANSI.red()}#{IO.ANSI.bright()}! #{IO.ANSI.reset()}#{IO.ANSI.red()}#{error}#{IO.ANSI.reset()}")
    IO.puts("  #{IO.ANSI.faint()}Start Ollama or LM Studio, or set OPENROUTER_API_KEY#{IO.ANSI.reset()}")
    IO.puts("")
  end

  defp display_backend_status(%{name: name, status: :healthy, host: host, models: models}) do
    IO.puts("  #{IO.ANSI.green()}#{IO.ANSI.bright()}✓ #{IO.ANSI.reset()}Connected to #{format_backend_name(name)} at #{host}")

    if length(models) > 0 do
      IO.puts("  #{IO.ANSI.faint()}#{length(models)} model(s) available#{IO.ANSI.reset()}")
    end

    IO.puts("")
  end

  defp display_backend_status(%{name: name, status: :configured}) do
    IO.puts("  #{IO.ANSI.green()}#{IO.ANSI.bright()}✓ #{IO.ANSI.reset()}#{format_backend_name(name)} configured")
    IO.puts("")
  end

  defp display_backend_status(%{name: name, status: :error, error: error}) do
    IO.puts("  #{IO.ANSI.red()}#{IO.ANSI.bright()}✗ #{IO.ANSI.reset()}#{format_backend_name(name)}: #{error}")
    IO.puts("")
  end

  defp display_backend_status(%{name: name}) do
    IO.puts("  #{IO.ANSI.yellow()}#{IO.ANSI.bright()}? #{IO.ANSI.reset()}#{format_backend_name(name)} status unknown")
    IO.puts("")
  end

  defp format_backend_name(:ollama), do: "Ollama"
  defp format_backend_name(:lmstudio), do: "LM Studio"
  defp format_backend_name(:openrouter), do: "OpenRouter"
  defp format_backend_name(other), do: to_string(other)

  defp process_user_message(input, state) do
    # Add user message to history
    user_message = %{role: :user, content: input}
    messages = state.messages ++ [user_message]

    # Show thinking indicator
    IO.write("\n#{IO.ANSI.magenta()}#{IO.ANSI.bright()}Assistant#{IO.ANSI.reset()}#{IO.ANSI.faint()} > #{IO.ANSI.reset()}")

    # Get response from backend
    response =
      if state.config.stream do
        Streamer.stream_response(messages, state.backend_info, state.config)
      else
        get_response(messages, state.backend_info, state.config)
      end

    # Process response
    case response do
      {:ok, content} ->
        IO.puts("")
        assistant_message = %{role: :assistant, content: content}

        %{
          state
          | messages: messages ++ [assistant_message],
            input_history: [input | state.input_history]
        }

      {:error, reason} ->
        IO.puts("\n#{IO.ANSI.red()}Error: #{inspect(reason)}#{IO.ANSI.reset()}\n")
        %{state | messages: messages}
    end
  end

  defp get_response(messages, backend_info, config) do
    case backend_info.name do
      :ollama -> call_ollama(messages, backend_info, config)
      :lmstudio -> call_lmstudio(messages, backend_info, config)
      :openrouter -> call_openrouter(messages, config)
      _ -> {:error, "No backend available"}
    end
  end

  defp call_ollama(messages, backend_info, config) do
    url = "#{backend_info.host}/v1/chat/completions"

    body = %{
      model: config.model || "llama3.1:8b",
      messages: format_messages(messages),
      temperature: config.temperature,
      stream: false
    }

    case Req.post(url, json: body, receive_timeout: 120_000) do
      {:ok, %{status: 200, body: %{"choices" => [%{"message" => %{"content" => content}} | _]}}} ->
        IO.write(content)
        {:ok, content}

      {:ok, %{status: status, body: body}} ->
        {:error, "HTTP #{status}: #{inspect(body)}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp call_lmstudio(messages, backend_info, config) do
    url = "#{backend_info.host}/v1/chat/completions"

    body = %{
      model: config.model || "local-model",
      messages: format_messages(messages),
      temperature: config.temperature,
      stream: false
    }

    case Req.post(url, json: body, receive_timeout: 120_000) do
      {:ok, %{status: 200, body: %{"choices" => [%{"message" => %{"content" => content}} | _]}}} ->
        IO.write(content)
        {:ok, content}

      {:ok, %{status: status, body: body}} ->
        {:error, "HTTP #{status}: #{inspect(body)}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp call_openrouter(messages, config) do
    api_key = System.get_env("OPENROUTER_API_KEY")
    url = "https://openrouter.ai/api/v1/chat/completions"

    body = %{
      model: config.model || "meta-llama/llama-3.1-8b-instruct",
      messages: format_messages(messages),
      temperature: config.temperature,
      stream: false
    }

    headers = [
      {"Authorization", "Bearer #{api_key}"},
      {"HTTP-Referer", "https://prismatic.dev"},
      {"X-Title", "Prismatic LLM Chat"}
    ]

    case Req.post(url, json: body, headers: headers, receive_timeout: 120_000) do
      {:ok, %{status: 200, body: %{"choices" => [%{"message" => %{"content" => content}} | _]}}} ->
        IO.write(content)
        {:ok, content}

      {:ok, %{status: status, body: body}} ->
        {:error, "HTTP #{status}: #{inspect(body)}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp format_messages(messages) do
    Enum.map(messages, fn msg ->
      %{"role" => to_string(msg.role), "content" => msg.content}
    end)
  end
end
