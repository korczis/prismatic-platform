# PrismaticNabla

NABLA-Infinity cognitive architecture - a 14-level hierarchical belief processing system for advanced epistemic reasoning, paradox handling, and cognitive state management.

## Features

- **Multi-Level Cognitive Processing** - 14 levels from raw perception to infinite recursion
- **Belief Management** - Formation, contradiction detection, paradox mapping
- **Epistemic Reasoning** - Knowledge representation and uncertainty handling
- **Identity Modeling** - Self-model construction and maintenance
- **Trauma/Crisis Handling** - Belief decomposition and reconstruction

## The 14 Levels

| Level | Name | Purpose |
|-------|------|---------|
| 0 | Raw Perception | Subsymbolic input processing |
| 1 | Belief Formation | Convert signals to structured beliefs |
| 2 | Recursive Belief | Higher-order belief processing |
| 3 | Emotional Modulation | Affect-based belief weighting |
| 4 | Contradiction Detection | Identify logical conflicts |
| 5 | Social Inference | Agent and intention modeling |
| 6 | Metacognitive Echo | Beliefs about beliefs |
| 7 | Paradox Mapping | Handle contradictions without resolution |
| 8 | Ethical Resonance | Value alignment processing |
| 9 | Self Modeling | Identity integration |
| 10 | Belief Decomposition | Crisis handling and reconstruction |
| 11 | Pattern Recognition | Cross-level pattern detection |
| 12 | Philosophical Override | Deep reasoning synthesis |
| Infinity | Recursive Convergence | Infinite self-reference handling |

## Usage

```elixir
# Process input through all levels
{:ok, result} = PrismaticNabla.process("The sky is blue")

# Process with options
{:ok, result} = PrismaticNabla.process(input,
  levels: 0..7,
  context: %{agent_id: "agent-1"},
  timeout: 30_000
)

# Access belief state
beliefs = result.beliefs
contradictions = result.contradictions
```

## Installation

Add `prismatic_nabla` to your list of dependencies in `mix.exs`:

```elixir
def deps do
  [
    {:prismatic_nabla, "~> 0.1.0"}
  ]
end
```

## Documentation

See [CLAUDE.md](CLAUDE.md) for detailed architecture documentation.

