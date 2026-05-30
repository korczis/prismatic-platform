# Consistency Alignment Template

> **Specialized Template**: Route consistency alignment with established patterns
> **Parent Template**: route-align.prompt.md
> **Focus**: Pattern standardization, style guide compliance, architectural harmony

## Consistency Context

You are aligning route `{{route}}` with established platform patterns and standards.

**Alignment Goals**:
- **Primary pattern**: {{primary_pattern | default: "auto-detect from similar routes"}}
- **Style guide**: {{style_guide | default: "Prismatic Platform standards"}}
- **Pattern library**: {{pattern_library | default: "auto-detect from codebase"}}
- **Consistency scope**: {{consistency_scope | default: "full stack"}}

**Analysis Depth**:
- **Surface alignment**: {{surface_level | default: "enabled"}} (naming, formatting)
- **Structural alignment**: {{structural_level | default: "enabled"}} (organization, patterns)
- **Behavioral alignment**: {{behavioral_level | default: "enabled"}} (error handling, responses)

## Enhanced Consistency Framework

### Phase 1: Pattern Discovery and Classification
Systematically identify existing patterns in the codebase:

1. **Architectural Patterns**
   - Router organization and grouping
   - Controller/LiveView structure conventions
   - Business logic organization patterns
   - Data access layer patterns

2. **Code Organization Patterns**
   - File and directory naming conventions
   - Module organization strategies
   - Function naming and ordering
   - Documentation patterns

3. **Implementation Patterns**
   - Error handling strategies
   - Parameter validation approaches
   - Response formatting standards
   - Logging and telemetry patterns

4. **Testing Patterns**
   - Test file organization
   - Test naming conventions
   - Setup and fixture patterns
   - Assertion strategies

### Phase 2: Deviation Analysis
Compare target route against discovered patterns:

**Naming Convention Analysis**:
- Module naming consistency
- Function and variable naming patterns
- File and directory naming alignment
- Route path naming conventions

**Structural Pattern Analysis**:
- Function organization and grouping
- Parameter handling consistency
- Return value patterns
- Error propagation strategies

**Documentation Pattern Analysis**:
- Module documentation standards
- Function documentation completeness
- Inline comment patterns
- README and usage examples

### Phase 3: Alignment Strategy Development
Create comprehensive alignment plan:

1. **Critical Alignments** (breaks established contracts)
   - Public API consistency
   - Error response format alignment
   - Security pattern compliance
   - Performance standard adherence

2. **Structural Alignments** (improves maintainability)
   - Code organization improvements
   - Function signature normalization
   - Documentation standardization
   - Test pattern alignment

3. **Style Alignments** (enhances readability)
   - Naming convention fixes
   - Formatting standardization
   - Comment and documentation style
   - Import organization

### Phase 4: Implementation Prioritization
Prioritize changes by impact and effort:

**High Impact, Low Effort** (quick wins):
- Naming convention fixes
- Documentation additions
- Import organization
- Basic formatting alignment

**High Impact, High Effort** (strategic improvements):
- Structural reorganization
- Error handling standardization
- Test pattern migration
- API contract alignment

**Low Impact, Low Effort** (polish items):
- Comment style fixes
- Variable name improvements
- Code formatting tweaks
- Documentation enhancements

## Consistency Quality Gates

### Pattern Compliance Validation
For each identified pattern, validate:
- **Usage consistency**: Applied uniformly across similar contexts
- **Parameter alignment**: Function signatures follow established conventions
- **Return value harmony**: Consistent response formats and structures
- **Error handling unity**: Standard error types and handling strategies

### Style Guide Enforcement
Verify adherence to established standards:
- **Naming conventions**: Variables, functions, modules, files follow rules
- **Code formatting**: Indentation, spacing, line length compliance
- **Documentation standards**: Complete, accurate, following template patterns
- **Import organization**: Consistent ordering and grouping

### Architectural Harmony
Ensure alignment with platform architecture:
- **Layer separation**: Proper boundaries between web, context, and data layers
- **Dependency direction**: No circular dependencies, proper abstraction layers
- **Security integration**: Authentication and authorization applied consistently
- **Observability pattern**: Logging, metrics, and tracing properly integrated

## Template Variables

```yaml
# Pattern context
primary_pattern: "auto-detect from similar routes"
style_guide: "Prismatic Platform standards"
pattern_library: "auto-detect from codebase"
consistency_scope: "full stack" # surface | structural | behavioral | full stack

# Analysis configuration
surface_level: "enabled" # enabled | disabled
structural_level: "enabled" # enabled | disabled  
behavioral_level: "enabled" # enabled | disabled
breaking_changes: "allowed" # forbidden | discouraged | allowed | encouraged

# Quality requirements
pattern_strictness: "strict" # loose | moderate | strict
style_enforcement: "comprehensive" # basic | standard | comprehensive
documentation_requirement: "complete" # minimal | standard | complete

# Execution preferences
change_batch_size: "moderate" # small | moderate | large
validation_level: "thorough" # basic | standard | thorough
rollback_preparation: "complete" # none | basic | complete
```

## Consistency Validation Protocol

### Pre-Alignment Assessment
1. **Pattern inventory**: Document all existing patterns in similar routes
2. **Deviation catalog**: List all inconsistencies with severity assessment
3. **Impact analysis**: Assess risk of alignment changes
4. **Dependency mapping**: Identify affected components and integrations

### Alignment Implementation
1. **Batch organization**: Group related changes for atomic commits
2. **Test preservation**: Ensure all existing tests continue to pass
3. **Documentation updates**: Reflect pattern changes in documentation
4. **Review preparation**: Package changes for thorough code review

### Post-Alignment Validation
1. **Pattern verification**: Confirm all targeted patterns now align
2. **Regression testing**: Run comprehensive test suite
3. **Performance validation**: Ensure no performance degradation
4. **Documentation accuracy**: Verify all documentation reflects changes

## Success Criteria

### Pattern Alignment Success
- ✅ Target route follows all identified core patterns
- ✅ Naming conventions align with codebase standards
- ✅ Code organization matches established structure
- ✅ Documentation follows platform templates

### Quality Preservation
- ✅ All existing functionality preserved
- ✅ Test coverage maintained or improved
- ✅ Performance characteristics unchanged
- ✅ Security properties maintained

### Maintainability Improvement
- ✅ Code is more consistent with platform patterns
- ✅ New team members can understand route more easily
- ✅ Future modifications will be more straightforward
- ✅ Technical debt reduced through standardization

---

**Template Specialization**: Consistency Alignment  
**Quality Level**: Platform pattern compliance  
**Compliance**: Style guide adherence with architectural harmony