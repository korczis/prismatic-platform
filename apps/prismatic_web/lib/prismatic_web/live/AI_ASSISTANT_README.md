# AI Assistant LiveView - Developer Guide

## Quick Start

### Accessing the Interface

```
http://localhost:4000/ai-assistant
```

### Basic Usage

1. Select agent type (Conversation, Analysis, Task Execution, Society Delegation)
2. Choose provider (Anthropic, OpenAI, Ollama, LMStudio)
3. Type message and click Send
4. Watch real-time streaming response
5. Manage session via controls button (top-right)

## Agent Types

### Conversation
- General-purpose chat
- Best for: Questions, discussions, creative writing
- Supports: Real-time streaming
- Provider: Any

### Analysis
- Data analysis and investigation
- Best for: Research, data interpretation, reports
- Supports: Structured responses
- Provider: Anthropic, OpenAI

### Task Execution
- Execute tasks via agent runtime
- Best for: Specific actions, automated workflows
- Supports: Task result formatting
- Provider: Anthropic, Ollama

### Society Delegation
- Route to multi-agent societies
- Best for: Complex, multi-step tasks
- Supports: Task ID tracking
- Provider: Anthropic only

## Architecture

```
User Input
    ↓
LiveView (handle_event)
    ↓
Async Task (handle_info)
    ↓
AgentCoordinator
    ↓
Provider (Anthropic/OpenAI/Ollama/LMStudio)
    ↓
Streaming Response
    ↓
LiveView Updates (handle_info)
    ↓
User sees response
```

## Key Functions

### Public Events

- `send_message` - Submit user message
- `update_input` - Update textarea value
- `select_provider` - Change provider
- `select_agent_type` - Change agent type
- `clear_session` - Clear conversation history
- `retry_last` - Retry last failed message
- `toggle_session_controls` - Show/hide session panel
- `export_session` - Download session JSON

### Handle Info Messages

- `{:execute_chat, message}` - Execute chat request
- `{:stream_chunk, chunk}` - Streaming response chunk
- `{:stream_complete, content}` - Response complete
- `{:chat_error, error}` - Request failed
- `:refresh_provider_health` - Update provider status
- `{:provider_health_update, health}` - Provider health changed

## State Structure

```elixir
%{
  page_title: "AI Assistant",
  session_id: "session_123_abc...",
  agent_type: :conversation,
  messages: [
    %{id: 1, role: :user, content: "Hello", timestamp: ~U[...]},
    %{id: 2, role: :assistant, content: "Hi there!", timestamp: ~U[...]}
  ],
  input_value: "",
  streaming: false,
  streaming_message_id: nil,
  current_provider: :anthropic,
  provider_health: %{
    anthropic: %{status: :healthy, latency_ms: 120},
    openai: %{status: :healthy, latency_ms: 150},
    ollama: %{status: :degraded, latency_ms: 300},
    lmstudio: %{status: :unhealthy, latency_ms: nil}
  },
  error_message: nil,
  stats: %{
    total_requests: 10,
    successful_requests: 9,
    failed_requests: 1
  },
  show_session_controls: false
}
```

## Integration Guide

### Adding New Provider

1. Add provider to AgentCoordinator configuration
2. Provider automatically appears in dropdown
3. Health status automatically monitored
4. No UI changes required

### Adding New Agent Type

1. Add agent type to AgentCoordinator
2. Add `execute_*` function in LiveView
3. Add placeholder text helper
4. Add display name helper
5. Agent type automatically appears in dropdown

### Customizing UI

**Colors**:
```elixir
# User messages
"bg-blue-600 text-white"

# Assistant messages
"bg-white dark:bg-gray-700 text-gray-900 dark:text-white"

# Error messages
"bg-red-50 dark:bg-red-900"
```

**Layouts**:
```elixir
# Full height
"flex flex-col h-screen"

# Message container
"flex-1 overflow-y-auto px-4 py-6 space-y-4"

# Fixed header
"flex-shrink-0 border-b"
```

## Error Handling

### Error Types

```elixir
{:rate_limited, retry_after} -> "Rate limit exceeded..."
{:provider_disabled, provider} -> "Provider disabled..."
:no_healthy_provider -> "No healthy providers..."
{:error, reason} -> "Request failed: #{reason}"
```

### Retry Logic

