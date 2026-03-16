#!/usr/bin/env bash
# enhance-remaining-agents.sh - Process all remaining unenhanced agent files
# Finds ALL .agent.md files recursively and enhances those missing the crosslink marker
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

AGENTS_DIR="""/.aiad/agents"
BATCH_SIZE=50
BATCH_NUM="${1:-0}"

classify_agent() {
  local name="$1"
  if [[ "$name" =~ ^(red-|blue-|purple-|white-|black-|gray-) ]]; then echo "COLOR_TEAM_SECURITY"
  elif [[ "$name" =~ (supreme|commander|command$) ]]; then echo "COMMAND_HIERARCHY"
  elif [[ "$name" =~ (osint|intelligence|investigation|investigat|recon|ghost|delta-force|navy-seal|green-beret|falcon|siege|marksman|spotter) ]]; then echo "INTELLIGENCE_OSINT"
  elif [[ "$name" =~ (facebook|linkedin|twitter|discord|telegram|reddit|tiktok|youtube|social-media|email-intel) ]]; then echo "SOCIAL_MEDIA_INTEL"
  elif [[ "$name" =~ (czech|registry|court|municipal|district|regional|constitutional|supreme-court) ]]; then echo "CZECH_REGIONAL"
  elif [[ "$name" =~ (evolution|evolve|genetic|mycelial|mycelium|darwinian|mendelian|neuro|swarm|emergence) ]]; then echo "EVOLUTION_GENETICS"
  elif [[ "$name" =~ (quality|qdp|enforcement|cascade|credo|coverage|regression|bypass) ]]; then echo "QUALITY_ENFORCEMENT"
  elif [[ "$name" =~ (llm|chatgpt|gemini|ollama|openrouter|local-llm) ]]; then echo "LLM_AI_INTEGRATION"
  elif [[ "$name" =~ (gitlab|cicd|ci-yaml|ci-) ]]; then echo "GITLAB_CICD"
  elif [[ "$name" =~ (architect|architecture|pattern|adapter|strangler|anti-corruption|microservice|distributed|event-driven|messaging|service-mesh|scalability|realtime) ]]; then echo "ARCHITECTURE_PATTERNS"
  elif [[ "$name" =~ (database|postgresql|data-|etl|migration|replication|caching) ]]; then echo "DATABASE_DATA"
  elif [[ "$name" =~ (security|penetration|vulnerability|secrets|cloud-security|mobile-security|network-security|wireless|web-application|hawkeye|incident) ]]; then echo "SECURITY"
  elif [[ "$name" =~ (performance|benchmark|profiling|optimization|optimizer) ]]; then echo "PERFORMANCE"
  elif [[ "$name" =~ (test|route.testing|integration-testing|systematic-verifier) ]]; then echo "TESTING"
  elif [[ "$name" =~ (deploy|docker|flyio|infrastructure|devops|zero-downtime|health-monitor|backup|rollback) ]]; then echo "DEPLOYMENT_DEVOPS"
  elif [[ "$name" =~ (session|context|stack-mode|compressor) ]]; then echo "SESSION_CONTEXT"
  elif [[ "$name" =~ (doc|documentation|adr|explain|report) ]]; then echo "DOCUMENTATION"
  elif [[ "$name" =~ (code-|fix-|refactor|debug|consolidation|commit|leon-cleaner|type-|unsafe) ]]; then echo "CODE_QUALITY"
  elif [[ "$name" =~ (financial|billing|crypto|compliance|regulatory|corporate|ma-|investment|pricing|cost) ]]; then echo "FINANCIAL_COMPLIANCE"
  elif [[ "$name" =~ ^aiad- ]]; then echo "AIAD_STANDARD"
  elif [[ "$name" =~ (garden|cultivat) ]]; then echo "GARDEN"
  elif [[ "$name" =~ (presales|proposal|competitor|opportunity|estimator|pricing-strategist) ]]; then echo "PRESALES"
  elif [[ "$name" =~ ^mcp- ]]; then echo "MCP_INTEGRATION"
  elif [[ "$name" =~ (3nl|nabla|trinity|formal|lean-|prolog|bayesian|monte-carlo|epistemic|reasoning|evidence) ]]; then echo "FORMAL_REASONING"
  elif [[ "$name" =~ (pvm|ir-) ]]; then echo "PVM_IR"
  elif [[ "$name" =~ (identity|person|biometric|employee|screening|manipulation|document-auth|hidden-asset|reputation|supplier|cross-border) ]]; then echo "IDENTITY_INVESTIGATION"
  elif [[ "$name" =~ (phoenix|liveview|livebook|ui-flowbite|elixir) ]]; then echo "ELIXIR_PHOENIX"
  elif [[ "$name" =~ ^git- ]]; then echo "GIT_OPERATIONS"
  elif [[ "$name" =~ (coordinator|orchestrator|planner|sequential|multi-agent|cross-domain|cross-pollination|unified|platform-integration|quickstart|shell-setup|scripts-infrastructure) ]]; then echo "COORDINATION"
  else echo "GENERAL"
  fi
}

get_domain_label() {
  case "$1" in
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
  local name="$1"
  if [[ "$name" =~ (supreme|prismatic-supreme) ]]; then echo "L1-SUPREME"
  elif [[ "$name" =~ (commander|command$) ]]; then echo "L2-COMMANDER"
  elif [[ "$name" =~ (coordinator|orchestrator) ]]; then echo "L3-COORDINATOR"
  elif [[ "$name" =~ (specialist|expert|analyst|architect) ]]; then echo "L4-SPECIALIST"
  elif [[ "$name" =~ (engine|controller|executor|generator|validator|sentinel|detector|finder|guard|enforcer|monitor) ]]; then echo "L5-OPERATOR"
  else echo "L4-SPECIALIST"
  fi
}

get_cross_domain_refs() {
  local domain="$1"
  case "$domain" in
    COLOR_TEAM_SECURITY) echo "- **Quality**: [quality-enforcement-commander](quality-enforcement-commander.agent.md) | [quality-gate-enforcer](quality-gate-enforcer.agent.md)
- **Formal**: [trinity-bridge-commander](trinity-bridge-commander.agent.md) | [formal-validator](formal-validator.agent.md)
- **Evolution**: [evolution-orchestrator-supreme](evolution-orchestrator-supreme.agent.md)" ;;
    COMMAND_HIERARCHY) echo "- **Security**: [red-commander](red-commander.agent.md) | [blue-commander](blue-commander.agent.md)
- **Quality**: [quality-enforcement-commander](quality-enforcement-commander.agent.md)
- **Evolution**: [autonomous-evolution-commander](autonomous-evolution-commander.agent.md)" ;;
    INTELLIGENCE_OSINT) echo "- **Social Media**: [facebook-intelligence-specialist](facebook-intelligence-specialist.agent.md) | [linkedin-intelligence-specialist](linkedin-intelligence-specialist.agent.md)
- **Czech**: [czech-business-intelligence-specialist](czech-business-intelligence-specialist.agent.md)
- **Identity**: [identity-intelligence-commander](identity-intelligence-commander.agent.md)" ;;
    SOCIAL_MEDIA_INTEL) echo "- **OSINT**: [osint-intelligence-operative](osint-intelligence-operative.agent.md) | [osint-digital-profile-specialist](osint-digital-profile-specialist.agent.md)
- **Identity**: [person-investigation-mycelial-agent](person-investigation-mycelial-agent.agent.md)
- **Analysis**: [social-media-network-analyst](social-media-network-analyst.agent.md)" ;;
    CZECH_REGIONAL) echo "- **OSINT**: [osint-intelligence-operative](osint-intelligence-operative.agent.md) | [investigate-coordinator](investigate-coordinator.agent.md)
- **Legal**: [osint-legal-economic-risk-specialist](osint-legal-economic-risk-specialist.agent.md)
- **Compliance**: [regulatory-intelligence-commander](regulatory-intelligence-commander.agent.md)" ;;
    EVOLUTION_GENETICS) echo "- **Quality**: [quality-enforcement-commander](quality-enforcement-commander.agent.md) | [cascade-quality-specialist](cascade-quality-specialist.agent.md)
- **Formal**: [trinity-bridge-commander](trinity-bridge-commander.agent.md)
- **AIAD**: [aiad-auto-evolution-supreme](aiad-auto-evolution-supreme.agent.md)" ;;
    QUALITY_ENFORCEMENT) echo "- **Code**: [code-quality-commander](code-quality-commander.agent.md) | [code-review-specialist](code-review-specialist.agent.md)
- **Testing**: [test-specialist](test-specialist.agent.md) | [integration-testing-specialist](integration-testing-specialist.agent.md)
- **Evolution**: [autoevolve-commander](autoevolve-commander.agent.md)" ;;
    LLM_AI_INTEGRATION) echo "- **MCP**: [mcp-coordination-specialist](mcp-coordination-specialist.agent.md) | [mcp-service-controller](mcp-service-controller.agent.md)
- **Performance**: [performance-optimization-conductor](performance-optimization-conductor.agent.md)
- **Architecture**: [system-architecture-specialist](system-architecture-specialist.agent.md)" ;;
    GITLAB_CICD) echo "- **Deployment**: [deployment-commander](deployment-commander.agent.md) | [flyio-deployment-specialist](flyio-deployment-specialist.agent.md)
- **Quality**: [quality-gate-enforcer](quality-gate-enforcer.agent.md)
- **Git**: [git-specialist](git-specialist.agent.md)" ;;
    ARCHITECTURE_PATTERNS) echo "- **Elixir**: [elixir-architect](elixir-architect.agent.md) | [phoenix-liveview-specialist](phoenix-liveview-specialist.agent.md)
- **Database**: [database-architecture-specialist](database-architecture-specialist.agent.md)
- **Performance**: [performance-specialist](performance-specialist.agent.md)" ;;
    DATABASE_DATA) echo "- **Architecture**: [system-architecture-specialist](system-architecture-specialist.agent.md)
- **Performance**: [database-performance-specialist](database-performance-specialist.agent.md)
- **DevOps**: [deployment-commander](deployment-commander.agent.md)" ;;
    SECURITY) echo "- **Color Team**: [red-commander](red-commander.agent.md) | [blue-commander](blue-commander.agent.md)
- **Compliance**: [compliance-auditing-specialist](compliance-auditing-specialist.agent.md)
- **Perimeter**: [hawkeye-security-auditor](hawkeye-security-auditor.agent.md)" ;;
    PERFORMANCE) echo "- **Database**: [database-performance-specialist](database-performance-specialist.agent.md)
- **Architecture**: [scalability-architect](scalability-architect.agent.md)
- **Testing**: [test-specialist](test-specialist.agent.md)" ;;
    TESTING) echo "- **Quality**: [quality-enforcement-commander](quality-enforcement-commander.agent.md) | [coverage-enforcement-supreme](coverage-enforcement-supreme.agent.md)
- **Code**: [fix-specialist](fix-specialist.agent.md) | [debug-investigation-specialist](debug-investigation-specialist.agent.md)
- **CI/CD**: [cicd-coordinator](cicd-coordinator.agent.md)" ;;
    DEPLOYMENT_DEVOPS) echo "- **CI/CD**: [gitlab-ci-specialist](gitlab-ci-specialist.agent.md) | [cicd-coordinator](cicd-coordinator.agent.md)
- **Security**: [secrets-management-specialist](secrets-management-specialist.agent.md)
- **Monitoring**: [health-monitoring-specialist](health-monitoring-specialist.agent.md)" ;;
    SESSION_CONTEXT) echo "- **Documentation**: [doc-specialist](doc-specialist.agent.md)
- **GitLab**: [session-gitlab-enforcer](session-gitlab-enforcer.agent.md)
- **Coordination**: [multi-agent-coordinator](multi-agent-coordinator.agent.md)" ;;
    DOCUMENTATION) echo "- **Code**: [code-review-specialist](code-review-specialist.agent.md)
- **Session**: [session-context-coordinator](session-context-coordinator.agent.md)
- **Quality**: [quality-enforcement-commander](quality-enforcement-commander.agent.md)" ;;
    CODE_QUALITY) echo "- **Quality**: [quality-enforcement-commander](quality-enforcement-commander.agent.md) | [code-quality-commander](code-quality-commander.agent.md)
- **Testing**: [test-specialist](test-specialist.agent.md)
- **Elixir**: [elixir-architect](elixir-architect.agent.md)" ;;
    FINANCIAL_COMPLIANCE) echo "- **Intelligence**: [business-financial-intelligence-commander](business-financial-intelligence-commander.agent.md)
- **OSINT**: [osint-legal-economic-risk-specialist](osint-legal-economic-risk-specialist.agent.md)
- **Identity**: [identity-intelligence-commander](identity-intelligence-commander.agent.md)" ;;
    AIAD_STANDARD) echo "- **Evolution**: [autoevolve-commander](autoevolve-commander.agent.md)
- **Quality**: [quality-enforcement-commander](quality-enforcement-commander.agent.md)
- **MCP**: [mcp-coordination-specialist](mcp-coordination-specialist.agent.md)" ;;
    GARDEN) echo "- **Code**: [code-consolidation-specialist](code-consolidation-specialist.agent.md)
- **Legacy**: [legacy-integration-specialist](legacy-integration-specialist.agent.md)
- **Patterns**: [universal-pattern-synthesizer](universal-pattern-synthesizer.agent.md)" ;;
    PRESALES) echo "- **Financial**: [financial-intelligence-commander](financial-intelligence-commander.agent.md)
- **Intelligence**: [business-financial-intelligence-commander](business-financial-intelligence-commander.agent.md)
- **Documentation**: [doc-specialist](doc-specialist.agent.md)" ;;
    MCP_INTEGRATION) echo "- **LLM**: [llm-unified-orchestrator](llm-unified-orchestrator.agent.md)
- **AIAD**: [aiad-injection-coordinator](aiad-injection-coordinator.agent.md)
- **Coordination**: [multi-agent-coordinator](multi-agent-coordinator.agent.md)" ;;
    FORMAL_REASONING) echo "- **Quality**: [quality-enforcement-commander](quality-enforcement-commander.agent.md)
- **Security**: [white-verifier-commander](white-verifier-commander.agent.md)
- **Evolution**: [evolution-orchestrator-supreme](evolution-orchestrator-supreme.agent.md)" ;;
    PVM_IR) echo "- **Performance**: [performance-specialist](performance-specialist.agent.md)
- **Architecture**: [system-architecture-specialist](system-architecture-specialist.agent.md)
- **Formal**: [formal-validator](formal-validator.agent.md)" ;;
    IDENTITY_INVESTIGATION) echo "- **OSINT**: [osint-intelligence-operative](osint-intelligence-operative.agent.md) | [investigate-coordinator](investigate-coordinator.agent.md)
- **Czech**: [czech-registry-person-investigator](czech-registry-person-investigator.agent.md)
- **Social**: [social-media-network-analyst](social-media-network-analyst.agent.md)" ;;
    ELIXIR_PHOENIX) echo "- **Architecture**: [system-architecture-specialist](system-architecture-specialist.agent.md)
- **Testing**: [test-specialist](test-specialist.agent.md)
- **Quality**: [code-quality-commander](code-quality-commander.agent.md)" ;;
    GIT_OPERATIONS) echo "- **CI/CD**: [gitlab-ci-specialist](gitlab-ci-specialist.agent.md) | [cicd-coordinator](cicd-coordinator.agent.md)
- **Quality**: [quality-gate-enforcer](quality-gate-enforcer.agent.md)
- **Deployment**: [deployment-commander](deployment-commander.agent.md)" ;;
    COORDINATION) echo "- **Command**: [supreme-coordinator](supreme-coordinator.agent.md) | [archer-supreme](archer-supreme.agent.md)
- **Quality**: [quality-enforcement-commander](quality-enforcement-commander.agent.md)
- **Evolution**: [autoevolve-commander](autoevolve-commander.agent.md)" ;;
    *) echo "- **Platform**: [CLAUDE.md](../../CLAUDE.md) | [AGENT_REGISTRY.md](../../.claude/AGENT_REGISTRY.md)" ;;
  esac
}

# Collect all pending agents
mapfile -t PENDING < <(find "$AGENTS_DIR" -name "*.agent.md" -not -path "*/templates/*" | while read f; do
  if ! grep -q "<!-- CROSSLINK-ENHANCED v1 -->" "$f" 2>/dev/null; then
    echo "$f"
  fi
done | sort)

TOTAL_PENDING=${#PENDING[@]}

if [[ "$BATCH_NUM" == "0" ]] || [[ "$BATCH_NUM" == "status" ]]; then
  echo "=========================================="
  echo "  Remaining Agent Enhancement Status"
  echo "=========================================="
  echo "Pending:  $TOTAL_PENDING agents"
  total_all=$(find "$AGENTS_DIR" -name "*.agent.md" -not -path "*/templates/*" | wc -l)
  enhanced=$((total_all - TOTAL_PENDING))
  echo "Enhanced: $enhanced agents"
  echo "Total:    $total_all agents"
  echo "Batches:  $(( (TOTAL_PENDING + BATCH_SIZE - 1) / BATCH_SIZE ))"
  echo ""
  echo "Usage: $0 <batch_number|all>"
  exit 0
fi

if [[ "$BATCH_NUM" == "all" ]]; then
  echo "Processing ALL $TOTAL_PENDING remaining agents..."
  echo ""
  processed=0
  batch_count=0

  for agent_file in "${PENDING[@]}"; do
    name=$(basename "$agent_file" .agent.md)
    domain=$(classify_agent "$name")
    domain_label=$(get_domain_label "$domain")
    authority=$(get_authority_level "$name")

    # Determine relative path for navigation links
    # Files in subdirectories need ../ prefix adjusted
    rel_dir=$(dirname "$agent_file")
    if [[ "$rel_dir" == "$AGENTS_DIR" ]]; then
      nav_prefix="../.."
      aiad_prefix=".."
    else
      nav_prefix="../../.."
      aiad_prefix="../.."
    fi

    # Get related agents in same domain (up to 8)
    related=""
    rel_count=0
    for other in "$AGENTS_DIR"/*.agent.md; do
      other_name=$(basename "$other" .agent.md)
      if [[ "$other_name" == "$name" ]]; then continue; fi
      other_domain=$(classify_agent "$other_name")
      if [[ "$other_domain" == "$domain" ]]; then
        related="$related- [$other_name]($other_name.agent.md)
"
        rel_count=$((rel_count + 1))
        if [[ $rel_count -ge 8 ]]; then break; fi
      fi
    done

    cross_refs=$(get_cross_domain_refs "$domain")

    cat >> "$agent_file" << ENHANCEMENT


---

<!-- CROSSLINK-ENHANCED v1 -->

## Platform Navigation

| Resource | Link |
|----------|------|
| Platform Overview | [CLAUDE.md](${nav_prefix}/CLAUDE.md) |
| Agent Registry | [AGENT_REGISTRY.md](${nav_prefix}/.claude/AGENT_REGISTRY.md) |
| Command Registry | [COMMAND_REGISTRY.md](${nav_prefix}/.claude/COMMAND_REGISTRY.md) |
| AIAD Standard | [README.md](${aiad_prefix}/README.md) |

## Agent Classification

| Property | Value |
|----------|-------|
| **Domain** | ${domain_label} |
| **Authority** | ${authority} |
| **Agent ID** | \`${name}\` |

## Related Agents (${domain_label})

${related}
## Cross-Domain References

${cross_refs}

---

*Enhanced with cross-linking v1 | Domain: ${domain_label} | Authority: ${authority}*
ENHANCEMENT

    processed=$((processed + 1))
    if (( processed % BATCH_SIZE == 0 )); then
      batch_count=$((batch_count + 1))
      echo "  Batch $batch_count complete ($processed / $TOTAL_PENDING)"
    fi
    echo "  ENHANCED: $name [$domain_label] [$authority]"
  done

  echo ""
  echo "=========================================="
  echo "  Enhancement Complete"
  echo "=========================================="
  echo "Processed: $processed / $TOTAL_PENDING agents"

  total_all=$(find "$AGENTS_DIR" -name "*.agent.md" -not -path "*/templates/*" | wc -l)
  total_enhanced=$(find "$AGENTS_DIR" -name "*.agent.md" -not -path "*/templates/*" -exec grep -l "<!-- CROSSLINK-ENHANCED v1 -->" {} \; | wc -l)
  echo "Overall:   $total_enhanced / $total_all enhanced"
  exit 0
fi

# Process specific batch
start_idx=$(( (BATCH_NUM - 1) * BATCH_SIZE ))
end_idx=$((start_idx + BATCH_SIZE))
if [[ $end_idx -gt $TOTAL_PENDING ]]; then end_idx=$TOTAL_PENDING; fi

if [[ $start_idx -ge $TOTAL_PENDING ]]; then
  echo "Batch $BATCH_NUM exceeds pending agents ($TOTAL_PENDING). All done."
  exit 0
fi

echo "=========================================="
echo "  Processing Batch $BATCH_NUM ($((start_idx+1)) to $end_idx of $TOTAL_PENDING)"
echo "=========================================="

processed=0
for (( i=start_idx; i<end_idx; i++ )); do
  agent_file="${PENDING[$i]}"
  name=$(basename "$agent_file" .agent.md)
  domain=$(classify_agent "$name")
  domain_label=$(get_domain_label "$domain")
  authority=$(get_authority_level "$name")

  rel_dir=$(dirname "$agent_file")
  if [[ "$rel_dir" == "$AGENTS_DIR" ]]; then
    nav_prefix="../.."
    aiad_prefix=".."
  else
    nav_prefix="../../.."
    aiad_prefix="../.."
  fi

  related=""
  rel_count=0
  for other in "$AGENTS_DIR"/*.agent.md; do
    other_name=$(basename "$other" .agent.md)
    if [[ "$other_name" == "$name" ]]; then continue; fi
    other_domain=$(classify_agent "$other_name")
    if [[ "$other_domain" == "$domain" ]]; then
      related="$related- [$other_name]($other_name.agent.md)
"
      rel_count=$((rel_count + 1))
      if [[ $rel_count -ge 8 ]]; then break; fi
    fi
  done

  cross_refs=$(get_cross_domain_refs "$domain")

  cat >> "$agent_file" << ENHANCEMENT


---

<!-- CROSSLINK-ENHANCED v1 -->

## Platform Navigation

| Resource | Link |
|----------|------|
| Platform Overview | [CLAUDE.md](${nav_prefix}/CLAUDE.md) |
| Agent Registry | [AGENT_REGISTRY.md](${nav_prefix}/.claude/AGENT_REGISTRY.md) |
| Command Registry | [COMMAND_REGISTRY.md](${nav_prefix}/.claude/COMMAND_REGISTRY.md) |
| AIAD Standard | [README.md](${aiad_prefix}/README.md) |

## Agent Classification

| Property | Value |
|----------|-------|
| **Domain** | ${domain_label} |
| **Authority** | ${authority} |
| **Agent ID** | \`${name}\` |

## Related Agents (${domain_label})

${related}
## Cross-Domain References

${cross_refs}

---

*Enhanced with cross-linking v1 | Domain: ${domain_label} | Authority: ${authority}*
ENHANCEMENT

  processed=$((processed + 1))
  echo "  ENHANCED: $name [$domain_label] [$authority]"
done

echo ""
echo "Batch $BATCH_NUM: $processed agents processed"
echo "Remaining: $((TOTAL_PENDING - end_idx))"
