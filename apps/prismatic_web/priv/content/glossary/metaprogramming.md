+++
title = "Metaprogramming"
weight = 50
[extra]
description = "Metaprogramming is the technique of writing code that generates, transforms, or manipulates other code at compile time, enabling powerful abstractions like self-registering modules, DSLs, and boilerplate elimination through Elixir's macro system and AST manipulation"
category = "architecture"
related_terms = ["module", "ast", "behaviour", "compilation", "process"]
tags = ["glossary", "metaprogramming", "macros", "ast", "elixir", "compile-time", "code-generation", "dsl"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "13 min"
difficulty = "advanced"
quality_score = 90
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Metaprogramming is the foundation of Prismatic Platform's self-registering architecture, enabling OSINT tools, Academy topics, and DD sources to auto-discover and register themselves through compile-time macro expansion"
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["metaprogramming", "macros", "AST manipulation", "code generation", "compile-time", "Elixir macros", "self-registering", "DSL"]
image = "/images/sections/glossary.png"
image_alt = "Metaprogramming - Prismatic Platform"
word_count = 1050
see_also = ["capabilities", "architecture", "agents"]
+++

## Definition

Metaprogramming is the practice of writing programs that treat other programs (or themselves) as data -- generating, analyzing, or transforming code programmatically. In Elixir, metaprogramming operates on the Abstract Syntax Tree (AST) through the macro system: macros receive AST fragments as input and return modified AST fragments that the compiler inserts at the call site. This compile-time code generation enables powerful patterns: domain-specific languages (DSLs), boilerplate elimination, protocol implementation, and most importantly for the Prismatic Platform, self-registering module architectures.

Elixir's approach to metaprogramming is deliberately constrained compared to languages with unrestricted code generation (Lisp, Ruby). Macros are hygienic by default (they do not inadvertently capture variables from the caller's scope), they operate only at compile time (not runtime), and the community convention is to use them sparingly and only for reducing genuine boilerplate. The motto "macros are for boilerplate, not for cleverness" reflects this philosophy.

## Technical Deep Dive

Elixir's AST is represented as nested three-element tuples: `{function_name, metadata, arguments}`. For example, `1 + 2` compiles to `{:+, [line: 1], [1, 2]}`. The `quote/2` macro converts Elixir code to its AST representation, and `unquote/1` injects values into a quoted expression. This quote/unquote mechanism is the foundation of all macro operations.

The `use` macro pattern -- `use MyModule` -- triggers `MyModule.__using__/1`, which returns AST that is injected into the calling module. This is the primary extension point for module-level metaprogramming. Combined with `@before_compile` and `@after_compile` callbacks, `use` enables sophisticated patterns where module compilation triggers registration side effects.

The `@after_compile` callback is particularly powerful: it executes after a module finishes compiling, with access to the module's compiled bytecode. This enables runtime registration of compile-time information -- extracting module attributes, function signatures, and configuration data from compiled modules and storing them in persistent storage (ETS tables) for runtime access. This is the exact pattern used by the Prismatic Platform's self-registering systems.

Module attributes (`@attr value`) store compile-time metadata that macros can read and transform. Accumulating attributes (`Module.register_attribute(__MODULE__, :attr, accumulate: true)`) enable collecting configuration across multiple macro invocations within a single module.

## Usage in Prismatic Platform

Metaprogramming is the architectural foundation of three core Prismatic subsystems, all using the same pattern: `use Behaviour` + `register_macro` + `@after_compile` -> ETS.

**OSINT ToolRegistry**: `use PrismaticOsintCore.Tool` injects the `register_tool/1` macro. When an OSINT adapter calls `register_tool(%{slug: "ares", ...})`, the macro stores the configuration as a module attribute. The `@after_compile` hook extracts this configuration via `:beam_lib.chunks/2` and inserts it into the ToolRegistry ETS table. This enables 157 OSINT tools to self-register without any central configuration file.

**Academy TopicRegistry**: `use PrismaticAcademy.Topic` provides `register_topic/1` with the identical pattern. Four topic modules self-register with category, difficulty, duration, and framework metadata.

**DD SourceRegistry**: `use PrismaticDd.Source` provides `register_source/1` for DD pipeline sources (ForbesCz, Parliament, Senate, LocalGov).

This triple replication of the same metaprogramming pattern demonstrates its effectiveness: no central registry maintenance, no configuration files to keep in sync, and automatic discovery of new modules simply by defining them.

## Code Examples

```elixir
defmodule PrismaticOsintCore.Tool do
  @moduledoc "Metaprogramming foundation for self-registering OSINT tools."

  defmacro __using__(_opts) do
    quote do
      @before_compile PrismaticOsintCore.Tool
      Module.register_attribute(__MODULE__, :tool_config, accumulate: false)
      import PrismaticOsintCore.Tool, only: [register_tool: 1]
    end
  end

  defmacro register_tool(config) do
    quote do
      @tool_config unquote(config)
    end
  end

  defmacro __before_compile__(env) do
    config = Module.get_attribute(env.module, :tool_config)

    if config do
      quote do
        @after_compile {PrismaticOsintCore.Tool, :__after_compile__}

        def __tool_config__, do: unquote(Macro.escape(config))
      end
    end
  end

  def __after_compile__(module, _bytecode) do
    if function_exported?(module, :__tool_config__, 0) do
      config = module.__tool_config__()
      PrismaticOsintCore.ToolRegistry.register(config.slug, module, config)
    end
  end
end

# Usage in an OSINT adapter module
defmodule PrismaticOsintCore.Adapters.CzechAres do
  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "czech-ares",
    name: "Czech ARES Business Register",
    category: :czech,
    api_style: :source,
    input_fields: [
      %{name: :ico, type: :text, label: "Company ICO", required: true}
    ],
    requires_auth: false
  })

  # Implementation of Source/Provider behaviour...
end
```

## Best Practices

Use macros only for genuine boilerplate elimination -- if the same code pattern appears in 10+ modules, a macro is justified. Keep macro implementations simple and well-documented -- complex macros are difficult to debug because errors manifest in generated code, not source code. Use `@before_compile` for injecting functions and `@after_compile` for registration side effects. Test macros by testing the modules that use them, not the macro expansion itself. Provide clear error messages when required macro calls are missing (e.g., module compiled without `register_tool/1`). Never use metaprogramming to obscure control flow or create "magical" behavior that surprises readers. Document the pattern once and reference it -- the Prismatic Platform's three registries share the same documentation pattern.

## Related Terms

- **Module** -- Elixir modules that contain and are generated by macros
- **Process** -- processes that host the ETS registries populated by metaprogramming
- [Compilation](@/glossary/compilation.md) -- the phase during which macros execute

## See Also

- [Architecture](/architecture/) -- self-registering architecture patterns
- [Capabilities](/capabilities/) -- extensibility through metaprogramming
- [OSINT](/osint/) -- 127 self-registering tools powered by metaprogramming

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
