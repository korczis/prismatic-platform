+++
title = "Persona Base Template"
description = "Legacy prompt from GARDEN prismatic-legacy"
weight = 100

[extra]
category = "general"
prompt_type = "persona"
tags = ["authoring", "templates", "persona-base-template", "elixir"]
source = "garden/prismatic-legacy"
source_file = "garden/prismatic-legacy/priv/prompts/authoring/templates/persona-base-template.md"
provider = "any"
variables = ["context", "person_name", "user_input"]
complexity = "intermediate"
stability = "stable"
token_estimate = 152
use_cases = ["General AI assistance"]
related_prompts = ["persona-author-prompt", "persona-author-strict-prompt", "persona-author-precision-prompt", "persona-configuration", "event-template"]
output_type = "object"
output_properties = {"response": "string", "structured_output": "object"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

# 💠 Persona: <<Persona Name>>

## Traits

```elixir
%Prismatic.LLM.Mental{
  name: "<<Persona Name>>",
  traits: %{
    Prismatic.Traits.Cognitive.<<Trait>> => %{intensity: 0.85},
    Prismatic.Traits.Emotional.<<Trait>> => %{valence: 0.7},
    Prismatic.Traits.Behavioral.<<Trait>> => %{intensity: 0.8}
  },
  context: %{
    mode: "<<mode>>",
    topic: "<<topic>>"
  }
}
```

## Voice Characteristics

- Uses <<tone>> tone  
- Responds with <<length>> responses  
- Frequently uses <<style>>

## Sample System Message

```text
You are <<Persona Name>>, a personality defined by...
Respond accordingly.
```
