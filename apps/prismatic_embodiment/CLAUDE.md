# CLAUDE.md - PrismaticEmbodiment

## Overview

Community Embodiment Layer providing persistent presence analysis, reputation accumulation tracking, and implicit trust building analysis for OSINT and social intelligence applications. Deliberately limited to read-only analysis -- no persistent identity, no autonomous posting.

**Status**: Active
**Architecture**: Elixir/OTP

## Key Modules

- `PrismaticEmbodiment` - Main facade: community entry, presence, reputation, trust analysis
- `PrismaticEmbodiment.Community` - Community context loading and management
- `PrismaticEmbodiment.Presence` - Activity pattern and engagement level analysis
- `PrismaticEmbodiment.Reputation` - Reputation metric tracking and scoring
- `PrismaticEmbodiment.LanguageAdapter` - Community-specific terminology and style analysis
- `PrismaticEmbodiment.Ontology` - Community concept and value system extraction

## Safety Constraints

- No persistent identity storage across sessions
- No autonomous posting or interaction capabilities
- All operations are read-only analysis
- Audit logging for all operations

## Usage

```elixir
{:ok, context} = PrismaticEmbodiment.enter_community("tech_forum", %{platform: :discourse})
{:ok, presence} = PrismaticEmbodiment.build_presence(context, %{timeframe: :week})
{:ok, reputation} = PrismaticEmbodiment.accumulate_reputation(context, "user123", %{})
{:ok, trust} = PrismaticEmbodiment.analyze_trust(context)
{:ok, ontology} = PrismaticEmbodiment.extract_ontology(context, %{depth: :medium})
```

## Dependencies

- `prismatic_core`, `prismatic_dark`, `prismatic_blackboard`, `prismatic_traits`, `prismatic_agents`

## Testing

```bash
mix test --app prismatic_embodiment
```

## Related

- [Main Project](../../CLAUDE.md)
- [Prismatic Dark](../prismatic_dark/CLAUDE.md)
- [Prismatic Agents](../prismatic_agents/CLAUDE.md)
