# Streaming LLM Response Component - Usage Guide

This guide shows how to integrate the [`StreamingResponseComponent`](streaming_response_component.ex) into your LiveViews for real-time LLM streaming.

## Quick Start

### 1. Add the Component to Your Template

```heex
<.live_component
  module={PrismaticWeb.Live.LLM.StreamingResponseComponent}
  id="llm-stream"
  content={@streaming_content}
  streaming?={@is_streaming}
  error={@stream_error}
/>
```

### 2. Initialize State in `mount/3`

```elixir
def mount(_params, _session, socket) do
  {:ok,
   socket
   |> assign(:streaming_content, "")
   |> assign(:is_streaming, false)
   |> assign(:stream_error, nil)
   |> assign(:conversation_id, generate_conversation_id())}
end
```

### 3. Handle Message Submission

```elixir
def handle_event("send_message", %{"message" => message}, socket) do
  conversation_id = socket.assigns.conversation_id
  
  # Start the chat session if needed
  {:ok, session_pid} = PrismaticWeb.LLM.ChatSession.start_link(
    conversation_id: conversation_id
  )
  
  # Define streaming callback
  callback = fn
    {:token, token} ->
      send(self(), {:stream_token, token})
    
    {:done, _response} ->
      send(self(), :stream_complete)
    
    {:error, reason} ->
      send(self(), {:stream_error, reason})
  end
  
  # Start streaming
  case PrismaticWeb.LLM.ChatSession.send_message_stream(
    conversation_id,
    message,
    callback
  ) do
    {:ok, :streaming} ->
      {:noreply,
       socket
       |> assign(:is_streaming, true)
       |> assign(:streaming_content, "")
       |> assign(:stream_error, nil)}
    
    {:error, reason} ->
      {:noreply,
       socket
       |> assign(:stream_error, "Failed to start stream: #{reason}")
       |> put_flash(:error, "Failed to send message")}
  end
end
```

### 4. Handle Streaming Events

```elixir
def handle_info({:stream_token, token}, socket) do
  new_content = socket.assigns.streaming_content <> token
  {:noreply, assign(socket, streaming_content: new_content)}
end

def handle_info(:stream_complete, socket) do
  {:noreply,
   socket
   |> assign(:is_streaming, false)
   |> put_flash(:info, "Response complete")}
end

def handle_info({:stream_error, reason}, socket) do
  {:noreply,
   socket
   |> assign(:is_streaming, false)
   |> assign(:stream_error, "Stream error: #{inspect(reason)}")}
end

def handle_info({:cancel_stream, _id}, socket) do
  # User clicked cancel button
  if socket.assigns.conversation_id do
    PrismaticWeb.LLM.ChatSession.cancel_stream(socket.assigns.conversation_id)
  end
  
  {:noreply,
   socket
   |> assign(:is_streaming, false)
   |> put_flash(:info, "Stream cancelled")}
end
```

## Full Example LiveView

```elixir
defmodule PrismaticWeb.Live.ChatLive do
  use PrismaticWeb, :live_view
  
  alias PrismaticWeb.LLM.ChatSession
  
  @impl true
  def mount(_params, _session, socket) do
    conversation_id = Ecto.UUID.generate()
    
    {:ok,
     socket
     |> assign(:page_title, "AI Chat")
     |> assign(:conversation_id, conversation_id)
     |> assign(:streaming_content, "")
     |> assign(:is_streaming, false)
     |> assign(:stream_error, nil)
     |> assign(:message_input, "")}
  end
  
  @impl true
  def render(assigns) do
    ~H"""
    <div class="max-w-4xl mx-auto p-6">
      <h1 class="text-2xl font-bold mb-4">AI Chat</h1>
      
      <div class="mb-6">
        <.live_component
          module={PrismaticWeb.Live.LLM.StreamingResponseComponent}
          id="chat-stream"
          content={@streaming_content}
          streaming?={@is_streaming}
          error={@stream_error}
        />
      </div>
      
      <form phx-submit="send_message" class="flex gap-2">
        <input
          type="text"
          name="message"
          value={@message_input}
          phx-change="update_input"
          placeholder="Type your message..."
          disabled={@is_streaming}
          class="flex-1 px-4 py-2 border rounded-lg focus:ring-2 focus:ring-blue-500 dark:bg-gray-800 dark:border-gray-700"
        />
        <button
          type="submit"
          disabled={@is_streaming || @message_input == ""}
          class="px-6 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 disabled:opacity-50 disabled:cursor-not-allowed"
        >
          {if @is_streaming, do: "Sending...", else: "Send"}
        </button>
      </form>
    </div>
    """
  end
  
  @impl true
  def handle_event("update_input", %{"message" => message}, socket) do
    {:noreply, assign(socket, message_input: message)}
  end
  
  @impl true
  def handle_event("send_message", %{"message" => message}, socket) do
    if String.trim(message) == "" do
      {:noreply, socket}
    else
      send_streaming_message(socket, message)
    end
  end
  
  defp send_streaming_message(socket, message) do
    conversation_id = socket.assigns.conversation_id
    
    # Define streaming callback
    callback = fn
      {:token, token} ->
        send(self(), {:stream_token, token})
      
      {:done, _response} ->
        send(self(), :stream_complete)
      
      {:error, reason} ->
        send(self(), {:stream_error, reason})
    end
    
    # Start streaming
    case ChatSession.send_message_stream(conversation_id, message, callback) do
      {:ok, :streaming} ->
        {:noreply,
         socket
         |> assign(:is_streaming, true)
         |> assign(:streaming_content, "")
         |> assign(:stream_error, nil)
         |> assign(:message_input, "")}
      
      {:error, reason} ->
        {:noreply,
         socket
         |> assign(:stream_error, "Failed to start: #{reason}")
         |> put_flash(:error, "Failed to send message")}
    end
  end
  
  @impl true
  def handle_info({:stream_token, token}, socket) do
    new_content = socket.assigns.streaming_content <> token
    {:noreply, assign(socket, streaming_content: new_content)}
  end
  
  @impl true
  def handle_info(:stream_complete, socket) do
    {:noreply,
     socket
     |> assign(:is_streaming, false)
     |> put_flash(:info, "Response complete")}
  end
  
  @impl true
  def handle_info({:stream_error, reason}, socket) do
    {:noreply,
     socket
     |> assign(:is_streaming, false)
     |> assign(:stream_error, inspect(reason))}
  end
  
  @impl true
  def handle_info({:cancel_stream, _id}, socket) do
    ChatSession.cancel_stream(socket.assigns.conversation_id)
    
    {:noreply,
     socket
     |> assign(:is_streaming, false)
     |> put_flash(:info, "Stream cancelled")}
  end
end
```

