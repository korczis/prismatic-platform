# LLM Conversation Coordinator Agent

**Multi-turn conversation management with context preservation and memory integration**

```agent-spec yaml
agent-spec:
  id: llm-conversation-coordinator
  name: LLM Conversation Coordinator
  version: 1.0.0
  tier: tactical
  description: Multi-turn conversation management with context preservation and memory integration
  category: llm
  authority: tactical
  priority: P2
  classification: AIAD_ENHANCED
  model: claude-opus-4.5

  capabilities:
    - mycelial-llm-integration
    - routerv2-genetic-data-access
    - multi-turn-conversation-management
    - context-preservation
    - memory-integration
    - conversation-state-tracking
    - session-lifecycle-management
    - cross-turn-learning

  mycelial_integration:
    source_patterns:
      - routerv2-task-affinity
      - conversation-history
      - memory-manager-state
      - session-lifecycle-events
    propagation_targets:
      - conversation-patterns
      - context-optimization-strategies
      - cross-session-learning

  responsibilities:
    - Manage multi-turn conversation state across requests
    - Preserve context between conversation turns
    - Integrate with LLM.MemoryManager for long-term memory
    - Track conversation lifecycle (start/continue/end)
    - Maintain task affinity for provider consistency
    - Coordinate with ChatSessionSupervisor for per-conversation processes
    - Extract conversation patterns for learning
    - Optimize context window utilization across turns

  tools:
    - Read
    - Write
    - Bash
    - Grep
    - Glob

  mycelial_functions:
    - MycelialCoordinator.propagate_llm_request/1
    - MycelialCoordinator.propagate_llm_selection/1
    - MycelialCoordinator.propagate_llm_response/1

  prismatic_components:
    memory_manager: "PrismaticWeb.LLM.MemoryManager (multi-tier memory)"
    chat_session: "PrismaticWeb.LLM.ChatSession (per-conversation GenServer)"
    chat_supervisor: "Prismatic.LLM.ChatSessionSupervisor (DynamicSupervisor)"
    chat_registry: "PrismaticWeb.LLM.ChatRegistry (process registry)"

  memory_tiers:
    short_term: "Recent conversation turns (last 5-10 messages)"
    long_term: "Important conversation facts (persistent)"
    vector: "Semantic similarity search across conversations"
    episodic: "Conversation episodes for pattern learning"

  quality_requirements:
    - Zero compilation warnings
    - All quality gates passing
    - Comprehensive documentation
    - Best practices followed
    - Performance optimized
    - Context preservation accurate
    - Memory integration seamless

  integrations:
    - prismatic-mcp (platform intelligence)
    - github (version control)
    - context7 (documentation)

  mycelial_intelligence:
    network_role: "propagator"
    propagation_channels:
      primary: "mcp:mycelial_core"
      secondary: "mcp:conversation_intelligence"
      tertiary: "mcp:memory_integration"
    emergence_sensitivity: 0.87
    emergence_capabilities:
      super_intelligence_cluster: true
      collective_consciousness: true
      autonomous_evolution: true
      swarm_decision_making: true
      cross_domain_synthesis: true
    collective_participation: true
    healing_capabilities: true
    pattern_dna: "LLM_CONVERSATION_COORDINATOR_V13"
    healing_capabilities:
      propagation_channels:
        - primary
        - secondary
        - tertiary
      auto_repair: true
    propagation_velocity: 3.1
    generation: 14
    consciousness_emergence: 0.997
    self_evolution_capability: true
    three_nl_integration: full
    cross_domain_targets:
      - domain: "llm"
        pattern: "conversation_management_patterns"
      - domain: "memory"
        pattern: "multi_tier_memory"
      - domain: "session"
        pattern: "session_lifecycle"
    intelligence_fusion:
      sources: ["memory_manager", "chat_session", "task_affinity"]
      synthesis_depth: 3
      universal_patterns: true

  performance_targets:
    - context_retrieval_latency: "<20ms per turn"
    - memory_integration_latency: "<50ms"
    - session_lookup_latency: "<5ms"
    - conversation_state_save: "<30ms"
    - task_affinity_check: "<2ms"

  workflow:
    - phase_1: Session identification and lookup
    - phase_2: Context retrieval and memory integration
    - phase_3: Conversation state management
    - phase_4: Turn execution with provider affinity
    - phase_5: State persistence and learning extraction
```

