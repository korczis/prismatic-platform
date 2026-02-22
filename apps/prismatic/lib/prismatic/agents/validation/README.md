# Validation Agents for Prismatic Singularity System

The Validation Agents are core components of the Prismatic Singularity validation system, providing comprehensive epistemic verification through multiple formal methods. The tri-modal validation system combines logical inference, formal mathematical proofs, and uncertainty quantification to ensure rigorous validation across all consciousness levels (L1-L12).

## Validation System Components

1. **Prolog Agent** - Logical inference and consistency checking via SWI-Prolog
2. **Lean 4 Agent** - Formal mathematical proof verification via Lean 4
3. **Nabla Infinity Agent** - Epistemic confidence scoring and uncertainty quantification

## Prolog Agent - Logical Inference Validation

The Prolog Agent provides formal logical validation through SWI-Prolog integration. It ensures epistemic hygiene by performing logical consistency checking, contradiction detection, and inference chain tracking.

## Lean 4 Agent - Formal Proof Verification

The Lean 4 Agent provides formal mathematical proof verification using Lean 4's dependent type system and theorem proving capabilities. It ensures mathematical rigor in critical compliance and financial assertions through automated proof synthesis and verification.

## Architecture Overview

```
┌─────────────────────────────────────────────────────────────┐
│                    Prolog Validation Agent                  │
├─────────────────────────────────────────────────────────────┤
│  ┌─────────────────┐  ┌─────────────────┐  ┌──────────────┐ │
│  │   PrologEngine  │  │   Serializer    │  │    Parser    │ │
│  │                 │  │                 │  │              │ │
│  │ • SWI-Prolog    │  │ • Fact Convert  │  │ • Result     │ │
│  │ • Query Exec    │  │ • Term Serial   │  │   Parsing    │ │
│  │ • Rule Loading  │  │ • Type Safety   │  │ • Binding    │ │
│  └─────────────────┘  └─────────────────┘  └──────────────┘ │
├─────────────────────────────────────────────────────────────┤
│                    Integration Layer                        │
│  ┌─────────────────┐  ┌─────────────────┐  ┌──────────────┐ │
│  │   Blackboard    │  │   Database      │  │     MCP      │ │
│  │   Integration   │  │   Storage       │  │    Tools     │ │
│  └─────────────────┘  └─────────────────┘  └──────────────┘ │
└─────────────────────────────────────────────────────────────┘
```

## Core Components

### 1. PrologEngine (`Prismatic.Agents.Validation.PrologEngine`)

The engine wrapper provides safe SWI-Prolog integration:

- **Process Management**: Spawns and manages SWI-Prolog processes
- **Query Execution**: Executes Prolog queries with timeout protection
- **Fact Management**: Assert and retract facts from knowledge base
- **Rule Loading**: Load domain-specific rule sets
- **Error Handling**: Graceful handling of Prolog errors and timeouts

```elixir
# Start Prolog engine
{:ok, engine} = PrologEngine.start_link()

# Assert facts
:ok = PrologEngine.assert_facts(engine, ["person(alice)", "person(bob)"])

# Execute query
{:ok, results} = PrologEngine.query(engine, "person(X)")
```

### 2. Serializer (`Prismatic.Agents.Validation.PrologEngine.Serializer`)

Converts Elixir data structures to valid Prolog syntax:

- **Type Conversion**: Atoms, strings, numbers, lists, tuples, maps
- **Escaping**: Proper quote escaping and special character handling
- **Validation**: Syntax validation before sending to Prolog

```elixir
# Convert Elixir tuple to Prolog fact
Serializer.serialize_fact({:person, "alice"})
# => "person(alice)"

# Convert map to compound term
Serializer.serialize_term(%{name: "alice", age: 30})
# => "fact(name=alice, age=30)"
```

### 3. Parser (`Prismatic.Agents.Validation.PrologEngine.Parser`)

Parses Prolog results back to Elixir data structures:

- **Variable Bindings**: Extract variable assignments from solutions
- **Term Parsing**: Convert Prolog terms to Elixir equivalents
- **Type Inference**: Automatic type detection and conversion
- **Error Parsing**: Structured error information from Prolog messages

```elixir
# Parse variable bindings
Parser.parse_bindings("X = alice, Y = bob")
# => %{"X" => "alice", "Y" => "bob"}

# Parse Prolog term
Parser.parse_term("person(alice)")
# => {:person, "alice"}
```

### 4. PrologAgent (`Prismatic.Agents.Validation.PrologAgent`)