## Features

### Real-time Token Streaming
Tokens appear as they're generated by the LLM, providing immediate feedback.

### Markdown Rendering
The `MarkdownRenderer` JavaScript hook automatically formats:
- **Bold** text with `**text**`
- *Italic* text with `*text*`
- `Inline code` with backticks
- Headers with `#`, `##`, `###`
- Line breaks

### Error Handling
Errors are displayed with a user-friendly alert showing:
- Connection errors
- Timeout errors
- Provider-specific errors

### Cancel Stream
Users can cancel ongoing streams with the "Cancel" button.

### Completion Indicator
A green checkmark appears when the stream completes successfully.

### Typing Indicator
Animated dots show that streaming is in progress.

## Styling

The component uses Tailwind CSS classes and can be customized:

```css
/* In your app.css */
.streaming-response-container {
  /* Custom container styles */
}

.typing-indicator .dot {
  /* Custom typing indicator animation */
}
```

## Advanced Usage

### Multiple Concurrent Streams

```elixir
<.live_component
  module={PrismaticWeb.Live.LLM.StreamingResponseComponent}
  id="stream-1"
  content={@stream1_content}
  streaming?={@stream1_active}
  error={@stream1_error}
/>

<.live_component
  module={PrismaticWeb.Live.LLM.StreamingResponseComponent}
  id="stream-2"
  content={@stream2_content}
  streaming?={@stream2_active}
  error={@stream2_error}
/>
```

### Custom Styling

```heex
<div class="custom-wrapper">
  <.live_component
    module={PrismaticWeb.Live.LLM.StreamingResponseComponent}
    id="custom-stream"
    content={@content}
    streaming?={@streaming}
    error={@error}
  />
</div>
```

## Testing

```elixir
defmodule PrismaticWeb.Live.ChatLiveTest do
  use PrismaticWeb.ConnCase
  import Phoenix.LiveViewTest
  
  test "streams LLM response", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/chat")
    
    # Send message
    view
    |> form("#chat-form", message: "Hello AI")
    |> render_submit()
    
    # Check streaming started
    assert has_element?(view, ".typing-indicator")
    
    # Simulate token arrival
    send(view.pid, {:stream_token, "Hello"})
    send(view.pid, {:stream_token, " there"})
    
    # Check content updated
    assert render(view) =~ "Hello there"
    
    # Complete stream
    send(view.pid, :stream_complete)
    
    # Check completion indicator
    assert has_element?(view, ".completion-indicator")
  end
end
```

## Troubleshooting

### Tokens not appearing
- Check that `handle_info({:stream_token, token}, socket)` is implemented
- Verify the callback function is sending messages correctly

### Markdown not rendering
- Ensure the `MarkdownRenderer` hook is registered in [`hooks.js`](../../assets/js/hooks.js)
- Check browser console for JavaScript errors

### Stream doesn't cancel
- Verify `handle_info({:cancel_stream, _id}, socket)` is implemented
- Check that [`ChatSession.cancel_stream/1`](../../llm/chat_session.ex) is being called

## See Also

- [`ChatSession`](../../llm/chat_session.ex) - GenServer managing streaming sessions
- [`OpenAIAdapter`](../../llm/providers/openai_adapter.ex) - Provider implementation
- [`llm-hooks.js`](../../assets/js/llm-hooks.js) - JavaScript hooks

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