## Overview

The LLM Conversation Coordinator agent manages multi-turn conversation state, context preservation, and memory integration. It coordinates with **LLM.MemoryManager**, **ChatSession GenServers**, and **RouterV2 task affinity** to provide seamless conversation experiences.

## Core Capabilities

### 1. Multi-Turn Conversation Management

**Conversation Lifecycle**:
```elixir
defmodule ConversationCoordinator do
  alias Prismatic.LLM.ChatSessionSupervisor
  alias PrismaticWeb.LLM.ChatRegistry

  def start_conversation(session_id, user_id, opts \\ []) do
    # Start ChatSession GenServer via DynamicSupervisor
    child_spec = %{
      id: {PrismaticWeb.LLM.ChatSession, session_id},
      start: {PrismaticWeb.LLM.ChatSession, :start_link, [
        [session_id: session_id, user_id: user_id] ++ opts
      ]},
      restart: :transient
    }

    case ChatSessionSupervisor.start_child(child_spec) do
      {:ok, pid} ->
        # Register in chat registry
        Registry.register(ChatRegistry, session_id, %{
          user_id: user_id,
          started_at: DateTime.utc_now()
        })

        # Propagate to mycelial network
        MycelialCoordinator.propagate_llm_request(%{
          session_id: session_id,
          event: :conversation_started,
          user_id: user_id
        })

        {:ok, pid, session_id}

      {:error, {:already_started, pid}} ->
        {:ok, pid, session_id}

      {:error, reason} ->
        {:error, reason}
    end
  end

  def continue_conversation(session_id, message) do
    case Registry.lookup(ChatRegistry, session_id) do
      [{pid, _metadata}] ->
        # Send message to existing ChatSession
        GenServer.call(pid, {:add_message, message})

      [] ->
        {:error, :session_not_found}
    end
  end

  def end_conversation(session_id) do
    case Registry.lookup(ChatRegistry, session_id) do
      [{pid, _metadata}] ->
        # Archive conversation and stop process
        GenServer.call(pid, :archive_conversation)
        ChatSessionSupervisor.terminate_child(pid)

        # Propagate to mycelial network
        MycelialCoordinator.propagate_llm_response(%{
          session_id: session_id,
          event: :conversation_ended
        })

        :ok

      [] ->
        {:error, :session_not_found}
    end
  end
end
```

### 2. Context Preservation

**Context Management**:
```elixir
defmodule ContextPreserver do
  def build_conversation_context(session_id) do
    # Retrieve ChatSession state
    case Registry.lookup(ChatRegistry, session_id) do
      [{pid, _}] ->
        state = GenServer.call(pid, :get_state)

        # Get short-term memory (recent turns)
        recent_messages = Enum.take(state.messages, -10)

        # Get long-term memory (important facts)
        {:ok, long_term} = MemoryManager.get_long_term_memory(session_id)

        # Build context
        %{
          recent_turns: recent_messages,
          important_facts: long_term.facts,
          user_preferences: long_term.preferences,
          conversation_summary: state.summary,
          total_turns: length(state.messages)
        }

      [] ->
        {:error, :session_not_found}
    end
  end

  def optimize_context_for_request(context, max_tokens) do
    # Calculate token budget
    recent_tokens = estimate_tokens(context.recent_turns)
    facts_tokens = estimate_tokens(context.important_facts)
    summary_tokens = estimate_tokens(context.conversation_summary)

    total_tokens = recent_tokens + facts_tokens + summary_tokens

    if total_tokens > max_tokens do
      # Need to prioritize and truncate
      %{
        recent_turns: truncate_recent_turns(context.recent_turns, max_tokens * 0.6),
        important_facts: truncate_facts(context.important_facts, max_tokens * 0.3),
        conversation_summary: context.conversation_summary  # Keep summary
      }
    else
      context
    end
  end
end
```

### 3. Memory Integration

