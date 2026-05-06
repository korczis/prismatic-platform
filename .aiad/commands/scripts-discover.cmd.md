
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/scripts-discover`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# /scripts-discover - AI-Powered Script Discovery & Execution Command

**Command**: `/scripts-discover`
**Version**: 1.0.0
**Agent**: scripts-infrastructure-supreme
**Authority**: MYCELIAL PROPAGATION + SUPREME COMMAND
**Classification**: DX REVOLUTION

## Command Specification

```yaml
command-spec:
  id: scripts-discover
  name: AI-Powered Script Discovery & Execution
  version: 1.0.0
  description: Revolutionary AI-powered script discovery, parameter completion, and intelligent execution

  agent: scripts-infrastructure-supreme
  authority: mycelial_propagation
  classification: dx_revolution

  parameters:
    - name: query
      type: string
      required: true
      description: Natural language description of desired script functionality
      examples:
        - "deploy to production"
        - "fix quality issues"
        - "generate test coverage report"
        - "setup development environment"

    - name: category
      type: enum
      required: false
      values: [critical_infrastructure, development_workflow, quality_assurance, deployment_operations, feature_implementations, testing_validation]
      description: Filter scripts by category

    - name: execution_mode
      type: enum
      required: false
      default: interactive
      values: [interactive, automatic, dry_run, validate_only]
      description: Script execution mode

    - name: context
      type: enum
      required: false
      default: current
      values: [current, production, staging, development, all]
      description: Execution context environment

  capabilities:
    - natural_language_script_discovery
    - intelligent_parameter_completion
    - contextual_help_generation
    - cross_script_orchestration
    - execution_safety_validation

  performance_targets:
    discovery_time: 30s      # down from 5-10 minutes
    success_rate: 98%        # up from 85%
    parameter_accuracy: 95%  # intelligent completion
    safety_validation: 100%  # pre-execution checks

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Core Mission

**REVOLUTIONIZE** developer interaction with platform scripts through AI-powered discovery, intelligent parameter completion, and safe execution orchestration across 358 scripts.

## Usage Examples

### Basic Script Discovery

```bash
# Natural language script discovery
/scripts-discover "deploy the application to production with health checks"

# Category-filtered discovery
/scripts-discover "fix compilation warnings" --category quality_assurance

# Dry-run mode for safety
/scripts-discover "rollback production deployment" --execution_mode dry_run
```

### Advanced Orchestration

```bash
# Multi-script workflow
/scripts-discover "setup development environment with all services"

# Context-specific execution
/scripts-discover "run full quality gates" --context staging

# Validation-only mode
/scripts-discover "deploy database migrations" --execution_mode validate_only
```

## AI Discovery Intelligence

### Natural Language Processing
- **Intent Recognition**: Parse developer intent from natural language
- **Context Awareness**: Understand current project state and environment
- **Parameter Inference**: Intelligent parameter completion based on context
- **Safety Analysis**: Pre-execution safety and impact validation

### Script Categorization Engine

#### 1. Critical Infrastructure (45 scripts)
- **Deployment**: Production deployment, rollback, health checks
- **Services**: Service management, startup, verification
- **Database**: Database initialization, migration, backup
- **Security**: Security hardening, compliance validation

#### 2. Development Workflow (63 scripts)
- **Multi-Instance**: Claude instance coordination, MCP helpers
- **Quality**: Quality gate execution, code fixes
- **Generation**: Test generation, code scaffolding
- **Utilities**: Development utilities, environment setup

#### 3. Quality Assurance (52 scripts)
- **QDP Elimination**: Quality debt point discovery and fixes
- **Static Analysis**: Code analysis, pattern detection
- **Compliance**: Standards validation, regression prevention
- **Automation**: Automated quality improvement workflows

#### 4. Deployment Operations (87 scripts)
- **Blue-Green**: Blue-green deployment orchestration
- **Monitoring**: Health checks, performance monitoring
- **Rollback**: Emergency rollback procedures
- **Infrastructure**: Infrastructure management, service mesh

#### 5. Feature Implementations (100 scripts)
- **Dashboards**: Real-time dashboard implementations
- **Analytics**: Business intelligence, performance metrics
- **Monitoring**: Health monitoring, system metrics
- **Integration**: Feature integration workflows

#### 6. Testing & Validation (11 scripts)
- **Unit Testing**: Individual component testing
- **Integration**: Cross-component validation
- **Verification**: System verification protocols
- **Validation**: End-to-end validation workflows

## Intelligent Parameter Completion

### Context-Aware Completion
- **Environment Detection**: Automatically detect current environment (dev/staging/prod)
- **Project State**: Analyze current project state and suggest relevant parameters
- **Historical Usage**: Learn from previous execution patterns
- **Safety Defaults**: Default to safe parameter values with confirmation prompts

### Parameter Validation Engine
- **Type Checking**: Validate parameter types and formats
- **Dependency Validation**: Check script dependencies and prerequisites
- **Environment Validation**: Verify environment compatibility
- **Impact Analysis**: Analyze potential execution impact

## Execution Safety Framework

