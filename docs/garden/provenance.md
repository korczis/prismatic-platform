# 🌱 Garden Provenance Log

This document maintains a comprehensive record of all features, code, and concepts adopted from garden projects. It serves as the authoritative source for attribution, licensing compliance, and adoption decision tracking.

## Purpose

- **Attribution**: Provide complete credit to original authors and projects
- **Licensing Compliance**: Track license compatibility and requirements
- **Decision History**: Document why features were adopted and how they were integrated
- **Quality Assurance**: Ensure all adoptions meet project standards
- **Audit Trail**: Enable comprehensive review of external code integration

## Adoption Record Format

Each adoption entry must include:

- **Source Project**: Garden project name and repository details
- **Original Author(s)**: Complete attribution information
- **License**: Original license and compatibility status
- **Feature Adopted**: Specific functionality transferred
- **Adoption Date**: When the feature was integrated
- **Adapter Location**: Where the integration code lives in our codebase
- **ADR Reference**: Architecture decision record documenting the adoption
- **Quality Gates**: Validation status and metrics
- **Provenance Chain**: Any prior adoptions or influences

## Current Adoptions

### Agent Protocol System from Prismatic

**Source Information:**

- **Project**: Prismatic (Original)
- **Repository**: Internal garden project (sig/garden/prismatic/)
- **Commit**: Current garden state
- **Original Author(s)**: korczis (Tomas Korcak)
- **License**: MIT License (fully compatible)

**Adoption Details:**

- **Feature Description**: Core agent behavior protocol with message processing, state management, configuration updates, and serialization support
- **Adoption Date**: 2024-12-19
- **Adopting Developer**: AI Agent (Claude-3.5-Sonnet)
- **Integration Location**: `lib/sig/agents/protocol.ex`, `lib/sig/agents/README.md`
- **ADR Reference**: ADR-0008: Garden Read-Only Legacy Integration

**Quality Validation:**

- **Tests**: Comprehensive test suite with protocol validation, lifecycle testing, and integration scenarios
- **Documentation**: Complete `@moduledoc` with 380+ lines, full typespecs, usage examples
- **Code Review**: Architecture compliance validated
- **CI Status**: ✅ Compiles successfully with strict warnings-as-errors

**Technical Details:**

- **Original API**: `Prismatic.Agent.Protocol` with 4 required callbacks
- **Adapter Design**: Direct protocol adoption with Sig-specific enhancements
- **Changes Made**: Enhanced documentation, telemetry integration, type safety improvements
- **Performance Impact**: Zero runtime overhead (compile-time protocol)

**Legal and Compliance:**

- **License Requirements**: MIT attribution provided in module documentation
- **Attribution Display**: Garden provenance documented in README and module comments
- **Compatibility Verification**: ✅ MIT license fully compatible
- **Export Restrictions**: None

**Decision Rationale:**

- **Business Value**: Foundational architecture for Sig's cognitive modeling system
- **Technical Merit**: Production-tested patterns with comprehensive error handling
- **Alternatives Considered**: Build from scratch (rejected due to proven quality)
- **Risk Assessment**: Low risk - same author, MIT license, comprehensive testing

**Maintenance Notes:**

- **Update Strategy**: Monitor garden changes for architectural improvements
- **Deprecation Plan**: Long-term core component, no deprecation planned
- **Dependencies**: None - self-contained protocol definition

---

### LLM Backend System from Prismatic

**Source Information:**

- **Project**: Prismatic (Original)
- **Repository**: Internal garden project (sig/garden/prismatic/)
- **Commit**: Current garden state
- **Original Author(s)**: korczis (Tomas Korcak)
- **License**: MIT License (fully compatible)

**Adoption Details:**

- **Feature Description**: Complete LLM integration system with provider abstraction, fault tolerance, circuit breakers, retry logic, and comprehensive error handling
- **Adoption Date**: 2024-12-19
- **Adopting Developer**: AI Agent (Claude-3.5-Sonnet)
- **Integration Location**: `lib/sig/llm/protocol.ex`, `lib/sig/llm/backend.ex`, `lib/sig/llm/backend/`, `lib/sig/llm/impl/test_backend.ex`, `lib/sig/llm/README.md`
- **ADR Reference**: ADR-0008: Garden Read-Only Legacy Integration

**Quality Validation:**

- **Tests**: Comprehensive test suite with protocol validation, error simulation, integration tests
- **Documentation**: Complete module documentation (2100+ lines total), full typespecs, extensive examples
- **Code Review**: Architecture compliance validated
- **CI Status**: ✅ Compiles successfully with strict warnings-as-errors

**Technical Details:**

- **Original API**: `Prismatic.LLM.Backend` with unified provider interface
- **Adapter Design**: Protocol-driven architecture with factory pattern and fault tolerance
- **Changes Made**: Enhanced Sig integration, updated Logger calls, comprehensive type safety
- **Performance Impact**: Built-in circuit breaker and retry logic for reliability

**Legal and Compliance:**

- **License Requirements**: MIT attribution provided in module documentation
- **Attribution Display**: Garden provenance documented in README and module comments
- **Compatibility Verification**: ✅ MIT license fully compatible
- **Export Restrictions**: None

**Decision Rationale:**

- **Business Value**: Essential LLM integration for cognitive modeling workflows
- **Technical Merit**: Production-ready fault tolerance and comprehensive provider support
- **Alternatives Considered**: Existing libraries (rejected for insufficient fault tolerance)
- **Risk Assessment**: Low risk - proven patterns with comprehensive error handling

