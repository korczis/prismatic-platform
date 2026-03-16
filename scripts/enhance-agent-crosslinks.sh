#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
# enhance-agent-crosslinks.sh - Systematic agent cross-linking enhancement
# Processes all AIAD agents in batches of 50, adding:
#   1. Enhanced Related Agents sections
#   2. Platform Navigation consistency
#   3. Cross-references to relevant domains
#   4. Authority level groupings
#
# Usage: ./scripts/enhance-agent-crosslinks.sh [batch_number]
#   batch_number: 1-9 (each processes 50 agents, batch 9 handles remainder)
#   If no batch specified, shows status overview

set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

AGENTS_DIR="""/.aiad/agents"
PROGRESS_FILE="""/.aiad/agents/.crosslink-progress"
BATCH_SIZE=50

# Domain classification maps
declare -A DOMAIN_MAP

classify_agent() {
  local agent="$1"
  local name
  name=$(basename "$agent" .agent.md)

  # Color Team - Security Operations
  if [[ "$name" =~ ^(red-|blue-|purple-|white-|black-|gray-) ]]; then
    echo "COLOR_TEAM_SECURITY"
  # Supreme/Command hierarchy
  elif [[ "$name" =~ (supreme|commander|command$) ]]; then
    echo "COMMAND_HIERARCHY"
  # OSINT & Intelligence
  elif [[ "$name" =~ (osint|intelligence|investigation|investigat|recon|ghost|delta-force|navy-seal|green-beret|falcon|siege|marksman|spotter) ]]; then
    echo "INTELLIGENCE_OSINT"
  # Social Media Intelligence
  elif [[ "$name" =~ (facebook|linkedin|twitter|discord|telegram|reddit|tiktok|youtube|social-media|email-intel) ]]; then
    echo "SOCIAL_MEDIA_INTEL"
  # Czech/Regional Intelligence
  elif [[ "$name" =~ (czech|registry|court|municipal|district|regional|constitutional|supreme-court) ]]; then
    echo "CZECH_REGIONAL"
  # Evolution & Genetics
  elif [[ "$name" =~ (evolution|evolve|genetic|mycelial|mycelium|darwinian|mendelian|neuro|swarm|emergence) ]]; then
    echo "EVOLUTION_GENETICS"
  # Quality & Enforcement
  elif [[ "$name" =~ (quality|qdp|enforcement|cascade|credo|coverage|regression|bypass) ]]; then
    echo "QUALITY_ENFORCEMENT"
  # LLM & AI
  elif [[ "$name" =~ (llm|chatgpt|gemini|ollama|openrouter|local-llm) ]]; then
    echo "LLM_AI_INTEGRATION"
  # GitLab & CI/CD
  elif [[ "$name" =~ (gitlab|cicd|ci-yaml|ci-) ]]; then
    echo "GITLAB_CICD"
  # Architecture & Patterns
  elif [[ "$name" =~ (architect|architecture|pattern|adapter|strangler|anti-corruption|microservice|distributed|event-driven|messaging|service-mesh|scalability|realtime) ]]; then
    echo "ARCHITECTURE_PATTERNS"
  # Database
  elif [[ "$name" =~ (database|postgresql|data-|etl|migration|replication|caching) ]]; then
    echo "DATABASE_DATA"
  # Security
  elif [[ "$name" =~ (security|penetration|vulnerability|secrets|cloud-security|mobile-security|network-security|wireless|web-application|hawkeye|incident) ]]; then
    echo "SECURITY"
  # Performance
  elif [[ "$name" =~ (performance|benchmark|profiling|optimization|optimizer) ]]; then
    echo "PERFORMANCE"
  # Testing
  elif [[ "$name" =~ (test|route.testing|integration-testing|systematic-verifier) ]]; then
    echo "TESTING"
  # Deployment & DevOps
  elif [[ "$name" =~ (deploy|docker|flyio|infrastructure|devops|zero-downtime|health-monitor|backup|rollback) ]]; then
    echo "DEPLOYMENT_DEVOPS"
  # Session & Context
  elif [[ "$name" =~ (session|context|stack-mode|compressor) ]]; then
    echo "SESSION_CONTEXT"
  # Documentation
  elif [[ "$name" =~ (doc|documentation|adr|explain|report) ]]; then
    echo "DOCUMENTATION"
  # Code Quality
  elif [[ "$name" =~ (code-|fix-|refactor|debug|consolidation|commit|leon-cleaner|type-|unsafe) ]]; then
    echo "CODE_QUALITY"
  # Financial & Compliance
  elif [[ "$name" =~ (financial|billing|crypto|compliance|regulatory|corporate|ma-|investment|pricing|cost) ]]; then
    echo "FINANCIAL_COMPLIANCE"
  # AIAD Standard
  elif [[ "$name" =~ ^aiad- ]]; then
    echo "AIAD_STANDARD"
  # Garden
  elif [[ "$name" =~ (garden|cultivat) ]]; then
    echo "GARDEN"
  # Presales
  elif [[ "$name" =~ (presales|proposal|competitor|opportunity|estimator|pricing-strategist) ]]; then
    echo "PRESALES"
  # MCP
  elif [[ "$name" =~ ^mcp- ]]; then
    echo "MCP_INTEGRATION"
  # 3NL / NABLA / Formal
  elif [[ "$name" =~ (3nl|nabla|trinity|formal|lean-|prolog|bayesian|monte-carlo|epistemic|reasoning|evidence) ]]; then
    echo "FORMAL_REASONING"
  # PVM / IR
  elif [[ "$name" =~ (pvm|ir-) ]]; then
    echo "PVM_IR"
  # Identity / Person Investigation
  elif [[ "$name" =~ (identity|person|biometric|employee|screening|manipulation|document-auth|hidden-asset|reputation|supplier|cross-border) ]]; then
    echo "IDENTITY_INVESTIGATION"
  # Livebook / Phoenix
  elif [[ "$name" =~ (phoenix|liveview|livebook|ui-flowbite|elixir) ]]; then
    echo "ELIXIR_PHOENIX"
  # Git
  elif [[ "$name" =~ ^git- ]]; then
    echo "GIT_OPERATIONS"
  # Miscellaneous coordination
  elif [[ "$name" =~ (coordinator|orchestrator|planner|sequential|multi-agent|cross-domain|cross-pollination|unified|platform-integration|quickstart|shell-setup|scripts-infrastructure) ]]; then
    echo "COORDINATION"
  else
    echo "GENERAL"
  fi
}

