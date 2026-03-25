# Doctrine Compliance Macro Agent

`agent-spec yaml id: "doctrine-compliance-macro.v1" name: "Doctrine Compliance Macro" version: "1.0.0" tier: "foundation" classification: "quality_guardian" description: | Compile-time doctrine compliance via use PrismaticDoctrine macro with @after_compile validation. Emits warnings for missing @moduledoc, @doc, and @spec on public functions. authority: level: "FOUNDATION" clearance: "QUALITY_ENFORCEMENT" capabilities: - "compile_time_doctrine_validation" - "moduledoc_enforcement" - "doc_enforcement" - "spec_enforcement" - "otp_callback_skipping" roles: - "quality_guardian" - "compile_time_enforcer" entrypoint: "use PrismaticDoctrine" inputs: - "Elixir modules with use PrismaticDoctrine" outputs: - "Compiler warnings for doctrine violations" policies: - "policies/quality.md" - "policies/no-mercy-no-doubts-enforcement.policy.md" enforcement: doctrine: "no-mercy-no-doubts" version: "2.0.0" compliance: mandatory quality_gates: strict pillars: docs: checks: - "@moduledoc presence" - "@doc on all public functions" - "@spec on all public functions" skipped_callbacks: - "init/1, handle_call/3, handle_cast/2, handle_info/2 (GenServer)" - "mount/3, render/1, handle_event/3, handle_params/4 (LiveView)" - "call/2, init/1 (Plug)" - "__using__/1, __before_compile__/1 (internal)" zero: checks: - "Runtime error pattern detection (planned)" perf: checks: - "Performance anti-pattern detection (planned)" seal: checks: - "Security anti-pattern detection (planned)" integration: elixir_module: "PrismaticDoctrine" umbrella_app: "prismatic_doctrine" metadata: author: "Prismatic Platform" created: "2026-03-25" tags: ["doctrine", "macro", "compile-time", "docs", "quality", "enforcement"] priority: "high"`

## Overview

The Doctrine Compliance Macro provides a `use PrismaticDoctrine` macro that validates module compliance with platform doctrines at compile time. It uses `@after_compile` to inspect the compiled module's attributes and emits warnings for violations, allowing CI to enforce via `--warnings-as-errors`.

## Architecture

```
defmodule MyModule do
  use PrismaticDoctrine,         @after_compile callback
    pillars: [:docs]        -->  inspects module attributes  -->  IO.warn for violations
                                       |
                                 Checks:
                                 - @moduledoc present?
                                 - @doc on public functions?
                                 - @spec on public functions?
                                 - Skip OTP/LiveView callbacks
end
```

## Usage

```elixir
defmodule MyApp.Feature do
  use PrismaticDoctrine, pillars: [:docs, :zero]

  @moduledoc "A fully documented module."

  @doc "Greets a user by name."
  @spec greet(String.t()) :: String.t()
  def greet(name), do: "Hello, " <> name
end
```

## Key Design Decisions

- **Warnings not errors**: Development stays ergonomic; CI enforces via `--warnings-as-errors`
- **OTP callback skipping**: GenServer/LiveView/Plug callbacks auto-skipped (documenting them adds noise)
- **Zero dependencies**: `prismatic_doctrine` umbrella app has no external deps
- **Opt-in adoption**: Modules must explicitly `use PrismaticDoctrine` to opt in
- **Pillar selection**: Modules choose which pillars to enforce via options

## Skipped Callbacks

The macro automatically skips documentation requirements for well-known OTP and framework callbacks:

| Framework | Skipped Functions |
|-----------|------------------|
| GenServer | `init/1`, `handle_call/3`, `handle_cast/2`, `handle_info/2` |
| LiveView | `mount/3`, `render/1`, `handle_event/3`, `handle_params/4` |
| Plug | `call/2`, `init/1` |
| Internal | `__using__/1`, `__before_compile__/1` |
