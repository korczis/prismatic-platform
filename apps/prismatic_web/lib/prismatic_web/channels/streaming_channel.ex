defmodule PrismaticWeb.StreamingChannel do
  @moduledoc """
  Phoenix Channel for real-time LLM streaming with smooth token delivery.

  Provides bi-directional communication for:
  - Stream initiation from LiveView
  - Real-time token chunk delivery to clients
  - Stream completion and error handling
  - Stream interruption (stop button)

  ## Protocol

  ### Client -> Server
  - `start_stream` - Initiate streaming request
  - `stop_stream` - Interrupt active stream

  ### Server -> Client
  - `stream_start` - Stream initiated
  - `stream_token` - Individual token chunk
  - `stream_complete` - Stream finished with usage stats
  - `stream_error` - Error occurred

  ## Usage

  ```javascript
  const channel = socket.channel("streaming:session123", {});
  channel.join();

  // Start stream
  channel.push("start_stream", {
    prompt: "Hello",
    model: "gpt-4o",
    provider: "openai"
  });

  // Receive tokens
  channel.on("stream_token", ({token}) => {
    appendToMessage(token);
  });

  // Stream complete
  channel.on("stream_complete", ({usage}) => {
    finalizeMessage(usage);
  });

  // Stop stream
  channel.push("stop_stream", {});
  ```
  """

  use Phoenix.Channel

  alias Prismatic.LLM.RuntimeAdapter

  require Logger

  @impl true
  @spec join(String.t(), map(), Phoenix.Socket.t()) :: {:ok, Phoenix.Socket.t()} | {:error, map()}
  def join("streaming:" <> session_id, _params, socket) do
    Logger.info("[StreamingChannel] Client joined streaming:#{session_id}")

    socket =
      socket
      |> assign(:session_id, session_id)
      |> assign(:stream_task, nil)
      |> assign(:stream_ref, nil)
      |> assign(:is_streaming, false)

    {:ok, socket}
  end

  @impl true
  @spec handle_in(String.t(), map(), Phoenix.Socket.t()) ::
          {:noreply, Phoenix.Socket.t()} | {:reply, {:ok, map()} | {:error, map()}, Phoenix.Socket.t()}
  def handle_in("start_stream", params, socket) do
    if socket.assigns.is_streaming do
      {:reply, {:error, %{reason: "already_streaming"}}, socket}
    else
      prompt = Map.get(params, "prompt", "")
      model = Map.get(params, "model", "gpt-4o")
      provider = Map.get(params, "provider", "openai")
      temperature = Map.get(params, "temperature", 0.7)
      max_tokens = Map.get(params, "max_tokens", 2000)

      Logger.info("[StreamingChannel] Starting stream",
        session_id: socket.assigns.session_id,
        model: model,
        provider: provider
      )

      # Generate unique stream reference
      stream_ref = make_ref()

      # Start async task for streaming
      task =
        Task.async(fn ->
          execute_stream(socket.channel_pid, stream_ref, provider, model, prompt, temperature, max_tokens)
        end)

      socket =
        socket
        |> assign(:stream_task, task)
        |> assign(:stream_ref, stream_ref)
        |> assign(:is_streaming, true)

      # Notify client that stream started
      push(socket, "stream_start", %{stream_ref: inspect(stream_ref)})

      {:noreply, socket}
    end
  end

  def handle_in("stop_stream", _params, socket) do
    if socket.assigns.is_streaming and socket.assigns.stream_task do
      Logger.info("[StreamingChannel] Stopping stream", session_id: socket.assigns.session_id)

      # Shutdown the task
      Task.shutdown(socket.assigns.stream_task, :brutal_kill)

      socket =
        socket
        |> assign(:stream_task, nil)
        |> assign(:stream_ref, nil)
        |> assign(:is_streaming, false)

      push(socket, "stream_stopped", %{reason: "user_requested"})

      {:reply, :ok, socket}
    else
      {:reply, {:error, %{reason: "not_streaming"}}, socket}
    end
  end

  def handle_in(_event, _params, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_info({:stream_token, stream_ref, token}, socket) do
    if stream_ref == socket.assigns.stream_ref do
      push(socket, "stream_token", %{token: token})
    end

    {:noreply, socket}
  end

  def handle_info({:stream_complete, stream_ref, response, usage}, socket) do
    if stream_ref == socket.assigns.stream_ref do
      Logger.info("[StreamingChannel] Stream complete",
        session_id: socket.assigns.session_id,
        response_length: String.length(response),
        total_tokens: Map.get(usage, :total_tokens, 0)
      )

      push(socket, "stream_complete", %{
        response: response,
        usage: %{
          input_tokens: Map.get(usage, :input_tokens, 0),
          output_tokens: Map.get(usage, :output_tokens, 0),
          total_tokens: Map.get(usage, :total_tokens, 0)
        }
      })

      socket =
        socket
        |> assign(:stream_task, nil)
        |> assign(:stream_ref, nil)
        |> assign(:is_streaming, false)

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  def handle_info({:stream_error, stream_ref, reason}, socket) do
    if stream_ref == socket.assigns.stream_ref do
      Logger.error("[StreamingChannel] Stream error",
        session_id: socket.assigns.session_id,
        reason: inspect(reason)
      )

      push(socket, "stream_error", %{error: format_error(reason)})

      socket =
        socket
        |> assign(:stream_task, nil)
        |> assign(:stream_ref, nil)
        |> assign(:is_streaming, false)

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  def handle_info({ref, _result}, socket) when is_reference(ref) do
    # Task completed - flush the DOWN message
    Process.demonitor(ref, [:flush])
    {:noreply, socket}
  end

  def handle_info({:DOWN, _ref, :process, _pid, _reason}, socket) do
    # Task process died
    {:noreply, socket}
  end

  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  # Private functions

  defp execute_stream(channel_pid, stream_ref, provider, _model, prompt, temperature, max_tokens) do
    # Convert provider string to atom for RuntimeAdapter
    provider_atom =
      case provider do
        "openai" -> :openai
        "openrouter" -> :openrouter
        "anthropic" -> :anthropic
        "ollama" -> :ollama
        "lm_studio" -> :lm_studio
        _ -> :openai
      end

    # Use RuntimeAdapter for proper tracking and orchestration
    session_id = "streaming_#{inspect(stream_ref)}"

    runtime_opts = [
      tenant_id: "streaming_channel",
      session_id: session_id,
      provider: provider_atom,
      prompt: prompt,
      temperature: temperature,
      max_tokens: max_tokens,
      tags: %{operation: "channel_stream", channel: true}
    ]

    # Use streaming request through RuntimeAdapter
    case RuntimeAdapter.stream_request(runtime_opts) do
      {:ok, stream} ->
        # Consume stream and send tokens to channel
        accumulated_response =
          stream
          |> Enum.reduce("", fn chunk, acc ->
            token = extract_token(chunk)
            send(channel_pid, {:stream_token, stream_ref, token})
            acc <> token
          end)

        usage = %{input_tokens: 0, output_tokens: 0, total_tokens: 0}
        send(channel_pid, {:stream_complete, stream_ref, accumulated_response, usage})

      {:error, reason} ->
        send(channel_pid, {:stream_error, stream_ref, reason})
    end
  end

  # Extract token content from stream chunk
  defp extract_token(%{content: content}), do: content
  defp extract_token(chunk) when is_binary(chunk), do: chunk
  defp extract_token(chunk) when is_map(chunk), do: Map.get(chunk, :content, inspect(chunk))
  defp extract_token(_), do: ""

  defp format_error(reason) when is_binary(reason), do: reason
  defp format_error(reason) when is_atom(reason), do: Atom.to_string(reason)
  defp format_error(reason), do: inspect(reason)
end