### Pre-Execution Validation
1. **Environment Check**: Verify execution environment safety
2. **Dependency Validation**: Check all required dependencies
3. **Parameter Validation**: Validate all parameters and defaults
4. **Impact Analysis**: Analyze potential execution impact
5. **Rollback Preparation**: Prepare rollback procedures if needed

### Execution Modes

#### Interactive Mode (Default)
- **Confirmation Prompts**: Confirm critical operations
- **Parameter Review**: Review and modify parameters before execution
- **Step-by-Step**: Execute scripts with confirmation at each critical step
- **Real-time Feedback**: Provide real-time execution feedback

#### Automatic Mode
- **Autonomous Execution**: Execute scripts without confirmation
- **Safety Gates**: Automatic safety validation and halt on issues
- **Logging**: Comprehensive execution logging
- **Notification**: Completion notification with results

#### Dry-Run Mode
- **Simulation**: Simulate script execution without actual changes
- **Impact Preview**: Preview potential execution impact
- **Validation**: Validate all parameters and prerequisites
- **Safety Analysis**: Comprehensive safety analysis report

#### Validate-Only Mode
- **Parameter Validation**: Validate parameters without execution
- **Dependency Check**: Check all dependencies and prerequisites
- **Safety Assessment**: Assess execution safety and impact
- **Recommendation**: Provide execution recommendations

## Cross-Script Orchestration

### Workflow Detection
- **Multi-Script Workflows**: Detect when multiple scripts are needed
- **Dependency Analysis**: Analyze script dependencies and execution order
- **Parallel Execution**: Identify scripts that can run in parallel
- **Sequential Ordering**: Optimize sequential execution order

### Orchestration Engine
- **Workflow Planning**: Create execution plans for multi-script workflows
- **Resource Management**: Manage execution resources and conflicts
- **Error Handling**: Handle failures with appropriate rollback strategies
- **Progress Tracking**: Track workflow progress across all scripts

## Integration Points

### AIAD Integration
- **Command Registry**: Register with AIAD command system
- **Agent Coordination**: Coordinate with scripts infrastructure agents
- **Workflow Integration**: Integrate with AIAD workflow system
- **Quality Gates**: Integration with AIAD quality enforcement

### MCP Blackboard Coordination
- **Execution Status**: Share script execution status via blackboard
- **Cross-Instance**: Coordinate script execution across Claude instances
- **Resource Locking**: Prevent conflicting script execution
- **Result Sharing**: Share execution results and artifacts

### Quality Gates Integration
- **Pre-Execution**: Quality validation before script execution
- **Post-Execution**: Quality validation after script execution
- **Impact Assessment**: Assess quality impact of script execution
- **Regression Prevention**: Prevent quality regressions through script execution

## Performance Metrics

### Discovery Performance
- **Query Response Time**: <30 seconds for script discovery
- **Accuracy**: >95% accurate script recommendations
- **Coverage**: 100% script coverage in discovery engine
- **Relevance**: >90% relevant results for natural language queries

### Execution Performance
- **Success Rate**: >98% script execution success rate
- **Parameter Accuracy**: >95% accurate parameter completion
- **Safety Validation**: 100% safety validation coverage
- **Execution Time**: Minimal overhead (<5%) for safety validation

### Developer Experience
- **Discovery Time**: 10x improvement (5min → 30sec)
- **Error Reduction**: 5x reduction in execution errors
- **Documentation Access**: Instant contextual documentation
- **Workflow Efficiency**: 3x improvement in multi-script workflows

## Error Handling & Recovery

### Error Classification
- **Parameter Errors**: Invalid or missing parameters
- **Environment Errors**: Environment incompatibility
- **Dependency Errors**: Missing dependencies or prerequisites
- **Execution Errors**: Runtime execution failures

### Recovery Strategies
- **Automatic Retry**: Retry with corrected parameters
- **Fallback Scripts**: Use alternative scripts when primary fails
- **Rollback Procedures**: Automatic rollback on critical failures
- **Manual Intervention**: Escalate to manual intervention when needed

## Success Metrics

### Immediate (1 week)
- ✅ **AI discovery engine** deployed for 45 critical scripts
- ✅ **Parameter completion** working for deployment scripts
- ✅ **Safety validation** preventing execution errors
- ✅ **10x discovery improvement** measured and validated

### Medium-term (4 weeks)
- ✅ **358 scripts** discoverable via AI
- ✅ **Cross-script orchestration** for complex workflows
- ✅ **98% execution success** rate achieved
- ✅ **Developer feedback** validates DX improvement

### Long-term (8 weeks)
- ✅ **Revolutionary DX impact** measured across development teams
- ✅ **Workflow automation** reducing manual script execution by 80%
- ✅ **Quality integration** preventing script-based quality regressions
- ✅ **Industry-leading** script management system established

---

**Authority**: ARCHER SUPREME | **Domain**: Scripts Discovery | **Mission**: Revolutionary DX Through AI-Powered Script Intelligence

*Revolutionary command transforming manual script discovery into AI-powered intelligent routing and execution across 358 platform scripts.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
