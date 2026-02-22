

# IRC-Style LLM Interface Architecture

Complete Phoenix LiveView architecture for real-time AI chat with IRC-inspired UX.

## Overview

This module implements a modern IRC-style interface for interacting with multiple LLM providers (OpenAI, Anthropic, Ollama, LM Studio) using Phoenix LiveView, proper streaming patterns, and dependency injection.

## Architecture

### LiveView Modules

#### 1. HubLive (`hub_live.ex`)

**Route**: `/llm` and `/llm/:provider`

**Purpose**: Landing page for LLM interface with provider selection, society/channel browsing, and recent activity.

**Key Features**:
- Provider switcher (OpenAI, Anthropic, Ollama, LMStudio)
- Society and channel list with unread counts
- Recent messages across all channels (stream-based)
- Real-time presence updates
- Responsive navigation

**Socket Assigns**:
```elixir
%{
  current_provider: atom(),
  providers: [atom()],
  societies: [society()],
  channels: %{society_id => [channel()]},
  recent_messages: stream,
  user_status: map()
}
```

**Events**:
- `change_provider` - Switch LLM provider
- `join_channel` - Navigate to channel room
- `create_society` - Create new society
- `create_channel` - Create new channel

#### 2. RoomLive (`room_live.ex`)

**Route**: `/llm/:provider/:society/:channel`

**Purpose**: Individual chat room with real-time messaging, AI interactions, and slash commands.

**Key Features**:
- Real-time message streaming (phx-update="stream")
- Slash command interpretation (`/help`, `/agents`, `/join`, etc.)
- Typing indicators
- User presence tracking
- AI response generation
- Message history pagination
- Online users sidebar

**Socket Assigns**:
```elixir
%{
  provider: atom(),
  society_id: String.t(),
  channel_id: String.t(),
  current_user: user(),
  online_users: [user()],
  typing_users: [user()],
  message_draft: String.t(),
  messages: stream
}
```

**Events**:
- `send_message` - Send message or execute slash command
- `typing` - User typing notification
- `update_draft` - Update message draft
- `load_history` - Load older messages (pagination)

### Behaviour System

Dependency injection via behaviours for testability and flexibility.

#### LLMClient Behaviour

**Module**: `PrismaticWeb.LLM.Behaviours.LLMClient`
**Stub**: `PrismaticWeb.LLM.Client.Stub`

**Callbacks**:
```elixir
@callback send(provider(), society_id(), channel_id(), message()) ::
  {:ok, message()} | {:error, term()}

@callback list_agents(provider(), society_id(), channel_id()) ::
  {:ok, [agent()]} | {:error, term()}

@callback cancel(provider(), message_id()) :: :ok | {:error, term()}
```

**Features**:
- Message delivery to LLM providers
- Agent management and discovery
- Request cancellation support

#### ChatLog Behaviour

**Module**: `PrismaticWeb.LLM.Behaviours.ChatLog`
**Stub**: `PrismaticWeb.LLM.ChatLog.Stub`

**Callbacks**:
```elixir
@callback fetch(provider(), society_id(), channel_id(), opts) ::
  {:ok, [message()]} | {:error, term()}

@callback fetch_recent(provider(), limit()) ::
  {:ok, [message()]} | {:error, term()}

@callback store(message()) :: {:ok, message()} | {:error, term()}
```

**Features**:
- Message history retrieval with pagination
- Cross-channel recent messages
- In-memory storage (ETS) for stub
- Automatic cleanup of old messages

#### SocietyDirectory Behaviour

**Module**: `PrismaticWeb.LLM.Behaviours.SocietyDirectory`
**Stub**: `PrismaticWeb.LLM.SocietyDirectory.Stub`

**Callbacks**:
```elixir
@callback list_societies(provider()) ::
  {:ok, [society()]} | {:error, term()}

@callback list_channels(provider(), society_id()) ::
  {:ok, [channel()]} | {:error, term()}

@callback create_society(provider(), name(), description()) ::
  {:ok, society()} | {:error, term()}

@callback create_channel(provider(), society_id(), name()) ::
  {:ok, channel()} | {:error, term()}
```

