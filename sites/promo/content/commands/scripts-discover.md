+++
title = "/scripts-discover"
weight = 1410
[extra]
category = "Infrastructure"
description = "AI-powered script discovery, parameter completion and intelligent execution"
syntax = "/scripts-discover [options]"
authority = "L2+"
agent = "scripts-infrastructure-supreme"
status = "Production"
usage = "medium"
+++

## Overview

**/scripts-discover** is a production command in the **Infrastructure** category of the Prismatic Platform. It provides AI-powered discovery, documentation, and intelligent execution of shell scripts across the platform's `scripts/` directory and beyond. The command scans script files, extracts their purpose from comments and code analysis, identifies required parameters, suggests default values, and can execute scripts with interactive parameter completion. This transforms a directory of potentially hundreds of undocumented scripts into a navigable, self-documenting toolbox.

This command operates under the **L2+** authority level and is executed by the `scripts-infrastructure-supreme` agent. It is part of the platform's 216-command slash command [registry](@/glossary/registry-otp.md), built on the [AIAD](@/glossary/aiad.md) (Autonomous Intelligence Agent Design) standard. The infrastructure-supreme agent has deep knowledge of shell scripting conventions, environment variable patterns, and the platform's operational procedures.

In a platform with 50+ shell scripts covering deployment, testing, validation, data management, and development utilities, remembering script names, their parameters, and their interactions is a significant cognitive burden. `/scripts-discover` eliminates this burden by providing a searchable, categorized, intelligently documented interface to the entire script ecosystem.

## Architecture

The script discovery system combines static analysis, AI-powered documentation generation, and interactive execution support.

### Discovery Architecture

```
             /scripts-discover
                    |
           Script Scanner
                    |
          +--------+--------+
          |        |        |
       Header   Code      Dependency
       Parser   Analyzer   Resolver
          |        |        |
          +--------+--------+
                   |
           AI Documenter
                   |
          +--------+--------+
          |        |        |
       Purpose   Param    Safety
       Extractor Detector  Analyzer
          |        |        |
          +--------+--------+
                   |
          Interactive Executor
                   |
          +--------+--------+
          |        |        |
       Param    Dry-Run   Execute
       Complete  Preview   Monitor
```

### Script Categories

| Category | Pattern | Examples |
|----------|---------|---------|
| **Deployment** | `deploy-*.sh`, `release-*.sh` | Fly.io deployment, release management |
| **Testing** | `test-*.sh`, `validate-*.sh` | Validation suites, integration tests |
| **Development** | `dev-*.sh`, `setup-*.sh` | Development environment, MCP setup |
| **Data** | `data-*.sh`, `migrate-*.sh` | Data migrations, seed scripts |
| **Quality** | `quality-*.sh`, `check-*.sh` | Quality checks, linting scripts |
| **Infrastructure** | `infra-*.sh`, `docker-*.sh` | Docker builds, infrastructure management |
| **Git** | `git-*.sh` | Git utilities, hooks, tree operations |

## Usage

```bash
# Discover all scripts with descriptions
/scripts-discover

# Search for scripts by keyword
/scripts-discover --search "deploy"

# Show detailed info for specific script
/scripts-discover --info scripts/deploy-dd-data.sh

# Execute script with parameter assistance
/scripts-discover --run scripts/setup-mcp-servers.sh

# List scripts by category
/scripts-discover --category deployment

# Show scripts that need documentation
/scripts-discover --undocumented

# Generate documentation for all scripts
/scripts-discover --generate-docs

# Discover scripts with dependency analysis
/scripts-discover --deps

# Show recently modified scripts
/scripts-discover --recent 7d

# Export script catalog as JSON
/scripts-discover --format json --export ./script-catalog.json
```

### Practical Examples

```bash
# Find all scripts related to database operations
/scripts-discover --search "database OR migrate OR seed"

# Get guided execution of deployment script
/scripts-discover --run scripts/deploy-production.sh --guided

# Discover scripts that depend on specific environment variables
/scripts-discover --env-var GITLAB_TOKEN

# Generate markdown documentation for all scripts
/scripts-discover --generate-docs --output ./docs/scripts/

# Find scripts that have not been run recently
/scripts-discover --unused --since 30d
```

## Options

| Option | Type | Default | Description |
|--------|------|---------|-------------|
| `--search` | `string` | none | Search scripts by keyword or pattern |
| `--info` | `path` | none | Show detailed information for specific script |
| `--run` | `path` | none | Execute script with parameter assistance |
| `--category` | `string` | all | Filter by category |
| `--format` | `enum` | `text` | Output format: `text`, `json`, `markdown` |
| `--export` | `path` | none | Export catalog to file |
| `--undocumented` | `flag` | false | Show only undocumented scripts |
| `--generate-docs` | `flag` | false | Generate documentation for scripts |
| `--deps` | `flag` | false | Include dependency analysis |
| `--recent` | `duration` | all | Filter by modification time |
| `--unused` | `flag` | false | Show scripts not recently executed |
| `--env-var` | `string` | none | Filter by required environment variable |
| `--guided` | `flag` | false | Interactive guided execution mode |
| `--dry-run` | `flag` | false | Show what script would do without executing |
| `--verbose` | `flag` | false | Detailed analysis output |

