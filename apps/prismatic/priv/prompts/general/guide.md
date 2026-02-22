+++
title = "Guide"
description = "Legacy prompt from GARDEN prismatic-legacy"
weight = 100

[extra]
category = "general"
prompt_type = "template"
tags = ["guide", "agent", "elixir"]
source = "garden/prismatic-legacy"
source_file = "garden/prismatic-legacy/priv/prompts/guide.md"
provider = "any"
variables = ["context", "ip_address", "person_name", "time_range", "user_input"]
complexity = "intermediate"
stability = "stable"
token_estimate = 1020
use_cases = ["General AI assistance", "Test pattern reference"]
related_prompts = ["chatgpt-agent-extended-examples-prompt", "guide-browser", "persona-author-prompt", "chatgpt-agent-prompt", "claude-agent-extended-examples-prompt"]
output_type = "object"
output_properties = {"response": "string", "structured_output": "object"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

# 🧠 Prismatic Prompt System — Usage Guide

This guide explains how to use and extend the `prompts/` directory in the Prismatic Framework. The structure supports LLM personality modeling, system instruction layering, role assignment, and behavioral testing.

---

## 📁 Directory Overview

```bash
prompts/
├── global-system*.prompt.md       # 🔧 Top-level system behavior config
├── helpers/                       # 🤖 LLM-specific instructions (ChatGPT, Claude)
├── personas/                      # 🧬 Personality-driven agents with traits
├── index.md                       # 📖 Global prompt registry/index
```

---

## 1. 🧠 Global System Prompts

### ✅ `global-system.prompt.md`
> Basic system-level definition for all agents.

- Loaded at runtime by default.
- Sets expectations for traits, memory, blackboard usage.
- Neutral in tone — safe fallback system prompt.

### ✅ `global-system-extended.prompt.md`
> Extended, detailed variant.

- Used for **high-fidelity agents**, dev introspection, or dynamic behavior.
- Includes layered cognition, society awareness, fallback handling, etc.
- Recommended for all non-trivial deployments.

---

## 2. 🤖 Helper Prompts

Located in `prompts/helpers/`

These define model-specific tuning for different LLM backends:

| File | Purpose |
|------|---------|
| `chatgpt-agent.prompt.md` | Base setup for ChatGPT agents (minimal personality, behavior awareness) |
| `chatgpt-agent-extended.prompt.md` | Rich behavioral model, trait mapping, developer hooks |
| `chatgpt-agent-extended-examples.prompt.md` | Trait-to-speech examples, society role patterns, fallback handling |
| `claude-agent.prompt.md` | Base setup for Claude |
| `claude-agent-extended.prompt.md` | Deep recursive reasoning, tone nuance, trait modeling |
| `claude-agent-extended-examples.prompt.md` | Behavior reference library (Claude style) |

✅ Use helper prompts when instantiating clients:
```elixir
AgentBuilder.with_system_prompt("prompts/helpers/claude-agent-extended.prompt.md")
```

---

## 3. 🧬 Personas

Located in `prompts/personas/`

Each persona is a **self-contained identity package**, including traits, context, tone, and samples.

### Folder Structure

```bash
persona-name/
├── persona.prompt.md        # 🔧 Primary trait + tone definition
├── persona.md               # 🎭 Output example (style snapshot)
├── persona.context.json     # 🧠 Machine-usable trait/context
├── meta.yaml                # 🧾 UI/display/selection metadata
├── samples/                 # 🧪 Typical responses by theme
└── events/                  # 🔁 Trait evolution based on interaction
```

### How to Load a Persona

```elixir
AgentBuilder
|> client(:chatgpt, config)
|> system("prompts/global-system-extended.prompt.md")
|> persona_prompt("prompts/personas/vulgar-grumpy-man/persona.prompt.md")
```

Or use `persona.context.json` to directly inject trait config.

---

## 4. 🧪 Examples and Tests

Use the `samples/` subfolders to:

- Validate tone and style
- Run snapshot tests
- Create training material or personality demos
- Observe behavior under different prompts

Use the `events/` subfolders to:

- Simulate trait evolution (`:praise`, `:contradiction`, etc.)
- Test emotional reactions
- Debug volatility or behavioral drift

---

## 5. 📖 `index.md`

This file provides a **centralized registry** of all prompt types and where to find them.

Use it to:
- Navigate the prompt structure
- Auto-generate UI dropdowns
- Ensure coverage and completeness across helper/persona prompts

---

## 🛠️ Dev Tips

- All `.prompt.md` files can be dynamically injected at runtime.
- Pair system prompts with `persona.prompt.md` for compound effects.
- Use `meta.yaml` to auto-generate persona selection UIs.
- Add `persona.md` to help designers and testers align behavior.
- Combine `samples/` and `events/` for regression testing.

---

## ✅ Recommended Loading Order

```elixir
AgentBuilder.new()
|> id("grumpy-test")
|> client(:claude, ...)
|> system("prompts/global-system-extended.prompt.md")
|> persona_prompt("prompts/personas/vulgar-grumpy-man/persona.prompt.md")
|> build()
```
