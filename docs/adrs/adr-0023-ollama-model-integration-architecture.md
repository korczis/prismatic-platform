# ADR-0023: Ollama Model Integration Architecture

**Date:** 2025-01-09  
**Status:** Accepted  
**Context:** Prismatic System Architecture Enhancement  

## Context

The Prismatic system requires local LLM model management capabilities that integrate seamlessly with the multi-agent cognitive architecture. Currently, there's no standardized approach for managing, versioning, and deploying local models within the Prismatic ecosystem.

## Decision

We will establish a dedicated `models/` directory at the project root with comprehensive Ollama integration architecture:

### 1. Models Directory Structure
```
models/
├── _index.md              # Zola section index
├── README.md              # Developer overview
├── .gitignore             # Model artifacts exclusion
├── scripts/               # Automation utilities
│   ├── build.sh
│   └── smoke.sh
├── prismatic-sig/         # Primary Sig model
│   ├── Modelfile          # Ollama configuration
│   ├── config.toml        # Runtime parameters
│   ├── README.md          # Model documentation
│   ├── prompts/           # Prompt sidecar pack
│   ├── eval/              # Evaluation harness
│   └── examples/          # Usage examples
└── qwen2.5/              # Base model variants
    ├── Modelfile
    └── README.md
```

### 2. Prismatic-SIG Model Architecture
- **Base Model:** `qwen2.5-coder:7b` for optimal performance/latency balance
- **System Prompt:** Embedded Sig persona with Alpine workflow contracts
- **Parameters:** Optimized for architectural guidance (`temperature: 0.45`, `top_p: 0.9`)
- **Stop Tokens:** Specialized for contract sections (`<|section:end|>`, `<|prismatic|>`)
- **Non-Fabrication Guards:** Built-in refusal templates for protected namespaces

### 3. Prompt Sidecar System
Modular prompt architecture with dedicated files:
- `SYSTEM_CORE.md` - Non-negotiable constraints
- `ALPINE_RULES.md` - Workflow commands and contracts
- `SIG_PERSONA.md` - Personality and interaction style
- `OUTPUT_MODES.md` - Response format specifications
- `UI_UX_CANON.md` - Design system standards
- `ELIXIR_DX.md` - Development experience contracts

### 4. Evaluation & Quality Assurance
- **Canonical Prompts:** 10 standardized test scenarios
- **Rubric System:** 5-point compliance scoring (non-fabrication, Alpine adherence, etc.)
- **Smoke Tests:** Automated validation pipeline
- **Contract Checking:** Elixir-based validation for response markers

### 5. Automation & Tooling Integration
- **Mix Tasks:** `mix models.build <name>`, `mix models.smoke <name>`
- **Justfile Integration:** `just model-build`, `just model-smoke`, `just model-ci`
- **Shell Scripts:** `models/scripts/build.sh`, `models/scripts/smoke.sh`
- **CI/CD Integration:** Optional GitLab pipeline stages for model validation

### 6. Documentation Integration
- **Zola Compliance:** `_index.md` with proper TOML frontmatter
- **Cross-References:** Integration with existing documentation tree
- **Standards Alignment:** TOML headers following `DOCUMENTATION_STANDARDS.md`

## Implementation

### Phase 1: Foundation
1. Create `models/` directory structure
2. Implement `prismatic-sig/Modelfile` with Sig constraints
3. Add basic automation scripts
4. Document model architecture

### Phase 2: Tooling
1. Implement Mix tasks for model management
2. Add Justfile integration
3. Create evaluation harness
4. Set up CI/CD integration

### Phase 3: Enhancement
1. Add alternative model variants
2. Expand prompt sidecar system
3. Enhance evaluation metrics
4. Optimize for production deployment

## Consequences

### Positive
- **Centralized Model Management:** All model assets under version control
- **Standardized Architecture:** Consistent approach across model variants
- **Quality Assurance:** Built-in evaluation and validation pipelines
- **Developer Experience:** Integrated tooling with existing workflow
- **Documentation Compliance:** Follows established Zola/ADR patterns
- **Non-Fabrication Safety:** Built-in guards for protected namespaces
- **Alpine Workflow Integration:** Models enforce established development practices

### Negative
- **Storage Requirements:** Model artifacts and evaluation outputs
- **Build Complexity:** Additional CI/CD stages for model validation
- **Dependency Management:** Requires Ollama binary on build/runtime systems
- **Maintenance Overhead:** Keeping models synchronized with evolving standards

### Risks & Mitigations
- **Model Drift:** Use versioned Modelfiles and automated validation
- **Performance Variance:** Provide multiple base model options (7B/14B)
- **Context Limitations:** Use Blackboard for extended state management
- **Integration Complexity:** Phase implementation with thorough testing

## Alternatives Considered

1. **External Model Registry:** Rejected due to version control and reproducibility concerns
2. **Embedded Models in `priv/`:** Rejected due to mixing concerns with application assets
3. **Documentation-Only Approach:** Rejected as it separates docs from actual Modelfiles
4. **Per-Application Models:** Rejected due to fragmentation and maintenance complexity

## Implementation Commands

```bash
# Create models directory structure
mkdir -p models/{scripts,prismatic-sig/{prompts,eval,examples}}

# Build and test model
ollama create prismatic-sig -f models/prismatic-sig/Modelfile
just model-smoke prismatic-sig

# Integration with existing tooling
mix models.build prismatic-sig
mix models.smoke prismatic-sig
```

## Related ADRs

- **ADR-0001:** Core System Instructions (non-fabrication requirements)
- **ADR-0002:** Project Workflow (Alpine methodology integration)
- **ADR-0009:** Mix Tasks Dot Notation (tooling consistency)

## Compliance

This ADR follows established architectural patterns:
- **Alpine Workflow:** Incremental, safe implementation phases
- **Documentation Standards:** Zola integration with proper metadata
- **Quality Gates:** Validation at multiple levels (smoke tests, CI/CD, manual review)
- **Non-Fabrication:** Built into model system prompts and evaluation criteria

---

**Decision Maker:** Prismatic Architecture Team  
**Implementation Owner:** Development Team  
**Review Date:** 2025-02-09  
**Dependencies:** Ollama binary, existing Mix task infrastructure

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
