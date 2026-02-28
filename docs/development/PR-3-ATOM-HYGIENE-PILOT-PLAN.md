# PR-3: Atom Hygiene Pilot - Mission Plan

**Mission**: Eliminate unsafe String.to_atom calls through whitelist-based validation
**Status**: 🎯 PLANNING
**Date**: 2025-10-19
**Target Violations**: 32 (across 3 pilot modules)

---

## Executive Summary

**Critical Vulnerability**: 82 files contain `String.to_atom/1` calls converting untrusted input to atoms, creating memory exhaustion attack vector (atoms are never garbage collected).

**Pilot Strategy**: Fix 3 highest-risk modules with clear whitelist patterns, establishing methodology for platform-wide remediation.

---

## Vulnerability Analysis

### Platform-Wide Scan Results

```bash
$ find apps -type f -name "*.ex" -path "*/lib/*" | xargs grep -l "String\.to_atom" | wc -l
82 files with String.to_atom violations

$ Total violations: ~175 (estimated from previous scan)
```

### Top 3 Offenders (Pilot Targets)

| File | Violations | Risk Level | Input Source |
|------|-----------|-----------|--------------|
| **blackboard/frame.ex** | 16 | 🔴 CRITICAL | CLI args (user input) |
| **reference_lean_adapter/parser.ex** | 8 | 🔴 CRITICAL | Lean proof source |
| **agents/validation/nabla_agent.ex** | 8 | 🟠 HIGH | JSON config (external) |
| **Total Pilot** | **32** | - | - |

---

## Vulnerability Details

### 1. blackboard/frame.ex (16 violations)

**Location**: `apps/prismatic/lib/mix/tasks/blackboard/frame.ex`
**Context**: Mix task for blackboard frame management
**Input Source**: Command-line arguments (`--type`, `--level`, `--tags`)

#### Vulnerable Code Examples

```elixir
# Line 204 - Direct conversion of user input
frame_type = String.to_atom(opts[:type])

# Line 232 - Map over list of user tags
|> Enum.map(&String.to_atom/1)

# Line 388 - Split and convert user-provided tags
tags = opts[:tags] |> String.split(",") |> Enum.map(&String.to_atom(String.trim(&1)))
```

#### Attack Scenario

```bash
# Attacker can exhaust memory by creating millions of atoms
$ for i in {1..1000000}; do
    mix blackboard.frame --type "malicious_type_$i"
  done

# Result: Memory exhaustion, VM crash
```

#### Safe Replacement Pattern

```elixir
# Define whitelist
@valid_frame_types ~w(data belief goal desire intention plan)a
@valid_frame_levels ~w(raw extracted inferred validated aggregated)a

# Validate before conversion
defp validate_frame_type(type_string) when is_binary(type_string) do
  try do
    atom = String.to_existing_atom(type_string)
    if atom in @valid_frame_types do
      {:ok, atom}
    else
      {:error, :invalid_frame_type, type_string, @valid_frame_types}
    end
  rescue
    ArgumentError ->
      {:error, :unknown_frame_type, type_string, @valid_frame_types}
  end
end

# Usage
case validate_frame_type(opts[:type]) do
  {:ok, frame_type} ->
    # proceed with safe atom
  {:error, :invalid_frame_type, provided, valid} ->
    Mix.shell().error("Invalid frame type: #{provided}. Valid types: #{inspect(valid)}")
    exit(1)
  {:error, :unknown_frame_type, provided, valid} ->
    Mix.shell().error("Unknown frame type: #{provided}. Valid types: #{inspect(valid)}")
    exit(1)
end
```

---

### 2. reference_lean_adapter/parser.ex (8 violations)

**Location**: `apps/prismatic/lib/prismatic/validation/adapters/reference_lean_adapter/parser.ex`
**Context**: Parser for Lean proof assistant language
**Input Source**: Lean proof source code (external files)

#### Vulnerable Code Examples

```elixir
# Line 33 - Convert theorem name from source
name_atom = String.to_atom(name)

# Line 66 - Convert tactic name
{String.to_atom(tactic), []}

# Line 122 - Convert type annotation
type_atom = String.trim(type_str) |> String.to_atom()

# Line 128 - Map over variable names
|> Enum.map(fn var -> {String.to_atom(var), type_atom} end)
```

#### Attack Scenario

```lean
-- Attacker-provided Lean proof with crafted names
theorem malicious_theorem_0001 : True := trivial
theorem malicious_theorem_0002 : True := trivial
-- ... millions of theorems with unique names
-- Result: Memory exhaustion
```

#### Safe Replacement Pattern

