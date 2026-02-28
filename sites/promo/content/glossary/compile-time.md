+++
title = "Compile-Time"
weight = 50
[extra]
description = "The build phase during which source code is transformed into executable artifacts, enabling static analysis, macro expansion, and configuration validation before runtime"
category = "architecture"
related_terms = ["compilation", "ast", "credo", "code-quality", "configuration"]
complexity_level = "intermediate"
platform_integration = "core"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
date_created = "2026-02-23"
date_modified = "2026-02-23"
keywords = ["compile-time", "build phase", "macro expansion", "static analysis", "BEAM compilation", "glossary", "Prismatic Platform"]
tags = ["glossary", "architecture", "elixir"]
quality_score = 78
see_also = ["capabilities", "architecture"]
image = "/images/sections/glossary.png"
image_alt = "Compile-Time - Prismatic Platform"
+++

## Definition & Overview

Compile-time refers to the phase of the software build process during which source code is transformed into executable artifacts -- bytecode, machine code, or intermediate representations. In statically-typed languages, compile-time is where type checking occurs; in dynamically-typed languages with macro systems (like Elixir), compile-time is where macro expansion, code generation, and module attribute evaluation happen. The distinction between compile-time and runtime is fundamental to understanding where validation, optimization, and configuration occur in a system.

Elixir's compile-time capabilities are exceptionally powerful due to its macro system, inherited from Lisp traditions via Erlang's metaprogramming. Elixir macros operate on the AST (Abstract Syntax Tree) at compile-time, enabling code generation, DSL creation, and compile-time validation patterns that would require runtime reflection in most other languages. The `@after_compile` callback is particularly significant -- it allows modules to execute code immediately after compilation, enabling self-registration patterns.

The Prismatic Platform leverages compile-time extensively. The three self-registering subsystems (OSINT ToolRegistry, Academy TopicRegistry, DD SourceRegistry) all use `@after_compile` hooks to register their configurations at compile-time. The `--warnings-as-errors` flag ensures that compilation itself serves as a quality gate, and Dialyzer's compile-time type analysis catches type specification violations before code ever runs.

## Technical Deep Dive

### Compile-Time vs. Runtime

| Aspect | Compile-Time | Runtime |
|--------|-------------|---------|
| **When** | During `mix compile` | During application execution |
| **Error detection** | Syntax, warnings, Dialyzer types | Logic errors, data-dependent bugs |
| **Code generation** | Macros, `@after_compile` hooks | Dynamic module creation (rare) |
| **Configuration** | Module attributes, `@config` | Application env, system env |
| **Performance** | No runtime cost for computed values | Every invocation pays the cost |
| **Feedback loop** | Seconds to minutes | Requires running the system |

### Self-Registration via @after_compile

```elixir
defmodule PrismaticOsintCore.Tool do
  @moduledoc """
  Behaviour and compile-time self-registration for OSINT tools.
  The @after_compile hook fires immediately after the module compiles,
  extracting config from BEAM chunks and registering in ETS.
  """

  defmacro __using__(_opts) do
    quote do
      @behaviour PrismaticOsintCore.Tool
      @before_compile PrismaticOsintCore.Tool
      @after_compile PrismaticOsintCore.Tool

      import PrismaticOsintCore.Tool, only: [register_tool: 1]
    end
  end

  defmacro register_tool(config) do
    quote do
      @tool_config unquote(config)
      Module.put_attribute(__MODULE__, :registered_tool, unquote(config))
    end
  end

  def __after_compile__(env, _bytecode) do
    module = env.module

    case :beam_lib.chunks(module, [:attributes]) do
      {:ok, {^module, [{:attributes, attrs}]}} ->
        case Keyword.get(attrs, :registered_tool) do
          nil -> :ok
          config -> PrismaticOsintCore.ToolRegistry.register(module, config)
        end

      _ ->
        :ok
    end
  end
end
```

### Compile-Time Configuration Validation