**Features**:
- Hierarchical organization (societies > channels)
- CRUD operations for societies and channels
- Cross-provider support
- Predefined sample data in stub

#### Presence Behaviour

**Module**: `PrismaticWeb.LLM.Behaviours.Presence`
**Stub**: `PrismaticWeb.LLM.Presence.Stub`

**Callbacks**:
```elixir
@callback track(pid(), provider(), society_id(), channel_id(), meta()) ::
  {:ok, reference()} | {:error, term()}

@callback list(provider(), society_id(), channel_id()) ::
  {:ok, [user()]} | {:error, term()}

@callback update(pid(), provider(), society_id(), channel_id(), meta()) ::
  {:ok, reference()} | {:error, term()}

@callback untrack(pid(), provider(), society_id(), channel_id()) ::
  :ok | {:error, term()}
```

**Features**:
- Real Phoenix.Presence tracking
- Automatic cleanup on process death
- Cross-process coordination
- Metadata support for user status

### JavaScript Hooks

**Module**: `assets/js/llm-irc-hooks.js`

#### ScrollToBottom Hook

**Usage**: `phx-hook="ScrollToBottom"`

**Features**:
- Auto-scroll to bottom on new messages
- Preserves scroll position when reading history
- Mutation observer for DOM changes
- Smooth scrolling with requestAnimationFrame

#### MessageInput Hook

**Usage**: `phx-hook="MessageInput"`

**Features**:
- Enter sends message (Shift+Enter for newline)
- Auto-resize textarea based on content
- Typing indicators with debounce
- Max height constraint (150px)

#### ChannelSelector Hook

**Usage**: `phx-hook="ChannelSelector"`

**Features**:
- Search filtering for channels
- Keyboard navigation (Arrow keys)
- Focus management
- Real-time filtering

#### ConnectionMonitor Hook

**Usage**: `phx-hook="ConnectionMonitor"`

**Features**:
- WebSocket connection status
- Visual indicators (green/yellow/red)
- Periodic health checks
- Phoenix event listeners

#### CodeBlockCopy Hook

**Usage**: `phx-hook="CodeBlockCopy"`

**Features**:
- Copy-to-clipboard for code blocks
- Visual feedback (Copied!/Failed)
- Clipboard API integration
- Hover-to-show buttons

### Streaming Patterns

#### Message Streaming

**Best Practice**: Use `phx-update="stream"` for all collections.

**Implementation**:
```elixir
# Mount
def mount(_params, _session, socket) do
  socket = stream(socket, :messages, [])
  {:ok, socket}
end

# Insert new message
def handle_info({:new_message, message}, socket) do
  {:noreply, stream_insert(socket, :messages, message, at: -1)}
end
```

**Template**:
```heex
<div id="messages" phx-update="stream">
  <.message_item
    :for={{dom_id, message} <- @streams.messages}
    id={dom_id}
    message={message}
  />
</div>
```

**Benefits**:
- Efficient DOM updates (only new/changed items)
- Automatic ID management
- No memory leaks with large lists
- Proper cleanup on disconnect

### Slash Commands

Local interpretation (no server-side processing) for instant feedback.

**Available Commands**:
- `/help` - Display available commands
- `/agents` - List active AI agents
- `/join <channel>` - Navigate to different channel
- `/nick <name>` - Change nickname (local only for stub)
- `/model <name>` - Switch AI model (local only for stub)
- `/clear` - Clear local message history
- `/quit` - Leave channel and return to hub

**Implementation**:
```elixir
def handle_event("send_message", %{"content" => "/" <> command}, socket) do
  handle_slash_command("/" <> command, socket)
end

defp handle_slash_command("/help", socket) do
  # Generate help message
  # Stream insert as system message
  {:noreply, socket}
end
```

### Configuration