```elixir
# Automatic retry on error
view
|> element("button[phx-click='retry_last']")
|> render_click()
```

## Testing

### Running Tests

```bash
# All tests
mix test apps/prismatic_web/test/prismatic_web/live/ai_assistant_live_test.exs

# Specific test
mix test apps/prismatic_web/test/prismatic_web/live/ai_assistant_live_test.exs:123

# With trace
mix test apps/prismatic_web/test/prismatic_web/live/ai_assistant_live_test.exs --trace
```

### Test Patterns

```elixir
# Mount test
{:ok, view, html} = live(conn, "/ai-assistant")

# Event test
view
|> element("form")
|> render_submit(%{"message" => "Test"})

# Assertion
assert view.assigns.messages |> length() == 2
```

## Performance Tips

1. **Provider Health Caching** - Updates every 30 seconds
2. **Message Limit** - Max 50 messages per session (auto-truncated)
3. **Async Execution** - All requests non-blocking
4. **Streaming** - Progressive rendering for long responses

## Troubleshooting

### Issue: No streaming updates

**Cause**: AgentCoordinator not started

**Fix**:
```elixir
# Check process
Process.whereis(PrismaticWeb.AIAssistant.AgentCoordinator)

# Start if needed
{:ok, _pid} = PrismaticWeb.AIAssistant.AgentCoordinator.start_link([])
```

### Issue: Provider health shows "?"

**Cause**: Provider not configured or not responding

**Fix**:
```elixir
# Check provider health
PrismaticWeb.AIAssistant.AgentCoordinator.get_provider_health()

# Refresh health
PrismaticWeb.AIAssistant.AgentCoordinator.refresh_provider_health()
```

### Issue: Messages not persisting

**Cause**: Session not found in coordinator

**Fix**:
```elixir
# Check session
{:ok, session} = PrismaticWeb.AIAssistant.AgentCoordinator.get_session(session_id)

# Clear and recreate
PrismaticWeb.AIAssistant.AgentCoordinator.clear_session(session_id)
```

## Configuration

### Environment Variables

```bash
# Optional: Health check interval (milliseconds)
AI_ASSISTANT_HEALTH_INTERVAL=30000

# Optional: Max messages per session
AI_ASSISTANT_MAX_MESSAGES=50
```

### Application Config

```elixir
# config/config.exs
config :prismatic_web, PrismaticWeb.AIAssistant.AgentCoordinator,
  providers: %{
    anthropic: %{enabled: true, priority: 1},
    openai: %{enabled: true, priority: 2},
    ollama: %{enabled: true, priority: 3},
    lmstudio: %{enabled: true, priority: 4}
  }
```

## Monitoring

### Telemetry Events

```elixir
# Attach handler
:telemetry.attach_many(
  "ai-assistant-handler",
  [
    [:ai_assistant, :request, :start],
    [:ai_assistant, :request, :stop],
    [:ai_assistant, :request, :exception],
    [:ai_assistant, :provider, :selected],
    [:ai_assistant, :session, :created]
  ],
  &handle_event/4,
  nil
)
```

### Metrics to Track

- Requests per minute
- Average response time
- Error rate by provider
- Session duration
- Messages per session
- Provider health changes

## Security

### Session Isolation

- Each session has unique ID
- No cross-session data access
- Session-specific PubSub topics

### Input Validation

- String trimming
- Empty message rejection
- Provider validation (atoms only)
- Agent type validation (atoms only)

### Rate Limiting

- Delegated to AgentCoordinator
- Per-provider limits
- Per-session limits
- Graceful error messages

## Resources

### Documentation

- [AgentCoordinator Module Docs](../ai_assistant/agent_coordinator.ex)
- [Implementation Report](.claude/deliverables/ai-assistant-liveview-agentcoordinator-integration-complete.md)
- [Phoenix LiveView Guide](https://hexdocs.pm/phoenix_live_view)

### Related Modules

- `PrismaticWeb.AIAssistant.AgentCoordinator` - Core coordination
- `PrismaticWeb.LLM.Gateway` - LLM runtime gateway
- `PrismaticWeb.LLM.ProviderManager` - Provider abstraction
- `Prismatic.LLM.SocietyBridge` - Society integration

---

**Version**: 1.0.0
**Last Updated**: 2025-11-08
**Status**: Production-Ready

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
