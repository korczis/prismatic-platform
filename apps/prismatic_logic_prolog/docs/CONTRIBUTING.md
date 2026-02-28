# Contributing to PrismaticLogicProlog

**Version**: 1.0.0
**Last Updated**: 2025-11-17

---

## Table of Contents

1. [Getting Started](#getting-started)
2. [Development Setup](#development-setup)
3. [Code Standards](#code-standards)
4. [Testing Requirements](#testing-requirements)
5. [Documentation](#documentation)
6. [Pull Request Process](#pull-request-process)
7. [Code Review](#code-review)

---

## Getting Started

Thank you for considering contributing to PrismaticLogicProlog! This document provides guidelines for contributing to the project.

### Ways to Contribute

- 🐛 **Bug reports** - Report issues you encounter
- ✨ **Feature requests** - Suggest new capabilities
- 📖 **Documentation** - Improve guides, examples, tutorials
- 🔧 **Code** - Fix bugs, implement features
- 🧪 **Tests** - Add test coverage
- 💡 **Examples** - Create usage examples

---

## Development Setup

### Prerequisites

- Elixir 1.19+ and OTP 26+
- Git
- Text editor/IDE with Elixir support

### Initial Setup

```bash
# 1. Clone the repository
git clone https://github.com/your-org/prismatic-platform.git
cd prismatic-platform

# 2. Navigate to Prolog app
cd apps/prismatic_logic_prolog

# 3. Install dependencies
mix deps.get

# 4. Run tests to verify setup
mix test

# 5. Run quality checks
mix compile --warnings-as-errors --force
mix credo --strict
mix dialyzer
```

### Development Workflow

```bash
# 1. Create a feature branch
git checkout -b feature/your-feature-name

# 2. Make your changes
# ... edit code ...

# 3. Run tests
mix test

# 4. Run quality checks
mix compile --warnings-as-errors --force
mix credo --strict

# 5. Run property tests
mix test --only property

# 6. Run benchmarks (if performance-related)
mix run test/bench/your_benchmark.exs
```

---

## Code Standards

### Quality Requirements

ALL code must meet these requirements (enforced by CI):

- ✅ **Zero compilation warnings** (dev/test/prod environments)
- ✅ **Zero Credo violations** (strict mode)
- ✅ **Zero Dialyzer errors**
- ✅ **100% test coverage** for new code
- ✅ **Complete documentation** (@moduledoc and @doc)
- ✅ **Full typespecs** (@spec for all public functions)
- ✅ **Doctests** for all public functions

### Code Style

```elixir
# 1. Use descriptive names
def find_matching_clauses(kb, goal) do  # ✓ Good
  # ...
end

def fmc(k, g) do  # ✗ Bad
  # ...
end

# 2. Pattern match in function heads
def unify({:var, name}, term, subst) do  # ✓ Good
  # ...
end

def unify(term1, term2, subst) do  # ✗ Less clear
  case term1 do
    {:var, name} -> ...
  end
end

# 3. Use guard clauses
def is_ground?({:var, _}), do: false  # ✓ Good
def is_ground?({:atom, _}), do: true

# 4. Document complex logic
# ✓ Good
# Apply the occurs check to prevent infinite structures
# by ensuring the variable doesn't appear within the term
if occurs?(var_name, term) do
  {:error, :occurs_check}
else
  {:ok, Map.put(subst, var_name, term)}
end
```

### Module Documentation

```elixir
defmodule MyModule do
  @moduledoc """
  One-sentence summary of the module's purpose.

  More detailed explanation of what this module does,
  its role in the system, and how it should be used.

  ## Features

  - Feature 1: Description
  - Feature 2: Description

  ## Examples

      iex> MyModule.function(arg)
      :ok

  ## See Also

  - `Related.Module` - Description
  """

  @doc """
  Function description.

  ## Parameters

  - `param1` - Description
  - `param2` - Description

  ## Returns

  - `{:ok, result}` - Success description
  - `{:error, reason}` - Error description

  ## Examples

      iex> MyModule.function(valid_input)
      {:ok, result}

      iex> MyModule.function(invalid_input)
      {:error, :invalid}
  """
  @spec function(type1(), type2()) :: {:ok, result()} | {:error, term()}
  def function(param1, param2) do
    # Implementation
  end
end
```

### Type Specifications

```elixir
# Define types at module level
@type t :: term()
@type substitution :: %{String.t() => term()}
@type unify_result :: {:ok, substitution()} | {:error, atom()}

# Complete @spec for ALL public functions
@spec unify(term(), term()) :: unify_result()
def unify(term1, term2) do
  # ...
end

# Include default arguments in spec
@spec query(kb(), term(), keyword()) :: Stream.t() when kb: pid()
def query(kb, goal, opts \\ []) do
  # ...
end
```

---

## Testing Requirements

### Test Coverage

**MANDATORY**: 100% coverage for all new/modified code.

```bash
# Run tests with coverage
mix test --cover

# View coverage report
open cover/excoveralls.html

# Check coverage threshold
mix test.coverage.check --threshold 100
```

### Test Types

#### 1. Unit Tests

```elixir
defmodule MyModuleTest do
  use ExUnit.Case, async: true
  doctest MyModule

  describe "function_name/2" do
    test "returns success on valid input" do
      assert {:ok, result} = MyModule.function(valid_input)
      assert result == expected
    end

    test "returns error on invalid input" do
      assert {:error, :invalid} = MyModule.function(invalid_input)
    end

    test "handles edge case" do
      assert {:ok, result} = MyModule.function(edge_case_input)
    end
  end
end
```

#### 2. Property Tests

```elixir
defmodule MyModulePropertyTest do
  use ExUnit.Case
  use PropCheck

  property "function maintains invariant" do
    forall input <- valid_input_generator() do
      {:ok, result} = MyModule.function(input)
      assert invariant_holds?(result)
    end
  end

  defp valid_input_generator do
    # Generate random valid inputs
    oneof([
      atom(:normal),
      {:compound, atom(:normal), list(term())}
    ])
  end
end
```

#### 3. Integration Tests

```elixir
defmodule IntegrationTest do
  use ExUnit.Case

  test "end-to-end workflow" do
    {:ok, kb} = PrismaticLogicProlog.start_link()

    # Setup
    PrismaticLogicProlog.assert(kb, fact1)
    PrismaticLogicProlog.assert_rule(kb, head, body)

    # Execute
    solutions = PrismaticLogicProlog.find_all(kb, goal)

    # Verify
    assert length(solutions) == expected_count
  end
end
```

### Benchmark Tests

For performance-critical code:

```elixir
# test/bench/my_benchmark.exs
defmodule MyBenchmark do
  def run do
    Benchee.run(%{
      "operation_name" => fn ->
        # Operation to benchmark
      end
    },
    time: 10,
    memory_time: 2)
  end
end
```

---

## Documentation

### Requirements

- **@moduledoc** for every module
- **@doc** for every public function
- **@spec** for every public function
- **Doctests** for all examples in documentation
- **README.md** updates if adding new features
- **CHANGELOG.md** entry for user-facing changes

### Writing Good Documentation

```elixir
@doc """
Clear, concise description of what the function does.

Use present tense, active voice. Explain the "what" and "why",
not the "how" (code shows the how).

## Parameters

Be specific about types, constraints, and defaults.

## Returns

Document all possible return values.

## Examples

Provide realistic, executable examples.

    iex> MyModule.function(:input)
    {:ok, :output}

Edge cases and error conditions:

    iex> MyModule.function(:invalid)
    {:error, :invalid_input}

## Performance

Mention time/space complexity if relevant.

## See Also

Link to related functions and modules.
"""
```

---

## Pull Request Process

### Before Submitting

- [ ] All tests pass
- [ ] Code coverage is 100%
- [ ] Zero compiler warnings
- [ ] Zero Credo violations
- [ ] Zero Dialyzer errors
- [ ] Documentation updated
- [ ] CHANGELOG.md updated (if user-facing)
- [ ] Examples added/updated (if applicable)

### PR Guidelines

1. **Create focused PRs**
   - One feature/fix per PR
   - Keep PRs small and reviewable
   - Split large changes into multiple PRs

2. **Write clear descriptions**
   ```markdown
   ## Summary
   Brief description of what this PR does.

   ## Motivation
   Why is this change needed?

   ## Changes
   - Change 1
   - Change 2

   ## Testing
   How was this tested?

   ## Screenshots (if UI-related)
   ![screenshot](url)
   ```

3. **Link related issues**
   ```markdown
   Fixes #123
   Relates to #456
   ```

4. **Follow commit conventions**
   ```bash
   feat: Add new feature
   fix: Fix bug in query engine
   docs: Update API documentation
   test: Add property tests for unification
   refactor: Simplify term normalization
   perf: Optimize clause indexing
   ```

### PR Template

```markdown
## Summary
[Brief description]

## Type of Change
- [ ] Bug fix
- [ ] New feature
- [ ] Documentation update
- [ ] Performance improvement
- [ ] Code refactoring

## Testing
- [ ] Unit tests added/updated
- [ ] Property tests added/updated
- [ ] Integration tests added/updated
- [ ] All tests pass
- [ ] Coverage is 100%

## Documentation
- [ ] @moduledoc/@doc added/updated
- [ ] Doctests added/updated
- [ ] README updated (if needed)
- [ ] CHANGELOG updated (if user-facing)

## Quality Checks
- [ ] Zero compilation warnings
- [ ] Zero Credo violations
- [ ] Zero Dialyzer errors
- [ ] Benchmarks run (if performance-related)
```

---

## Code Review

### For Reviewers

**Check**:
- [ ] Code follows style guidelines
- [ ] Tests are comprehensive
- [ ] Documentation is clear and complete
- [ ] No obvious bugs or edge cases
- [ ] Performance implications considered
- [ ] Breaking changes handled appropriately

**Provide**:
- Specific, actionable feedback
- Suggestions for improvement
- Praise for good work
- Context for your comments

### For Contributors

**Be receptive to feedback**:
- Respond to all review comments
- Ask questions if unclear
- Make requested changes
- Thank reviewers for their time

**Keep discussion focused**:
- Keep comments on-topic
- Be respectful and professional
- Assume good intent

---

## Development Tips

### Testing Locally

```bash
# Quick iteration
mix test --stale           # Only run changed tests
mix test test/path/file.exs:42  # Run specific test

# Full verification (what CI runs)
./verify_quality_gates.sh
```

### Using IEx for Development

```elixir
# Start IEx with project loaded
iex -S mix

# Reload module after changes
iex> r MyModule

# Test functions interactively
iex> MyModule.function(test_input)
```

### Profiling

```elixir
# Profile function execution
:fprof.apply(&MyModule.function/1, [input])
:fprof.profile()
:fprof.analyse()

# Or use Benchee
Benchee.run(%{
  "my_function" => fn -> MyModule.function(input) end
})
```

---

## Questions?

- Check [CLAUDE.md](../CLAUDE.md)
- Read [API Reference](API_REFERENCE.md)
- Search [existing issues](https://github.com/your-org/prismatic-platform/issues)
- Ask in discussions

---

## License

By contributing, you agree that your contributions will be licensed under the same license as the project.

---

**Thank you for contributing to PrismaticLogicProlog!** 🎉

---

**Last Updated**: 2025-11-17
**Version**: 1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