**Application Config** (`config/config.exs`):
```elixir
config :prismatic_web, PrismaticWeb.LLM.HubLive,
  society_directory: PrismaticWeb.LLM.SocietyDirectory.Stub,
  chat_log: PrismaticWeb.LLM.ChatLog.Stub,
  presence: PrismaticWeb.LLM.Presence.Stub

config :prismatic_web, PrismaticWeb.LLM.RoomLive,
  llm_client: PrismaticWeb.LLM.Client.Stub,
  chat_log: PrismaticWeb.LLM.ChatLog.Stub,
  presence: PrismaticWeb.LLM.Presence.Stub
```

**Router** (`router.ex`):
```elixir
scope "/llm", PrismaticWeb.LLM do
  pipe_through :browser

  live "/", HubLive
  live "/:provider", HubLive
  live "/:provider/:society/:channel", RoomLive
end
```

## Testing

### Test Structure

**Hub Tests** (`test/prismatic_web/live/llm/hub_live_test.exs`):
- Mount with default/specified provider
- Provider switching
- Channel navigation
- Society/channel creation
- PubSub message handling
- Component rendering

**Room Tests** (`test/prismatic_web/live/llm/room_live_test.exs`):
- Message sending and receiving
- Slash command execution
- Typing indicators
- Presence tracking
- History pagination
- Stream-based rendering

### Running Tests

```bash
# All LLM tests
mix test test/prismatic_web/live/llm/

# Specific test file
mix test test/prismatic_web/live/llm/hub_live_test.exs

# Specific test
mix test test/prismatic_web/live/llm/room_live_test.exs:123
```

## Development Workflow

### 1. Start Services

```bash
# Terminal 1: Start Phoenix server
mix phx.server

# Terminal 2: Start asset watcher
cd assets && npm run watch
```

### 2. Access Interface

```
http://localhost:4000/llm
```

### 3. Test with Stubs

All services default to stub implementations:
- No database required
- No external API calls
- Predefined sample data
- In-memory storage (ETS)

### 4. Implement Real Services

Replace stubs with actual implementations:

**Example: Real LLM Client**:
```elixir
defmodule PrismaticWeb.LLM.Client.OpenAI do
  @behaviour PrismaticWeb.LLM.Behaviours.LLMClient

  def send(provider, society_id, channel_id, message) do
    # Call OpenAI API
    # Broadcast response via PubSub
  end

  def list_agents(provider, society_id, channel_id) do
    # Query agent registry
  end
end
```

**Update Config**:
```elixir
config :prismatic_web, PrismaticWeb.LLM.RoomLive,
  llm_client: PrismaticWeb.LLM.Client.OpenAI
```

## Best Practices

### 1. Stream-Based Rendering

**Do**:
```elixir
# Initialize stream
stream(socket, :messages, [])

# Insert items
stream_insert(socket, :messages, message, at: -1)

# Template
<div id="messages" phx-update="stream">
  <.item :for={{dom_id, item} <- @streams.messages} id={dom_id} />
</div>
```

**Don't**:
```elixir
# Don't use phx-update="append" or "prepend"
<div phx-update="append">...</div>

# Don't manually manage assigns list
assign(socket, :messages, messages ++ [new_message])
```

### 2. Navigation

**Do**:
```elixir
# Use push_navigate for LiveView-to-LiveView
push_navigate(socket, to: ~p"/llm/#{provider}")
```

**Don't**:
```elixir
# Don't use live_redirect (deprecated)
live_redirect(socket, to: path)

# Don't use redirect for LiveView navigation
redirect(socket, to: path)
```

### 3. Event Handling

**Do**:
```elixir
# Validate input
def handle_event("send", %{"content" => content}, socket) do
  content = String.trim(content)

  if content == "" do
    {:noreply, socket}
  else
    send_message(content, socket)
  end
end
```

**Don't**:
```elixir
# Don't skip validation
def handle_event("send", params, socket) do
  send_message(params["content"], socket)
end
```