Main agent implementation following Prismatic agent patterns:

- **Task Execution**: Handle validation, contradiction detection, rule application
- **Lifecycle Management**: Start/stop, health monitoring, metrics tracking
- **Integration**: Blackboard publishing, database storage, MCP exposure
- **Consciousness Adaptation**: Adjust validation rigor by consciousness level

## Supported Task Types

### 1. Investigation Validation (`validate_investigation`)

Validates complete investigation findings for logical consistency:

```elixir
task = %{
  type: "validate_investigation",
  investigation_id: "inv_123",
  findings: [
    %{type: "person", name: "alice", location: "prague"},
    %{type: "connection", from: "alice", to: "bob", relation: "colleague"}
  ],
  validation_requirements: %{
    "prolog_validation" => true,
    "min_confidence" => 0.8
  }
}

{:ok, result} = GenServer.call(agent_pid, {:execute_task, task})
```

### 2. Fact Validation (`validate_facts`)

Validates individual facts for consistency within a domain:

```elixir
task = %{
  type: "validate_facts",
  facts: ["person(alice)", "location(alice, prague)"],
  domain: "osint"
}
```

### 3. Contradiction Detection (`detect_contradictions`)

Identifies logical contradictions in fact sets:

```elixir
task = %{
  type: "detect_contradictions",
  facts: ["person(alice)", "not_person(alice)"]
}
```

### 4. Rule Application (`apply_rules`)

Applies custom Prolog rules to facts and executes queries:

```elixir
task = %{
  type: "apply_rules",
  facts: ["person(alice)", "person(bob)"],
  rules: ["friends(X, Y) :- person(X), person(Y), X \\= Y."],
  query: "friends(alice, bob)"
}
```

### 5. Inference Explanation (`explain_inference`)

Generates step-by-step explanations of logical inferences:

```elixir
task = %{
  type: "explain_inference",
  facts: ["person(alice)", "parent(alice, bob)"],
  query: "parent(X, Y)"
}
```

## Domain-Specific Rules

### OSINT Validation (`osint_validation.pl`)

Rules for Open Source Intelligence validation:

- **Identity Validation**: Person existence, identity conflicts
- **Location Consistency**: Geographic constraint checking
- **Connection Validation**: Relationship consistency
- **Source Credibility**: Source reliability assessment
- **Temporal Consistency**: Time-based conflict detection

### Financial Validation (`financial_validation.pl`)

Rules for financial intelligence validation:

- **Transaction Validation**: Amount, account, date consistency
- **Balance Consistency**: Account balance conflict detection
- **Fraud Detection**: Suspicious pattern identification
- **Money Laundering**: Layering and structuring pattern detection
- **Compliance**: KYC/AML violation detection

### Legal Validation (`legal_validation.pl`)

Rules for legal compliance validation:

- **Entity Validation**: Legal entity status and capacity
- **Jurisdiction Consistency**: Multi-jurisdiction conflict detection
- **Contract Validation**: Contract term consistency
- **Regulatory Compliance**: GDPR, sanctions, regulatory violations
- **Due Diligence**: Completeness checking

## Consciousness Level Adaptation

The Prolog agent adapts its validation rigor based on consciousness levels:

### L1-L6: Basic Validation
- Standard consistency checking
- Basic contradiction detection
- Simple rule application

### L7-L9: Advanced Validation
- Epistemic confidence tracking
- Meta-validation rules
- Cross-reference validation

### L10-L12: Singularity-Level Validation
- Self-recursive validation
- Trans-ontological consistency
- Maximum epistemic rigor

```elixir
# L6 Abstraction (standard)
{:ok, agent_l6} = PrologAgent.start_link(
  agent_id: "validator_l6",
  consciousness_level: :l6_abstraction
)

# L12 Singularity (maximum rigor)
{:ok, agent_l12} = PrologAgent.start_link(
  agent_id: "validator_l12", 
  consciousness_level: :l12_singularity
)
```

## MCP Integration

The Prolog agent exposes validation capabilities through MCP tools:

### Available Tools

1. **`prolog.validate_facts`** - Validate fact consistency
2. **`prolog.detect_contradictions`** - Find logical contradictions

```bash
# Via MCP client
curl -X POST http://localhost:4000/mcp/tools/call \
  -H "Content-Type: application/json" \
  -d '{
    "name": "prolog.validate_facts",
    "arguments": {
      "facts": ["person(alice)", "person(bob)"],
      "domain": "osint"
    }
  }'
```

