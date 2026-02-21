+++
title = "Macro"
weight = 40
[extra]
category = "technology"
description = "Elixir compile-time metaprogramming construct for code generation"
related_terms = ["elixir", "mix", "protocol", "behaviour", "pattern-matching", "pipe-operator"]
+++

## Definition

Macros in Elixir are compile-time metaprogramming constructs that receive abstract syntax tree (AST) fragments as arguments and return transformed AST that is injected into the calling module during compilation. They enable the generation of code at compile time rather than runtime, providing capabilities for domain-specific languages (DSLs), boilerplate elimination, compile-time validation, and syntactic abstraction. Elixir's macro system is built on the `quote/unquote` mechanism, which provides hygienic macro expansion -- meaning variables introduced by a macro do not leak into or conflict with variables in the calling context unless explicitly intended.

The theoretical foundation of Elixir's macro system derives from homoiconicity -- the property that code and data share the same representation. In Elixir, every expression can be represented as a three-element tuple `{atom, metadata, arguments}` forming the AST. The `quote` special form converts code into its AST representation, and `unquote` injects values into a quoted expression. This uniform representation means that macros manipulate code using the same data structures and functions used for any other data processing, making metaprogramming a natural extension of regular programming rather than a separate discipline requiring specialized syntax.

Elixir itself is substantially built on macros. Core language constructs including `def`, `defmodule`, `if`, `unless`, `case`, `cond`, `with`, and the pipe operator `|>` are implemented as macros in the standard library, expanding to lower-level primitives during compilation. This design philosophy -- building the language from a minimal core and expressing higher-level constructs as macros -- provides both extensibility and transparency. Developers can inspect how any language construct works by examining its macro implementation, and they can create similarly powerful constructs for their own domains.

## Overview

Macros serve three primary purposes in Elixir development: reducing boilerplate through code generation, creating domain-specific languages for expressive problem descriptions, and performing compile-time validation that catches errors before runtime. Understanding when each purpose applies -- and more importantly, when macros should not be used -- is essential for writing maintainable Elixir code.

### The Quote/Unquote Mechanism

```elixir
# quote converts code to AST
quote do
  1 + 2
end
# => {:+, [context: Elixir, imports: [{1, Kernel}]], [1, 2]}

# unquote injects values into quoted expressions
defmacro log_execution(expr) do
  quote do
    start = System.monotonic_time()
    result = unquote(expr)
    elapsed = System.monotonic_time() - start
    Logger.info("Executed in #{elapsed}ns")
    result
  end
end
```

### AST Structure

Every Elixir expression is represented as a tuple in the AST:

| AST Form | Structure | Example Expression | AST Representation |
|----------|-----------|-------------------|--------------------|
| **Literal** | value | `42` | `42` |
| **Atom** | `:atom` | `:ok` | `:ok` |
| **Variable** | `{name, meta, context}` | `x` | `{:x, [], Elixir}` |
| **Call** | `{function, meta, args}` | `foo(1, 2)` | `{:foo, [], [1, 2]}` |
| **Qualified call** | `{{:., meta, [module, fun]}, meta, args}` | `String.length(s)` | `{{:., [], [String, :length]}, [], [{:s, [], Elixir}]}` |
| **Block** | `{:__block__, [], exprs}` | `a; b` | `{:__block__, [], [{:a, [], Elixir}, {:b, [], Elixir}]}` |

### Macro Expansion

```
Source Code --> Parse --> AST --> Macro Expansion --> Expanded AST --> Compile --> BEAM bytecode
                                      ^   |
                                      |   v
                                 (recursive until no macros remain)
```

## Technical Details

### Hygiene

Macro hygiene prevents unintended variable capture between the macro definition and the calling context:

```elixir
defmacro hygienic_example do
  quote do
    # This 'x' is scoped to the macro - it does NOT interfere
    # with any 'x' in the caller's scope
    x = 42
    x + 1
  end
end

# To intentionally break hygiene (inject into caller's scope):
defmacro unhygienic_example(var_name) do
  quote do
    var!(unquote(var_name)) = 42
  end
end
```

