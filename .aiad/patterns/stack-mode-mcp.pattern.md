# Stack Mode MCP Server Integration Pattern

**Pattern ID**: `stack-mode-mcp` **Version**: 1.0.0 **Domain**: MCP Server Integration
**Classification**: P0 ABSOLUTE

`pattern-spec yaml id: "stack-mode-mcp" version: "1.0.0" type: "mcp_integration" domain: "mcp" source_pattern: "stack-based-conversation-mode" propagation: confidence: 0.95 adaptations: - "MCP tool definitions" - "Blackboard coordination" - "Event streaming" quality_indicators: - "Tool schema compliance" - "Frame persistence" - "Cross-session continuity"`

## Pattern Description

MCP (Model Context Protocol) server integration for Stack-Based Conversation Mode, enabling
tool-based frame management, blackboard coordination, and cross-session continuity.

## MCP Tool Definitions

### Stack Control Tools

```json
{
  "tools": [
    {
      "name": "stack_display",
      "description": "Display all conversation frames with summaries. Implements /stack command.",
      "inputSchema": {
        "type": "object",
        "properties": {
          "format": {
            "type": "string",
            "enum": ["text", "json", "tree"],
            "default": "text",
            "description": "Output format for stack display"
          },
          "include_details": {
            "type": "boolean",
            "default": false,
            "description": "Include full frame details"
          }
        }
      }
    },
    {
      "name": "stack_get_frame",
      "description": "Get detailed information about a specific frame. Implements /frame N command.",
      "inputSchema": {
        "type": "object",
        "properties": {
          "frame_id": {
            "type": "integer",
            "minimum": 0,
            "description": "The frame ID to retrieve"
          }
        },
        "required": ["frame_id"]
      }
    },
    {
      "name": "stack_pop",
      "description": "Remove last N frames from stack and revert state. DESTRUCTIVE operation. Implements /pop N command.",
      "inputSchema": {
        "type": "object",
        "properties": {
          "count": {
            "type": "integer",
            "minimum": 1,
            "description": "Number of frames to remove"
          },
          "confirm": {
            "type": "boolean",
            "default": false,
            "description": "Confirmation flag for destructive operation"
          }
        },
        "required": ["count", "confirm"]
      }
    },
    {
      "name": "stack_fork",
      "description": "Create new branch starting from frame N. DESTRUCTIVE operation. Implements /fork N command.",
      "inputSchema": {
        "type": "object",
        "properties": {
          "from_frame_id": {
            "type": "integer",
            "minimum": 0,
            "description": "Frame ID to fork from (all subsequent frames discarded)"
          },
          "confirm": {
            "type": "boolean",
            "default": false,
            "description": "Confirmation flag for destructive operation"
          }
        },
        "required": ["from_frame_id", "confirm"]
      }
    },
    {
      "name": "stack_checkpoint",
      "description": "Create named checkpoint at current frame. Implements /checkpoint command.",
      "inputSchema": {
        "type": "object",
        "properties": {
          "name": {
            "type": "string",
            "minLength": 1,
            "maxLength": 50,
            "pattern": "^[a-zA-Z][a-zA-Z0-9_-]*$",
            "description": "Name for the checkpoint"
          },
          "description": {
            "type": "string",
            "maxLength": 200,
            "description": "Optional description of checkpoint purpose"
          }
        },
        "required": ["name"]
      }
    },
    {
      "name": "stack_goto",
      "description": "Restore stack state to named checkpoint. DESTRUCTIVE operation. Implements /goto command.",
      "inputSchema": {
        "type": "object",
        "properties": {
          "checkpoint_name": {
            "type": "string",
            "description": "Name of checkpoint to restore"
          },
          "confirm": {
            "type": "boolean",
            "default": false,
            "description": "Confirmation flag for destructive operation"
          }
        },
        "required": ["checkpoint_name", "confirm"]
      }
    },
    {
      "name": "stack_list_checkpoints",
      "description": "List all available checkpoints.",
      "inputSchema": {
        "type": "object",
        "properties": {}
      }
    },
    {
      "name": "stack_stats",
      "description": "Get conversation statistics. Implements /stats command.",
      "inputSchema": {
        "type": "object",
        "properties": {
          "include_assumptions": {
            "type": "boolean",
            "default": false
          },
          "include_decisions": {
            "type": "boolean",
            "default": false
          }
        }
      }
    }
  ]
}
```

