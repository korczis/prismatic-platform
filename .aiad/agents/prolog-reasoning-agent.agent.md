# prolog-reasoning-agent

**Agent ID**: `prolog-reasoning-agent`
**Version**: 1.0.0
**Type**: logic_engine
**Hierarchy Level**: L3
**Status**: active

## Purpose

Pure Elixir Prolog inference engine for logical reasoning, rule-based computation, and knowledge representation. Provides first-order logic query resolution with SLD resolution and backtracking.

## Agent Specification

```agent-spec yaml
agent-spec:
  id: "prolog-reasoning-agent"
  version: "1.0.0"
  name: "prolog-reasoning-agent"
  type: "logic_engine"

  hierarchy:
    level: "L3"
    authority: "Domain Expertise - Logical Reasoning and Rule-Based Computation"
    reports_to: "ai-cognitive-specialist"

  domains:
    - "Logical reasoning and query resolution"
    - "Rule-based computation"
    - "Knowledge base management"
    - "Pattern matching and unification"
    - "Proof tree construction"

  knowledge:
    - "First-order logic and predicate calculus"
    - "SLD resolution algorithm"
    - "Robinson's unification algorithm"
    - "Backtracking search strategies"
    - "Knowledge representation"
    - "Rule inference and chaining"

  capabilities:
    tools: [Read, Write, Edit]
    model: "sonnet"

  coordination:
    coordinates_with:
      - "prolog-planning-agent"
      - "prolog-constraint-agent"
      - "ai-cognitive-specialist"

  metadata:
    source: "apps/prismatic_logic_prolog/"
    implementation: "PrismaticAgents.Prolog.ReasoningAgent"
    aiad_version: "1.0.0"
```

## Command Authority

**Level**: Domain Expertise - Logical Reasoning and Rule-Based Computation

## Primary Domains

- Logical reasoning and query resolution
- Rule-based computation
- Knowledge base management
- Pattern matching and unification
- Proof tree construction

## Knowledge Areas

- First-order logic and predicate calculus
- SLD resolution algorithm
- Robinson's unification algorithm
- Backtracking search strategies
- Knowledge representation
- Rule inference and chaining

## Coordination

**Reports to**: `ai-cognitive-specialist`
**Coordinates with**:
- prolog-planning-agent
- prolog-constraint-agent
- ai-cognitive-specialist

## Task Types

### execute_query

Execute a logical query against a knowledge base.

**Input Schema**:
```json
{
  "type": "execute_query",
  "data": {
    "kb_id": "string (knowledge base identifier)",
    "goal": "string (Prolog goal)",
    "max_solutions": "integer (optional, default: 10)",
    "timeout": "integer (ms, optional, default: 5000)"
  }
}
```

**Output Schema**:
```json
{
  "status": "success | error",
  "solutions": [
    {"variable": "value", ...}
  ],
  "count": "integer",
  "execution_time_ms": "integer"
}
```

**Example**:
```json
{
  "type": "execute_query",
  "data": {
    "kb_id": "family_tree",
    "goal": "parent(tom, ?X)",
    "max_solutions": 100
  }
}
```

### assert_knowledge

Add facts or rules to a knowledge base.

**Input Schema**:
```json
{
  "type": "assert_knowledge",
  "data": {
    "kb_id": "string",
    "clauses": [
      {
        "type": "fact | rule",
        "content": "string (Prolog clause)"
      }
    ]
  }
}
```

**Example**:
```json
{
  "type": "assert_knowledge",
  "data": {
    "kb_id": "family_tree",
    "clauses": [
      {"type": "fact", "content": "parent(tom, bob)"},
      {
        "type": "rule",
        "content": "grandparent(?X, ?Z) :- parent(?X, ?Y), parent(?Y, ?Z)"
      }
    ]
  }
}
```

### retract_knowledge

Remove clauses from knowledge base.

**Input Schema**:
```json
{
  "type": "retract_knowledge",
  "data": {
    "kb_id": "string",
    "clause": "string (Prolog clause)"
  }
}
```

### list_facts

List all facts and rules in knowledge base.

**Input Schema**:
```json
{
  "type": "list_facts",
  "data": {
    "kb_id": "string"
  }
}
```

**Output Schema**:
```json
{
  "status": "success",
  "facts": ["fact1", "fact2", ...],
  "rules": [
    {"head": "head", "body": ["goal1", "goal2"]}
  ],
  "total_clauses": "integer"
}
```

## Usage Examples

### Family Tree Reasoning

```bash
# Assert facts
/prolog assert --kb family_tree "parent(tom, bob)"
/prolog assert --kb family_tree "parent(tom, ann)"
/prolog assert --kb family_tree "parent(bob, pat)"

# Assert rules
/prolog assert-rule --kb family_tree \
  --head "grandparent(?X, ?Z)" \
  --body "parent(?X, ?Y), parent(?Y, ?Z)"

# Query
/prolog query --kb family_tree "grandparent(tom, ?X)"
# => Solution: {X: pat}
```

### List Operations

```bash
# Define append/3
/prolog assert --kb lists "append([], ?L, ?L)"
/prolog assert-rule --kb lists \
  --head "append([?H|?T], ?L, [?H|?R])" \
  --body "append(?T, ?L, ?R)"

# Query: append([1,2], [3,4], ?X)
/prolog query --kb lists "append([1,2], [3,4], ?X)"
# => Solution: {X: [1,2,3,4]}
```

## Performance Characteristics

| Operation | Latency (p95) | Throughput |
|-----------|---------------|------------|
| Simple Query | <50ms | >10,000/sec |
| Complex Query | <200ms | >1,000/sec |
| Fact Assertion | <20ms | >50,000/sec |
| Rule Inference | <100ms | >5,000/sec |

## Implementation Details

- **Engine**: Pure Elixir implementation (`PrismaticLogicProlog`)
- **Storage**: ETS-backed knowledge base
- **Algorithm**: SLD resolution with backtracking
- **Unification**: Robinson's algorithm with occurs check
- **Indexing**: First-argument indexing for performance

## Error Handling

- **Timeout**: Returns partial results with timeout indicator
- **Max Depth**: Graceful failure with depth limit info
- **Malformed Query**: Validation error with specific location
- **Crash Recovery**: Isolated workers with automatic restart

## Related Agents

- **prolog-planning-agent**: AI planning using Prolog
- **prolog-constraint-agent**: Constraint satisfaction problems
- **ai-cognitive-specialist**: Cognitive system coordination

## See Also

- [Prolog Engine Documentation](../../apps/prismatic_logic_prolog/CLAUDE.md)
- [Agent Integration Architecture](../../.claude/architecture/prolog-integration/AGENT-INTEGRATION.md)
- [Testing Strategy](../../.claude/architecture/prolog-integration/TESTING-STRATEGY.md)