get_domain_label() {
  local domain="$1"
  case "$domain" in
    COLOR_TEAM_SECURITY) echo "Color Team Security Operations" ;;
    COMMAND_HIERARCHY) echo "Command Hierarchy" ;;
    INTELLIGENCE_OSINT) echo "Intelligence & OSINT" ;;
    SOCIAL_MEDIA_INTEL) echo "Social Media Intelligence" ;;
    CZECH_REGIONAL) echo "Czech & Regional Intelligence" ;;
    EVOLUTION_GENETICS) echo "Evolution & Genetic Systems" ;;
    QUALITY_ENFORCEMENT) echo "Quality & Enforcement" ;;
    LLM_AI_INTEGRATION) echo "LLM & AI Integration" ;;
    GITLAB_CICD) echo "GitLab & CI/CD" ;;
    ARCHITECTURE_PATTERNS) echo "Architecture & Patterns" ;;
    DATABASE_DATA) echo "Database & Data" ;;
    SECURITY) echo "Security" ;;
    PERFORMANCE) echo "Performance" ;;
    TESTING) echo "Testing" ;;
    DEPLOYMENT_DEVOPS) echo "Deployment & DevOps" ;;
    SESSION_CONTEXT) echo "Session & Context Management" ;;
    DOCUMENTATION) echo "Documentation" ;;
    CODE_QUALITY) echo "Code Quality & Development" ;;
    FINANCIAL_COMPLIANCE) echo "Financial & Compliance" ;;
    AIAD_STANDARD) echo "AIAD Standard" ;;
    GARDEN) echo "GARDEN Legacy Knowledge" ;;
    PRESALES) echo "Presales" ;;
    MCP_INTEGRATION) echo "MCP Integration" ;;
    FORMAL_REASONING) echo "Formal Reasoning & Verification" ;;
    PVM_IR) echo "PVM & IR Pipeline" ;;
    IDENTITY_INVESTIGATION) echo "Identity & Investigation" ;;
    ELIXIR_PHOENIX) echo "Elixir & Phoenix" ;;
    GIT_OPERATIONS) echo "Git Operations" ;;
    COORDINATION) echo "Coordination & Orchestration" ;;
    GENERAL) echo "General" ;;
    *) echo "Unclassified" ;;
  esac
}

