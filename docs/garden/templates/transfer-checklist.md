# 🌱 Garden Transfer Checklist

**Project**: [Garden project name]
**Feature**: [Specific feature being adopted]
**Transfer Date**: [YYYY-MM-DD]
**Developer**: [Name of developer performing transfer]
**Reviewer**: [Name of architecture reviewer]

## Pre-Implementation Phase

### Documentation and Planning
- [ ] **Capability Sheet Complete**: Feature documented in project capability sheet
- [ ] **Value Assessment**: Business value and strategic fit confirmed
- [ ] **Complexity Analysis**: Technical complexity and effort estimated
- [ ] **License Verification**: License compatibility confirmed and documented
- [ ] **Architecture Review**: Integration approach reviewed and approved

### Contract Design
- [ ] **Behavior/Protocol Defined**: Clean interface boundaries specified
- [ ] **Data Structures Designed**: Input/output types and error handling defined
- [ ] **Adapter Architecture**: Integration layer design completed and reviewed
- [ ] **Test Strategy**: Comprehensive testing approach planned
- [ ] **Documentation Plan**: Documentation structure and requirements defined

### Prerequisites
- [ ] **README Updates**: Relevant README.md files updated to document planned changes
- [ ] **ADR Preparation**: Architecture decision documented or updated
- [ ] **Dependencies Resolved**: All technical dependencies identified and addressed
- [ ] **Environment Setup**: Development environment ready for implementation

## Implementation Phase

### Code Development
- [ ] **Adapter Implementation**: Clean adapter layer implemented (no direct garden imports)
- [ ] **Zero Garden Dependencies**: Confirmed no runtime dependencies on garden code
- [ ] **Contract Compliance**: Implementation follows defined behavior/protocol
- [ ] **Error Handling**: Comprehensive error handling and fault tolerance
- [ ] **OTP Integration**: Proper supervision, lifecycle, and state management

### Testing Requirements
- [ ] **Unit Tests**: Comprehensive unit test coverage for all functionality
- [ ] **Doctests**: Executable documentation examples in moduledoc
- [ ] **Property-Based Tests**: Property tests for critical functionality
- [ ] **Integration Tests**: End-to-end testing of adapter integration
- [ ] **Error Path Testing**: All error conditions tested and validated
- [ ] **Performance Tests**: Performance characteristics verified (if applicable)

### Documentation Requirements
- [ ] **Module Documentation**: Rich `@moduledoc` suitable for LLM agents
- [ ] **Function Documentation**: Complete function docs with examples
- [ ] **Typespecs**: Comprehensive type specifications for all public functions
- [ ] **Usage Examples**: Clear examples of how to use adopted functionality
- [ ] **API Reference**: Complete API documentation for adapted interface

### Quality Validation
- [ ] **Strict Compilation**: `mix compile --strict --all --force --warnings-as-errors` passes
- [ ] **Pre-commit Validation**: `mix precommit` passes without errors or warnings
- [ ] **Code Quality**: Code follows project style and quality standards
- [ ] **Security Review**: Security implications reviewed and addressed
- [ ] **Performance Review**: Performance impact assessed and acceptable

## Post-Implementation Phase

### Integration Validation
- [ ] **CI Pipeline**: All CI checks pass including garden exclusion validation
- [ ] **Documentation Sync**: `just sync-docs` completed successfully
- [ ] **Link Validation**: `just docs --strict` passes with no broken links
- [ ] **ADR Updates**: Architecture decisions updated to reflect adoption
- [ ] **Cross-Reference Integrity**: All documentation references validated

### Compliance and Provenance
- [ ] **Provenance Documentation**: Complete entry in `docs/garden/provenance.md`
- [ ] **Attribution Requirements**: All attribution requirements met
- [ ] **License Compliance**: License terms properly followed and documented
- [ ] **Copyright Notices**: Appropriate copyright and attribution notices added
- [ ] **Export Compliance**: Any export or regulatory requirements addressed

### Review and Approval
- [ ] **Code Review**: Implementation reviewed by qualified team member
- [ ] **Architecture Review**: Integration approach approved by architecture team
- [ ] **Security Review**: Security implications reviewed (if applicable)
- [ ] **Legal Review**: License and compliance aspects reviewed (if required)
- [ ] **Final Approval**: All approvals obtained and documented

## Quality Gate Verification

### Technical Standards
- [ ] **Test Coverage**: Meets or exceeds project coverage thresholds
- [ ] **Documentation Coverage**: All public APIs fully documented
- [ ] **Type Safety**: Complete typespecs with no dynamic typing warnings
- [ ] **Error Handling**: All error paths properly handled and tested
- [ ] **Monitoring**: Appropriate telemetry and logging integrated

### Process Standards
- [ ] **Alpine Methodology**: Transfer followed disciplined small-step approach
- [ ] **Documentation First**: README updates completed before implementation
- [ ] **Garden Isolation**: No runtime dependencies on garden code verified
- [ ] **Contract Boundaries**: Clean separation between adapter and system
- [ ] **Quality Equivalence**: Adopted code meets same standards as native code

### Compliance Standards
- [ ] **License Requirements**: All license terms properly satisfied
- [ ] **Attribution Standards**: Original authors properly credited
- [ ] **Audit Trail**: Complete record of adoption decisions and process
- [ ] **Version Control**: All changes properly committed with descriptive messages
- [ ] **Documentation Integrity**: All cross-references and links validated

## Post-Transfer Monitoring

### Immediate Follow-up (First 30 Days)
- [ ] **Functionality Validation**: Adopted feature working as expected in production
- [ ] **Performance Monitoring**: No performance degradation observed
- [ ] **Error Monitoring**: No unexpected errors or failure modes
- [ ] **User Feedback**: Any user-facing changes well-received
- [ ] **Integration Stability**: No conflicts with existing system components

### Long-term Maintenance
- [ ] **Upstream Monitoring**: Process established for tracking upstream changes
- [ ] **Security Updates**: Process for handling security issues in original project
- [ ] **Maintenance Plan**: Clear ownership and maintenance responsibilities assigned
- [ ] **Deprecation Strategy**: Plan for eventual replacement if needed
- [ ] **Knowledge Transfer**: Team members trained on adopted functionality

## Sign-off

### Developer Certification
**Developer**: [Name]
**Date**: [YYYY-MM-DD]
**Statement**: I certify that all checklist items have been completed and the adopted feature meets all project quality standards.
**Signature**: [Digital signature or approval record]

### Architecture Review
**Reviewer**: [Name]
**Date**: [YYYY-MM-DD]
**Statement**: I have reviewed this transfer and confirm it meets architectural standards and integration requirements.
**Signature**: [Digital signature or approval record]

### Final Approval
**Approver**: [Name and Role]
**Date**: [YYYY-MM-DD]
**Statement**: This garden transfer is approved for production deployment.
**Signature**: [Digital signature or approval record]

## References

- [Garden Project Capability Sheet](../[project]/capability-[feature].md)
- [ADR-0008: Garden Read-Only Legacy Integration](../../adrs/adr-0008-garden-read-only-legacy-integration.md)
- [Project Instructions](../../../PROJECT_INSTRUCTIONS.md) - Garden workflow
- [System Instructions](../../../SYSTEM_INSTRUCTIONS.md) - Garden constraints

---

**This checklist ensures every garden transfer maintains the highest quality standards while providing complete transparency and accountability for all external code adoption.**
