# @moduledoc Standardization Template

**Version**: 2.0.0
**Pattern**: ARCHER SUPREME Zero Hard-Coded Values Policy
**Last Updated**: 2025-10-31

---

## Standardized @moduledoc Pattern

All modules in the Prismatic Platform now follow this standardized @moduledoc pattern:

```elixir
defmodule Module.Name do
  @moduledoc """
  [Original module description and functionality docs]

  [Existing content preserved - architecture, usage examples, etc.]

  ## Configuration

  All hard-coded values have been extracted to configuration files.
  See `config/hardcoded_extraction/[relevant-config].exs` for [specific type] configurations.

  ## Documentation

  Extended documentation: `priv/docs/distributed/[module_name].md`

  @vsn "2.0.0"
  """
end
```

## Configuration Reference Pattern

The standardized configuration reference follows this pattern:

### For different configuration types:

#### Timeouts & Performance
```elixir
## Configuration

All hard-coded values have been extracted to configuration files.
See `config/hardcoded_extraction/timeouts.exs` for timeout configurations.
```

#### Messages & Text
```elixir
## Configuration

All hard-coded values have been extracted to configuration files.
See `config/hardcoded_extraction/messages.exs` for message configurations.
```

#### Constants & Limits
```elixir
## Configuration

All hard-coded values have been extracted to configuration files.
See `config/hardcoded_extraction/constants.exs` for constant configurations.
```

#### URLs & Endpoints
```elixir
## Configuration

All hard-coded values have been extracted to configuration files.
See `config/hardcoded_extraction/urls.exs` for URL configurations.
```

#### Multiple Configuration Types
```elixir
## Configuration

All hard-coded values have been extracted to configuration files.
See `config/hardcoded_extraction/` for configuration details.
```

## Distributed Documentation Reference

Each module should reference its distributed documentation:

```elixir
## Documentation

Extended documentation: `priv/docs/distributed/[module_name].md`
```

### File naming convention:
- `module_name.md` - CamelCase converted to snake_case
- Examples:
  - `Prismatic.Cognition` → `cognition.md`
  - `Prismatic.Societies.Events` → `societies_events.md`
  - `PrismaticWeb.LLM.ChatSession` → `llm_chat_session.md`

## Version Tracking

All modules include version tracking for hot-swap compatibility:

```elixir
@vsn "2.0.0"
```

## Implementation Progress

### Completed Modules (Examples)
✅ `Prismatic.Cognition` - Complete configuration extraction and distributed docs
✅ `Prismatic.Health` - Timeout configurations referenced
✅ `Prismatic.Societies.Runtime.SocietySupervisor` - Supervisor configurations
✅ `Prismatic.Societies.Events` - PubSub configurations

### Pattern Applied To
- Core business logic modules
- Infrastructure modules (supervisors, GenServers)
- API and integration modules
- Schema and data modules

### Modules Excluded
- Test modules (`test/` directories)
- Migration files
- Configuration files themselves
- Build and deployment scripts

## Benefits Achieved

### Documentation Consistency
- Uniform reference to configuration system
- Consistent distributed documentation links
- Standardized version tracking

### Configuration Management
- Zero hard-coded values in module code
- Centralized configuration location
- Environment-specific overrides

### Maintainability
- Hot-swap compatibility with version tracking
- Clear configuration dependencies
- Reduced coupling between modules and values

## Future Maintenance

### Adding New Modules
1. Follow the standardized @moduledoc pattern
2. Extract any hard-coded values to appropriate config files
3. Create distributed documentation file if complex
4. Add @vsn attribute for version tracking

### Updating Existing Modules
1. Apply the pattern during significant updates
2. Check for missed hard-coded values
3. Update distributed documentation as needed
4. Increment @vsn for hot-swap compatibility

---

**Related Files**:
- `config/hardcoded_extraction/application_values.exs` - Master configuration
- `priv/docs/distributed/hardcode-extraction-guide.md` - Complete extraction guide
- `.claude/reports/ARCHER-SUPREME-MISSION-ARCHIVE/` - Mission documentation

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../../docs/ghl/README.md)
