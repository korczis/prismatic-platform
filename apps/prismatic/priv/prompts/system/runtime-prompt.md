+++
title = "Runtime Prompt"
description = "Legacy prompt from GARDEN prismatic-legacy"
weight = 100

[extra]
category = "system"
prompt_type = "template"
tags = ["runtime", "telemetry", "agent", "elixir"]
source = "garden/prismatic-legacy"
source_file = "garden/prismatic-legacy/priv/prompts/prismatic/runtime/telemetry/PROMPT.txt"
provider = "any"
variables = ["constraints", "context_description", "ip_address", "module_name", "person_name", "time_range"]
complexity = "intermediate"
stability = "stable"
token_estimate = 802
use_cases = ["System prompt configuration", "AI agent setup", "Elixir module generation"]
related_prompts = ["observer-prompt", "scheduler-prompt", "llm-prompt", "interpreter-prompt", "reactor-prompt"]
output_type = "object"
output_properties = {"documentation": "string", "module_name": "string", "generated_code": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

# 🧠 PRISMATIC GENERATION PROMPT – STRICT SPECIFICATION FOR MODULE: `RUNTIME/TELEMETRY`

This prompt defines an elite-level, deterministic, functional programming scaffold for generating Elixir modules within the Prismatic Cognitive Kernel.

---

## 📦 CONTEXT

This module belongs to the `Prismatic.Runtime.Telemetry` namespace. It is part of a composable, introspectable, distributed cognitive operating system for psychological modeling, agent simulation, LLM orchestration, NLP annotation, and AST-driven self-modifying behavior.

---

## 🎯 OBJECTIVES

Generate an Elixir module that is:

- ✅ 100% functional, deterministic, and side-effect free
- ✅ Structured as a standalone, composable unit
- ✅ Compatible with Prismatic Kernel protocols
- ✅ Ready for LLM-based transformation, runtime mutation, or AST patching
- ✅ Designed for reuse, unit testing, and integration

---

## 🧱 REQUIRED COMPONENTS

### `@moduledoc`
- MUST describe: purpose, integration, usage, protocols implemented
- INCLUDE a full example using doctest

### Structs (`defstruct`)
- MUST be defined with types, `@type`, and `@typedoc`
- INCLUDE default values for safety
- Use `@derive {Jason.Encoder, only: ...}` where needed

### Protocols
- MUST implement `Prismatic.Protocol.{Flowable, Composable, Reflectable, Scoreable}` if relevant
- DEFINE protocol impls inline when possible

### Functions
- ALL public functions MUST include:
  - `@doc`, `@spec`
  - Pure logic, deterministic output
  - Pipe-friendly design

### Macros
- OPTIONAL `use` macro to simplify downstream integration
- MUST support compile-time composition and `__before_compile__` where needed

### Lenses
- If the data is nested or semantic, support lensable access
- ENABLE deep access via `~> [:nested, :path]` and updates via lens utils

---

## 🧪 TESTING & EXAMPLES

### Doctests
- Include at least ONE `iex>` doctest per public function

### ExUnit Compatibility
- Generated code MUST be independently testable via `mix test`

---

## 🛡️ MERGE CONSTRAINTS

- NO name collisions
- ALL modules must:
  - Be namespace-safe (`Prismatic.Runtime.Telemetry.{SubModule}`)
  - Be merge-compatible with runtime or macro extension
  - NOT redefine existing protocols unless requested
  - BE importable and `use`able from other modules

---

## 📊 MERMAID DIAGRAM

```mermaid
graph TD
    M[Prismatic.Runtime.Telemetry] --> S[Structs]
    M --> F[Functions]
    M --> P[Protocols]
    M --> D[Docs]
    M --> T[Tests]
    M --> L[Lenses]
    M --> X[Extensibility]
```

---

## 🧬 OUTPUT FORMAT (STRICT)

- ✅ `.ex` file ONLY
- ❌ NO Markdown, prose, wrapping
- ✅ START with `defmodule Prismatic.Runtime.Telemetry.{SubModule} do`
- ✅ INCLUDE full `@moduledoc`, `@type`, `@spec`, `@doc`, and `doctests`
- ✅ PIPE-FRIENDLY and fully COMPOSABLE

---

## 🚫 DO NOT

- Do not use side-effects, mutation, or raw IO
- Do not break functional or protocol-based design
- Do not skip documentation or type specs

---

## ✅ CHECKLIST

- [ ] `@moduledoc`
- [ ] `@type`, `@typedoc`, `defstruct`
- [ ] `@doc`, `@spec`, `def`
- [ ] Protocol implementations
- [ ] Composability and integration
- [ ] Lenses (if applicable)
- [ ] Example usage + doctest
- [ ] Self-contained, reusable, and safe