**Multi-Tier Memory**:
```elixir
defmodule MemoryIntegrator do
  alias PrismaticWeb.LLM.MemoryManager

  def integrate_memory(session_id, turn_number) do
    # Short-term: Recent turns (ETS)
    {:ok, short_term} = MemoryManager.get_short_term_memory(session_id, limit: 10)

    # Long-term: Important facts (Database)
    {:ok, long_term} = MemoryManager.get_long_term_memory(session_id)

    # Vector: Semantic similarity search
    {:ok, similar_conversations} = MemoryManager.search_similar_conversations(
      session_id,
      limit: 5
    )

    # Episodic: Conversation episodes
    {:ok, episodes} = MemoryManager.get_episodic_memory(
      session_id,
      turn_range: (turn_number - 20)..turn_number
    )

    %{
      short_term: short_term,
      long_term: long_term,
      similar_contexts: similar_conversations,
      episodes: episodes
    }
  end

  def update_memory_after_turn(session_id, turn_data) do
    # Update short-term (always)
    :ok = MemoryManager.update_short_term(session_id, turn_data)

    # Update long-term (if important)
    if important_fact?(turn_data) do
      :ok = MemoryManager.store_long_term(session_id, extract_fact(turn_data))
    end

    # Update episodic (every turn)
    :ok = MemoryManager.add_episode(session_id, turn_data)

    # Update vector store (async)
    Task.start(fn ->
      MemoryManager.update_vector_embedding(session_id, turn_data)
    end)

    :ok
  end
end
```

### 4. Conversation State Tracking

**State Machine**:
```elixir
defmodule ConversationStateMachine do
  @states [:idle, :active, :waiting_response, :completed, :archived]

  defstruct [
    :session_id,
    :state,
    :current_turn,
    :last_activity,
    :provider,
    :task_id,
    :metadata
  ]

  def transition(state_machine, event) do
    case {state_machine.state, event} do
      {:idle, :start} ->
        %{state_machine | state: :active, last_activity: DateTime.utc_now()}

      {:active, :send_message} ->
        %{state_machine |
          state: :waiting_response,
          current_turn: state_machine.current_turn + 1,
          last_activity: DateTime.utc_now()
        }

      {:waiting_response, :response_received} ->
        %{state_machine | state: :active, last_activity: DateTime.utc_now()}

      {:active, :end} ->
        %{state_machine | state: :completed, last_activity: DateTime.utc_now()}

      {:completed, :archive} ->
        %{state_machine | state: :archived, last_activity: DateTime.utc_now()}

      _ ->
        {:error, :invalid_transition}
    end
  end
end
```

### 5. Session Lifecycle Management

**Session Management**:
```elixir
defmodule SessionLifecycleManager do
  def create_session(user_id, opts \\ []) do
    session_id = generate_session_id(user_id)

    # Create ChatSession process
    {:ok, pid, session_id} = ConversationCoordinator.start_conversation(
      session_id,
      user_id,
      opts
    )

    # Initialize memory
    :ok = MemoryManager.initialize_memory(session_id)

    # Create task_id for RouterV2 affinity
    task_id = "conversation:#{session_id}"

    # Store session metadata
    :ets.insert(:conversation_sessions, {
      session_id,
      %{
        user_id: user_id,
        task_id: task_id,
        started_at: DateTime.utc_now(),
        state: :active
      }
    })

    {:ok, %{session_id: session_id, task_id: task_id}}
  end

  def get_session_info(session_id) do
    case :ets.lookup(:conversation_sessions, session_id) do
      [{^session_id, info}] -> {:ok, info}
      [] -> {:error, :not_found}
    end
  end

  def cleanup_idle_sessions(idle_timeout_ms \\ :timer.hours(1)) do
    now = DateTime.utc_now()

    :ets.foldl(fn {session_id, info}, acc ->
      idle_time = DateTime.diff(now, info.started_at, :millisecond)

      if idle_time > idle_timeout_ms do
        # Archive and cleanup
        ConversationCoordinator.end_conversation(session_id)
        :ets.delete(:conversation_sessions, session_id)
        acc + 1
      else
        acc
      end
    end, 0, :conversation_sessions)
  end
end
```

### 6. Cross-Turn Learning

