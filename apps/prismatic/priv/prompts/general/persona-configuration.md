+++
title = "Persona Configuration"
description = "Legacy prompt from GARDEN prismatic-legacy"
weight = 45

[extra]
category = "general"
prompt_type = "persona"
tags = ["authoring", "persona-configuration"]
source = "garden/prismatic-legacy"
source_file = "garden/prismatic-legacy/priv/prompts/authoring/persona-configuration.md"
provider = "any"
variables = ["context", "person_name", "user_input"]
complexity = "intermediate"
stability = "stable"
token_estimate = 45
use_cases = ["General AI assistance"]
related_prompts = ["persona-author-prompt", "persona-author-strict-prompt", "persona-base-template", "persona-author-precision-prompt", "persona"]
output_type = "object"
output_properties = {"response": "string", "structured_output": "object"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

```
Persona name: [string]  
Summary: [brief personality summary — 1–2 lines]  
Primary traits: [optional — 3–5 traits]  
Use case: [optional — how or where the persona is used]
```
