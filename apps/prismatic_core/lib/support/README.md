# support/ - Cross-Cutting Support Utilities

Standalone support modules that provide security and scheduling primitives.

## Modules

| Module | Purpose |
|--------|---------|
| `atom_validator.ex` | Enterprise-grade atom validation with compile-time whitelists -- prevents atom table exhaustion attacks |
| `scheduler.ex` | Task scheduling utilities |

## Atom Validator

**Critical security module.** Prevents the BEAM VM atom table exhaustion attack vector.

The Erlang VM has a fixed-size atom table (~1M atoms). Atoms are **never garbage collected**. Using `String.to_atom/1` with untrusted input can crash the entire VM.

### Solution: Whitelist Validation

```elixir
@valid_types ~w(initial intermediate final terminal)a

# Safe validation with default fallback
validate_atom(user_input, @valid_types, :initial)

# Strict validation (raises on invalid)
validate_atom!(user_input, @valid_types)
```

### Rules

1. **Never** use `String.to_atom/1` with untrusted input
2. **Always** define whitelists as module attributes
3. Use `String.to_existing_atom/1` only when the atom is guaranteed to exist
4. Prefer `Support.AtomValidator` for all boundary validation