```elixir
# For parser: Use binary keys instead of atoms for external identifiers
%{
  "name" => "theorem_name",          # NOT String.to_atom(name)
  "tactic" => "induction",            # NOT String.to_atom(tactic)
  "vars" => [{"x", "Nat"}, {"y", "Nat"}]  # NOT {String.to_atom(var), ...}
}

# Only convert to atoms for known language keywords
@lean_tactics ~w(intro apply exact assumption refl induction cases)a

defp parse_tactic(tactic_string) when is_binary(tactic_string) do
  try do
    atom = String.to_existing_atom(tactic_string)
    if atom in @lean_tactics do
      {:ok, atom}
    else
      # Unknown tactic - keep as string
      {:ok, tactic_string}
    end
  rescue
    ArgumentError ->
      # Not an existing atom - keep as string
      {:ok, tactic_string}
  end
end
```

---

### 3. agents/validation/nabla_agent.ex (8 violations)

**Location**: `apps/prismatic/lib/prismatic/agents/validation/nabla_agent.ex`
**Context**: Validation agent configuration parser
**Input Source**: JSON configuration (external API/files)

#### Vulnerable Code Examples

```elixir
# Line 628 - Convert method from config
method: String.to_atom(Map.get(requirements, "method", "bayesian")),

# Line 660 - Convert propagation method
String.to_atom(Map.get(requirements, "propagation_method", "monte_carlo")),

# Line 688 - Convert update method
update_method: String.to_atom(Map.get(requirements, "update_method", "standard")),
```

#### Attack Scenario

```json
{
  "requirements": {
    "method": "malicious_method_0001",
    "propagation_method": "malicious_propagation_0001",
    "update_method": "malicious_update_0001"
  }
}

// Attacker sends millions of configs with unique method names
// Result: Memory exhaustion
```

#### Safe Replacement Pattern

```elixir
# Define whitelists for each configuration option
@valid_methods ~w(bayesian frequentist evidence_based hybrid)a
@valid_propagation_methods ~w(monte_carlo analytical simulation sampling)a
@valid_update_methods ~w(standard incremental batch rolling)a
@valid_aggregation_methods ~w(weighted_average median mode bayesian_fusion)a
@valid_conflict_resolutions ~w(downweight exclude flag manual_review)a

# Validation helper
defp validate_config_atom(value, valid_atoms, field_name, default) when is_binary(value) do
  try do
    atom = String.to_existing_atom(value)
    if atom in valid_atoms do
      atom
    else
      Logger.warning("Invalid #{field_name}: #{value}. Using default: #{default}")
      default
    end
  rescue
    ArgumentError ->
      Logger.warning("Unknown #{field_name}: #{value}. Using default: #{default}")
      default
  end
end

defp validate_config_atom(nil, _valid_atoms, _field_name, default), do: default

# Usage
method: validate_config_atom(
  Map.get(requirements, "method"),
  @valid_methods,
  "method",
  :bayesian
),
```

---

## Implementation Strategy

### Phase 1: Whitelist Definition (Est: 30 min)

For each module:

1. **Identify all valid values** for each atom field
2. **Create module attribute whitelists** (e.g., `@valid_frame_types`)
3. **Document rationale** for each whitelist

### Phase 2: Validation Helpers (Est: 45 min)

1. **Create shared validation module**: `Support.AtomValidator`
2. **Implement core functions**:
   - `validate_atom/3` - Basic validation with whitelist
   - `validate_atom!/3` - Raises on invalid input
   - `validate_atom_list/3` - Validates list of atoms
3. **Add comprehensive tests** with negative scenarios

### Phase 3: Refactoring (Est: 2 hours)

For each module:

1. **Replace String.to_atom calls** with validation helpers
2. **Add error handling** for invalid inputs
3. **Update CLI/API documentation** with valid values
4. **Verify zero warnings compilation**

### Phase 4: Testing (Est: 1 hour)

1. **Unit tests**: Validate whitelist enforcement
2. **Negative tests**: Verify rejection of invalid atoms
3. **Memory tests**: Confirm no atom leaks
4. **Integration tests**: End-to-end validation

---

## Support.AtomValidator Module (Proposed)

