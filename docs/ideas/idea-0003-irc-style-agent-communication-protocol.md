---
# Template: IDEA
# File: docs/ideas/idea-0003-irc-style-agent-communication-protocol.md
# Naming convention: idea-NNNN-kebab-case-title.md (flat structure like ADRs)
---

# IDEA-0003 — IRC-Style Agent Communication Protocol

**Status:** Draft  
**Created:** 2025-09-06  
**Updated:** 2025-09-06  
**Owner:** @tomas  
**Category:** feature  
**Priority:** high

---

## 💡 Summary

Design and implement an IRC-style communication protocol for the Prismatic/Sig multi-agent system, enabling efficient real-time interaction between agents, humans, and system processes through familiar chat paradigms, channel-based organization, slash commands, and presence management.

---

## 🎯 Problem

Current agent-to-agent and agent-to-human communication in multi-agent systems lacks standardized, efficient protocols, resulting in:

- Fragmented communication patterns across different agent types
- Inefficient broadcast and targeted messaging mechanisms
- Poor visibility into agent activities and coordination
- Complex integration overhead for new agents joining conversations
- Lack of persistent communication history and context
- Difficult debugging and monitoring of agent interactions
- No standardized command interface for agent control
- Poor scalability for large agent societies

The absence of a unified communication protocol creates coordination bottlenecks and reduces the effectiveness of multi-agent collaboration.

---

## 📐 Hypothesis

_If we implement an IRC-style communication protocol with channels, commands, and presence management, then agent coordination efficiency will increase by 50% and system observability will improve by 70% measured by message throughput, response times, and debugging effectiveness._

---

## 📦 Scope

**In Scope:**

