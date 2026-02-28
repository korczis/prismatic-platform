# ADR-0031: Front-end Conventions & Governance (TypeScript + Composition)

**Status**: Accepted  
**Date**: 2024-12-19  
**Deciders**: Architecture Team, Frontend Team  

## Context

The current frontend codebase exhibits several maintainability challenges:

- `assets/js/app.js` serves as both entry point and kitchen sink with mixed responsibilities
- Multiple classes/functions per file make ownership unclear
- Inconsistent composition patterns across modules  
- No systematic governance for architectural changes
- JavaScript lacks type safety for complex interactions

These issues compound as the system grows, making refactoring risky and onboarding difficult.

## Decision

We implement strict frontend conventions enforced through automated gates:

### 1. TypeScript Migration
- Replace `assets/js/app.js` with `assets/js/app.ts` as the sole entry point
- Maintain API compatibility for LiveView hooks and existing integrations
- All new frontend code must be TypeScript (.ts/.tsx files)

### 2. Single Responsibility Files  
- **One module/class per file** (exceptions require waiver ADR)
- Filename must match primary exported symbol (e.g., `DarkModeToggle.ts` exports `DarkModeToggle`)
- Default exports discouraged; prefer named exports for composability

### 3. Composable Design Patterns
- Prefer pure functions and small components over monoliths
- Explicit dependency injection; no hidden coupling across feature boundaries
- Stable interfaces between modules; changes require interface versioning

### 4. Architectural Governance
- Any change affecting frontend architecture requires ADR before merge
- PR template mandates: ADR link, composability checklist, migration delta
- Model-based policy validation for complex changes

## Consequences

### Positive
- **Clear ownership**: Each file has single purpose and owner
- **Easier testing**: Isolated units with explicit dependencies  
- **Predictable imports**: File names match exports
- **Safer refactors**: Type system catches breaking changes
- **Consistent patterns**: Enforced through automation

### Negative  
- **Migration overhead**: Converting existing multi-purpose files
- **More files**: Feature may span multiple small files
- **Learning curve**: Developers must understand composition patterns
- **Process friction**: ADR requirement slows some changes

### Risks
- Developer resistance to "bureaucratic" processes
- CI gates might block legitimate work if poorly configured
- TypeScript compilation adds build complexity

## Guardrails (Enforcement)

### CI Gates
1. **Structure Gate**: Blocks files with >1 primary export; prevents `app.js` reintroduction
2. **Type Gate**: Ensures TypeScript compilation with strict mode
3. **Model Gate**: Validates complex changes against ADR policies using Anthropic

### Process Controls  
- PR template requires: ADR ID, composability checklist, migration note
- CODEOWNERS: `docs/adr/` + `assets/` owned by Architecture + Frontend leads
- Exception handling: Waiver ADRs with expiry dates and auto-reminders

### Static Analysis
- ESLint rules for single-export files
- Import/export naming conventions
- Dependency graph analysis to detect coupling violations

## Migration Plan

### Phase 1: Foundation (Week 1)
- [ ] Rename `app.js → app.ts`; maintain public API stability
- [ ] Add TypeScript strict compilation to CI
- [ ] Deploy PR template and CODEOWNERS

### Phase 2: Decomposition (Weeks 2-4)  
- [ ] Extract `initDarkMode()` → `DarkModeToggle.ts`
- [ ] Extract LiveSocket setup → `LiveSocketConfig.ts`
- [ ] Split `chat_hooks.js` into individual hook files
- [ ] Add composability checklist validation

### Phase 3: Enforcement (Week 5+)
- [ ] Enable structure gates to block violations
- [ ] Deploy model validation for architectural PRs
- [ ] Remove temporary waivers
- [ ] Retrospective and process refinement

## Implementation Notes

### File Organization
```
assets/js/
├── app.ts                 # Entry point only
├── config/
│   └── LiveSocketConfig.ts
├── hooks/
│   ├── ChatHooks.ts
│   └── AutofocusHook.ts
├── ui/
│   └── DarkModeToggle.ts
└── vendor/                # External dependencies
```

### Composability Checklist (PR Template)
- [ ] Single responsibility per file
- [ ] Filename matches primary export  
- [ ] No hidden dependencies
- [ ] Pure functions where possible
- [ ] Interfaces documented for complex interactions

## References

- **ADR-0002**: Project Instructions & Workflow
- **ADR-0007**: Strict Compilation and CI Consistency  
- **ADR-0028**: Mandatory Regression Testing
- Team Frontend Guidelines v2.1

## Monitoring

- **Weekly**: Count files violating single-responsibility rule
- **Monthly**: Review waiver ADRs for patterns requiring standard updates
- **Quarterly**: Developer survey on process friction vs. code quality improvement

---

**Decision Date**: 2024-12-19  
**Review Date**: 2025-03-19 (3 months)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