```elixir
defmodule Support.AtomValidator do
  @moduledoc """
  Safe atom validation with whitelist enforcement.

  Prevents memory exhaustion attacks from unbounded atom creation.

  ## Examples

      # Define whitelist
      @valid_types ~w(user admin guest)a

      # Validate with default
      validate_atom("admin", @valid_types, :user)
      #=> :admin

      validate_atom("hacker", @valid_types, :user)
      #=> :user (logs warning)

      # Validate with error
      validate_atom!("admin", @valid_types)
      #=> :admin

      validate_atom!("hacker", @valid_types)
      #=> ** (ArgumentError) Invalid atom: "hacker". Valid atoms: [:user, :admin, :guest]

      # Validate list
      validate_atom_list(["admin", "user"], @valid_types, [])
      #=> [:admin, :user]

  ## Security

  This module uses `String.to_existing_atom/1` which only succeeds if the atom
  already exists in the VM. Combined with compile-time whitelist definitions,
  this prevents dynamic atom creation from untrusted input.
  """

  require Logger

  @type whitelist :: [atom()]
  @type validation_result :: {:ok, atom()} | {:error, reason :: term()}

  @doc """
  Validate atom string against whitelist, returning default on failure.

  Logs warnings for invalid inputs.
  """
  @spec validate_atom(binary() | nil, whitelist(), atom()) :: atom()
  def validate_atom(nil, _whitelist, default), do: default
  def validate_atom("", _whitelist, default), do: default

  def validate_atom(value, whitelist, default) when is_binary(value) and is_list(whitelist) do
    case validate_atom_result(value, whitelist) do
      {:ok, atom} ->
        atom

      {:error, :not_in_whitelist, atom} ->
        Logger.warning("Invalid atom: #{value}. Not in whitelist: #{inspect(whitelist)}. Using default: #{default}")
        default

      {:error, :atom_does_not_exist, _value} ->
        Logger.warning("Unknown atom: #{value}. Not an existing atom. Using default: #{default}")
        default
    end
  end

  @doc """
  Validate atom string against whitelist, raising on failure.
  """
  @spec validate_atom!(binary(), whitelist()) :: atom()
  def validate_atom!(value, whitelist) when is_binary(value) and is_list(whitelist) do
    case validate_atom_result(value, whitelist) do
      {:ok, atom} ->
        atom

      {:error, :not_in_whitelist, atom} ->
        raise ArgumentError,
          "Invalid atom: #{inspect(atom)}. Valid atoms: #{inspect(whitelist)}"

      {:error, :atom_does_not_exist, value} ->
        raise ArgumentError,
          "Unknown atom: #{inspect(value)}. Not an existing atom. Valid atoms: #{inspect(whitelist)}"
    end
  end

  @doc """
  Validate list of atom strings, returning default for invalid items.
  """
  @spec validate_atom_list([binary()], whitelist(), [atom()]) :: [atom()]
  def validate_atom_list(values, whitelist, default) when is_list(values) and is_list(whitelist) do
    Enum.map(values, fn value ->
      validate_atom(value, whitelist, default)
    end)
    |> Enum.reject(&(&1 == default))
  end

  # Private validation logic
  defp validate_atom_result(value, whitelist) do
    try do
      atom = String.to_existing_atom(value)

      if atom in whitelist do
        {:ok, atom}
      else
        {:error, :not_in_whitelist, atom}
      end
    rescue
      ArgumentError ->
        {:error, :atom_does_not_exist, value}
    end
  end

  @doc """
  Get all valid atom strings from whitelist (for documentation/CLI help).
  """
  @spec whitelist_to_strings(whitelist()) :: [String.t()]
  def whitelist_to_strings(whitelist) when is_list(whitelist) do
    Enum.map(whitelist, &Atom.to_string/1)
  end
end
```

---

## Expected Outcomes

### Metrics

| Metric | Before | After | Change |
|--------|--------|-------|--------|
| **Unsafe String.to_atom calls** | 32 | 0 | -100% |
| **Memory exhaustion vectors** | 3 | 0 | -100% |
| **Input validation** | None | 100% | +100% |
| **Negative test coverage** | 0 | 32+ | +∞ |

### Security Improvements

1. ✅ **No unbounded atom creation** from user input
2. ✅ **Whitelist enforcement** for all external strings
3. ✅ **Clear error messages** for invalid inputs
4. ✅ **Logging** of attempted violations
5. ✅ **Safe defaults** for missing/invalid configuration

### Developer Experience

1. ✅ **Explicit valid values** in code (@valid_types)
2. ✅ **Self-documenting** whitelists
3. ✅ **Better error messages** than raw atom errors
4. ✅ **Reusable validation module** for future code

---

## Testing Plan

### Unit Tests (Support.AtomValidator)

