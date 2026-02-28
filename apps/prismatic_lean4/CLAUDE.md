# CLAUDE.md - Prismatic Lean4

## Overview

`prismatic_lean4` provides integration with the Lean 4 theorem prover for formal verification, proof checking, and mathematically verified code generation.

## Purpose

- **Formal Verification** - Prove correctness of critical code
- **Proof Checking** - Verify mathematical proofs
- **Type Theory** - Advanced dependent type support
- **Code Generation** - Generate verified Elixir code

## Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticLean4` | Main API |
| `PrismaticLean4.Prover` | Theorem proving interface |
| `PrismaticLean4.Compiler` | Lean to Elixir compilation |
| `PrismaticLean4.Tactics` | Proof tactics |

## Usage

```elixir
# Verify a theorem
{:ok, proof} = PrismaticLean4.prove("""
  theorem add_comm : ∀ a b : Nat, a + b = b + a := by
    intro a b
    induction a with
    | zero => simp
    | succ n ih => simp [Nat.succ_add, ih]
""")

# Type check
{:ok, type} = PrismaticLean4.typecheck("fun x => x + 1")

# Generate verified code
{:ok, elixir_code} = PrismaticLean4.compile_to_elixir(lean_module)
```

## Dependencies

- `prismatic_core` - Core utilities
- Lean 4 (external installation)

## Configuration

```elixir
config :prismatic_lean4,
  lean_path: "/usr/local/bin/lean",
  mathlib_path: "~/.elan/toolchains/leanprover-lean4-v4.0.0/lib/lean4/library",
  timeout: 60_000
```

## Testing

```bash
cd apps/prismatic_lean4
mix test
```

**Note**: Requires Lean 4 installation.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
