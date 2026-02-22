# ADR-0017: Multi-Agent Chat Interface Implementation

**Date:** 2024-12-19  
**Status:** Accepted  
**Authors:** Tomáš Korčák  
**Reviewers:** Prismatic Core Team  
**Supersedes:** N/A  
**Superseded by:** N/A

## Metadata

**Tags:** [chat, multi-agent, irc, communication, real-time, liveview]  
**Related Versions:** [0.2.1, 0.2.2]  
**Changelog Impact:** high  
**User Groups Affected:** [agents, developers, users]  
**Integration Points:** [blackboard, phoenix-pubsub, liveview, chat-system]

## Summary

This ADR documents the implementation of the **Multi-Agent Chat Interface** - an IRC-style real-time communication system designed for multi-agent coordination in the Prismatic Sig framework. The chat interface provides a familiar, efficient communication pattern with modern web technologies and agent-specific enhancements.

## Context

### Requirements

Multi-agent systems require efficient, real-time communication channels that enable:

- **Human-Agent Collaboration** - Natural conversation between human users and AI agents
- **Agent-to-Agent Communication** - Direct communication between different AI agents
- **Channel-Based Organization** - Topic-specific communication channels (#general, #agents, #debug, #system)
- **IRC-Style Commands** - Familiar command interface for power users (/join, /nick, /me, etc.)
- **Real-Time Updates** - Instant message delivery and presence indicators
- **Persistent History** - Message history and conversation context preservation

### Technical Requirements

- **Phoenix LiveView** integration for real-time UI without JavaScript complexity
- **ETS/Mnesia persistence** for message storage and retrieval
- **Phoenix PubSub** for scalable real-time message distribution
- **Flowbite/Tailwind** styling for modern, responsive design
- **Mobile-responsive** interface that works on all devices
- **Accessibility** compliance for screen readers and keyboard navigation

## Decision

### Architecture Overview

Implement a **three-layer chat architecture**:

1. **Presentation Layer** - LiveView components with IRC-style interface
2. **Business Logic Layer** - Chat module with message management
3. **Storage Layer** - ETS tables with PubSub event distribution

### Implementation Components

#### 1. Chat Business Logic (`Sig.Chat`)

Core functionality for message management:

```elixir
defmodule Sig.Chat do
  # Message operations
  def send_message(sender, content, channel, opts)
  def get_messages(channel, limit)
  def list_channels()
  
  # Agent presence management
  def agent_status(agent_name, status)
  
  # PubSub integration
  def subscribe()
end
```

**Key Features:**
- ETS-based message storage with persistence across restarts
- Channel-based message organization
- Agent presence tracking and status updates
- Phoenix PubSub integration for real-time updates

#### 2. LiveView Interface (`SigWeb.ChatLive`)

Real-time chat interface with IRC-style functionality:

**Core Features:**
- **Real-time messaging** with instant delivery
- **Channel switching** with message history per channel
- **IRC-style commands** (/join, /nick, /me, /help, /agents, /clear)
- **Agent presence indicators** showing online/offline status
- **Mobile-responsive sidebar** with collapsible navigation
- **Auto-scrolling messages** with smooth animations
- **Message timestamps** and sender identification

#### 3. User Interface Design

**IRC-Inspired Layout:**
```
[🌌 Prismatic Navigation Bar]
+-------------------+-------------------------+
|     Sidebar       |      Main Chat         |
|                   |                         |
| 📋 Channels       | 📋 #general            |
|  - #general       | ┌─────────────────────┐ |
|  - #agents        | │ Message History     │ |
|  - #debug         | │                     │ |
|  - #system        | │                     │ |
|                   | └─────────────────────┘ |
| 🤖 Online Agents  |                         |
|  - architect-ai   | [Type message...] [Send]|
|  - debug-assistant|                         |
+-------------------+-------------------------+
```

#### 4. Command System

**Implemented IRC Commands:**
- `/join <channel>` - Join or create a channel
- `/nick <name>` - Change nickname
- `/me <action>` - Send action message (* user does something)
- `/help` - Display command help
- `/agents` - List online agents
- `/clear` - Clear chat history (local only)

### Integration with Prismatic Architecture

#### Blackboard Integration
- Messages stored in unified format compatible with blackboard system
- Agent coordination messages automatically distributed
- Cross-system event propagation for system-wide awareness

#### Agent Framework Integration
- Agents can send/receive messages through standard Chat API
- Agent status tracked and displayed in real-time
- Command system extensible for agent-specific commands

#### Phoenix LiveView Integration
- Seamless integration with Prismatic navigation system
- Real-time updates without page refreshes
- Efficient message streaming with Phoenix streams

## Implementation Details

### Message Format

```elixir
%{
  id: "msg_" <> unique_id,
  sender: "human-user" | "agent-name",
  content: "message text",
  channel: "#general",
  timestamp: DateTime.utc_now(),
  type: "message" | "action" | "system",
  meta: %{additional_context}
}
```

### Storage Strategy

**ETS Tables:**
- `:chat_messages` - Main message storage
- Efficient retrieval by channel and timestamp
- Automatic cleanup policies (future enhancement)

**PubSub Topics:**
- `"chat:messages"` - New message notifications
- `"agents:status"` - Agent online/offline events

### Security Considerations

- **Input Sanitization** - All user input properly escaped
- **Rate Limiting** - Message frequency limits (future enhancement)  
- **Command Validation** - IRC commands properly parsed and validated
- **Access Control** - Channel-based permissions (future enhancement)

### Performance Characteristics

**Target Metrics:**
- < 50ms message delivery latency
- Support for 100+ concurrent users
- < 100MB memory usage for 10,000 messages
- Real-time updates with < 200ms UI response time

## Benefits

### User Experience Benefits

- **Familiar Interface** - IRC-style commands and layout patterns
- **Real-time Collaboration** - Instant communication with agents and humans
- **Multi-channel Organization** - Separate topics and contexts
- **Mobile Accessibility** - Works seamlessly on all device types
- **Rich Interaction** - Agent presence, status indicators, and contextual information

### Technical Benefits

- **Phoenix LiveView** - Real-time updates without complex JavaScript
- **Scalable Architecture** - PubSub enables horizontal scaling
- **Simple Storage** - ETS provides fast, efficient message storage
- **Extensible Design** - Easy to add new commands and features
- **Integration Ready** - Compatible with existing Prismatic systems

### Development Benefits

- **Rapid Development** - LiveView reduces frontend complexity
- **Easy Testing** - Clear separation of concerns and testable components
- **Maintainable Code** - Well-structured modules with clear responsibilities
- **Documentation** - Comprehensive inline documentation and examples

## Alternatives Considered

### Alternative 1: WebSocket-based Chat

**Pros:** Lower latency, more control over real-time behavior
**Cons:** More complex implementation, JavaScript requirements, harder to maintain
**Rejected:** Phoenix LiveView provides sufficient real-time capabilities with much less complexity

### Alternative 2: Slack-style Interface

**Pros:** Modern UI patterns, familiar to many users
**Cons:** More complex UI, doesn't fit with IRC-style agent commands, heavier implementation
**Rejected:** IRC-style interface better suits technical users and agent interactions

### Alternative 3: Database-backed Storage

**Pros:** Durability, complex queries, reporting capabilities
**Cons:** Higher latency, more complex setup, overkill for chat messages
**Rejected:** ETS provides sufficient performance and persistence for chat use case

### Alternative 4: External Chat Service Integration

**Pros:** Professional features, maintained by specialists, enterprise support
**Cons:** External dependencies, less control, integration complexity, cost
**Rejected:** Custom solution provides better integration with Prismatic features

## Risks and Mitigations

### High Impact Risks

1. **Message Loss During Restarts**
   - _Risk_: ETS data lost when application restarts
   - _Mitigation_: Implemented Chat.Supervisor with demo data restoration, future Mnesia migration planned

2. **Scaling Limitations**
   - _Risk_: ETS and single-node architecture limits scalability
   - _Mitigation_: PubSub already supports distributed deployment, Mnesia migration path planned

### Medium Impact Risks

3. **Real-time Performance Degradation**
   - _Risk_: High message volume could slow down LiveView updates
   - _Mitigation_: Message streaming, pagination, and rate limiting planned

4. **Mobile Experience Issues**
   - _Risk_: IRC-style interface might not work well on small screens
   - _Mitigation_: Responsive design implemented, collapsible sidebar, touch-friendly controls

## Success Metrics

### User Engagement Metrics
- **Daily Active Users** - Users engaging with chat daily
- **Message Volume** - Messages sent per day/hour
- **Channel Utilization** - Active channels and message distribution
- **Command Usage** - IRC command adoption rates

### Technical Performance Metrics
- **Message Latency** - Time from send to display < 50ms
- **System Uptime** - Chat system availability > 99.9%
- **Memory Usage** - Stable memory consumption under load
- **Error Rates** - Message delivery failure rates < 0.1%

### Agent Integration Metrics
- **Agent Participation** - Agents actively sending messages
- **Human-Agent Interaction** - Successful collaboration patterns
- **Command Automation** - Agents using IRC commands effectively

## Future Enhancements

### Planned Features
- **File/Image Sharing** - Upload and share files in chat
- **Message Reactions** - Emoji reactions to messages
- **Threading** - Reply to specific messages with threads
- **Message Search** - Full-text search across message history
- **Notifications** - Desktop and mobile push notifications

### Integration Enhancements
- **Blackboard Integration** - Messages automatically stored in blackboard
- **Agent Automation** - Agents can use all IRC commands programmatically  
- **External Integrations** - Slack, Discord, Teams bridges
- **Voice Chat** - Voice communication channels for agents and humans

### Advanced Features
- **Message Encryption** - End-to-end encryption for sensitive channels
- **Access Control** - Role-based channel permissions
- **Audit Logging** - Comprehensive message auditing and compliance
- **AI Moderation** - Automated content moderation and spam prevention

## Recent Updates (ADR-0019 Integration)

### UI/UX Polish Improvements (2024-12-19)

**Implemented Enhancements:**
- **IRC-Style Layout** - Message input now properly sticky at bottom following traditional IRC patterns
- **Channel Display Cleanup** - Removed double hash symbols for cleaner visual appearance
- **Header Height Consistency** - Standardized all headers to 64px (h-16) for visual coherence
- **Proper Flexbox Structure** - Eliminated absolute positioning in favor of maintainable flexbox layout
- **Enhanced Channel Routing** - Added support for direct channel URLs (e.g., `/chat/agents`, `/chat/debug`)
- **Real-time Agent Presence** - Improved agent status tracking with PubSub integration

**Technical Changes:**
```elixir
# New flexbox-based layout structure
<div class="flex-1 flex flex-col">
  <header class="flex-shrink-0 h-16"><!-- Consistent header --></header>
  <div class="flex-1 overflow-y-auto"><!-- Messages area --></div>
  <div class="flex-shrink-0"><!-- Sticky input at bottom --></div>
</div>

# Channel routing enhancement
live "/chat/:channel", ChatLive, :show

# Clean channel display
{String.replace(@current_channel, "#", "")}
```

**User Experience Improvements:**
- Professional IRC-style interface with input always at bottom
- Shareable channel URLs for better collaboration
- Cleaner visual hierarchy with consistent spacing
- Real-time agent presence indicators

See [ADR-0019: UI/UX Polish & IRC Chat Interface Improvements](adr-0019-ui-ux-polish-irc-improvements.md) for complete technical details.

- [ADR-0010: Blackboard System Architecture](adr-0010-blackboard-system-architecture.md) - Communication backbone integration
- [ADR-0016: Prismatic UI Architecture](adr-0016-prismatic-ui-architecture.md) - UI framework and navigation
- [ADR-0001: Core System Instructions](adr-0001-core-system-instructions.md) - Quality standards and development principles

## Implementation Timeline

### Phase 1: Core Implementation (Completed)
- ✅ Basic chat interface with LiveView
- ✅ ETS-based message storage
- ✅ PubSub real-time updates
- ✅ IRC-style command system
- ✅ Channel-based organization
- ✅ Agent presence indicators
- ✅ Mobile-responsive design

### Phase 2: Enhancement (Planned)
- [ ] Message search functionality
- [ ] File upload and sharing
- [ ] Enhanced mobile experience
- [ ] Performance optimizations
- [ ] Comprehensive test coverage

### Phase 3: Advanced Features (Future)
- [ ] Voice chat integration
- [ ] External service bridges
- [ ] Advanced moderation tools
- [ ] Enterprise features

## Conclusion

The Multi-Agent Chat Interface successfully provides an efficient, familiar communication platform for the Prismatic Sig multi-agent system. By leveraging Phoenix LiveView and IRC-style interaction patterns, we've created a solution that serves both human users and AI agents effectively while maintaining simplicity and performance.

The implementation demonstrates the power of the BEAM platform for real-time applications and establishes a foundation for more advanced collaboration features in future phases of the project.

---

**Last Updated:** December 19, 2024  
**Implementation Status:** ✅ Complete  
**Version:** 1.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
