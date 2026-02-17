# Escript Directory - Executable Scripts Collection

This directory contains all executable Elixir scripts (`.exs`) organized by category for better maintainability and discoverability.

## Directory Structure

```
escript/
├── testing/          # Test scripts for various components
│   ├── osint/       # OSINT functionality tests
│   ├── ui/          # UI/UX component tests
│   └── integration/ # Integration and end-to-end tests
├── fixes/           # Quick fix scripts for common issues
├── analysis/        # Performance and data analysis scripts
├── validation/      # Code quality and validation scripts
└── build/           # Build and compilation helper scripts
```

## Categories

### `testing/` - Test Scripts

Scripts for testing various components of the Prismatic Platform.

#### `testing/osint/` - OSINT Tests
- **test_osint_email.exs** - Email investigation workflow testing
- **test_osint_email_form.exs** - Email form submission testing
- **test_osint_email_phoenix.exs** - Phoenix integration for email OSINT
- **test_osint_context.exs** - OSINT context management testing
- **test_osint_flow.exs** - OSINT data flow testing
- **test_czech_registry_investigation.exs** - Czech registry investigation testing
- **test_complete_osint.exs** - Complete OSINT workflow testing
- **test_end_to_end_osint.exs** - End-to-end OSINT integration testing

#### `testing/ui/` - UI Component Tests
- **test_ui_comprehensive.exs** - Comprehensive UI component testing
- **test_landing_update.exs** - Landing page update testing

#### `testing/integration/` - Integration Tests
- **test_email_investigation.exs** - Email investigation integration testing
- **test_prismatic_prompts.exs** - Prompt library integration testing

### `fixes/` - Quick Fix Scripts

Scripts for fixing common issues and performing maintenance tasks.

- **fix_adapter_icons.exs** - Fix adapter icon paths and references
- **simple_fix.exs** - Simple quick fixes for common issues
- **comprehensive_fix.exs** - Comprehensive system fixes

### `analysis/` - Analysis Scripts

Scripts for performance analysis and data investigation.

- **performance_analysis_vasina_pavlik.exs** - Performance analysis for specific use case

### `validation/` - Validation Scripts

Scripts for validating code quality, behaviors, and system state.

- **check_behaviours.exs** - Validate Elixir behaviours implementation

### `build/` - Build Helper Scripts

Scripts that assist with build processes and compilation tasks.

*(Currently empty - build helpers to be added as needed)*

## Usage Guidelines

### Running Scripts

All scripts can be run from the project root using Mix:

```bash
# From project root
mix run escript/testing/osint/test_osint_email.exs

# Or with explicit runtime
elixir --no-halt escript/testing/osint/test_osint_email.exs
```

### Running with Dependencies

Most scripts require the full application environment:

```bash
# Start with full application context
MIX_ENV=dev mix run --no-start escript/testing/osint/test_complete_osint.exs

# Or start applications explicitly
MIX_ENV=dev mix run escript/testing/osint/test_complete_osint.exs
```

### Creating New Scripts

When creating new scripts, follow these guidelines:

1. **Choose the right category** - Place scripts in the appropriate subdirectory
2. **Use descriptive names** - Name should clearly indicate purpose (e.g., `test_*`, `fix_*`, `analyze_*`)
3. **Add documentation header** - Include purpose, usage, and dependencies
4. **Track in git** - Add new scripts to version control

Example script header:

```elixir
# escript/testing/osint/test_new_feature.exs
# Purpose: Test new OSINT feature X
# Usage: mix run escript/testing/osint/test_new_feature.exs
# Dependencies: Requires OSINT application started

Mix.install([])

# Application.ensure_all_started(:prismatic)
# ... script code
```

## Configuration Files (Root Level)

The following `.exs` files remain in the project root as they are configuration files:

- **`.dialyzer_ignore.exs`** - Dialyzer static analysis ignore patterns
- **`mix_helpers.exs`** - Shared Mix configuration helpers for all child apps
- **`mix.exs`** - Main Mix project configuration
- **`.formatter.exs`** - Code formatting configuration

## Migration Notes

All executable scripts were migrated from root to this directory structure on **2025-10-02**.

Original flat structure:
```
/
├── test_osint_email.exs
├── test_ui_comprehensive.exs
├── fix_adapter_icons.exs
└── ... (18 total scripts)
```

New hierarchical structure:
```
escript/
├── testing/osint/          (8 scripts)
├── testing/ui/             (2 scripts)
├── testing/integration/    (2 scripts)
├── fixes/                  (3 scripts)
├── analysis/               (1 script)
└── validation/             (1 script)
```

## Benefits

1. **Better Organization** - Scripts grouped by purpose and functionality
2. **Easy Discovery** - Find scripts quickly by category
3. **Clear Naming** - Consistent naming conventions within categories
4. **Maintainability** - Easier to maintain and update related scripts
5. **Scalability** - Easy to add new categories as project grows

## Future Enhancements

Potential future additions:

- **`deployment/`** - Deployment and migration scripts
- **`monitoring/`** - System monitoring and health check scripts
- **`data/`** - Data import/export and transformation scripts
- **`benchmarks/`** - Performance benchmarking scripts

## Contributing

When adding new scripts:

1. Choose appropriate category or propose new one
2. Follow naming conventions (`test_*.exs`, `fix_*.exs`, `analyze_*.exs`)
3. Add documentation header
4. Update this README if adding new category
5. Commit with descriptive message

## See Also

- [Project Documentation](../CLAUDE.md) - Main project documentation
- [Development Guidelines](../README.md) - Development setup and guidelines

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../docs/ghl/README.md)