```elixir
defmodule PrismaticConfig.CompileTimeValidator do
  @moduledoc """
  Validates configuration at compile-time using module attributes.
  Catches configuration errors during build rather than at startup.
  """

  defmacro validate_config!(config_key, schema) do
    quote do
      @config_value Application.compile_env(:prismatic, unquote(config_key))

      case validate_against_schema(@config_value, unquote(schema)) do
        :ok ->
          :ok

        {:error, reason} ->
          raise CompileError,
            description: "Invalid config for #{inspect(unquote(config_key))}: #{reason}"
      end
    end
  end

  @spec validate_against_schema(term(), map()) :: :ok | {:error, String.t()}
  def validate_against_schema(nil, %{required: true}), do: {:error, "required but missing"}
  def validate_against_schema(val, %{type: :string}) when is_binary(val), do: :ok
  def validate_against_schema(val, %{type: :integer}) when is_integer(val), do: :ok
  def validate_against_schema(val, %{type: type}), do: {:error, "expected #{type}, got #{inspect(val)}"}
end
```

### Compile-Time Quality Gates

| Gate | Tool | Flag | Enforcement |
|------|------|------|-------------|
| Zero warnings | `mix compile` | `--warnings-as-errors` | BLOCKING |
| Type specs | Dialyzer | `--halt-exit-status` | BLOCKING |
| Style | Credo | `--strict` | BLOCKING |
| Forbidden patterns | Custom | `mix quality.forbidden_patterns` | BLOCKING |
| Module docs | Credo | `Credo.Check.Readability.ModuleDoc` | WARNING |

## Architecture & Implementation

The Prismatic Platform's compilation pipeline is a multi-stage process orchestrated by Mix. The first stage compiles all 115 umbrella apps in dependency order, with `--warnings-as-errors` converting any compiler warning into a hard failure. The second stage runs Dialyzer type analysis against the compiled BEAM files, using a cached PLT for performance. The third stage runs Credo static analysis on the source files.

The `@after_compile` hook pattern is the foundation of the platform's self-registering architecture. When OSINT tool modules, Academy topics, or DD sources compile, their `@after_compile` callbacks fire and register configurations into ETS tables managed by the respective GenServer registries. This means that the act of compilation itself builds the platform's runtime registry -- no separate registration step is needed.

Module attributes evaluated at compile-time (`@moduledoc`, `@spec`, `@impl`, `@tool_config`) are embedded in the BEAM bytecode and accessible at runtime via `:beam_lib.chunks/2`. This bridge between compile-time and runtime enables the platform to introspect its own compiled modules for documentation generation, API auto-discovery, and registry construction.

## Usage in Prismatic Platform

The 11-phase pre-commit hook starts with compilation as Phase 1, establishing the foundational quality gate. If code does not compile cleanly with `--warnings-as-errors`, no further checks run -- the commit is blocked immediately. This "fail fast" approach ensures that developers get the fastest possible feedback on the most basic quality dimension.

The API gateway (`prismatic_api`) leverages compile-time information for its auto-introspection capabilities. At boot time, it scans compiled BEAM files using `Code.fetch_docs/1` and `Code.Typespec.fetch_specs/1` to discover public function signatures, type specifications, and documentation. This compile-time metadata becomes the foundation for automatic OpenAPI spec generation.

The Academy's metaprogramming system uses compile-time topic registration to build the interconnection graph at application startup. When the TopicRegistry GenServer initializes, it reads the compile-time registered topics from the module attributes embedded in BEAM files, building its ETS index and `:digraph` interconnection map from this compile-time data.

## Cross-References

- [Compilation](@/glossary/compilation.md) - the build process that encompasses compile-time
- [AST](@/glossary/ast.md) - abstract syntax tree manipulated at compile-time
- [Credo](@/glossary/credo.md) - static analysis tool operating on compiled code
- [Code Quality](@/glossary/code-quality.md) - quality enforcement at compile-time
- **Configuration** - settings validated at compile-time
- **Livebooks**: `livebooks/domains/quality_testing/` - compile-time validation experiments
- **Academy**: Elixir metaprogramming and macro topics

---
**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | [GitHub](https://github.com/korczis/prismatic-platform)