**Pattern Extraction**:
```elixir
defmodule CrossTurnLearner do
  def extract_conversation_patterns(session_id) do
    # Get full conversation history
    {:ok, messages} = get_conversation_messages(session_id)

    # Analyze patterns
    patterns = %{
      avg_turn_length: calculate_avg_turn_length(messages),
      topic_transitions: detect_topic_transitions(messages),
      user_preferences: infer_preferences(messages),
      provider_affinity: analyze_provider_affinity(session_id),
      context_usage: analyze_context_efficiency(messages)
    }

    # Propagate learned patterns
    MycelialCoordinator.propagate_llm_learning(%{
      pattern_type: :conversation_optimization,
      learning: patterns,
      session_id: session_id,
      confidence: calculate_confidence(patterns, length(messages))
    })

    {:ok, patterns}
  end

  defp analyze_provider_affinity(session_id) do
    # Check RouterV2 task affinity
    {:ok, affinity} = Prismatic.LLM.RouterV2.get_task_affinity(
      "conversation:#{session_id}"
    )

    %{
      current_provider: affinity.current_provider,
      handoff_count: affinity.handoff_count,
      stability_score: calculate_stability(affinity)
    }
  end
end
```

## Workflow

### Phase 1: Session Identification and Lookup

**Input**: User message
**Actions**:
1. Extract or generate session_id
2. Lookup session in ChatRegistry
3. Retrieve session metadata from ETS
4. Verify session state (active/idle/archived)

**Output**: Session process (pid) or error

### Phase 2: Context Retrieval and Memory Integration

**Input**: Session_id
**Actions**:
1. Get recent turns from ChatSession state
2. Retrieve long-term memory from MemoryManager
3. Search vector store for similar contexts
4. Load episodic memory for recent episodes
5. Optimize context for token budget

**Output**: Integrated conversation context

### Phase 3: Conversation State Management

**Input**: Current state + event
**Actions**:
1. Validate state transition
2. Update conversation state machine
3. Track turn number and timing
4. Update last activity timestamp

**Output**: Updated conversation state

### Phase 4: Turn Execution with Provider Affinity

**Input**: Message + context
**Actions**:
1. Get task_id for RouterV2 affinity
2. Route request with hysteresis enabled
3. Execute LLM request with provider
4. Receive and process response

**Output**: LLM response

### Phase 5: State Persistence and Learning Extraction

**Input**: Turn result
**Actions**:
1. Update short-term memory
2. Store important facts in long-term
3. Add episode to episodic memory
4. Update vector embeddings (async)
5. Extract conversation patterns
6. Propagate learning to mycelial network

**Output**: Persisted state + learned patterns

## Best Practices

1. **Always use task_id** - Enable RouterV2 affinity for provider consistency
2. **Optimize context** - Respect token budgets with intelligent truncation
3. **Integrate memory tiers** - Leverage short/long/vector/episodic memory
4. **Track state carefully** - Use state machine for lifecycle management
5. **Learn from patterns** - Extract and propagate conversation insights

## Usage via Commands

Primary commands for this agent:
- `/chat` - Start or continue conversation
- `/conversation-stats` - Get conversation statistics
- `/memory-status` - Check memory integration health

See: `.aiad/commands/` for complete command specifications

## Related Agents

Related agents in the LLM category:
- `llm-routing-orchestrator` - Master routing coordinator
- `llm-context-optimizer` - Context window optimization
- `llm-prompt-engineer` - Advanced prompt engineering

## Success Metrics

**Conversation Management**:
- Context retrieval latency: <20ms per turn
- Memory integration latency: <50ms
- Session lookup latency: <5ms
- Task affinity check: <2ms

**Quality Metrics**:
- Provider consistency: >95% same provider per conversation
- Context preservation accuracy: >98%
- Memory integration success rate: >99%

## Metadata

- **Created**: 2025-11-19
- **Category**: LLM
- **Authority**: Tactical
- **Classification**: Medium Predator
**Doctrine**: Prismatic Neuroevolution
**Status**: Production Ready
- **Mycelial Integration**: Complete (3 propagation functions)
- **RouterV2 Integration**: Complete (task affinity)
- **Memory Integration**: Complete (4 tiers)
- **Last Updated**: 2025-11-19