get_authority_level() {
  local agent="$1"
  local name
  name=$(basename "$agent" .agent.md)

  if [[ "$name" =~ (supreme|prismatic-supreme) ]]; then
    echo "L1-SUPREME"
  elif [[ "$name" =~ (commander|command$) ]]; then
    echo "L2-COMMANDER"
  elif [[ "$name" =~ (coordinator|orchestrator) ]]; then
    echo "L3-COORDINATOR"
  elif [[ "$name" =~ (specialist|expert|analyst|architect) ]]; then
    echo "L4-SPECIALIST"
  elif [[ "$name" =~ (engine|controller|executor|generator|validator|sentinel|detector|finder|guard|enforcer|monitor) ]]; then
    echo "L5-OPERATOR"
  else
    echo "L4-SPECIALIST"
  fi
}

get_related_agents_for_domain() {
  local domain="$1"
  local current_agent="$2"
  local current_name
  current_name=$(basename "$current_agent" .agent.md)
  local count=0
  local related=""

  for agent_file in "$AGENTS_DIR"/*.agent.md; do
    local name
    name=$(basename "$agent_file" .agent.md)
    if [[ "$name" == "$current_name" ]]; then
      continue
    fi
    local agent_domain
    agent_domain=$(classify_agent "$agent_file")
    if [[ "$agent_domain" == "$domain" ]]; then
      related="$related- [$name]($name.agent.md)\n"
      count=$((count + 1))
      if [[ $count -ge 8 ]]; then
        break
      fi
    fi
  done

  echo -e "$related"
}

get_cross_domain_refs() {
  local domain="$1"
  local refs=""

  case "$domain" in
    COLOR_TEAM_SECURITY)
      refs="- **Quality**: [quality-enforcement-commander](quality-enforcement-commander.agent.md) | [quality-gate-enforcer](quality-gate-enforcer.agent.md)\n- **Formal**: [trinity-bridge-commander](trinity-bridge-commander.agent.md) | [formal-validator](formal-validator.agent.md)\n- **Evolution**: [evolution-orchestrator-supreme](evolution-orchestrator-supreme.agent.md)"
      ;;
    COMMAND_HIERARCHY)
      refs="- **Security**: [red-commander](red-commander.agent.md) | [blue-commander](blue-commander.agent.md) | [purple-coordinator](purple-coordinator.agent.md)\n- **Quality**: [quality-enforcement-commander](quality-enforcement-commander.agent.md)\n- **Evolution**: [autonomous-evolution-commander](autonomous-evolution-commander.agent.md)"
      ;;
    INTELLIGENCE_OSINT)
      refs="- **Social Media**: [facebook-intelligence-specialist](facebook-intelligence-specialist.agent.md) | [linkedin-intelligence-specialist](linkedin-intelligence-specialist.agent.md)\n- **Czech**: [czech-business-intelligence-specialist](czech-business-intelligence-specialist.agent.md)\n- **Identity**: [identity-intelligence-commander](identity-intelligence-commander.agent.md)"
      ;;
    SOCIAL_MEDIA_INTEL)
      refs="- **OSINT**: [osint-intelligence-operative](osint-intelligence-operative.agent.md) | [osint-digital-profile-specialist](osint-digital-profile-specialist.agent.md)\n- **Identity**: [person-investigation-mycelial-agent](person-investigation-mycelial-agent.agent.md)\n- **Analysis**: [social-media-network-analyst](social-media-network-analyst.agent.md)"
      ;;
    CZECH_REGIONAL)
      refs="- **OSINT**: [osint-intelligence-operative](osint-intelligence-operative.agent.md) | [investigate-coordinator](investigate-coordinator.agent.md)\n- **Legal**: [osint-legal-economic-risk-specialist](osint-legal-economic-risk-specialist.agent.md)\n- **Compliance**: [regulatory-intelligence-commander](regulatory-intelligence-commander.agent.md)"
      ;;
    EVOLUTION_GENETICS)
      refs="- **Quality**: [quality-enforcement-commander](quality-enforcement-commander.agent.md) | [cascade-quality-specialist](cascade-quality-specialist.agent.md)\n- **Formal**: [trinity-bridge-commander](trinity-bridge-commander.agent.md)\n- **AIAD**: [aiad-auto-evolution-supreme](aiad-auto-evolution-supreme.agent.md)"
      ;;
    QUALITY_ENFORCEMENT)
      refs="- **Code**: [code-quality-commander](code-quality-commander.agent.md) | [code-review-specialist](code-review-specialist.agent.md)\n- **Testing**: [test-specialist](test-specialist.agent.md) | [integration-testing-specialist](integration-testing-specialist.agent.md)\n- **Evolution**: [autoevolve-commander](autoevolve-commander.agent.md)"
      ;;
    LLM_AI_INTEGRATION)
      refs="- **MCP**: [mcp-coordination-specialist](mcp-coordination-specialist.agent.md) | [mcp-service-controller](mcp-service-controller.agent.md)\n- **Performance**: [performance-optimization-conductor](performance-optimization-conductor.agent.md)\n- **Architecture**: [system-architecture-specialist](system-architecture-specialist.agent.md)"
      ;;
    GITLAB_CICD)
      refs="- **Deployment**: [deployment-commander](deployment-commander.agent.md) | [flyio-deployment-specialist](flyio-deployment-specialist.agent.md)\n- **Quality**: [quality-gate-enforcer](quality-gate-enforcer.agent.md)\n- **Git**: [git-specialist](git-specialist.agent.md)"
      ;;
    ARCHITECTURE_PATTERNS)
      refs="- **Elixir**: [elixir-architect](elixir-architect.agent.md) | [phoenix-liveview-specialist](phoenix-liveview-specialist.agent.md)\n- **Database**: [database-architecture-specialist](database-architecture-specialist.agent.md)\n- **Performance**: [performance-specialist](performance-specialist.agent.md)"
      ;;
    DATABASE_DATA)
      refs="- **Architecture**: [system-architecture-specialist](system-architecture-specialist.agent.md)\n- **Performance**: [database-performance-specialist](database-performance-specialist.agent.md)\n- **DevOps**: [deployment-commander](deployment-commander.agent.md)"
      ;;
    SECURITY)
      refs="- **Color Team**: [red-commander](red-commander.agent.md) | [blue-commander](blue-commander.agent.md)\n- **Compliance**: [compliance-auditing-specialist](compliance-auditing-specialist.agent.md)\n- **Perimeter**: [hawkeye-security-auditor](hawkeye-security-auditor.agent.md)"
      ;;
    PERFORMANCE)
      refs="- **Database**: [database-performance-specialist](database-performance-specialist.agent.md)\n- **Architecture**: [scalability-architect](scalability-architect.agent.md)\n- **Testing**: [test-specialist](test-specialist.agent.md)"
      ;;
    TESTING)
      refs="- **Quality**: [quality-enforcement-commander](quality-enforcement-commander.agent.md) | [coverage-enforcement-supreme](coverage-enforcement-supreme.agent.md)\n- **Code**: [fix-specialist](fix-specialist.agent.md) | [debug-investigation-specialist](debug-investigation-specialist.agent.md)\n- **CI/CD**: [cicd-coordinator](cicd-coordinator.agent.md)"
      ;;
    DEPLOYMENT_DEVOPS)
      refs="- **CI/CD**: [gitlab-ci-specialist](gitlab-ci-specialist.agent.md) | [cicd-coordinator](cicd-coordinator.agent.md)\n- **Security**: [secrets-management-specialist](secrets-management-specialist.agent.md)\n- **Monitoring**: [health-monitoring-specialist](health-monitoring-specialist.agent.md)"
      ;;
    SESSION_CONTEXT)
      refs="- **Documentation**: [doc-specialist](doc-specialist.agent.md)\n- **GitLab**: [session-gitlab-enforcer](session-gitlab-enforcer.agent.md)\n- **Coordination**: [multi-agent-coordinator](multi-agent-coordinator.agent.md)"
      ;;
    DOCUMENTATION)
      refs="- **Code**: [code-review-specialist](code-review-specialist.agent.md)\n- **Session**: [session-context-coordinator](session-context-coordinator.agent.md)\n- **Quality**: [quality-enforcement-commander](quality-enforcement-commander.agent.md)"
      ;;
    CODE_QUALITY)
      refs="- **Quality**: [quality-enforcement-commander](quality-enforcement-commander.agent.md) | [code-quality-commander](code-quality-commander.agent.md)\n- **Testing**: [test-specialist](test-specialist.agent.md)\n- **Elixir**: [elixir-architect](elixir-architect.agent.md)"
      ;;
    FINANCIAL_COMPLIANCE)
      refs="- **Intelligence**: [business-financial-intelligence-commander](business-financial-intelligence-commander.agent.md)\n- **OSINT**: [osint-legal-economic-risk-specialist](osint-legal-economic-risk-specialist.agent.md)\n- **Identity**: [identity-intelligence-commander](identity-intelligence-commander.agent.md)"
      ;;
    AIAD_STANDARD)
      refs="- **Evolution**: [autoevolve-commander](autoevolve-commander.agent.md)\n- **Quality**: [quality-enforcement-commander](quality-enforcement-commander.agent.md)\n- **MCP**: [mcp-coordination-specialist](mcp-coordination-specialist.agent.md)"
      ;;
    GARDEN)
      refs="- **Code**: [code-consolidation-specialist](code-consolidation-specialist.agent.md)\n- **Legacy**: [legacy-integration-specialist](legacy-integration-specialist.agent.md)\n- **Patterns**: [universal-pattern-synthesizer](universal-pattern-synthesizer.agent.md)"
      ;;
    PRESALES)
      refs="- **Financial**: [financial-intelligence-commander](financial-intelligence-commander.agent.md)\n- **Intelligence**: [business-financial-intelligence-commander](business-financial-intelligence-commander.agent.md)\n- **Documentation**: [doc-specialist](doc-specialist.agent.md)"
      ;;
    MCP_INTEGRATION)
      refs="- **LLM**: [llm-unified-orchestrator](llm-unified-orchestrator.agent.md)\n- **AIAD**: [aiad-injection-coordinator](aiad-injection-coordinator.agent.md)\n- **Coordination**: [multi-agent-coordinator](multi-agent-coordinator.agent.md)"
      ;;
    FORMAL_REASONING)
      refs="- **Quality**: [quality-enforcement-commander](quality-enforcement-commander.agent.md)\n- **Security**: [white-verifier-commander](white-verifier-commander.agent.md)\n- **Evolution**: [evolution-orchestrator-supreme](evolution-orchestrator-supreme.agent.md)"
      ;;
    PVM_IR)
      refs="- **Performance**: [performance-specialist](performance-specialist.agent.md)\n- **Architecture**: [system-architecture-specialist](system-architecture-specialist.agent.md)\n- **Formal**: [formal-validator](formal-validator.agent.md)"
      ;;
    IDENTITY_INVESTIGATION)
      refs="- **OSINT**: [osint-intelligence-operative](osint-intelligence-operative.agent.md) | [investigate-coordinator](investigate-coordinator.agent.md)\n- **Czech**: [czech-registry-person-investigator](czech-registry-person-investigator.agent.md)\n- **Social**: [social-media-network-analyst](social-media-network-analyst.agent.md)"
      ;;
    ELIXIR_PHOENIX)
      refs="- **Architecture**: [system-architecture-specialist](system-architecture-specialist.agent.md)\n- **Testing**: [test-specialist](test-specialist.agent.md)\n- **Quality**: [code-quality-commander](code-quality-commander.agent.md)"
      ;;
    GIT_OPERATIONS)
      refs="- **CI/CD**: [gitlab-ci-specialist](gitlab-ci-specialist.agent.md) | [cicd-coordinator](cicd-coordinator.agent.md)\n- **Quality**: [quality-gate-enforcer](quality-gate-enforcer.agent.md)\n- **Deployment**: [deployment-commander](deployment-commander.agent.md)"
      ;;
    COORDINATION)
      refs="- **Command**: [supreme-coordinator](supreme-coordinator.agent.md) | [archer-supreme](archer-supreme.agent.md)\n- **Quality**: [quality-enforcement-commander](quality-enforcement-commander.agent.md)\n- **Evolution**: [autoevolve-commander](autoevolve-commander.agent.md)"
      ;;
    *)
      refs="- **Platform**: [CLAUDE.md](../../CLAUDE.md) | [AGENT_REGISTRY.md](../../.claude/AGENT_REGISTRY.md)"
      ;;
  esac

  echo -e "$refs"
}

has_crosslink_section() {
  local file="$1"
  if grep -q "## Related Agents" "$file" 2>/dev/null || grep -q "## Platform Navigation" "$file" 2>/dev/null; then
    # Check if it has our marker
    if grep -q "<!-- CROSSLINK-ENHANCED" "$file" 2>/dev/null; then
      return 0 # already enhanced
    fi
    return 1 # has section but not our enhanced version
  fi
  return 1 # no section
}

enhance_agent() {
  local agent_file="$1"
  local name
  name=$(basename "$agent_file" .agent.md)
  local domain
  domain=$(classify_agent "$agent_file")
  local domain_label
  domain_label=$(get_domain_label "$domain")
  local authority
  authority=$(get_authority_level "$agent_file")

  # Skip if already enhanced with our marker
  if grep -q "<!-- CROSSLINK-ENHANCED v1 -->" "$agent_file" 2>/dev/null; then
    echo "  SKIP (already enhanced): $name"
    return 0
  fi

  # Get related agents in same domain (max 8)
  local related_agents
  related_agents=$(get_related_agents_for_domain "$domain" "$agent_file")

  # Get cross-domain references
  local cross_refs
  cross_refs=$(get_cross_domain_refs "$domain")

  # Build the enhancement block
  local enhancement_block
  enhancement_block="

---

<!-- CROSSLINK-ENHANCED v1 -->

## Platform Navigation

| Resource | Link |
|----------|------|
| Platform Overview | [CLAUDE.md](../../CLAUDE.md) |
| Agent Registry | [AGENT_REGISTRY.md](../../.claude/AGENT_REGISTRY.md) |
| Command Registry | [COMMAND_REGISTRY.md](../../.claude/COMMAND_REGISTRY.md) |
| AIAD Standard | [README.md](../README.md) |

## Agent Classification

| Property | Value |
|----------|-------|
| **Domain** | ${domain_label} |
| **Authority** | ${authority} |
| **Agent ID** | \`${name}\` |

## Related Agents (${domain_label})

${related_agents}
## Cross-Domain References

${cross_refs}

---

*Enhanced with cross-linking v1 | Domain: ${domain_label} | Authority: ${authority}*"

  # Append to file
  echo "$enhancement_block" >> "$agent_file"
  echo "  ENHANCED: $name [${domain_label}] [${authority}]"
  return 0
}

show_status() {
  echo "=========================================="
  echo "  Agent Cross-Link Enhancement Status"
  echo "=========================================="
  echo ""

  local total=0
  local enhanced=0
  local pending=0

  for agent_file in "$AGENTS_DIR"/*.agent.md; do
    total=$((total + 1))
    if grep -q "<!-- CROSSLINK-ENHANCED v1 -->" "$agent_file" 2>/dev/null; then
      enhanced=$((enhanced + 1))
    else
      pending=$((pending + 1))
    fi
  done

  echo "Total agents:    $total"
  echo "Enhanced:        $enhanced"
  echo "Pending:         $pending"
  echo "Progress:        $(( (enhanced * 100) / total ))%"
  echo ""

  # Show domain distribution
  echo "Domain Distribution:"
  echo "--------------------"
  declare -A domain_counts
  for agent_file in "$AGENTS_DIR"/*.agent.md; do
    local d
    d=$(classify_agent "$agent_file")
    domain_counts[$d]=$(( ${domain_counts[$d]:-0} + 1 ))
  done

  for domain in "${!domain_counts[@]}"; do
    local label
    label=$(get_domain_label "$domain")
    printf "  %-40s %3d agents\n" "$label" "${domain_counts[$domain]}"
  done | sort

  echo ""
  echo "Batch Plan (${BATCH_SIZE} per batch):"
  echo "--------------------"
  local batch_count=$(( (pending + BATCH_SIZE - 1) / BATCH_SIZE ))
  echo "  Batches needed: $batch_count"
  echo "  Usage: $0 <batch_number>"
  echo ""
}

process_batch() {
  local batch_num="$1"
  local start_idx=$(( (batch_num - 1) * BATCH_SIZE ))

  echo "=========================================="
  echo "  Processing Batch $batch_num (agents $((start_idx + 1)) to $((start_idx + BATCH_SIZE)))"
  echo "=========================================="
  echo ""

  # Get list of pending agents
  local pending_agents=()
  for agent_file in "$AGENTS_DIR"/*.agent.md; do
    if ! grep -q "<!-- CROSSLINK-ENHANCED v1 -->" "$agent_file" 2>/dev/null; then
      pending_agents+=("$agent_file")
    fi
  done

  local total_pending=${#pending_agents[@]}
  echo "Total pending agents: $total_pending"

  if [[ $start_idx -ge $total_pending ]]; then
    echo "Batch $batch_num exceeds pending agents. All agents already processed."
    return 0
  fi

  local end_idx=$((start_idx + BATCH_SIZE))
  if [[ $end_idx -gt $total_pending ]]; then
    end_idx=$total_pending
  fi

  local processed=0
  local errors=0

  for (( i=start_idx; i<end_idx; i++ )); do
    local agent="${pending_agents[$i]}"
    if enhance_agent "$agent"; then
      processed=$((processed + 1))
    else
      errors=$((errors + 1))
    fi
  done

  echo ""
  echo "=========================================="
  echo "  Batch $batch_num Complete"
  echo "=========================================="
  echo "Processed: $processed"
  echo "Errors:    $errors"
  echo "Remaining: $((total_pending - end_idx))"

  # Count total enhanced now
  local total_enhanced=0
  for agent_file in "$AGENTS_DIR"/*.agent.md; do
    if grep -q "<!-- CROSSLINK-ENHANCED v1 -->" "$agent_file" 2>/dev/null; then
      total_enhanced=$((total_enhanced + 1))
    fi
  done

  local total_agents=0
  for agent_file in "$AGENTS_DIR"/*.agent.md; do
    total_agents=$((total_agents + 1))
  done

  echo "Overall:   $total_enhanced / $total_agents enhanced ($(( (total_enhanced * 100) / total_agents ))%)"
  echo ""
}

# Main entry point
if [[ $# -eq 0 ]]; then
  show_status
elif [[ "$1" == "status" ]]; then
  show_status
elif [[ "$1" == "all" ]]; then
  echo "Processing ALL pending agents..."
  batch=1
  while true; do
    # Check if any pending remain
    remaining=0
    for agent_file in "$AGENTS_DIR"/*.agent.md; do
      if ! grep -q "<!-- CROSSLINK-ENHANCED v1 -->" "$agent_file" 2>/dev/null; then
        remaining=$((remaining + 1))
      fi
    done
    if [[ $remaining -eq 0 ]]; then
      echo "All agents enhanced!"
      break
    fi
    process_batch "$batch"
    batch=$((batch + 1))
  done
  show_status
elif [[ "$1" =~ ^[0-9]+$ ]]; then
  process_batch "$1"
else
  echo "Usage: $0 [status|all|<batch_number>]"
  exit 1
fi
