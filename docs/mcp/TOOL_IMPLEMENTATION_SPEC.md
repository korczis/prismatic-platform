
# MCP Tool Implementation Specification

**Version:** 1.0  
**Date:** 2025-10-08  
**Status:** Design Specification  
**Related ADR:** [ADR-0058](../adrs/ADR-0058-mcp-completion-and-self-healing.md)

## Table of Contents

1. [Overview](#overview)
2. [P0 Critical Tools](#p0-critical-tools)
3. [P1 High Priority Tools](#p1-high-priority-tools)
4. [Testing Requirements](#testing-requirements)
5. [Security Considerations](#security-considerations)

---

## Overview

This specification defines implementation requirements for **13 missing MCP tools** (41% → 100% completion).

### Implementation Priority

| Priority | Tools | Effort | Unlocks |
|----------|-------|--------|---------|
| **P0** | 6 tools | 4-6 days | Blackboard + Agents |
| **P1** | 7 tools | 5-9 days | Storage + Prompts + Resources |
| **Total** | 13 tools | 9-15 days | 100% MCP completion |

### File Locations

- **Primary:** [`apps/prismatic/lib/prismatic/mcp/exec.ex`](../../apps/prismatic/lib/prismatic/mcp/exec.ex:1)
- **Blackboard:** [`apps/prismatic/lib/prismatic/blackboard.ex`](../../apps/prismatic/lib/prismatic/blackboard.ex:1)
- **Registry:** [`apps/prismatic_agents/lib/prismatic_agents/registry.ex`](../../apps/prismatic_agents/lib/prismatic_agents/registry.ex:1)
- **JSON-RPC:** [`apps/prismatic/lib/prismatic/mcp/server.ex`](../../apps/prismatic/lib/prismatic/mcp/server.ex:1)
- **New:** `apps/prismatic/lib/prismatic/mcp/resources.ex`

---

## P0 Critical Tools

### 1. blackboard.list

**Category:** blackboard  
**Effort:** 6 hours  
**Complexity:** Medium

#### Function Signature

```elixir
# Location: apps/prismatic/lib/prismatic/blackboard.ex
@spec list_topics() :: [String.t()]
@spec list_messages(topic :: String.t(), opts :: keyword()) :: [map()]
```

#### Input Schema

```json
{
  "type": "object",
  "properties": {
    "topic": {"type": "string", "description": "Filter by topic"},
    "limit": {"type": "integer", "minimum": 1, "maximum": 500, "default": 100},
    "offset": {"type": "integer", "minimum": 0, "default": 0}
  }
}
```

#### Output Schema

```json
{
  "type": "object",
  "required": ["topics", "messages", "total_count", "has_more"],
  "properties": {
    "topics": {"type": "array", "items": {"type": "string"}},
    "messages": {"type": "array", "items": {"$ref": "#/definitions/Message"}},
    "total_count": {"type": "integer"},
    "has_more": {"type": "boolean"}
  }
}
```

#### Implementation

```elixir
# apps/prismatic/lib/prismatic/blackboard.ex
defmodule Prismatic.Blackboard do
  @moduledoc """
  Enhanced Blackboard with messaging for multi-agent coordination.
  """
  
  # Add to existing module
  
  @doc "List all blackboard topics"
  @spec list_topics() :: [String.t()]
  def list_topics do
    ensure_tables()
    :ets.match(:blackboard_topics, {:"$1", :_})
    |> List.flatten()
    |> Enum.sort()
  end
  
  @doc "List messages from a topic with pagination"
  @spec list_messages(String.t(), keyword()) :: [map()]
  def list_messages(topic, opts \\ []) do
    ensure_tables()
    limit = Keyword.get(opts, :limit, 100)
    offset = Keyword.get(opts, :offset, 0)
    
    case :ets.lookup(:blackboard_messages, topic) do
      [{^topic, messages}] ->
        messages
        |> Enum.drop(offset)
        |> Enum.take(limit)
      [] ->
        []
    end
  end
  
  defp ensure_tables do
    unless :ets.whereis(:blackboard_topics) != :undefined do
      :ets.new(:blackboard_topics, [:set, :public, :named_table])
    end
    unless :ets.whereis(:blackboard_messages) != :undefined do
      :ets.new(:blackboard_messages, [:set, :public, :named_table])
    end
  end
end

# apps/prismatic/lib/prismatic/mcp/exec.ex (update handler at line 279)
defp execute_blackboard_tool("blackboard.list", args) do
  topic = Map.get(args, "topic")
  limit = Map.get(args, "limit", 100)
  offset = Map.get(args, "offset", 0)
  
  topics = if topic do
    [topic]
  else
    Prismatic.Blackboard.list_topics()
  end
  
  messages = if topic do
    Prismatic.Blackboard.list_messages(topic, limit: limit, offset: offset)
  else
    []
  end
  
  {:ok, %{
    topics: topics,
    messages: messages,
    total_count: length(messages),
    has_more: length(messages) == limit
  }}
end
```

#### Integration Points

- ETS tables: `:blackboard_topics`, `:blackboard_messages`
- PubSub: Broadcast to `blackboard:#{topic}` on new messages
- Telemetry: `[:blackboard, :messages, :listed]`

#### Security

- **Auth Required:** No (read-only)
- **Permission:** None
- **Whitelist:** Should be in default whitelist
- **Rate Limit:** Standard (120 req/min)

#### Tests Required

```elixir
# test/prismatic/mcp/tools/blackboard_test.exs
test "blackboard.list returns empty when no topics" do
  {:ok, result} = Exec.execute("blackboard.list", %{})
  assert result.data.topics == []
  assert result.data.messages == []
end

test "blackboard.list filters by topic" do
  Blackboard.post("test", %{msg: "hello"})
  {:ok, result} = Exec.execute("blackboard.list", %{"topic" => "test"})
  assert "test" in result.data.topics
  assert length(result.data.messages) >= 1
end

test "blackboard.list respects pagination" do
  # Post 150 messages
  for i <- 1..150, do: Blackboard.post("test", %{num: i})
  
  {:ok, result} = Exec.execute("blackboard.list", %{
    "topic" => "test",
    "limit" => 50,
    "offset" => 0
  })
  
  assert length(result.data.messages) == 50
  assert result.data.has_more == true
end
```

---

###

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
