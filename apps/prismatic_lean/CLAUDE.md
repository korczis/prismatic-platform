# CLAUDE.md - Prismatic Lean

**Version**: 0.1.0
**Status**: Beta
**Domain**: Logic
**App Type**: Library

---

## Quick Navigation

| Level | Document | Description |
|-------|----------|-------------|
| **Platform** | [CLAUDE.md](../../CLAUDE.md) | Main platform documentation |
| **Agents** | [AGENTS.md](../../AGENTS.md) | Platform agent ecosystem |
| **Knowledge** | [KNOWLEDGE_INDEX.md](../../.claude/KNOWLEDGE_INDEX.md) | Documentation cross-reference |

### App Documentation

| Document | Purpose |
|----------|---------|
| [README.md](./README.md) | User-facing overview |
| [CLAUDE.md](./CLAUDE.md) | Development guide (this file) |
| [AGENTS.md](./AGENTS.md) | Agent deployment patterns |

---

## Overview

`prismatic_lean` provides integration with the Lean theorem prover for formal verification of platform logic and proofs.

### Purpose

- **Theorem Proving** - Formal verification of critical logic
- **Proof Generation** - Automated proof construction
- **Lean Integration** - Bridge between Elixir and Lean4
- **Formal Methods** - Mathematical rigor for platform decisions

### Use Cases

- Trinity Gate formal verification
- Critical decision proof chains
- Mathematical correctness guarantees
- Epistemic certainty validation

---

## Architecture

### Directory Structure

```
apps/prismatic_lean/
├── lib/
│   ├── prismatic_lean.ex              # Main module
│   └── prismatic_lean/
│       ├── application.ex             # OTP Application
│       ├── prover.ex                  # Lean prover interface
│       ├── compiler.ex                # Lean compilation
│       └── bridge.ex                  # Elixir-Lean bridge
├── lean/                              # Lean4 source files
│   ├── Prismatic.lean
│   └── Trinity.lean
├── test/
└── mix.exs
```

### Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticLean` | Main API |
| `PrismaticLean.Prover` | Theorem proving |
| `PrismaticLean.Compiler` | Lean compilation |
| `PrismaticLean.Bridge` | Elixir-Lean bridge |

---

## API Reference

### Theorem Proving

```elixir
# Prove a theorem
{:ok, proof} = PrismaticLean.prove("forall x, P(x) -> Q(x)")

# Verify a proof
{:ok, :verified} = PrismaticLean.verify(proof)

# Check theorem
{:ok, true} = PrismaticLean.check("theorem example : 1 + 1 = 2 := rfl")
```

### Compilation

```elixir
# Compile Lean file
{:ok, result} = PrismaticLean.compile("path/to/file.lean")

# Build project
{:ok, _} = PrismaticLean.build()
```

---

## Integration with QEVE

The Lean integration is part of the QEVE (Quantified Evidence and Verification Engine) system:

1. **Lean4** - Formal proofs and theorems
2. **Nabla** - Epistemic uncertainty
3. **Monte Carlo** - Probabilistic verification

---

## Dependencies

### External Dependencies

```elixir
{:briefly, "~> 0.4", only: :test}
```

### System Requirements

- Lean4 installed and available in PATH
- `lake` (Lean build system)

---

## Configuration

```elixir
config :prismatic_lean,
  lean_path: System.get_env("LEAN_PATH", "/usr/local/bin/lean"),
  lake_path: System.get_env("LAKE_PATH", "/usr/local/bin/lake"),
  timeout: 30_000
```

---

## Testing

```bash
# Run all tests
cd apps/prismatic_lean && mix test

# Run with coverage
mix test --cover
```

---

## Quality Requirements

```bash
mix compile --warnings-as-errors --force
mix credo --strict
mix quality.gates
mix test
```

---

## Related Documentation

- **[App README](./README.md)** - User-facing documentation
- **[Lean4 Verification](./prismatic_verification/)** - Lean4 proofs and theorems
- **[Nabla](../prismatic_nabla/CLAUDE.md)** - Epistemic framework
- **[Monte Carlo](../prismatic_monte_carlo/CLAUDE.md)** - Probabilistic verification
- **[Platform CLAUDE.md](../../CLAUDE.md)** - Platform documentation

---

**Template Version**: 2.0.0
**Doctrine**: [No Mercy No Doubts](../../.aiad/doctrine/no-mercy-no-doubts.doctrine.md)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