**Maintenance Notes:**

- **Update Strategy**: Monitor for new provider integrations and fault tolerance improvements
- **Deprecation Plan**: Core infrastructure component, no deprecation planned
- **Dependencies**: Requires telemetry library for observability

**Components Transferred:**

- **Core Protocol**: `Sig.LLM.Protocol` with 6 callback requirements
- **Backend Factory**: `Sig.LLM.Backend` with provider abstraction
- **Circuit Breaker**: `Sig.LLM.Backend.CircuitBreaker` with 3-state protection
- **Retry Logic**: `Sig.LLM.Backend.RetryLogic` with exponential backoff
- **Test Backend**: `Sig.LLM.Impl.TestBackend` with comprehensive simulation capabilities

**Verification Status**: ✅ All core components successfully transferred and validated

## Adoption Template

```markdown
### [Feature Name] from [Project Name]

**Source Information:**

- **Project**: [Project Name]
- **Repository**: [URL]
- **Commit**: [Specific commit hash]
- **Original Author(s)**: [Names and contact information]
- **License**: [License type and compatibility status]

**Adoption Details:**

- **Feature Description**: [What functionality was adopted]
- **Adoption Date**: [YYYY-MM-DD]
- **Adopting Developer**: [Name]
- **Integration Location**: [Path to adapter/implementation in our codebase]
- **ADR Reference**: [ADR-XXXX: Title]

**Quality Validation:**

- **Tests**: [Coverage percentage, test types implemented]
- **Documentation**: [Moduledoc, typespecs, examples completion status]
- **Code Review**: [Reviewer name and approval date]
- **CI Status**: [All quality gates passed confirmation]

**Technical Details:**

- **Original API**: [Brief description of original interface]
- **Adapter Design**: [How the integration was structured]
- **Changes Made**: [Any modifications from original implementation]
- **Performance Impact**: [Benchmarks or performance notes]

**Legal and Compliance:**

- **License Requirements**: [Any attribution or notice requirements]
- **Attribution Display**: [Where and how attribution is provided]
- **Compatibility Verification**: [Legal review confirmation]
- **Export Restrictions**: [Any relevant compliance considerations]

**Decision Rationale:**

- **Business Value**: [Why this feature was worth adopting]
- **Technical Merit**: [Quality and architectural fit assessment]
- **Alternatives Considered**: [Other options and why they were rejected]
- **Risk Assessment**: [Potential risks and mitigation strategies]

**Maintenance Notes:**

- **Update Strategy**: [How to handle upstream changes]
- **Deprecation Plan**: [If/when this adoption might be replaced]
- **Dependencies**: [Any ongoing relationships with source project]
```

## License Compatibility Matrix

| Source License | Compatibility      | Requirements          | Notes                                   |
| -------------- | ------------------ | --------------------- | --------------------------------------- |
| MIT            | ✅ Compatible      | Attribution required  | Standard attribution in code comments   |
| Apache 2.0     | ✅ Compatible      | Attribution + Notice  | Include NOTICE file, preserve copyright |
| BSD-3-Clause   | ✅ Compatible      | Attribution required  | Copyright notice in documentation       |
| GPL v2/v3      | ⚠️ Review Required | Copyleft implications | Requires legal review for each case     |
| Proprietary    | ❌ Restricted      | Permission required   | Explicit authorization needed           |

## Quality Gate Requirements

All garden adoptions must pass identical validation as native development:

### Technical Validation

- [ ] Comprehensive test suite (unit, doctest, property-based)
- [ ] Full documentation (`@moduledoc`, typespecs, examples)
- [ ] Error handling and fault tolerance
- [ ] Telemetry and monitoring integration
- [ ] OTP compliance and supervision integration

### Process Validation

- [ ] Contract-first design with clean behavior/protocol
- [ ] Adapter pattern implementation (no direct garden imports)
- [ ] README.md synchronization completed
- [ ] ADR documentation updated
- [ ] Code review completed by architecture team

### Compliance Validation

- [ ] License compatibility verified
- [ ] Attribution requirements met
- [ ] Provenance documentation complete
- [ ] CI exclusion rules maintained
- [ ] Security review completed (if applicable)

## Review and Maintenance

### Quarterly Review Process

1. **Attribution Verification**: Ensure all attributions remain accurate and complete
2. **License Compliance**: Verify ongoing compliance with all license requirements
3. **Quality Assessment**: Review adopted features for continued quality and relevance
4. **Upstream Monitoring**: Check for important updates or security issues in source projects
5. **Documentation Updates**: Ensure provenance documentation remains current and accurate

### Annual Audit Requirements

- Complete review of all garden adoptions and their continued value
- Legal compliance audit for all licensing and attribution requirements
- Technical debt assessment for adopted features
- Strategic review of garden project relevance and maintenance needs

## Compliance Contacts

- **Legal Review**: [Contact for license and compliance questions]
- **Security Review**: [Contact for security assessment requirements]
- **Architecture Review**: [Contact for technical integration approval]

## References

- [ADR-0008: Garden Read-Only Legacy Integration](../adrs/adr-0008-garden-read-only-legacy-integration.md)
- [Garden Directory](../../garden/README.md)
- [Project Instructions](../../PROJECT_INSTRUCTIONS.md) - Garden workflow
- [System Instructions](../../SYSTEM_INSTRUCTIONS.md) - Garden constraints

---

**This provenance log ensures complete transparency, legal compliance, and quality assurance for all garden adoptions while maintaining the attribution and respect due to the original creators of valuable software.**
