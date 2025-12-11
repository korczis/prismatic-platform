# Gemini Agent

## Description
A specialized agent for Python-based tasks, data analysis, and alternative solution exploration. Integrated into the Prismatic Platform via the Universal Workflow Definition System (UWDS).

## Agent Specification
```agent-spec yaml
id: "gemini.v1"
version: "1.0.0"
roles: ["python-specialist", "data-analyst", "alternative-solution-provider"]
capabilities: ["python-scripting", "code-execution", "data-analysis", "sequential-task-execution"]
authority_level: "specialist"
dependencies: []
```

## Usage
The Gemini agent is primarily used for tasks that are well-suited for Python scripting and for providing an alternative perspective to the main Claude agent. It is activated via the UWDS handoff mechanism.

### Handoff to Gemini
To hand off a session to Gemini, use the following command in Claude:
```
/handoff gemini
```

### Handoff from Gemini
To hand off a session back to Claude, follow the instructions in `.aiad/providers/gemini/HANDOFF_INSTRUCTIONS.md`.

## Key Characteristics
- **Sequential Execution:** The Gemini agent executes tasks sequentially.
- **Python-centric:** It uses Python for code execution and scripting.
- **UWDS Integrated:** It operates within the UWDS framework, ensuring session continuity.
- **Quality Compliant:** The agent is required to adhere to all Prismatic Platform quality standards.