### Compile-Time vs Runtime

| Aspect | Compile-Time (Macros) | Runtime (Functions) |
|--------|----------------------|---------------------|
| **Execution** | During compilation | During program execution |
| **Input** | AST fragments | Evaluated values |
| **Output** | Transformed AST | Return values |
| **Error detection** | Compilation errors | Runtime exceptions |
| **Performance** | Zero runtime overhead | Function call overhead |
| **Debugging** | Harder (AST manipulation) | Standard debugging tools |
| **Use when** | Code generation, DSLs, validation | Business logic, data processing |

### Macro Anti-Patterns

| Anti-Pattern | Problem | Solution |
|-------------|---------|----------|
| **Macro for everything** | Obscures code flow, harder to debug | Use functions first, macros only when necessary |
| **Complex logic in macros** | Untestable, hard to reason about | Extract logic to functions, use macros only for AST generation |
| **Nested macros** | Expansion order confusion | Flatten macro calls, avoid macro-generating macros |
| **Unquoted external calls** | Side effects during compilation | Keep macro bodies pure, defer side effects to generated code |
| **Magic macros** | Implicit behavior surprises developers | Document thoroughly, prefer explicit over implicit |

## Implementation in Prismatic Platform

The Prismatic Platform uses macros judiciously, following the mandate that forbids magic macros except for boilerplate elimination. Key macro usage patterns include:

### Adapter Contract Test Generation

```elixir
defmodule PrismaticStorage.AdapterContractTest do
  @moduledoc """
  Macro that generates a standardized test suite ensuring any
  storage adapter implements the required contract correctly.
  """

  defmacro __using__(opts) do
    adapter_module = Keyword.fetch!(opts, :adapter_module)

    quote do
      use ExUnit.Case, async: true

      @adapter unquote(adapter_module)

      describe "#{inspect(@adapter)} contract compliance" do
        test "implements store/2" do
          assert {:ok, _} = @adapter.store("test_key", %{data: "value"})
        end

        test "implements fetch/1" do
          {:ok, _} = @adapter.store("fetch_key", %{data: "test"})
          assert {:ok, %{data: "test"}} = @adapter.fetch("fetch_key")
        end

        test "implements delete/1" do
          {:ok, _} = @adapter.store("delete_key", %{data: "test"})
          assert :ok = @adapter.delete("delete_key")
          assert {:error, :not_found} = @adapter.fetch("delete_key")
        end

        test "returns {:error, :not_found} for missing keys" do
          assert {:error, :not_found} = @adapter.fetch("nonexistent")
        end
      end
    end
  end
end

# Usage in test files across 90 umbrella apps:
defmodule PrismaticStorage.ETSAdapterTest do
  use PrismaticStorage.AdapterContractTest, adapter_module: PrismaticStorage.ETS
end
```

### Telemetry Instrumentation Macro

```elixir
defmodule PrismaticTelemetry.Instrumented do
  @moduledoc """
  Macro for adding telemetry instrumentation to functions
  with zero boilerplate. Generates before/after telemetry events.
  """

  defmacro definstrumented(name, args, do: body) do
    event_prefix = [:prismatic, :instrumented]

    quote do
      def unquote(name)(unquote_splicing(args)) do
        start_time = System.monotonic_time()
        start_metadata = %{function: unquote(name), args: unquote(args)}

        :telemetry.execute(
          unquote(event_prefix) ++ [:start],
          %{system_time: System.system_time()},
          start_metadata
        )

        result = unquote(body)

        :telemetry.execute(
          unquote(event_prefix) ++ [:stop],
          %{duration: System.monotonic_time() - start_time},
          Map.put(start_metadata, :result, elem(result, 0))
        )

        result
      end
    end
  end
end
```

## Comparison with Alternatives