### Tool Implementation (Elixir)

```elixir
defmodule PrismaticMcp.Tools.StackMode do
  @moduledoc """
  MCP tool implementations for Stack-Based Conversation Mode.
  """

  alias PrismaticMcp.{Blackboard, Session}
  alias StackMode.{Stack, Frame}

  @doc """
  Display all conversation frames.
  """
  def stack_display(%{"format" => format, "include_details" => details}) do
    session = Session.current()
    stack = Blackboard.get("conversation_stack:#{session.id}")

    frames = Stack.list(stack)

    result = case format do
      "json" -> Jason.encode!(format_frames_json(frames, details))
      "tree" -> format_frames_tree(frames)
      _ -> format_frames_text(frames, details)
    end

    {:ok, %{content: result, frame_count: length(frames)}}
  end

  @doc """
  Get specific frame details.
  """
  def stack_get_frame(%{"frame_id" => frame_id}) do
    session = Session.current()
    stack = Blackboard.get("conversation_stack:#{session.id}")

    case Stack.get_frame(stack, frame_id) do
      {:ok, frame} ->
        {:ok, %{
          id: frame.id,
          user_input_summary: frame.user_input_summary,
          assistant_output_summary: frame.assistant_output_summary,
          assumptions: frame.assumptions,
          decisions: frame.decisions
        }}

      {:error, :not_in_active_stack} ->
        {:error, "Frame #{frame_id} is not in the active stack"}

      {:error, :not_found} ->
        {:error, "Frame #{frame_id} does not exist"}
    end
  end

  @doc """
  Pop N frames from stack. DESTRUCTIVE.
  """
  def stack_pop(%{"count" => count, "confirm" => true}) do
    session = Session.current()
    stack = Blackboard.get("conversation_stack:#{session.id}")

    case Stack.pop(stack, count) do
      {:ok, new_stack} ->
        # Persist updated stack
        Blackboard.put("conversation_stack:#{session.id}", new_stack)

        # Emit telemetry
        :telemetry.execute(
          [:prismatic_mcp, :stack_mode, :pop],
          %{frames_removed: count},
          %{session_id: session.id}
        )

        {:ok, %{
          message: "Removed #{count} frames from stack",
          new_frame_count: length(Stack.list(new_stack)),
          current_frame_id: List.last(Stack.list(new_stack)).id
        }}

      {:error, :insufficient_frames} ->
        {:error, "Cannot pop #{count} frames: insufficient frames in stack"}
    end
  end

  def stack_pop(%{"confirm" => false}) do
    {:error, "Destructive operation requires confirm: true"}
  end

  @doc """
  Fork from specific frame. DESTRUCTIVE.
  """
  def stack_fork(%{"from_frame_id" => frame_id, "confirm" => true}) do
    session = Session.current()
    stack = Blackboard.get("conversation_stack:#{session.id}")

    case Stack.fork(stack, frame_id) do
      {:ok, forked_stack} ->
        Blackboard.put("conversation_stack:#{session.id}", forked_stack)

        :telemetry.execute(
          [:prismatic_mcp, :stack_mode, :fork],
          %{from_frame: frame_id},
          %{session_id: session.id}
        )

        {:ok, %{
          message: "Forked from frame #{frame_id}",
          new_frame_count: length(Stack.list(forked_stack))
        }}

      {:error, :frame_not_found} ->
        {:error, "Frame #{frame_id} not found in stack"}
    end
  end

  def stack_fork(%{"confirm" => false}) do
    {:error, "Destructive operation requires confirm: true"}
  end

  @doc """
  Create named checkpoint.
  """
  def stack_checkpoint(%{"name" => name} = params) do
    description = Map.get(params, "description", "")
    session = Session.current()
    stack = Blackboard.get("conversation_stack:#{session.id}")

    {:ok, new_stack} = Stack.checkpoint(stack, name)
    Blackboard.put("conversation_stack:#{session.id}", new_stack)

    # Also persist checkpoint metadata
    Blackboard.put("checkpoint_meta:#{session.id}:#{name}", %{
      created_at: DateTime.utc_now(),
      description: description,
      frame_count: length(Stack.list(new_stack))
    })

    :telemetry.execute(
      [:prismatic_mcp, :stack_mode, :checkpoint],
      %{checkpoint_name: name},
      %{session_id: session.id}
    )

    {:ok, %{message: "Checkpoint '#{name}' created", frame_count: length(Stack.list(new_stack))}}
  end

  @doc """
  Restore to named checkpoint. DESTRUCTIVE.
  """
  def stack_goto(%{"checkpoint_name" => name, "confirm" => true}) do
    session = Session.current()
    stack = Blackboard.get("conversation_stack:#{session.id}")

    case Stack.goto(stack, name) do
      {:ok, restored_stack} ->
        Blackboard.put("conversation_stack:#{session.id}", restored_stack)

        :telemetry.execute(
          [:prismatic_mcp, :stack_mode, :goto],
          %{checkpoint_name: name},
          %{session_id: session.id}
        )

        {:ok, %{
          message: "Restored to checkpoint '#{name}'",
          frame_count: length(Stack.list(restored_stack))
        }}

      {:error, :checkpoint_not_found} ->
        {:error, "Checkpoint '#{name}' not found"}
    end
  end

  def stack_goto(%{"confirm" => false}) do
    {:error, "Destructive operation requires confirm: true"}
  end

  @doc """
  List all checkpoints.
  """
  def stack_list_checkpoints(_params) do
    session = Session.current()
    stack = Blackboard.get("conversation_stack:#{session.id}")

    checkpoints = Stack.list_checkpoints(stack)

    checkpoint_details = Enum.map(checkpoints, fn name ->
      meta = Blackboard.get("checkpoint_meta:#{session.id}:#{name}") || %{}
      %{
        name: name,
        created_at: meta[:created_at],
        description: meta[:description] || "",
        frame_count: meta[:frame_count] || 0
      }
    end)

    {:ok, %{checkpoints: checkpoint_details}}
  end

  @doc """
  Get conversation statistics.
  """
  def stack_stats(params) do
    session = Session.current()
    stack = Blackboard.get("conversation_stack:#{session.id}")

    frames = Stack.list(stack)

    stats = %{
      total_frames: length(frames),
      checkpoints: length(Stack.list_checkpoints(stack)),
      current_frame_id: if(length(frames) > 0, do: List.last(frames).id, else: nil),
      session_id: session.id
    }

    stats = if params["include_assumptions"] do
      Map.put(stats, :assumptions, Stack.all_assumptions(stack))
    else
      stats
    end

    stats = if params["include_decisions"] do
      Map.put(stats, :decisions, Stack.all_decisions(stack))
    else
      stats
    end

    {:ok, stats}
  end

  # Formatting helpers

  defp format_frames_text(frames, details) do
    header = "CONVERSATION STACK (#{length(frames)} frames)\n" <>
             String.duplicate("═", 50) <> "\n\n"

    body = Enum.map_join(frames, "\n", fn frame ->
      base = "Frame #{frame.id}: #{String.slice(frame.user_input_summary, 0, 40)}..."

      if details do
        base <> "\n" <>
        "  → #{String.slice(frame.assistant_output_summary, 0, 60)}...\n" <>
        "  Assumptions: #{length(frame.assumptions)}, Decisions: #{length(frame.decisions)}"
      else
        base
      end
    end)

    header <> body
  end

  defp format_frames_tree(frames) do
    header = "STACK TREE\n" <>
             String.duplicate("─", 30) <> "\n"

    body = Enum.map_join(frames, "\n", fn frame ->
      indent = String.duplicate("  ", min(frame.id, 5))
      "#{indent}├── Frame #{frame.id}"
    end)

    header <> body
  end

  defp format_frames_json(frames, details) do
    Enum.map(frames, fn frame ->
      base = %{
        id: frame.id,
        user_input_summary: frame.user_input_summary
      }

      if details do
        Map.merge(base, %{
          assistant_output_summary: frame.assistant_output_summary,
          assumptions: frame.assumptions,
          decisions: frame.decisions
        })
      else
        base
      end
    end)
  end
end
```

