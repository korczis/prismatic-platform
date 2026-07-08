# Architecture Refactor Template

> **Specialized Template**: Large-scale architectural refactoring for route systems
> **Parent Template**: route-align.prompt.md
> **Focus**: Structural redesign, performance optimization, scalability improvements

## Architecture Refactor Context

You are refactoring the architecture for route `{{route}}` to achieve specific architectural goals.

**Refactor Goals**:
- **Target architecture**: {{target_architecture}}
- **Primary objective**: {{primary_objective | default: "scalability improvement"}}
- **Performance targets**: {{performance_targets | default: "maintain current performance"}}
- **Migration strategy**: {{migration_strategy | default: "incremental"}}

**Refactor Constraints**:
- **Breaking change tolerance**: {{breaking_changes | default: "minimal"}}
- **Timeline**: {{timeline | default: "flexible"}}
- **Resource constraints**: {{resource_constraints | default: "standard team bandwidth"}}
- **Risk tolerance**: {{risk_tolerance | default: "conservative"}}

## Enhanced Architecture Framework

### Phase 1: Current Architecture Assessment
Thoroughly analyze existing architectural patterns:

1. **System Boundary Analysis**
   - Request flow mapping from router to response
   - Data flow analysis through all layers
   - External dependency identification
   - Internal service communication patterns

2. **Performance Profile Analysis**
   - Response time characteristics
   - Resource utilization patterns
   - Bottleneck identification
   - Scaling limitation analysis

3. **Maintainability Assessment**
   - Code coupling analysis
   - Technical debt inventory
   - Change impact assessment
   - Testing complexity evaluation

4. **Security Architecture Review**
   - Authentication/authorization flow
   - Data validation boundaries
   - Input sanitization points
   - Output encoding mechanisms

### Phase 2: Target Architecture Design
Design the desired future state architecture:

**Architectural Pattern Selection**:
- **Layered architecture**: Clear separation of concerns
- **Hexagonal architecture**: Ports and adapters for external integration
- **Event-driven architecture**: Asynchronous processing capabilities
- **Microservice patterns**: Service decomposition strategies

**Performance Architecture Design**:
- **Caching strategies**: Multi-level caching approach
- **Database optimization**: Query optimization and connection pooling
- **Asynchronous processing**: Background job patterns
- **Resource management**: Memory and CPU optimization

**Scalability Architecture Planning**:
- **Horizontal scaling**: Load distribution strategies
- **Vertical scaling**: Resource optimization approaches
- **Data partitioning**: Sharding and partitioning strategies
- **Service decomposition**: Microservice boundary definition

### Phase 3: Migration Strategy Development
Plan safe transition to target architecture:

1. **Incremental Migration Approach**
   - Identify migration phases and dependencies
   - Define rollback points and safety nets
   - Plan parallel operation periods
   - Establish success criteria for each phase

2. **Risk Mitigation Strategy**
   - Identify high-risk migration components
   - Plan contingency approaches
   - Establish monitoring and alerting
   - Prepare rollback procedures

3. **Data Migration Planning**
   - Schema evolution strategy
   - Data transformation requirements
   - Consistency maintenance approaches
   - Migration validation procedures

4. **Service Integration Strategy**
   - API versioning approach
   - Backward compatibility maintenance
   - Client migration coordination
   - Integration testing strategies

### Phase 4: Implementation Planning
Create detailed implementation roadmap:

1. **Phase-by-Phase Breakdown**
   - Detailed task identification
   - Dependency mapping and sequencing
   - Resource allocation planning
   - Timeline estimation and buffers

2. **Quality Assurance Strategy**
   - Test strategy evolution
   - Performance benchmarking
   - Security validation approach
   - Documentation requirements

3. **Operational Readiness**
   - Monitoring and observability setup
   - Alerting configuration
   - Runbook preparation
   - Team training requirements

## Architecture Quality Gates

### Design Quality Standards
Target architecture must demonstrate:
- **Separation of concerns**: Clear boundaries between different responsibilities
- **Scalability potential**: Ability to handle increased load efficiently
- **Maintainability improvement**: Reduced complexity and improved modularity
- **Performance optimization**: Meeting or exceeding performance targets

### Migration Quality Standards
Migration process must ensure:
- **Zero data loss**: All data preserved during migration
- **Minimal downtime**: Service availability maintained during transition
- **Backward compatibility**: Existing clients continue to function
- **Rollback capability**: Safe rollback to previous architecture if needed

### Implementation Quality Standards
Refactored implementation must provide:
- **Comprehensive testing**: Full test coverage for new architecture
- **Performance validation**: Benchmarks confirm performance targets met
- **Security preservation**: All security properties maintained or improved
- **Documentation completeness**: Architecture and migration fully documented

## Template Variables

```yaml
# Architecture context
target_architecture: "REQUIRED - describe target architectural pattern"
primary_objective: "scalability improvement" # performance | maintainability | scalability | security
performance_targets: "maintain current performance" # improve | maintain | specific targets
migration_strategy: "incremental" # big-bang | incremental | parallel | phased

# Constraint context
breaking_changes: "minimal" # forbidden | minimal | acceptable | required
timeline: "flexible" # urgent | fixed | flexible | long-term
resource_constraints: "standard team bandwidth" # limited | standard | extended | unlimited
risk_tolerance: "conservative" # aggressive | moderate | conservative | minimal

# Quality requirements
architecture_validation: "comprehensive" # basic | standard | comprehensive
performance_benchmarking: "required" # optional | recommended | required
security_review: "mandatory" # optional | recommended | mandatory
documentation_level: "architectural" # basic | standard | architectural | comprehensive

# Implementation preferences
rollback_preparation: "comprehensive" # none | basic | comprehensive
monitoring_enhancement: "required" # none | basic | required | comprehensive
team_training: "planned" # none | basic | planned | comprehensive
client_impact: "minimized" # ignored | managed | minimized | coordinated
```

## Architecture Refactor Protocol

### Pre-Refactor Assessment
1. **Architecture audit**: Comprehensive analysis of current architecture
2. **Performance baseline**: Establish current performance characteristics
3. **Risk assessment**: Identify and evaluate all migration risks
4. **Stakeholder alignment**: Ensure agreement on goals and constraints

### Refactor Implementation
1. **Incremental execution**: Implement changes in safe, reversible phases
2. **Continuous validation**: Monitor performance and functionality throughout
3. **Quality maintenance**: Ensure all quality gates pass at each phase
4. **Progress tracking**: Regular checkpoint reviews and adjustments

### Post-Refactor Validation
1. **Architecture compliance**: Verify target architecture achieved
2. **Performance validation**: Confirm performance targets met
3. **Quality assurance**: Comprehensive testing and security review
4. **Knowledge transfer**: Team training and documentation completion

## Success Criteria

### Architectural Achievement
- ✅ Target architecture patterns successfully implemented
- ✅ Scalability and performance targets achieved
- ✅ Code maintainability and modularity improved
- ✅ Technical debt significantly reduced

### Migration Success
- ✅ Zero data loss or functionality regression
- ✅ Minimal service disruption during migration
- ✅ All existing clients continue to function
- ✅ Rollback capability tested and confirmed

### Operational Excellence
- ✅ Comprehensive monitoring and alerting in place
- ✅ Team fully trained on new architecture
- ✅ Documentation complete and accessible
- ✅ Future enhancement path clearly defined

---

**Template Specialization**: Large-Scale Architecture Refactor  
**Quality Level**: Production system with enterprise-grade migration safety  
**Compliance**: Architectural excellence with comprehensive risk management