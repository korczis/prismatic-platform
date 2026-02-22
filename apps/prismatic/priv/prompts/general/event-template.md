+++
title = "Event Template"
description = "Legacy prompt from GARDEN prismatic-legacy"
weight = 49

[extra]
category = "general"
prompt_type = "template"
tags = ["authoring", "templates", "event.template"]
source = "garden/prismatic-legacy"
source_file = "garden/prismatic-legacy/priv/prompts/authoring/templates/event.template.md"
provider = "any"
variables = ["context", "person_name", "user_input"]
complexity = "intermediate"
stability = "stable"
token_estimate = 49
use_cases = ["General AI assistance"]
related_prompts = ["sample-script", "persona-base-template", "voice", "gesture-style", "event-05-event"]
output_type = "object"
output_properties = {"response": "string", "structured_output": "object"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

**Event**: <<Event name>>

**Trigger**: <<What causes this?>>

**Effect**:
- Trait <<X>> ↑ +0.1
- Trait <<Y>> ↓ -0.1

**Sample Response**:
<<How the persona would react, using its tone and traits>>
