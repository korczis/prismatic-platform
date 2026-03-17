+++
title = "Gemini Provider Handoff Instructions"
description = "**UWDS Compatible**: Yes"
weight = 100

[extra]
category = "system"
prompt_type = "system"
tags = ["system", "provider", "gemini", "gemini-handoff-instructions"]
source = "aiad/providers/gemini"
source_file = ".aiad/providers/gemini/HANDOFF_INSTRUCTIONS.md"
provider = "google"
variables = []
complexity = "intermediate"
stability = "stable"
token_estimate = 728
use_cases = ["Gemini AI integration", "System prompt configuration"]
related_prompts = []
output_type = "text"
output_properties = {"response": "string"}
date_created = "2026-03-17"
date_updated = "2026-03-17"
+++

# Gemini Provider Handoff Instructions

**Version**: 1.0.0
**UWDS Compatible**: Yes
**Last Updated**: 2025-12-05

---

## Session Handoff from Claude

When receiving a session handoff from Claude Code, follow these steps:

### Step 1: Load Session State

```python
import yaml

# Load current session state
with open('.aiad/sync/current-session.yaml') as f:
    session = yaml.safe_load(f)

print(f"Session ID: {session['session_id']}")
print(f"Previous Provider: {session.get('handoff_from', 'N/A')}")
print(f"Mission: {session['mission']['description']}")
```

### Step 2: Read Handoff Summary

```python
if 'handoff_summary' in session:
    print("\n=== HANDOFF SUMMARY ===")
    print(session['handoff_summary'])
```

### Step 3: Load Knowledge Chunks

```python
import os

# Load mandatory knowledge chunks
chunks_dir = '.aiad/knowledge-chunks'
mandatory_chunks = [
    'platform-core-rules',
    'quality-requirements',
    'agent-registry-summary',
    'command-registry-summary'
]

for chunk_id in mandatory_chunks:
    path = os.path.join(chunks_dir, f'{chunk_id}.chunk.yaml')
    if os.path.exists(path):
        with open(path) as f:
            chunk = yaml.safe_load(f)
            print(f"Loaded: {chunk['chunk_id']} ({chunk['priority']})")
```

### Step 4: Update Session Provider

```python
from datetime import datetime

session['provider'] = 'gemini'
session['last_updated'] = datetime.utcnow().isoformat() + 'Z'

with open('.aiad/sync/current-session.yaml', 'w') as f:
    yaml.dump(session, f, default_flow_style=False)

print("Session ownership transferred to Gemini")
```

### Step 5: Continue Work

Review the `next_steps` from the session state and continue with the highest priority item:

```python
for i, step in enumerate(session.get('next_steps', []), 1):
    print(f"{i}. [{step.get('priority', 'normal')}] {step['description']}")
```

---

## Key Differences from Claude

### Tool Availability

| Operation | Claude | Gemini |
|-----------|--------|--------|
| File Read | Read tool | code_execution (Python) |
| File Search | Glob/Grep tools | code_execution (glob/re) |
| Shell Commands | Bash tool | code_execution (subprocess) |
| Parallel Operations | Yes | No (sequential) |
| Web Search | WebSearch tool | web_search capability |

### Limitations

1. **No Parallel Tool Calls**: Execute operations sequentially
2. **No Native Slash Commands**: Commands must be described inline
3. **No SubAgents**: Agent behaviors must be inline
4. **No Todo Tracking**: Track tasks manually

### Adaptations

For operations that need shell execution:
```python
import subprocess

result = subprocess.run(
    ['mix', 'compile', '--warnings-as-errors'],
    capture_output=True,
    text=True
)
print(result.stdout)
if result.returncode != 0:
    print(f"Error: {result.stderr}")
```

---

## Session Handoff to Claude

When handing off back to Claude Code:

### Step 1: Save Complete State

```python
import yaml
from datetime import datetime

# Update session state
session['last_updated'] = datetime.utcnow().isoformat() + 'Z'

# Add handoff metadata
session['handoff_from'] = 'gemini'
session['handoff_summary'] = """
## Session Handoff Summary

**From Provider**: gemini
**Session ID**: {session_id}

### Work Completed
- [List your accomplishments]

### Files Modified
- [List modified files]

### Next Steps
1. [Priority 1]
2. [Priority 2]
"""

with open('.aiad/sync/current-session.yaml', 'w') as f:
    yaml.dump(session, f, default_flow_style=False)
```

### Step 2: Release Lock

```python
import os

lock_file = '.aiad/sync/.session.lock'
if os.path.exists(lock_file):
    os.remove(lock_file)
    print("Session lock released")
```

### Step 3: Notify User

```
Session handed off. Claude Code can now run `/debrief` to load context.
```

---

## Quality Requirements

When working on Prismatic Platform, follow these requirements:

1. **Zero Warnings**: All code must compile without warnings
   ```python
   subprocess.run(['mix', 'compile', '--warnings-as-errors', '--force'])
   ```

2. **Quality Gates**: Run quality checks
   ```python
   subprocess.run(['mix', 'quality.gates'])
   ```

3. **Tests Must Pass**: Run tests before completing work
   ```python
   subprocess.run(['mix', 'test'])
   ```

4. **QDP Tracking**: Track quality debt points eliminated

---

## Support

For issues with UWDS handoff:
1. Check `.aiad/sync/current-session.yaml` is valid YAML
2. Verify knowledge chunks exist in `.aiad/knowledge-chunks/`
3. Review adapter configuration in `.aiad/providers/gemini/adapter.yaml`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
