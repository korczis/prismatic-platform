+++
title = "Voice"
description = "Legacy prompt from GARDEN prismatic-legacy"
weight = 100

[extra]
category = "general"
prompt_type = "template"
tags = ["authoring", "templates", "voice"]
source = "garden/prismatic-legacy"
source_file = "garden/prismatic-legacy/priv/prompts/authoring/templates/voice.md"
provider = "any"
variables = ["context", "person_name", "user_input"]
complexity = "intermediate"
stability = "stable"
token_estimate = 126
use_cases = ["General AI assistance"]
related_prompts = ["sample-script", "event-template", "gesture-style", "persona-base-template", "persona-author-prompt"]
output_type = "object"
output_properties = {"response": "string", "structured_output": "object"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

# 🎙️ Voice Profile Template

Describe how this persona should sound when rendered through a TTS system.

- **Tone**: <<e.g., sarcastic, warm, clinical, theatrical>>
- **Pitch**: <<e.g., medium, low, variable>>
- **Pacing**: <<e.g., slow, fast, deliberate>>
- **Accent**: <<e.g., American neutral, British RP, Japanese>>  
- **Gender Presentation**: <<e.g., masculine, androgynous, feminine>>
- **Emotional Range**:
  - Default: <<e.g., calm>>
  - Expressive Modes: <<e.g., annoyed, playful, disappointed>>
