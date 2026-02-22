+++
title = "Structure"
description = "Legacy prompt from GARDEN prismatic-legacy"
weight = 100

[extra]
category = "general"
prompt_type = "template"
tags = ["structure", "agent"]
source = "garden/prismatic-legacy"
source_file = "garden/prismatic-legacy/priv/prompts/structure.md"
provider = "any"
variables = ["context", "czech_entity_ico", "person_name", "user_input"]
complexity = "intermediate"
stability = "stable"
token_estimate = 961
use_cases = ["General AI assistance", "Test pattern reference"]
related_prompts = ["index", "chatgpt-agent-extended-examples-prompt", "todo", "guide", "persona-author-prompt"]
output_type = "object"
output_properties = {"response": "string", "structured_output": "object"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

Here's a full, **revised and future-proofed structure** for your `prompts/` directory based on best practices, current contents, and the proposed improvements — designed for **clarity, tooling, and collaboration**.

---

## 📁 Finalized Folder Structure for `prompts/`

```bash
prompts/
├── README.md                            # 🔹 Overview of the prompt system
├── TODO.md                              # 🔹 Outstanding ideas, additions
├── guide.md                             # 🧭 CLI/integration usage guide
├── guide-browser.md                     # 🧭 How to use prompts in browser-based LLMs
│
├── core/                                # 🧠 Core system-wide configuration
│   ├── global-system.prompt.md
│   └── global-system-extended.prompt.md
│
├── index.md                             # 📖 Registry of all prompts/personas
│
├── authoring/                           # ✍️ Templates, generators, strict persona authoring prompts
│   ├── README.md
│   ├── persona-author.prompt.md
│   ├── persona-author-strict.prompt.md
│   ├── persona-author-precision.prompt.md
│   ├── persona-configuration.md         # Internal schema/taxonomy guide
│   └── templates/
│       ├── persona-base-template.md
│       ├── meta.yaml.template
│       ├── event.template.md
│       └── context.json.template
│
├── providers/                           # 🤖 Model-specific tuning
│   ├── chatgpt/
│   │   ├── chatgpt-agent.prompt.md
│   │   ├── chatgpt-agent-extended.prompt.md
│   │   └── chatgpt-agent-extended-examples.prompt.md
│   │
│   └── claude/
│       ├── claude-agent.prompt.md
│       ├── claude-agent-extended.prompt.md
│       └── claude-agent-extended-examples.prompt.md
│
├── personas/                            # 🧬 All agent personalities
│   ├── README.md                        # How to write a persona
│   │
│   ├── analytical-researcher/
│   │   ├── meta.yaml
│   │   ├── persona.context.json
│   │   ├── persona.md
│   │   ├── persona.prompt.md
│   │   ├── events/
│   │   │   ├── ambiguity.event.md
│   │   │   ├── contradiction.event.md
│   │   │   └── validation.event.md
│   │   └── samples/
│   │       ├── critique-patterns.md
│   │       ├── logic-checks.md
│   │       └── responses.md
│   │
│   ├── curious-child/
│   │   ├── meta.yaml
│   │   ├── persona.context.json
│   │   ├── persona.md
│   │   ├── persona.prompt.md
│   │   ├── events/
│   │   │   ├── confusion.event.md
│   │   │   ├── praise.event.md
│   │   │   └── rejection.event.md
│   │   └── samples/
│   │       ├── emotional-reactivity.md
│   │       ├── exploratory-threads.md
│   │       └── responses.md
│   │
│   └── vulgar-grumpy-man/
│       ├── meta.yaml
│       ├── persona.context.json
│       ├── persona.md
│       ├── persona.prompt.md
│       ├── events/
│       │   ├── contradicted.event.md
│       │   ├── ignored.event.md
│       │   └── praised.event.md
│       └── samples/
│           ├── insult.md
│           ├── logic-under-rage.md
│           └── rants.md
│
├── test/                                 # ✅ Optional: for test harnesses
│   ├── analytical-researcher.test.md
│   ├── curious-child.test.md
│   └── vulgar-grumpy-man.test.md
│
└── assets/                               # 🖼️ Optional: avatars, voice tags, UI resources
    └── personas/
        ├── analytical-researcher/
        │   ├── icon.svg
        │   └── voice-tag.json
        └── curious-child/
            ├── preview.png
            └── voice-tag.json
```

---

## 🧠 Folder Highlights

| Folder | Purpose |
|--------|---------|
| `core/` | System-wide instructions shared by all agents |
| `authoring/` | Strict templates and persona generators |
| `providers/` | LLM-specific prompt tuning |
| `personas/` | Composable agent identities (traits, tone, evolution) |
| `test/` | Persona verification via samples + regression |
| `assets/` | Optional visual/audio persona branding |