## Execution Flow

### Phase 1: Script Enumeration

The command scans the `scripts/` directory and other configured locations for executable shell scripts. Each script is identified by its shebang line, file extension, and executable permissions.

### Phase 2: Header Analysis

Script headers are parsed for documentation comments (lines starting with `#`), extracting purpose descriptions, author information, parameter documentation, and usage examples.

### Phase 3: Code Analysis

The script body is analyzed for parameter usage (`$1`, `$2`, `$@`), environment variable references (`$ENV_VAR`), external command dependencies, file system operations, and network calls. This analysis builds a comprehensive profile of what the script does and what it needs.

### Phase 4: AI Documentation

For scripts lacking adequate documentation, the AI documenter generates purpose descriptions, parameter documentation, and safety assessments based on code analysis. Generated documentation is clearly marked as AI-generated.

### Phase 5: Interactive Execution (when --run)

When executing a script, the system presents discovered parameters with descriptions and suggested defaults. The user confirms or modifies each parameter. A dry-run preview shows what the script will do before actual execution.

### Phase 6: Catalog Output

The final catalog is formatted according to the requested format, with scripts organized by category, purpose, and recency. The catalog includes health indicators (documentation quality, last execution, dependency status).

## Integration Points

| Component | Integration Type | Description |
|-----------|-----------------|-------------|
| [/seadf](@/commands/seadf.md) | Framework | Scripts are part of SEADF infrastructure |
| [/ollama](@/commands/ollama.md) | AI Engine | Ollama powers AI documentation generation |
| [Git Trees](@/glossary/git-trees.md) | Infrastructure | Fast script enumeration |
| [Telemetry](@/glossary/telemetry.md) | Monitoring | Script execution tracking |
| [Quality Gates](@/glossary/quality-gates.md) | Enforcement | Script quality standards |
| [GARDEN](@/glossary/garden.md) | Data Source | Legacy scripts from GARDEN repos |

## Best Practices

### Script Documentation

Always add documentation headers to new scripts. While the AI documenter can generate descriptions, human-written documentation is more accurate and trustworthy. Use the standard format with purpose, parameters, and examples.

### Parameter Safety

When using `--run` mode, always review the dry-run output before confirming execution. Scripts may perform irreversible operations (database modifications, deployments) that require careful parameter verification.

### Regular Discovery

Run `/scripts-discover --undocumented` periodically to identify scripts that need documentation. Undocumented scripts become knowledge silos that only their authors can safely operate.

### Catalog Export

Export the script catalog to documentation (`--generate-docs`) as part of the development workflow. This keeps the team's operational knowledge base current.

## Error Handling

| Error Code | Description | Resolution |
|------------|-------------|------------|
| `SCRIPT_NOT_FOUND` | Specified script does not exist | Check path and filename |
| `NOT_EXECUTABLE` | Script lacks execute permissions | Run `chmod +x script.sh` |
| `MISSING_DEPENDENCY` | Script requires unavailable command | Install missing dependency |
| `ENV_VAR_MISSING` | Required environment variable not set | Set the variable or provide as parameter |
| `PARSE_FAILURE` | Cannot parse script structure | Check script for syntax errors |
| `EXECUTION_TIMEOUT` | Script execution exceeded timeout | Investigate script for infinite loops |

## Advanced Usage

### Custom Script Locations

Scan additional directories beyond the default `scripts/`:

```bash
/scripts-discover --scan-dirs "scripts/,devops/,tools/" --verbose
```

### Script Health Dashboard

Generate a health overview of all scripts:

```bash
/scripts-discover --health --format json --export ./script-health.json
```

### Automated Documentation Updates

Integrate script documentation generation into CI:

```bash
/scripts-discover --generate-docs --output ./docs/scripts/ --format markdown
```

## Doctrine Compliance

All commands operate under the **[NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md)** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations. Undocumented scripts are flagged for remediation.
- **NO DOUBTS**: Full investigation before action, evidence-based results. Script analysis is based on actual code examination, not filename guessing.

## Related Commands

- [/seadf](@/commands/seadf.md) - Self-Evolving Autonomous Development Framework control and monitoring
- [/ollama](@/commands/ollama.md) - Local AI Ollama model management, installation and optimization
- [/gardener](@/commands/gardener.md) - [GARDEN](@/glossary/garden.md) legacy knowledge repository management across 116 repos
- [/agents](@/commands/agents.md) - List and manage agent ecosystem with status monitoring
- [/analyze](@/commands/analyze.md) - System architecture analysis with dependency mapping
- [/integrate](@/commands/integrate.md) - Cross-system integration design and implementation
