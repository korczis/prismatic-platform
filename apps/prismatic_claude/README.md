# Prismatic Claude Bridge (MVP)

- Import/Validace/Export `.claude` manifestů
- Překlad do kanonického modelu (AgentSpec/FlowSpec/ToolSpec/Prompt/Policy/Eval/Traits/Modalities)
- Žádná přímá závislost na `Prismatic.*`; integrace přes adaptery později
- Mix tasks:
  - `mix prismatic.claude.validate PATH`
  - `mix prismatic.claude.import PATH > canon.json`
  - `mix prismatic.claude.export OUT_DIR < canon.json`
  - `mix prismatic.claude.merge` (stub)

## Roadmap
- 3-way semantic merge
- Runtime adapter → LLM router
- LiveView UI panel (Import/Validate/Diff/Dry-Run)
- Round-trip fidelity tests