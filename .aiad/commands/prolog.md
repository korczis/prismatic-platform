
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/prolog`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# prolog

**Command**: `/prolog` **Version**: 1.0.0 **Agent**: `prolog-reasoning-agent` **Category**: logic
**Priority**: medium

## Purpose

Execute Prolog queries and manage knowledge bases through the Prolog reasoning engine.

## Command Specification

`command-spec yaml command-spec: id: "prolog" version: "1.0.0" name: "prolog" category: "logic" agent: "prolog-reasoning-agent" description: "Execute logical queries using the Prolog reasoning engine" usage: | /prolog query "goal" # Execute query /prolog assert "fact" # Assert fact /prolog assert-rule "head" "body" # Assert rule /prolog retract "fact" # Retract fact /prolog list # List all facts /prolog stats # Show KB statistics parameters: - name: "subcommand" type: "string" required: true choices: ["query", "assert", "assert-rule", "retract", "list", "stats"] description: "Operation to perform" - name: "goal" type: "string" required: false description: "Prolog goal for query operation" - name: "fact" type: "string" required: false description: "Prolog fact or clause" - name: "kb" type: "string" required: false default: "default" description: "Knowledge base identifier" - name: "max_solutions" type: "integer" required: false default: 10 description: "Maximum number of solutions to return" - name: "timeout" type: "integer" required: false default: 5000 description: "Query timeout in milliseconds" examples: - description: "Query parent relationships" command: '/prolog query "parent(tom, ?X)"' - description: "Find all grandparents" command: '/prolog query "grandparent(?GP, ?GC)"' - description: "Assert a fact" command: '/prolog assert "parent(tom, bob)"' - description: "Assert a rule" command: '/prolog assert-rule "grandparent(?X, ?Z)" "parent(?X, ?Y), parent(?Y, ?Z)"' - description: "List all knowledge" command: '/prolog list' - description: "Show statistics" command: '/prolog stats' metadata: aiad_version: "1.0.0" created: "2025-11-17"`

## Usage

### Query Operations

Execute logical queries to find solutions:

```bash
# Basic query
/prolog query "parent(tom, ?X)"

# Query with options
/prolog query "parent(tom, ?X)" --max_solutions 5 --timeout 3000

# Complex query
/prolog query "grandparent(?X, ?Y)"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

### Knowledge Management

Add and remove facts and rules:

```bash
# Assert facts
/prolog assert "parent(tom, bob)"
/prolog assert "parent(tom, ann)"
/prolog assert "parent(bob, pat)"

# Assert rules
/prolog assert-rule "grandparent(?X, ?Z)" "parent(?X, ?Y), parent(?Y, ?Z)"
/prolog assert-rule "sibling(?X, ?Y)" "parent(?P, ?X), parent(?P, ?Y), ?X != ?Y"

# Retract knowledge
/prolog retract "parent(tom, bob)"
```

### Knowledge Base Management

View and manage knowledge bases:

```bash
# List all facts and rules
/prolog list

# Show statistics
/prolog stats

# Use specific knowledge base
/prolog query "parent(?X, ?Y)" --kb family_tree
```

## Examples

### Example 1: Family Tree Reasoning

```bash
# Build family tree
/prolog assert "parent(tom, bob)"
/prolog assert "parent(tom, ann)"
/prolog assert "parent(bob, pat)"
/prolog assert "male(tom)"
/prolog assert "male(bob)"
/prolog assert "male(pat)"
/prolog assert "female(ann)"

# Define rules
/prolog assert-rule "grandparent(?X, ?Z)" "parent(?X, ?Y), parent(?Y, ?Z)"
/prolog assert-rule "sibling(?X, ?Y)" "parent(?P, ?X), parent(?P, ?Y), ?X != ?Y"

# Query
/prolog query "grandparent(tom, ?X)"
# => Solution: {X: pat}

/prolog query "sibling(?X, ?Y)"
# => Solutions: {X: bob, Y: ann}, {X: ann, Y: bob}
```

### Example 2: List Operations

```bash
# Define append/3
/prolog assert "append([], ?L, ?L)"
/prolog assert-rule "append([?H|?T], ?L, [?H|?R])" "append(?T, ?L, ?R)"

# Query: append([1,2], [3,4], ?X)
/prolog query "append([1,2], [3,4], ?X)"
# => Solution: {X: [1,2,3,4]}

# Query: append(?X, ?Y, [1,2,3]) - generates all splits
/prolog query "append(?X, ?Y, [1,2,3])" --max_solutions 100
# => Solutions:
#   {X: [], Y: [1,2,3]}
#   {X: [1], Y: [2,3]}
#   {X: [1,2], Y: [3]}
#   {X: [1,2,3], Y: []}
```

### Example 3: Graph Traversal

```bash
# Define graph
/prolog assert "edge(a, b)"
/prolog assert "edge(b, c)"
/prolog assert "edge(c, d)"
/prolog assert "edge(b, e)"

# Define reachability
/prolog assert-rule "reachable(?X, ?Y)" "edge(?X, ?Y)"
/prolog assert-rule "reachable(?X, ?Z)" "edge(?X, ?Y), reachable(?Y, ?Z)"

# Query
/prolog query "reachable(a, ?X)"
# => Solutions: {X: b}, {X: c}, {X: d}, {X: e}
```

## Output Format

### Query Results

```json
{
  "status": "success",
  "solutions": [
    {"X": "bob", "Y": "ann"},
    {"X": "ann", "Y": "bob"}
  ],
  "count": 2,
  "execution_time_ms": 15
}
```

### Knowledge Management

```json
{
  "status": "success",
  "clauses_added": 3
}
```

### Statistics

```json
{
  "status": "success",
  "stats": {
    "fact_count": 10,
    "rule_count": 3,
    "total_clauses": 13
  },
  "query_count": 42,
  "total_solutions": 156
}
```

## Error Handling

- **Malformed Query**: Returns validation error with details - **Timeout**: Returns partial results
  with timeout indicator - **No Solutions**: Returns empty solution set - **Parse Error**: Returns
  error with specific parsing issue

## Performance

| Operation | Typical Latency | |-----------|-----------------| | Simple query (1-2 facts) | <10ms |
| Complex query (5-10 facts) | <50ms | | Fact assertion | <5ms | | Rule assertion | <10ms | |
Statistics | <5ms |

## Related Commands

- `/prolog-plan` - AI planning using Prolog - `/prolog-csp` - Constraint satisfaction problems -
  `/orchestrate` - Unified task orchestration

## See Also

- [Prolog Reasoning Agent](../agents/prolog-reasoning-agent.agent.md) - [Prolog Engine
  Documentation](../../apps/prismatic_logic_prolog/CLAUDE.md) - [Agent Integration Architecture](../../.claude/architecture/prolog-integration/AGENT-INTEGRATION.md)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