### Blackboard Integration

```elixir
defmodule PrismaticMcp.StackMode.BlackboardAdapter do
  @moduledoc """
  Blackboard adapter for Stack Mode persistence.
  """

  alias PrismaticMcp.Blackboard

  @stack_key_prefix "conversation_stack:"
  @checkpoint_meta_prefix "checkpoint_meta:"

  @doc """
  Persists conversation stack to blackboard.
  """
  def persist_stack(session_id, stack) do
    key = "#{@stack_key_prefix}#{session_id}"
    Blackboard.put(key, stack)

    # Also create a session log entry
    Blackboard.append("session_log:#{session_id}", %{
      event: :stack_updated,
      timestamp: DateTime.utc_now(),
      frame_count: length(StackMode.Stack.list(stack))
    })
  end

  @doc """
  Loads conversation stack from blackboard.
  """
  def load_stack(session_id) do
    key = "#{@stack_key_prefix}#{session_id}"

    case Blackboard.get(key) do
      nil -> {:ok, StackMode.Stack.new([])}
      stack -> {:ok, stack}
    end
  end

  @doc """
  Creates a new frame and persists it.
  """
  def create_frame(session_id, user_input, assistant_output, assumptions, decisions) do
    {:ok, stack} = load_stack(session_id)

    next_id = case StackMode.Stack.list(stack) do
      [] -> 0
      frames -> List.last(frames).id + 1
    end

    frame = StackMode.Frame.new(next_id, user_input, assistant_output, assumptions, decisions)
    {:ok, new_stack} = StackMode.Stack.push(stack, frame)

    persist_stack(session_id, new_stack)

    {:ok, frame}
  end

  @doc """
  Enables cross-session stack continuity.
  """
  def enable_continuity(session_id, parent_session_id) do
    # Link sessions for stack inheritance
    Blackboard.put("session_parent:#{session_id}", parent_session_id)

    # Copy stack from parent
    {:ok, parent_stack} = load_stack(parent_session_id)
    persist_stack(session_id, parent_stack)

    :ok
  end
end
```

