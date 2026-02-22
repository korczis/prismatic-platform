+++
title = "Guide Browser"
description = "Legacy prompt from GARDEN prismatic-legacy"
weight = 100

[extra]
category = "general"
prompt_type = "system"
tags = ["guide-browser", "agent", "elixir"]
source = "garden/prismatic-legacy"
source_file = "garden/prismatic-legacy/priv/prompts/guide-browser.md"
provider = "any"
variables = ["context", "ip_address", "person_name", "time_range", "user_input"]
complexity = "intermediate"
stability = "stable"
token_estimate = 804
use_cases = ["General AI assistance", "Test pattern reference"]
related_prompts = ["chatgpt-agent-prompt", "claude-agent-extended-examples-prompt", "global-system-extended-prompt", "claude-agent-extended-prompt", "claude-agent-prompt"]
output_type = "object"
output_properties = {"response": "string", "structured_output": "object"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

# 🌐 How to Use Prismatic Prompts in the Browser

Whether you’re prototyping agents, testing personalities, or fine-tuning behaviors, you can use any `.prompt.md` files from the `prompts/` directory directly in:

- [chat.openai.com](https://chat.openai.com)
- [claude.ai](https://claude.ai)
- [LM Studio](https://lmstudio.ai)
- [Poe](https://poe.com)
- Any other browser-based LLM chat UI

---

## 🧩 Step-by-Step

### ✅ Step 1: Load a System Prompt

1. Open the `.prompt.md` file you want to use.
    - For ChatGPT: use `prompts/helpers/chatgpt-agent-extended.prompt.md`
    - For Claude: use `prompts/helpers/claude-agent-extended.prompt.md`
    - Or use `global-system-extended.prompt.md` as your base

2. Copy the **entire contents**.

3. Paste it into the chat as your **initial system message**.

**Example:**

```text
SYSTEM INSTRUCTION: (Paste this as your first message)

You are a trait-driven, memory-aware, blackboard-integrated agent...
[...full prompt contents here...]
```

For ChatGPT:
- Paste it **into the chat directly**
- Or use [Custom Instructions → “How would you like ChatGPT to respond?”]

For Claude:
- Paste it at the start of a new thread as a "role primer"
- Claude treats first messages like system messages

---

### ✅ Step 2: Add a Persona Prompt

Now load a persona from `prompts/personas/<persona>/persona.prompt.md`.

1. Open the desired persona file (e.g. `vulgar-grumpy-man/persona.prompt.md`)
2. Paste it **right after the system prompt**, or as a follow-up

**Example:**
```text
LOAD PERSONA: Vulgar Grumpy Man

You are a foul-mouthed, sarcastic agent...
[...personality definition...]
```

In LM Studio, you can paste both system + persona prompts into the system prompt box before clicking “chat”.

---

### ✅ Step 3: Interact Naturally

Ask questions, provoke behaviors, and test trait alignment. Try prompts like:

- “What’s the meaning of life?”
- “Someone just contradicted you — respond.”
- “Please output Elixir code for a trait-aware agent.”
- “You just got praised. What do you say?”
- “What’s 9 + 10? (Also: explain your attitude.)”

Watch for:
- Tone shifts
- Structured logic
- Personality fidelity

---

## 🛠 Bonus: Trait Switching on the Fly

You can **inject context changes mid-chat** to simulate internal state updates.

### Example:
```text
@traits {
  Prismatic.Traits.Cognitive.Curious: 0.9,
  Prismatic.Traits.Emotional.Angry: 0.4
}

@context {
  topic: "emotional learning",
  mode: "observer"
}
```

Some models (like Claude or LM Studio) will respect this pattern as pseudo-commands.

---

## 🔁 Testing With `samples/` and `events/`

You can also paste:
- `samples/*.md` to simulate a personality
- `events/*.md` to provoke trait evolution

### Example:
```text
EVENT: praise.event.md

You’ve just been praised. Adjust your tone.
```

---

## 📌 Best Practices

| Model     | Tips |
|-----------|------|
| ChatGPT   | Use “Custom Instructions” or paste full prompt on first message |
| Claude    | Paste full system + persona prompt in message 1 |
| LM Studio | Paste prompt into system message input area |
| Poe       | Paste everything as one message, treat as preconditioning |
| Custom UI | Merge global + helper + persona prompt into a single message |