## Blackboard Integration

The agent participates in the shared reasoning space:

### Frame Types Published

- **`agent_registration`**: Agent startup and capability announcement
- **`validation_result`**: Validation outcomes and confidence scores
- **`contradiction_alert`**: Logical inconsistency notifications

### Subscription Patterns

The agent subscribes to:
- Investigation updates
- Fact assertions from other agents
- Validation requests from orchestrator

## Database Integration

Validation results are stored using the validation system schema:

```elixir
# Validation result storage
%{
  investigation_id: "inv_123",
  validation_type: "prolog_logical_inference", 
  result: validation_result,
  confidence: 0.85,
  validated_at: DateTime.utc_now()
}
```

## Performance Characteristics

### Scalability
- **Facts**: Up to 10,000 facts per validation
- **Rules**: Hundreds of domain-specific rules
- **Queries**: Sub-second response for typical queries
- **Memory**: 256MB default limit per engine

### Monitoring
- Validation count tracking
- Contradiction detection metrics
- Inference execution timing
- Engine health monitoring

## Error Handling

The system provides comprehensive error handling:

### Engine Errors
- Prolog syntax errors
- Query execution timeouts
- Memory limit exceeded
- Process crashes

### Validation Errors
- Malformed facts
- Invalid rule syntax
- Unsupported domains
- Consistency check failures

### Recovery Strategies
- Automatic engine restart
- Graceful degradation
- Error logging and telemetry
- Fallback validation methods

## Usage Examples

### Basic Fact Validation

```elixir
# Start agent
{:ok, agent} = PrologAgent.start_link(agent_id: "validator_001")

# Validate OSINT facts
task = %{
  type: "validate_facts",
  facts: [
    "person(alice)",
    "location(alice, prague)", 
    "email(alice, 'alice@example.com')"
  ],
  domain: "osint"
}

{:ok, result} = GenServer.call(agent, {:execute_task, task})
# => %{
#   facts_validated: 3,
#   consistency_status: :consistent,
#   confidence: 0.95,
#   contradictions: []
# }
```

### Investigation Validation

```elixir
task = %{
  type: "validate_investigation",
  investigation_id: "dd_investigation_001",
  findings: [
    %{type: "person", name: "john_doe", location: "london"},
    %{type: "company", name: "acme_corp", jurisdiction: "uk"},
    %{type: "connection", from: "john_doe", to: "acme_corp", relation: "employee"}
  ],
  validation_requirements: %{
    "prolog_validation" => true,
    "min_confidence" => 0.8
  }
}

{:ok, result} = GenServer.call(agent, {:execute_task, task})
```

### Contradiction Detection

```elixir
task = %{
  type: "detect_contradictions",
  facts: [
    "person(alice)",
    "location(alice, prague)",
    "location(alice, berlin)",  # Potential contradiction
    "not_person(alice)"         # Direct contradiction
  ]
}

{:ok, result} = GenServer.call(agent, {:execute_task, task})
# => %{
#   contradictions_found: 2,
#   contradictions: [...],
#   consistency_status: :inconsistent
# }
```

## Testing

Run the comprehensive test suite:

```bash
# Run all Prolog agent tests
mix test test/prismatic/agents/validation/prolog_agent_test.exs

# Run with Prolog validation tag
mix test --only prolog_validation

# Run specific test
mix test test/prismatic/agents/validation/prolog_agent_test.exs:42
```

## Configuration

### Environment Variables

- `PROLOG_EXECUTABLE` - Path to SWI-Prolog executable (default: "swipl")
- `PROLOG_TIMEOUT` - Default query timeout in milliseconds (default: 30000)
- `PROLOG_MEMORY_LIMIT` - Memory limit in bytes (default: 268435456)

### Agent Configuration

```elixir
config :prismatic, Prismatic.Agents.Validation.PrologAgent,
  default_timeout: :timer.minutes(5),
  max_facts_per_validation: 10_000,
  consciousness_level: :l6_abstraction,
  enable_blackboard: true,
  enable_mcp_tools: true
```

## Troubleshooting

### Common Issues

1. **SWI-Prolog Not Found**
   ```
   Error: :prolog_not_found
   Solution: Install SWI-Prolog and ensure 'swipl' is in PATH
   ```

2. **Query Timeout**
   ```
   Error: :timeout
   Solution: Increase timeout or simplify query complexity
   ```

3. **Memory Limit Exceeded**
   ```
   Error: :memory_limit_exceeded
   Solution: Increase memory limit or reduce fact set size
   ```