### MCP Server Configuration

```json
{
  "mcpServers": {
    "prismatic-stack-mode": {
      "command": "mix",
      "args": ["run", "--no-halt", "-e", "PrismaticMcp.StackMode.Server.start()"],
      "env": {
        "MIX_ENV": "prod",
        "STACK_MODE_ENFORCEMENT": "strict"
      }
    }
  }
}
```

## Event Streaming

```elixir
defmodule PrismaticMcp.StackMode.EventStream do
  @moduledoc """
  Event streaming for Stack Mode operations.
  """

  use GenStage

  def start_link(opts) do
    GenStage.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def init(_opts) do
    {:producer, %{pending: []}}
  end

  def emit_event(event) do
    GenStage.cast(__MODULE__, {:emit, event})
  end

  def handle_cast({:emit, event}, state) do
    {:noreply, [event], state}
  end

  def handle_demand(demand, state) when demand > 0 do
    {:noreply, [], state}
  end
end

# Telemetry integration
:telemetry.attach_many(
  "stack-mode-mcp-telemetry",
  [
    [:prismatic_mcp, :stack_mode, :pop],
    [:prismatic_mcp, :stack_mode, :fork],
    [:prismatic_mcp, :stack_mode, :checkpoint],
    [:prismatic_mcp, :stack_mode, :goto]
  ],
  fn event, measurements, metadata, _config ->
    PrismaticMcp.StackMode.EventStream.emit_event(%{
      event: event,
      measurements: measurements,
      metadata: metadata,
      timestamp: DateTime.utc_now()
    })
  end,
  nil
)
```

## Quality Gates

| Gate | Requirement | Enforcement | |------|-------------|-------------| | **Tool Schema** | Valid
JSON Schema | HARD | | **Confirmation** | Destructive ops require confirm | HARD | | **Persistence**
| All changes persisted | HARD | | **Telemetry** | All ops emit events | HARD |

---

**Domain**: MCP Server Integration **Confidence**: 0.95 **Status**: Propagation Complete

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