| Feature | Elixir Macros | Rust proc_macros | C/C++ Preprocessor | Lisp Macros | Java Annotations |
|---------|---------------|------------------|---------------------|-------------|------------------|
| **Input** | AST (typed tuples) | Token streams | Text substitution | S-expressions | Class metadata |
| **Hygiene** | Yes (default) | N/A (different model) | No | Varies (Scheme yes, CL no) | N/A |
| **Type safety** | Pattern matching on AST | Full Rust type system | None | Runtime types | Compile-time processing |
| **Debugging** | `Macro.expand/2`, `Macro.to_string/1` | `cargo expand` | `-E` flag | `macroexpand` | Annotation processor output |
| **Power** | Full language at compile time | Full Rust at compile time | Text replacement only | Full language at compile time | Limited to metadata |
| **Risk** | Moderate (hygienic) | Moderate (complex) | High (text-level bugs) | High (unhygienic in CL) | Low (constrained) |

## Best Practices

1. **Functions First, Macros Last**: Default to regular functions for all logic. Reach for macros only when you need to generate code, create DSLs, or perform compile-time validation. The Prismatic Platform's rule -- "no magic macros except for boilerplate elimination" -- enforces this principle.

2. **Keep Macro Bodies Simple**: Extract complex logic into regular functions called from within the macro's quoted block. The macro should handle only AST transformation; all business logic should live in testable functions.

3. **Test Generated Code, Not Macros**: Test the behavior of code generated by macros, not the macro expansion itself. The `AdapterContractTest` macro is validated by the fact that all adapter implementations pass the generated test suite.

4. **Document Thoroughly**: Every macro should have comprehensive `@moduledoc` and `@doc` explaining what code it generates, what inputs it expects, and what side effects (if any) the generated code produces. Macros that surprise developers are bugs.

5. **Use `Macro.expand/2` for Debugging**: When macro behavior is unclear, use `Macro.expand/2` to see the generated code. `Macro.to_string/1` converts the expanded AST back to readable Elixir source.

6. **Prefer `use` over `import` for Macros**: The `__using__/1` callback provides a single, documented entry point for macro injection. Avoid requiring users to `import` and call individual macros, which scatters macro usage across files.

## Use Cases

- **Contract Test Generation**: The `AdapterContractTest` macro generates standardized test suites for all storage adapters (ETS, Ecto, Meilisearch, KuzuDB), ensuring consistent contract compliance across the 7-backend storage architecture.

- **Behaviour Callback Boilerplate**: Macros generate default implementations for OTP behaviour callbacks (GenServer, Supervisor), reducing repetitive code across the platform's hundreds of GenServer processes.

- **Typespec Generation**: Macros generate `@spec` annotations from struct definitions, maintaining typespec coverage without manual annotation of every function.

- **Telemetry Instrumentation**: The instrumentation macro adds telemetry event emission to functions without modifying their logic, enabling observability across the platform with minimal code intrusion.

- **Mix Task Definition**: Custom Mix tasks use macros to define standardized task metadata (description, shortdoc, moduledoc) and argument parsing boilerplate.

## Related Concepts

- [Elixir](@/glossary/elixir.md) - Language providing the macro system and AST manipulation primitives
- [Protocol](@/glossary/protocol.md) - Polymorphism mechanism that macros help implement across types
- [Behaviour](@/glossary/behaviour.md) - Callback contracts that macros can auto-implement
- [Pattern Matching](@/glossary/pattern-matching.md) - Core language feature used within macro-generated code
- [Mix](@/glossary/mix.md) - Build tool that orchestrates compilation triggering macro expansion
- [BEAM](@/glossary/beam.md) - Virtual machine executing compiled macro-expanded bytecode
- [Pipe Operator](@/glossary/pipe-operator.md) - Language construct itself implemented as a macro

## See Also

- [Architecture](@/architecture/_index.md) - Code generation patterns and metaprogramming architecture
- [Technologies](@/technologies/_index.md) - Elixir macro system and compile-time tooling
- [Capabilities](@/capabilities/_index.md) - Code generation and automation capabilities

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)