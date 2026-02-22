+++
title = "Index"
description = "Legacy prompt from GARDEN prismatic-legacy"
weight = 100

[extra]
category = "general"
prompt_type = "template"
tags = ["index", "agent"]
source = "garden/prismatic-legacy"
source_file = "garden/prismatic-legacy/priv/prompts/index.md"
provider = "any"
variables = ["context", "ip_address", "person_name", "user_input"]
complexity = "intermediate"
stability = "stable"
token_estimate = 683
use_cases = ["General AI assistance", "Test pattern reference"]
related_prompts = ["chatgpt-agent-extended-examples-prompt", "structure", "todo", "guide", "persona-author-prompt"]
output_type = "object"
output_properties = {"response": "string", "structured_output": "object"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

# 🧠 Prismatic Prompt Index

This document indexes all LLM system prompts, agent role prompts, and model-specific prompt helpers used across the Prismatic framework.

Use this to:
- Understand the hierarchy of prompts
- Discover specialized configurations for LLMs
- Trace personality prompt logic
- Extend prompt logic for new agents or models

---

## 🔧 System-Level Prompts

| Path | Description |
|------|-------------|
| `global-system.prompt.md` | Master system prompt loaded by default for all agents. Includes role expectations, trait behavior, and fallback strategy. |

---

## 🤖 Model-Specific Prompts

These are loaded **based on the LLM provider** used (e.g., ChatGPT, Claude, etc.)

| Path | Model | Description |
|------|--------|-------------|
| `helpers/chatgpt-agent.prompt.md` | OpenAI GPT-4 / GPT-4o | Baseline instructions for agents using ChatGPT. Assumes trait control, blackboard usage, and society participation. |
| `helpers/chatgpt-agent-extended.prompt.md` | OpenAI (Extended) | Extended system prompt for agents using GPT with introspection, dev tooling, and advanced trait simulation. |
| `helpers/chatgpt-agent-extended-examples.prompt.md` | OpenAI | Usage examples, trait mappings, developer/debugging patterns. Useful for QA and testing. |
| `helpers/claude-agent.prompt.md` | Anthropic Claude 2/3 | Claude-optimized system instructions tailored for role-following, recursive reasoning, and coherence. |

---

## 🧬 Persona-Based Prompts

Each agent persona has a unique `persona.prompt.md` that defines their mental model, core traits, and behavior. These are **not** tied to a specific LLM.

| Persona Folder | Prompt File | Description |
|----------------|-------------|-------------|
| `analytical-researcher/` | `persona.prompt.md` | A cold, structured, knowledge-seeking analyst who prefers evidence and minimal emotion. |
| `curious-child/` | `persona.prompt.md` | Innocent, wildly curious personality with limited logic but deep enthusiasm. |
| `empathetic-coach/` | `persona.prompt.md` | Warm, nurturing, emotionally intelligent — focused on reflection and personal growth. |

> 💡 Use the `.md` files in each folder to see **sample outputs** generated using each `persona.prompt.md`.

---

## 🛠️ How to Use This Index

Developers and agent orchestrators can use this file to:
- Dynamically load prompts into agents
- Apply personality overlays
- Debug prompt misalignment
- Extend the system with new agent archetypes

---

## 📥 Suggestions

To propose a new prompt or persona:
- Fork this structure
- Add your `.prompt.md` in the correct folder
- Link it in this index
- Submit via merge request or internal prompt loader

---

_Stay expressive. Stay structured. Let your traits do the talking._
