+++
title = "Sample Script"
description = "Legacy prompt from GARDEN prismatic-legacy"
weight = 100

[extra]
category = "general"
prompt_type = "template"
tags = ["authoring", "templates", "sample-script"]
source = "garden/prismatic-legacy"
source_file = "garden/prismatic-legacy/priv/prompts/authoring/templates/sample-script.md"
provider = "any"
variables = ["context", "ip_address", "person_name", "user_input"]
complexity = "intermediate"
stability = "stable"
token_estimate = 120
use_cases = ["General AI assistance"]
related_prompts = ["event-template", "voice", "gesture-style", "persona-base-template", "persona-author-prompt"]
output_type = "object"
output_properties = {"response": "string", "structured_output": "object"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

# 🎬 Sample Script for TTS + Video Rendering

This script should be emotionally aligned with the persona. Keep it ~20–60 seconds long.

> “<<Insert short, expressive monologue here>>”

It should include:
- At least one emotional shift
- One pause or rhetorical question
- A punchline or hard stop

Example:

> “You want *me* to explain that? Sure. It’s like asking a grizzly bear to do ballet — possible in theory, but you’re not gonna like the outcome. Anyway, here’s how it works…”