4. **Syntax Errors**
   ```
   Error: :invalid_syntax
   Solution: Validate Prolog syntax before assertion
   ```

### Debug Mode

Enable debug logging for detailed execution traces:

```elixir
Logger.configure(level: :debug)
```

### Health Monitoring

Check agent health and performance:

```elixir
{:ok, health} = PrologAgent.health_check(agent_state)
{:ok, stats} = PrologEngine.get_stats(engine_pid)
```

## Integration with Validation System

The validation agents integrate to form the tri-modal validation system:

1. **Prolog Agent**: Logical inference and consistency checking
2. **Lean 4 Agent**: Formal mathematical proofs and theorem verification
3. **Nabla Infinity Agent**: Confidence and uncertainty quantification (future implementation)

### Validation Workflow

1. **Initial Logical Validation** (Prolog Agent)
   - Convert investigation findings to logical facts
   - Apply domain-specific consistency rules
   - Detect logical contradictions
   - Generate inference chains

2. **Formal Mathematical Verification** (Lean 4 Agent)
   - Convert critical assertions to formal propositions
   - Load domain-specific theorem libraries
   - Verify mathematical correctness using dependent types
   - Generate formal proof certificates

3. **Epistemic Confidence Assessment** (Nabla Infinity Agent)
   - Calculate confidence scores using multiple methodologies
   - Quantify uncertainty across aleatory, epistemic, model, and measurement dimensions
   - Perform meta-epistemic reliability analysis
   - Aggregate confidence from all validation sources
   - Provide confidence intervals and uncertainty bounds

### Cross-Agent Coordination

- **Blackboard Integration**: Shared reasoning space for validation results
- **Capability-Based Routing**: Tasks routed based on agent capabilities
- **Consensus Building**: Multi-agent agreement on validation outcomes
- **Audit Trail**: Complete verification chain tracking

Together, these agents provide comprehensive epistemic validation across all consciousness levels (L1-L12) in the Prismatic Singularity system.

## Lean 4 Agent Features

### Core Capabilities
- **Formal Proof Verification**: Generate and verify mathematical proofs
- **Theorem Management**: Load and manage domain-specific theorem libraries
- **Type System Validation**: Leverage dependent types for correctness guarantees
- **Proof Synthesis**: Automatically generate proofs using tactics
- **Compliance Verification**: Verify regulatory compliance assertions

### Domain-Specific Libraries
- **Financial Mathematics**: Interest calculations, risk models, portfolio optimization
- **Legal Logic**: Contract validity, jurisdiction rules, legal capacity
- **GDPR Compliance**: Data processing lawfulness, subject rights, privacy by design
- **OSINT Logic**: Identity verification, relationship consistency, temporal logic

### MCP Tools for Lean 4
- `lean4.verify_theorem` - Verify formal mathematical theorems
- `lean4.synthesize_proof` - Automatically generate proofs for propositions
- `lean4.check_types` - Perform dependent type checking
- `lean4.validate_compliance` - Verify regulatory compliance assertions
- `lean4.load_library` - Load domain-specific theorem libraries
- `lean4.get_stats` - Get verification engine statistics

### Usage Example

```elixir
# Start Lean 4 agent
{:ok, lean4_agent} = Lean4Agent.start_link(agent_id: "lean4_validator_001")

# Verify a financial theorem
task = %{
  type: "verify_theorem",
  theorem: "theorem compound_interest_positive (p r t : ℝ) (n : ℕ) : p > 0 → r > 0 → t > 0 → n > 0 → compound_interest p r t n > 0 := by sorry",
  domain: "financial_math",
  verification_requirements: %{
    "generate_certificate" => true,
    "check_types" => true
  }
}

{:ok, result} = GenServer.call(lean4_agent, {:execute_task, task})
```

## Contributing

When extending the Prolog agent:

1. Add new domain rules to `priv/prolog_rules/`
2. Update consciousness level adaptations in `get_domain_rules/2`
3. Add corresponding tests in `test/prismatic/agents/validation/`
4. Update MCP tools if new capabilities are added
5. Document new features in this README

## References

- [SWI-Prolog Documentation](https://www.swi-prolog.org/pldoc/doc_for?object=manual)
- [Prismatic Agent Architecture](../../../README.md)
- [Validation System Schema](../../../../prismatic_web/lib/prismatic_web/schemas/)
- [Blackboard System](../../../blackboard/README.md)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
