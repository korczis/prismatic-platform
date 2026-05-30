# Component Extraction Template

> **Specialized Template**: Route component extraction and reusability optimization
> **Parent Template**: route-align.prompt.md  
> **Focus**: Code duplication elimination, component abstraction, reuse optimization

## Component Extraction Context

You are analyzing route `{{route}}` for component extraction and reuse opportunities.

**Extraction Goals**:
- **Primary focus**: {{extraction_focus | default: "template components"}}
- **Duplication threshold**: {{duplication_threshold | default: "3+ occurrences"}}
- **Extraction scope**: {{extraction_scope | default: "template level"}}
- **Reuse pressure**: {{reuse_pressure | default: "moderate"}}

**Analysis Boundaries**:
- **Code type scope**: {{code_scope | default: "templates and components"}}
- **Abstraction level**: {{abstraction_level | default: "conservative"}}
- **Breaking change tolerance**: {{breaking_changes | default: "minimal"}}

## Enhanced Extraction Framework

### Phase 1: Duplication Discovery
Systematically identify reusable patterns:

1. **Template-Level Duplication**
   - Repeated HTML structures
   - Common form patterns
   - Shared layout elements
   - Duplicate styling patterns

2. **Component-Level Duplication**
   - Similar LiveView components
   - Repeated function components
   - Common JavaScript hooks
   - Shared CSS classes

3. **Logic-Level Duplication**
   - Controller action patterns
   - Context function similarities
   - Parameter validation logic
   - Response formatting patterns

4. **Test-Level Duplication**
   - Similar test setup patterns
   - Repeated assertion logic
   - Common test data factories
   - Shared test utilities

### Phase 2: Extraction Opportunity Assessment
Evaluate each duplication for extraction viability:

**Abstraction Value Analysis**:
- **Frequency of use**: How often is this pattern repeated?
- **Variation complexity**: How much do instances differ?
- **Change coupling**: Do instances change together?
- **Maintenance burden**: Cost of keeping instances separate vs. unified?

**Extraction Feasibility Analysis**:
- **Interface complexity**: How complex would the component interface be?
- **Parameterization needs**: What configuration options are required?
- **Backward compatibility**: Can existing uses be migrated safely?
- **Testing implications**: How does extraction affect test strategy?

### Phase 3: Component Design Strategy
Design extracted components for optimal reusability:

1. **Interface Design Principles**
   - Minimal required parameters
   - Sensible default behaviors
   - Clear configuration options
   - Predictable error handling

2. **Composition Strategies**
   - Slot-based composition for templates
   - Higher-order components for logic
   - Mix-in patterns for shared behavior
   - Decorator patterns for enhancement

3. **Flexibility vs. Simplicity Balance**
   - Start with conservative abstraction
   - Provide escape hatches for special cases
   - Support gradual enhancement
   - Maintain clear separation of concerns

### Phase 4: Migration Strategy Development
Plan safe migration to extracted components:

1. **Incremental Migration Approach**
   - Extract component with existing behavior
   - Migrate one usage at a time
   - Validate each migration step
   - Preserve fallback to original code

2. **Backwards Compatibility Strategy**
   - Maintain existing APIs during transition
   - Provide deprecation warnings
   - Document migration paths
   - Plan eventual cleanup timeline

3. **Testing Strategy Evolution**
   - Test extracted components independently
   - Maintain integration test coverage
   - Update existing tests for new components
   - Add component-specific test suites

## Extraction Quality Gates

### Component Quality Standards
Each extracted component must meet:
- **Single responsibility**: Component has one clear purpose
- **Interface clarity**: Parameters and behavior are well-documented
- **Error handling**: Graceful handling of edge cases and errors
- **Performance**: No significant performance regression from extraction

### Code Quality Preservation
Extraction process must maintain:
- **Functionality**: All existing behavior preserved
- **Test coverage**: Coverage maintained or improved
- **Performance**: Response times and resource usage unchanged
- **Security**: No new vulnerabilities introduced

### Maintainability Improvement
Successful extraction should provide:
- **Reduced duplication**: Clear reduction in repeated code
- **Simplified maintenance**: Easier to update shared behavior
- **Enhanced testability**: Components can be tested in isolation
- **Improved documentation**: Shared components are well-documented

## Template Variables

```yaml
# Extraction context
extraction_focus: "template components" # templates | logic | styles | tests | all
duplication_threshold: "3+ occurrences" # 2+ | 3+ | 4+ | custom
extraction_scope: "template level" # file | module | template | component | cross-cutting
reuse_pressure: "moderate" # low | moderate | high | critical

# Analysis configuration  
code_scope: "templates and components" # templates | logic | styles | tests | all
abstraction_level: "conservative" # minimal | conservative | aggressive | maximum
breaking_changes: "minimal" # forbidden | minimal | acceptable | encouraged

# Quality requirements
interface_complexity: "simple" # minimal | simple | moderate | complex
backward_compatibility: "required" # forbidden | optional | required | strict
testing_requirement: "comprehensive" # basic | standard | comprehensive
documentation_level: "complete" # minimal | standard | complete

# Migration preferences
migration_strategy: "incremental" # big-bang | incremental | parallel
rollback_capability: "required" # none | basic | required | comprehensive
validation_thoroughness: "thorough" # basic | standard | thorough
```

## Component Extraction Protocol

### Pre-Extraction Analysis
1. **Duplication audit**: Map all similar code patterns with variance analysis
2. **Usage context study**: Understand how duplicated code is used
3. **Change history review**: Analyze how instances have evolved over time
4. **Dependency impact**: Assess extraction effects on dependent code

### Extraction Implementation
1. **Component design**: Create minimal viable component interface
2. **Reference implementation**: Build component with comprehensive tests
3. **Migration planning**: Define step-by-step migration approach
4. **Validation strategy**: Plan testing and verification approach

### Post-Extraction Validation
1. **Functionality verification**: Ensure all existing behavior preserved
2. **Performance validation**: Confirm no performance regressions
3. **Maintainability assessment**: Verify improved maintainability
4. **Documentation completeness**: Ensure component is fully documented

## Success Criteria

### Extraction Quality
- ✅ Component has clear, minimal interface
- ✅ All duplication eliminated or significantly reduced
- ✅ Component is properly tested and documented
- ✅ Migration path is safe and well-defined

### System Preservation
- ✅ All existing functionality preserved
- ✅ No performance degradation
- ✅ No security vulnerabilities introduced
- ✅ All tests continue to pass

### Maintainability Gains
- ✅ Shared behavior can be modified in one place
- ✅ New features can leverage extracted components
- ✅ Code complexity reduced through reuse
- ✅ Team velocity improved through shared components

---

**Template Specialization**: Component Extraction and Reuse  
**Quality Level**: Production-ready with backward compatibility  
**Compliance**: DRY principles with maintainability focus