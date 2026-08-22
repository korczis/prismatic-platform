# ADR-0089: Models Directory Architecture

## Status
✅ **Accepted** - December 19, 2024

## Context

The Sig project requires a systematic approach to managing local model assets, configurations, and related tooling. Currently, the project has a `Prismatic-SIG-Modelfile` in the root directory, but lacks a comprehensive structure for:

1. **Model Asset Organization** - Centralized location for all local model configurations
2. **Build and Deployment Scripts** - Automated model building and smoke testing
3. **Evaluation Harnesses** - Systematic model validation and quality assurance
4. **Documentation Integration** - Zola-compatible documentation for model capabilities
5. **Mix Task Integration** - Elixir tooling for model orchestration and management

## Decision

We will implement a comprehensive `models/` directory structure that serves as the single source of truth for all local model assets, following these architectural principles:

### 🏗️ Directory Structure

```
models/                         # NEW: all local model assets live here
├── _index.md                   # Zola section index (docs)
├── README.md                   # Dev-facing overview for the models system
├── .gitignore                  # Ignore model artifacts & local caches
├── scripts/                    # Shell helpers (build, smoke)
│   ├── build.sh
│   └── smoke.sh
├── prismatic-sig/              # Primary Sig model (Ollama)
│   ├── Modelfile               # Ollama Modelfile (Qwen2.5 Coder 7B base)
│   ├── config.toml             # Tunables for runtime invocation
│   ├── README.md               # Model-specific doc
│   ├── prompts/                # Prompt sidecar pack
│   │   ├── SYSTEM_CORE.md
│   │   ├── ALPINE_RULES.md
│   │   ├── SIG_PERSONA.md
│   │   ├── OUTPUT_MODES.md
│   │   ├── UI_UX_CANON.md
│   │   └── ELIXIR_DX.md
│   ├── eval/                   # Eval harness
│   │   ├── eval_prompts.md
│   │   ├── rubric.md
│   │   ├── smoke.sh
│   │   └── contract-check.exs  # Optional: tiny Elixir checker for contract markers
│   └── examples/
│       ├── run-align.sh
│       └── broadway-explanation.md
├── qwen2.5/                    # Example base variants (optional)
│   ├── Modelfile
│   └── README.md
└── lm-studio/                  # LM Studio profile (optional)
    ├── README.md
    └── prismatic-sig.profile.json
```

### 🛠️ Mix Task Integration

```
lib/
└── mix/
    └── tasks/                  # NEW: Mix tasks to orchestrate models
        ├── models.build.ex
        └── models.smoke.ex
```

### 📋 Justfile Integration

The root `Justfile` will be updated with model management commands:

```bash
# Model management commands
models-build target="prismatic-sig":
models-smoke target="prismatic-sig":
models-eval target="prismatic-sig":
models-deploy target environment:
```

## Architecture Principles

### 1. **Centralized Asset Management**
- Single location (`models/`) for all model-related assets
- Consistent directory structure across different model variants
- Version control for configurations and prompt templates

### 2. **Tooling Integration**
- Mix tasks provide Elixir-native model orchestration
- Shell scripts handle platform-specific operations
- Justfile provides unified interface for all model operations

### 3. **Documentation-First Approach**
- Zola-compatible documentation structure
- Model-specific README files with usage examples
- Comprehensive evaluation rubrics and methodologies

### 4. **Evaluation and Quality Assurance**
- Built-in evaluation harnesses for each model
- Smoke testing for rapid validation
- Contract checking for behavioral compliance

### 5. **Multi-Platform Support**
- Ollama integration for local development
- LM Studio profiles for alternative deployment
- Base model variants for experimentation

### 6. **Prompt Engineering**
- Modular prompt templates organized by domain
- Sidecar packs for model-specific customization
- Version-controlled prompt evolution

## Implementation Details

### Model Configuration Format

Each model directory follows this structure:
- `Modelfile` - Ollama model definition
- `config.toml` - Runtime configuration and tunables
- `README.md` - Model-specific documentation
- `prompts/` - Prompt template library
- `eval/` - Evaluation harnesses and rubrics
- `examples/` - Usage examples and demonstrations

### Mix Task Architecture

Following ADR-0009 (dot notation requirement):
- `mix models.build <target>` - Build model from Modelfile
- `mix models.smoke <target>` - Run smoke tests
- `mix models.eval <target>` - Execute evaluation harness
- `mix models.deploy <target> <environment>` - Deploy to target environment

### Documentation Integration

- Zola section index (`_index.md`) for documentation site
- README synchronization following ADR-0006
- Cross-references to relevant ADRs and project documentation

## Consequences

### ✅ Positive

1. **Centralized Management** - Single location for all model assets
2. **Systematic Evaluation** - Built-in quality assurance and validation
3. **Tooling Integration** - Seamless integration with existing development workflow
4. **Documentation Excellence** - Comprehensive documentation following project standards
5. **Multi-Platform Support** - Flexibility across different model deployment platforms
6. **Prompt Engineering** - Systematic approach to prompt development and management

### ⚠️ Considerations

1. **Migration Effort** - Need to migrate existing `Prismatic-SIG-Modelfile` to new structure
2. **Storage Requirements** - Model assets may require significant disk space
3. **Platform Dependencies** - Ollama and LM Studio dependencies need proper management
4. **Evaluation Complexity** - Comprehensive evaluation harnesses require ongoing maintenance

### 🔄 Migration Path

1. Create `models/` directory structure
2. Move `Prismatic-SIG-Modelfile` to `models/prismatic-sig/Modelfile`
3. Implement Mix tasks for model management
4. Update Justfile with model commands
5. Create comprehensive documentation
6. Implement evaluation harnesses

## Compliance Requirements

This ADR implements the following project standards:

- **ADR-0001**: Elixir-first approach with comprehensive documentation
- **ADR-0006**: Documentation synchronization and Justfile integration
- **ADR-0009**: Mix task architecture with mandatory dot notation
- **AGENTS.md**: Agent rules for documentation standards and tooling integration

## Related ADRs

- [ADR-0001](adr-0001-core-system-instructions.md) - Core System Instructions
- [ADR-0006](adr-0006-documentation-synchronization-and-justfile-integration.md) - Documentation and Justfile Integration
- [ADR-0009](adr-0009-mix-task-architecture-dot-notation.md) - Mix Task Architecture

## Commands Specified by This ADR

All agents MUST implement and use these standardized commands:

```bash
# Model Management (MANDATORY dot notation)
mix models.build <target>              # Build model from configuration
mix models.smoke <target>              # Execute smoke tests
mix models.eval <target>               # Run evaluation harness
mix models.deploy <target> <env>       # Deploy to environment
mix models.list                        # List available models
mix models.info <target>               # Display model information

# Justfile Integration (unified interface)
just models-build <target>             # Build specified model
just models-smoke <target>             # Smoke test model
just models-eval <target>              # Evaluate model performance
just models-deploy <target> <env>      # Deploy model to environment
```

## Metadata

- **Tags**: architecture, models, tooling, documentation, mix-tasks
- **Impact Level**: High - Introduces new architectural component
- **Dependencies**: ADR-0001, ADR-0006, ADR-0009
- **Implementation Status**: Ready for implementation
- **Review Date**: December 2025

---

**Decision Date**: December 19, 2024
**Decision Makers**: Tomas Korcak
**Consulted**: N/A
**Informed**: Development team, LLM agents

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