- Channel-based communication architecture (#general, #blackboard, #society/name)
- Slash command system for agent control and system interaction
- Presence management and status broadcasting
- Message routing and delivery guarantees
- Command parsing and execution framework
- Real-time message streaming via Phoenix PubSub
- Message persistence and history management
- User/agent authentication and authorization
- Channel access control and moderation
- Integration with Blackboard system for knowledge sharing

**Out of Scope:**

- Voice or video communication features
- File transfer mechanisms (separate from message attachments)
- End-to-end encryption (security layer concern)
- External IRC server compatibility
- Mobile client optimization
- Third-party integration plugins

---

## 📊 Expected KPI Effects

| Metric                     | Direction | Magnitude | Rationale                                    |
| -------------------------- | --------- | --------- | -------------------------------------------- |
| development_velocity       | +         | large     | Faster agent debugging and coordination      |
| code_quality_score         | +         | medium    | Better communication patterns improve code   |
| test_coverage              | +         | medium    | Communication testing becomes standardized   |
| documentation_completeness | +         | large     | Self-documenting command system             |
| pipeline_success_rate      | +         | small     | Better coordination reduces integration issues|
| agent_effectiveness        | +         | large     | Efficient communication improves performance |
| system_reliability         | +         | large     | Standardized error handling and monitoring   |
| innovation_throughput      | +         | large     | Rapid agent interaction enables experimentation|

---

## ⚠️ Risks & Mitigation

- **Risk:** Message flooding overwhelming the system with high agent counts
  - **Mitigation:** Rate limiting, message batching, priority queuing
  - **Probability:** high
  - **Impact:** high

- **Risk:** Channel organization becoming chaotic with many agents
  - **Mitigation:** Automatic channel management, naming conventions, cleanup policies
  - **Probability:** medium
  - **Impact:** medium

- **Risk:** Command injection or malicious slash commands
  - **Mitigation:** Command validation, permission systems, sandboxing
  - **Probability:** medium
  - **Impact:** high

- **Risk:** Performance degradation with message history storage
  - **Mitigation:** Message archiving policies, efficient storage backends
  - **Probability:** medium
  - **Impact:** medium

---

## 🤖 Agent Impact

**Affected Agents:** all  
**Compatibility:** hybrid  
**Implementation Complexity:** medium

**Agent Benefits:**

- Standardized communication API reduces agent development complexity
- Real-time coordination enables responsive multi-agent behaviors
- Command system provides powerful agent control and introspection capabilities
- Channel organization allows agents to focus on relevant conversations
- Presence system enables agents to discover and coordinate with peers
- Message history provides context for agent decision making
- Broadcasting capabilities enable efficient one-to-many communication

---

## 🛠️ Implementation Approach

### Phase 1: Core Protocol Foundation (4 weeks)

- [ ] Design message structure and protocol specification
- [ ] Implement basic channel management (create, join, leave)
- [ ] Set up Phoenix PubSub integration for real-time messaging
- [ ] Create user/agent registration and authentication
- [ ] Build basic message routing and delivery system
- [ ] Implement presence tracking and status management

### Phase 2: Command System (3 weeks)

- [ ] Design slash command parsing and execution framework
- [ ] Implement core commands (/join, /leave, /who, /help)
- [ ] Add agent-specific commands (/agent start, /agent stop, /agent status)
- [ ] Create Blackboard integration commands (/bb query, /bb subscribe)
- [ ] Build command permission and validation system
- [ ] Add command help and documentation system

### Phase 3: Advanced Features (5 weeks)

- [ ] Implement message persistence and history
- [ ] Add channel access control and moderation
- [ ] Create message threading and replies
- [ ] Build message search and filtering
- [ ] Add file/data attachment support
- [ ] Implement message reactions and acknowledgments

### Phase 4: Integration & Optimization (4 weeks)

- [ ] Integrate with existing agent systems
- [ ] Add monitoring and metrics collection
- [ ] Implement rate limiting and abuse prevention
- [ ] Create admin tools and management interfaces
- [ ] Performance optimization and load testing
- [ ] Documentation and training materials

---

## 🎯 Success Criteria

- 100% of agents can communicate through the IRC protocol
- Sub-100ms message delivery latency within channels
- Support for 1000+ concurrent agents with stable performance
- 99.9% message delivery reliability
- Complete command system covering all agent operations
- Zero message loss during normal operation
- Comprehensive audit trail of all communications
- Successful integration with Blackboard and Society systems
- 90%+ user satisfaction with communication experience

---

## 🔗 Links

**Related Ideas:**

- [IDEA-0001](idea-0001-comprehensive-flowbite-liveview-ui-architecture.md) - Parent UI Architecture
- [IDEA-0002](idea-0002-liveview-component-standards-and-patterns.md) - LiveView Component Standards
- [IDEA-0004](idea-0004-accessibility-and-internationalization-standards.md) - Accessibility Standards

**Related ADRs:**

- [ADR-0010](../adrs/adr-0010-blackboard-system-architecture.md) - Blackboard integration
- [ADR-0011](../adrs/adr-0011-ideas-system-architecture.md) - Ideas system context

**Related Documentation:**

- [Phoenix PubSub Guide](https://hexdocs.pm/phoenix_pubsub/) - Real-time messaging
- [IRC Protocol RFC](https://tools.ietf.org/html/rfc1459) - Protocol inspiration
- [Phoenix Presence Guide](https://hexdocs.pm/phoenix/presence.html) - Presence tracking

**Mix Tasks:**

- `mix phx.gen.presence` - Presence generation
- `mix irc.channel.create` - Proposed channel management
- `mix irc.command.register` - Proposed command registration

---

## 🏷️ Tags

`irc`, `communication`, `protocol`, `agents`, `real-time`, `channels`, `commands`, `presence`, `pubsub`, `coordination`

---

## 📈 Effort Estimate

**Complexity:** complex  
**Time Estimate:** 3-months

**Dependencies:**

- Phoenix PubSub stable API
- IDEA-0001 UI Architecture for client interface
- Agent system integration points
- Blackboard system integration (ADR-0010)

**Current Blockers:**

- None - ready to proceed with protocol design

---

## 📌 Context Snapshot

- **Branch:** main
- **Commit:** current
- **Related Files:**
  - `lib/sig_web/channels/` - Phoenix channels
  - `lib/sig/communication/` - Communication modules
  - `lib/sig/agents/` - Agent integration
- **Related Work:**
  - Agent protocol development
  - Blackboard system implementation
  - UI chat interface design

---

## ✅ Validation

**Evidence Quality:** strong

**Stakeholder Input:**

- **@tomas:** IRC protocol provides familiar, efficient communication paradigm (✅ Approved)

**Validation Tests:**

- IRC protocols proven effective in developer tools and team communication
- Real-time messaging patterns scale to thousands of concurrent users
- Command-based interfaces reduce cognitive load and enable automation
- Channel organization improves focus and reduces noise in communication

---

## 🗳️ Votes

**Upvotes:** 1  
**Downvotes:** 0

---

## 🧮 Meta

- **Source:** human
- **Created by:** Tomas Korčák
- **Last updated by:** Tomas Korčák

---

## 📋 Detailed Protocol Specification

### Channel Architecture

**Channel Types:**
- `#general` - General discussion and announcements
- `#system` - System messages and alerts
- `#blackboard` - Blackboard activity and notifications
- `#agents` - Agent lifecycle and coordination
- `#society/<name>` - Society-specific channels
- `#debug` - Debug messages and troubleshooting
- `#replay/<session>` - Replay session discussions

**Channel Naming Conventions:**
```
#<type>                    // Global channels
#<type>/<identifier>       // Scoped channels  
#<type>/<identifier>/<sub> // Sub-channels
```

### Message Structure

**Standard Message Format:**
```json
{
  "id": "msg_01234567890",
  "channel": "#general",
  "sender": {
    "id": "agent_reasoning_01",
    "type": "agent",
    "display_name": "Reasoning Agent #1"
  },
  "content": "Message content here",
  "timestamp": "2025-09-06T17:00:00Z",
  "message_type": "text",
  "metadata": {
    "reply_to": "msg_01234567889",
    "thread_id": "thread_abc123",
    "attachments": []
  }
}
```

**System Message Format:**
```json
{
  "id": "sys_01234567890",
  "channel": "#system",
  "sender": {
    "id": "system",
    "type": "system",
    "display_name": "System"
  },
  "content": "Agent reasoning_01 joined #general",
  "timestamp": "2025-09-06T17:00:00Z",
  "message_type": "system",
  "system_event": "user_joined"
}
```

### Slash Command System

**Core Commands:**
- `/help` - List available commands
- `/join #channel` - Join a channel
- `/leave #channel` - Leave a channel
- `/who` - List users in current channel
- `/me <action>` - Send action message
- `/msg <user> <message>` - Private message
- `/list` - List available channels

**Agent Commands:**
- `/agent list` - List all agents
- `/agent start <type>` - Start new agent
- `/agent stop <id>` - Stop agent
- `/agent status <id>` - Get agent status
- `/agent restart <id>` - Restart agent
- `/society create <name>` - Create agent society
- `/society join <name>` - Join agent society

**Blackboard Commands:**
- `/bb query <pattern>` - Query blackboard
- `/bb subscribe <pattern>` - Subscribe to pattern
- `/bb publish <key> <value>` - Publish to blackboard
- `/bb unsubscribe <pattern>` - Unsubscribe from pattern
- `/bb list` - List subscriptions

**System Commands:**
- `/status` - System status
- `/metrics` - Performance metrics
- `/logs <level>` - View logs
- `/replay save <name>` - Save current session
- `/replay load <name>` - Load replay session

### Presence Management

**Presence Information:**
```json
{
  "user_id": "agent_reasoning_01",
  "display_name": "Reasoning Agent #1",
  "user_type": "agent",
  "status": "online",
  "last_seen": "2025-09-06T17:00:00Z",
  "capabilities": ["reasoning", "analysis"],
  "current_channels": ["#general", "#agents"],
  "metadata": {
    "agent_version": "1.2.3",
    "load_average": 0.45
  }
}
```

**Status Types:**
- `online` - Active and available
- `busy` - Active but occupied
- `idle` - Connected but inactive
- `away` - Temporarily unavailable
- `offline` - Not connected

### Real-time Integration

**Phoenix PubSub Topics:**
- `irc:channel:#{channel_name}` - Channel messages
- `irc:presence:#{channel_name}` - Channel presence updates
- `irc:dm:#{user_id}` - Direct messages
- `irc:system` - System-wide announcements

**LiveView Integration:**
```elixir
# Subscribe to channel updates
Phoenix.PubSub.subscribe(Sig.PubSub, "irc:channel:#{channel}")

# Handle incoming messages
def handle_info({:irc_message, message}, socket) do
  {:noreply, stream_insert(socket, :messages, message)}
end
```

### Command Execution Framework

**Command Registration:**
```elixir
defmodule Sig.IRC.Commands.Agent do
  use Sig.IRC.Command
  
  command "start", fn args, context ->
    case AgentSupervisor.start_agent(args.type) do
      {:ok, pid} -> {:reply, "Agent started: #{inspect(pid)}"}
      {:error, reason} -> {:error, "Failed to start agent: #{reason}"}
    end
  end
  
  command "status", fn args, context ->
    status = AgentManager.get_status(args.id)
    {:reply, format_agent_status(status)}
  end
end
```

**Permission System:**
```elixir
defmodule Sig.IRC.Permissions do
  def can_execute?(command, user, channel) do
    case {command, user.type, channel} do
      {"agent" <> _, :admin, _} -> true
      {"agent" <> _, :agent, _} -> true
      {"bb" <> _, _, "#blackboard"} -> true
      _ -> false
    end
  end
end
```

### Performance Considerations

**Rate Limiting:**
- 10 messages per second per user
- 100 commands per minute per user
- Channel message backlog limited to 1000 messages
- Presence updates batched every 5 seconds

**Message Archival:**
- Messages older than 30 days archived to cold storage
- Search index maintained for recent messages
- Replay sessions stored separately with different retention

**Scalability Patterns:**
- Channel sharding for high-traffic channels
- Message queue for reliable delivery
- Connection pooling for database access
- Cache frequently accessed data

---

**Template Version:** 1.0.0  
**Schema:** [idea.schema.json](../schemas/idea.schema.json)  
**ADR Reference:** [ADR-0011](../adrs/adr-0011-ideas-system-architecture.md)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