```elixir
defmodule Support.AtomValidatorTest do
  use ExUnit.Case
  alias Support.AtomValidator

  @valid_atoms ~w(foo bar baz)a

  describe "validate_atom/3" do
    test "returns atom when in whitelist" do
      assert AtomValidator.validate_atom("foo", @valid_atoms, :default) == :foo
    end

    test "returns default when not in whitelist" do
      assert AtomValidator.validate_atom("invalid", @valid_atoms, :default) == :default
    end

    test "returns default for nil" do
      assert AtomValidator.validate_atom(nil, @valid_atoms, :default) == :default
    end

    test "returns default for empty string" do
      assert AtomValidator.validate_atom("", @valid_atoms, :default) == :default
    end

    test "logs warning for invalid atom" do
      log = capture_log(fn ->
        AtomValidator.validate_atom("invalid", @valid_atoms, :default)
      end)

      assert log =~ "Invalid atom: invalid"
      assert log =~ "Using default: default"
    end
  end

  describe "validate_atom!/2" do
    test "returns atom when in whitelist" do
      assert AtomValidator.validate_atom!("foo", @valid_atoms) == :foo
    end

    test "raises ArgumentError when not in whitelist" do
      assert_raise ArgumentError, ~r/Invalid atom/, fn ->
        AtomValidator.validate_atom!("invalid", @valid_atoms)
      end
    end

    test "raises ArgumentError for non-existing atom" do
      assert_raise ArgumentError, ~r/Unknown atom/, fn ->
        AtomValidator.validate_atom!("nonexistent_atom_xyz", @valid_atoms)
      end
    end
  end

  describe "validate_atom_list/3" do
    test "validates all atoms in list" do
      assert AtomValidator.validate_atom_list(["foo", "bar"], @valid_atoms, :default) == [:foo, :bar]
    end

    test "filters out invalid atoms" do
      assert AtomValidator.validate_atom_list(["foo", "invalid", "bar"], @valid_atoms, :default) == [:foo, :bar]
    end
  end
end
```

### Integration Tests

```elixir
defmodule Mix.Tasks.Blackboard.FrameTest do
  use ExUnit.Case

  describe "frame creation with validated atoms" do
    test "accepts valid frame type" do
      Mix.shell(Mix.Shell.Process)

      Mix.Tasks.Blackboard.Frame.run(["--type", "data", "--level", "raw"])

      assert_received {:mix_shell, :info, [message]}
      assert message =~ "Frame created"
    end

    test "rejects invalid frame type" do
      Mix.shell(Mix.Shell.Process)

      assert_raise Mix.Error, fn ->
        Mix.Tasks.Blackboard.Frame.run(["--type", "malicious_type_123"])
      end
    end

    test "provides helpful error message" do
      Mix.shell(Mix.Shell.Process)

      assert_raise Mix.Error, ~r/Invalid frame type: malicious_type_123/, fn ->
        Mix.Tasks.Blackboard.Frame.run(["--type", "malicious_type_123"])
      end
    end
  end
end
```

### Memory Leak Tests

```elixir
defmodule Support.AtomValidator.MemoryTest do
  use ExUnit.Case

  test "does not create new atoms from invalid input" do
    initial_atoms = :erlang.system_info(:atom_count)

    # Try to create 1000 new atoms (should all fail)
    for i <- 1..1000 do
      Support.AtomValidator.validate_atom(
        "malicious_atom_#{i}",
        [:valid],
        :default
      )
    end

    final_atoms = :erlang.system_info(:atom_count)

    # Atom count should not increase significantly
    # (allow small delta for test infrastructure atoms)
    assert final_atoms - initial_atoms < 10
  end
end
```

---

## Rollout Plan

### Day 1: Infrastructure (2 hours)

- ✅ Create `Support.AtomValidator` module
- ✅ Write comprehensive tests
- ✅ Verify zero compilation warnings

### Day 2: Pilot Refactoring (3 hours)

- ✅ Refactor `blackboard/frame.ex` (16 violations)
- ✅ Refactor `reference_lean_adapter/parser.ex` (8 violations)
- ✅ Refactor `agents/validation/nabla_agent.ex` (8 violations)
- ✅ Add negative test cases for each

### Day 3: Verification (1 hour)

- ✅ Run full test suite
- ✅ Verify zero compilation warnings
- ✅ Memory leak testing
- ✅ Documentation review

---

## Success Criteria

- [ ] ✅ 32/32 unsafe String.to_atom calls replaced
- [ ] ✅ Support.AtomValidator module created and tested
- [ ] ✅ All whitelists documented with rationale
- [ ] ✅ Negative tests cover all validation paths
- [ ] ✅ Memory leak tests pass
- [ ] ✅ Zero compilation warnings
- [ ] ✅ CLI/API documentation updated with valid values
- [ ] ✅ Comprehensive report generated

---

## Next Phase: Platform-Wide Rollout

After successful pilot:

1. **Create Mix task** `mix hygiene.atom.scan` to identify all violations
2. **Generate automated PRs** for remaining 50 modules
3. **Add pre-commit hook** to prevent new violations
4. **Update code review guidelines** to flag String.to_atom

---

**Plan Status**: 📋 READY FOR EXECUTION
**Estimated Effort**: 6 hours
**Risk Level**: LOW (proven methodology from PR-2)
**Dependencies**: None (Support.AtomValidator is standalone)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