### 4. PubSub Broadcasting

**Do**:
```elixir
# Use specific topics
topic = "llm:#{provider}:#{society_id}:#{channel_id}"
Phoenix.PubSub.broadcast(Prismatic.PubSub, topic, message)
```

**Don't**:
```elixir
# Don't use overly broad topics
Phoenix.PubSub.broadcast(Prismatic.PubSub, "llm", message)
```

## Performance Considerations

### 1. Streaming Collections

- Use `phx-update="stream"` for all lists
- Limits DOM updates to only changed items
- Automatic memory management
- Scales to thousands of items

### 2. Pagination

- Load messages in chunks (50-100 per page)
- Infinite scroll or "Load More" button
- Clear old messages when limit reached

### 3. ETS Storage (Stub)

- Fast in-memory access
- Concurrent reads
- Automatic cleanup
- Max 1000 messages per channel

### 4. Presence Tracking

- Phoenix.Presence for distributed tracking
- Automatic cleanup on disconnect
- Efficient delta updates
- Scales to hundreds of users per channel

## Troubleshooting

### Messages Not Appearing

1. Check PubSub subscription:
   ```elixir
   Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)
   ```

2. Verify topic format:
   ```elixir
   topic = "llm:#{provider}:#{society_id}:#{channel_id}"
   ```

3. Check stream initialization:
   ```elixir
   stream(socket, :messages, [])
   ```

### Scroll Not Working

1. Verify hook is attached:
   ```heex
   <div phx-hook="ScrollToBottom">...</div>
   ```

2. Check hook import in `app.js`:
   ```javascript
   import { LLMIRCHooks } from './llm-irc-hooks.js';
   ```

3. Add hook to Hooks object:
   ```javascript
   let Hooks = { ...LLMIRCHooks };
   ```

### Typing Indicators Not Showing

1. Check typing event handling:
   ```elixir
   def handle_event("typing", _params, socket)
   ```

2. Verify PubSub broadcast:
   ```elixir
   Phoenix.PubSub.broadcast(topic, {:user_typing, user})
   ```

3. Check handle_info implementation:
   ```elixir
   def handle_info({:user_typing, user}, socket)
   ```

## Future Enhancements

### Planned Features

1. **Thread Replies** - Nested message threads
2. **Message Reactions** - Emoji reactions to messages
3. **File Uploads** - Attach files to messages
4. **Voice Messages** - Record and send audio
5. **Video Calls** - Integrated video chat
6. **Screen Sharing** - Share screen in channels
7. **Message Search** - Full-text search across messages
8. **Message Editing** - Edit sent messages
9. **Message Deletion** - Delete sent messages
10. **User Profiles** - Detailed user information
11. **Direct Messages** - Private 1-on-1 chats
12. **Notifications** - Desktop and push notifications
13. **Keyboard Shortcuts** - Power user shortcuts
14. **Themes** - Light/dark mode, custom themes
15. **Internationalization** - Multi-language support

### Integration Points

1. **Agent System** - Integration with Prismatic agents
2. **Knowledge Base** - Access to knowledge repositories
3. **File Storage** - S3/object storage integration
4. **Search Engine** - Elasticsearch/Meilisearch integration
5. **Analytics** - Usage tracking and metrics
6. **Authentication** - OAuth, SSO integration
7. **Webhooks** - External integrations
8. **API Gateway** - REST/GraphQL API access

## References

- [Phoenix LiveView Docs](https://hexdocs.pm/phoenix_live_view/)
- [Phoenix.Presence Docs](https://hexdocs.pm/phoenix/Phoenix.Presence.html)
- [Phoenix.PubSub Docs](https://hexdocs.pm/phoenix_pubsub/)
- [Streaming Collections Guide](https://hexdocs.pm/phoenix_live_view/Phoenix.LiveView.html#stream/4)
- [Behaviours in Elixir](https://elixir-lang.org/getting-started/typespecs-and-behaviours.html)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
