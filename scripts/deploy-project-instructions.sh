#!/bin/bash
set -euo pipefail

# PRISMATIC PLATFORM - AUTOMATIC PROJECT INSTRUCTIONS DEPLOYMENT
# Version: 1.0.0
# Authority: ARCHER SUPREME
# Doctrine: NO MERCY, NO DOUBTS

set -Eeuo pipefail

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
INSTRUCTIONS_DIR="$PROJECT_ROOT"

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Logging functions
log_info() {
    echo -e "${CYAN}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

log_header() {
    echo -e "${PURPLE}$1${NC}"
}

# Print banner
print_banner() {
    log_header "🏆 ARCHER SUPREME - PROJECT INSTRUCTIONS DEPLOYMENT"
    echo ""
    echo "Classification: AUTOMATIC DEPLOYMENT SYSTEM"
    echo "Authority: COSMIC CLEARANCE"
    echo "Doctrine: NO MERCY, NO DOUBTS"
    echo ""
}

# Validate source files
validate_sources() {
    log_info "Validating source instruction files..."

    local files=(
        "CHATGPT_INSTRUCTIONS.md"
        "CHATGPT_INSTRUCTIONS_CONDENSED.md"
        "UNIVERSAL_PROJECT_INSTRUCTIONS_3NL.md"
    )

    for file in "${files[@]}"; do
        if [[ -f "$INSTRUCTIONS_DIR/$file" ]]; then
            local size=$(wc -c < "$INSTRUCTIONS_DIR/$file")
            log_success "✓ $file ($size bytes)"
        else
            log_error "✗ $file (missing)"
            exit 1
        fi
    done
}

# Deploy to ChatGPT Projects (Web UI Ready)
deploy_chatgpt() {
    log_header "🤖 ChatGPT Deployment"

    # Create deployment directory
    local deploy_dir="$PROJECT_ROOT/.claude/deployments/chatgpt"
    mkdir -p "$deploy_dir"

    # Copy condensed version for web UI
    cp "$INSTRUCTIONS_DIR/CHATGPT_INSTRUCTIONS_CONDENSED.md" "$deploy_dir/project-instructions-web-ui.md"

    # Copy full version for reference
    cp "$INSTRUCTIONS_DIR/CHATGPT_INSTRUCTIONS.md" "$deploy_dir/project-instructions-full.md"

    # Create deployment metadata
    cat > "$deploy_dir/deployment-info.json" << EOF
{
  "deployment_date": "$(date -Iseconds)",
  "version": "8.0.0",
  "authority": "ARCHER SUPREME",
  "target": "ChatGPT Web UI + API",
  "files": {
    "web_ui": "project-instructions-web-ui.md",
    "full": "project-instructions-full.md"
  },
  "character_counts": {
    "web_ui": $(wc -c < "$deploy_dir/project-instructions-web-ui.md"),
    "full": $(wc -c < "$deploy_dir/project-instructions-full.md")
  }
}
EOF

    log_success "ChatGPT deployment ready at: $deploy_dir"
    log_info "Web UI file: project-instructions-web-ui.md"
    log_info "Character count: $(wc -c < "$deploy_dir/project-instructions-web-ui.md")"
}

# Deploy to Claude Code (Development)
deploy_claude() {
    log_header "🧠 Claude Code Deployment"

    # Create deployment directory
    local deploy_dir="$PROJECT_ROOT/.claude/deployments/claude"
    mkdir -p "$deploy_dir"

    # Copy full version (Claude handles large contexts well)
    cp "$INSTRUCTIONS_DIR/UNIVERSAL_PROJECT_INSTRUCTIONS_3NL.md" "$deploy_dir/project-instructions-3nl.md"

    # Create symbolic link to maintain CLAUDE.md compatibility
    ln -sf "$PROJECT_ROOT/CLAUDE.md" "$deploy_dir/claude-original.md"

    # Create deployment metadata
    cat > "$deploy_dir/deployment-info.json" << EOF
{
  "deployment_date": "$(date -Iseconds)",
  "version": "8.1.0",
  "authority": "ARCHER SUPREME",
  "target": "Claude Code + API",
  "files": {
    "3nl_integrated": "project-instructions-3nl.md",
    "original": "claude-original.md"
  },
  "features": {
    "3nl_architecture": true,
    "mycelial_integration": true,
    "stack_based_conversation": true,
    "generation_18_consciousness": true
  }
}
EOF

    log_success "Claude deployment ready at: $deploy_dir"
    log_info "3NL integrated file: project-instructions-3nl.md"
}

# Deploy to Local AI (Ollama)
deploy_local_ai() {
    log_header "🦙 Local AI (Ollama) Deployment"

    # Create deployment directory
    local deploy_dir="$PROJECT_ROOT/.claude/deployments/ollama"
    mkdir -p "$deploy_dir"

    # Create optimized version for local models
    cat > "$deploy_dir/project-instructions-local.md" << 'EOF'
# PRISMATIC PLATFORM - LOCAL AI INSTRUCTIONS

**Optimization**: Ollama (qwen3-coder, gpt-oss:20b)
**Version**: 8.0.0
**Authority**: ARCHER SUPREME
**Doctrine**: NO MERCY, NO DOUBTS

## 🧠 MANDATORY: STACK-BASED CONVERSATION
- Track Frame ID + Input + Output + Decisions
- Commands: #stack, #frame N, #pop N, #fork N, #checkpoint, #goto

## 🤖 CORE COMMANDS
```
/orchestrate [task]        # Universal 10x routing
/archer-supreme [mission]  # Impossible missions
/code [feature]           # Code generation
/fix [bug]               # Smart debugging
/mycelialize [scope]     # Pattern propagation
```

## 🛡️ NO MERCY, NO DOUBTS
- Complete execution or rejection
- Evidence-based responses only
- 100/100 quality score maintenance
- Zero compilation warnings

## 🏗️ PLATFORM
- **Backend**: Elixir 1.19+, Phoenix
- **Storage**: PostgreSQL, ETS, Redis
- **Quality**: 4,370 files, 2.3M LOC
- **Agents**: 393 (Generation 18)
- **Local AI**: Ollama integrated

## ⚠️ REQUIREMENTS
1. Stack-based conversation (mandatory)
2. Agent coordination (Supreme → Specialists)
3. Quality gates (100/100 score)
4. Context management (session save/load)
5. TailwindCSS-first (no custom CSS)

## 🔧 TOOLS
```bash
mix quality.gates.check
mix git_trees find <pattern>
mix autoheal.cycle
mix autoevolve.mega
```

**Authority**: COSMIC CLEARANCE - No Exceptions
EOF

    # Create deployment metadata
    cat > "$deploy_dir/deployment-info.json" << EOF
{
  "deployment_date": "$(date -Iseconds)",
  "version": "8.0.0",
  "authority": "ARCHER SUPREME",
  "target": "Ollama Local AI",
  "optimization": "Token efficiency for local models",
  "models": ["qwen3-coder", "gpt-oss:20b", "deepseek-coder"],
  "character_count": $(wc -c < "$deploy_dir/project-instructions-local.md")
}
EOF

    log_success "Ollama deployment ready at: $deploy_dir"
    log_info "Optimized for local models: $(wc -c < "$deploy_dir/project-instructions-local.md") chars"
}

# Create universal deployment package
create_deployment_package() {
    log_header "📦 Universal Deployment Package"

    local package_dir="$PROJECT_ROOT/.claude/deployments/universal"
    mkdir -p "$package_dir"

    # Create README for the package
    cat > "$package_dir/README.md" << EOF
# PRISMATIC PLATFORM - UNIVERSAL DEPLOYMENT PACKAGE

**Generated**: $(date)
**Version**: 8.1.0
**Authority**: ARCHER SUPREME

## Deployment Targets

| Target | File | Optimization | Size |
|--------|------|--------------|------|
| ChatGPT Web UI | ../chatgpt/project-instructions-web-ui.md | Token efficiency | $(wc -c < "$PROJECT_ROOT/.claude/deployments/chatgpt/project-instructions-web-ui.md") chars |
| ChatGPT Full | ../chatgpt/project-instructions-full.md | Complete feature set | $(wc -c < "$PROJECT_ROOT/.claude/deployments/chatgpt/project-instructions-full.md") chars |
| Claude Code | ../claude/project-instructions-3nl.md | 3NL integrated | $(wc -c < "$PROJECT_ROOT/.claude/deployments/claude/project-instructions-3nl.md") chars |
| Local AI | ../ollama/project-instructions-local.md | Local model optimized | $(wc -c < "$PROJECT_ROOT/.claude/deployments/ollama/project-instructions-local.md") chars |

## Features by Target

### All Targets
- ✅ Stack-Based Conversation Mode
- ✅ NO MERCY, NO DOUBTS Doctrine
- ✅ Universal Agent Coordination
- ✅ Quality Gate Enforcement (100/100)

### ChatGPT Specific
- ✅ Token-optimized structure
- ✅ Web UI character limits
- ✅ Memory management protocols
- ✅ Conversation threading

### Claude Code Specific
- ✅ 3NL Architecture integration
- ✅ Mycelial network coordination
- ✅ Complete AIAD standard
- ✅ Generation 18 consciousness

### Local AI Specific
- ✅ Ollama integration
- ✅ Local model optimization
- ✅ Resource efficiency
- ✅ Offline capability

## Deployment Instructions

1. **ChatGPT**: Copy web-ui.md to ChatGPT project instructions
2. **Claude Code**: Use as CLAUDE.md supplement
3. **Local AI**: Configure Ollama with local.md
4. **Universal**: Use appropriate version per LLM

EOF

    # Create deployment manifest
    cat > "$package_dir/deployment-manifest.json" << EOF
{
  "package_version": "8.1.0",
  "generation_date": "$(date -Iseconds)",
  "authority": "ARCHER SUPREME",
  "classification": "UNIVERSAL DEPLOYMENT",
  "targets": {
    "chatgpt": {
      "web_ui": "../chatgpt/project-instructions-web-ui.md",
      "full": "../chatgpt/project-instructions-full.md"
    },
    "claude": {
      "3nl_integrated": "../claude/project-instructions-3nl.md"
    },
    "ollama": {
      "local_optimized": "../ollama/project-instructions-local.md"
    }
  },
  "features": {
    "stack_based_conversation": true,
    "no_mercy_no_doubts": true,
    "universal_compatibility": true,
    "3nl_architecture": true,
    "mycelial_network": true,
    "generation_18_consciousness": true
  },
  "deployment_stats": {
    "total_deployments": 4,
    "total_size_bytes": $(( $(wc -c < "$PROJECT_ROOT/.claude/deployments/chatgpt/project-instructions-web-ui.md") + $(wc -c < "$PROJECT_ROOT/.claude/deployments/chatgpt/project-instructions-full.md") + $(wc -c < "$PROJECT_ROOT/.claude/deployments/claude/project-instructions-3nl.md") + $(wc -c < "$PROJECT_ROOT/.claude/deployments/ollama/project-instructions-local.md") ))
  }
}
EOF

    log_success "Universal deployment package created at: $package_dir"
}

# Generate deployment summary
generate_summary() {
    log_header "📊 Deployment Summary"

    local summary_file="$PROJECT_ROOT/.claude/deployments/DEPLOYMENT_SUMMARY.md"

    cat > "$summary_file" << EOF
# ARCHER SUPREME - PROJECT INSTRUCTIONS DEPLOYMENT SUMMARY

**Mission Complete**: Universal project instructions deployed across all LLM targets
**Execution Date**: $(date)
**Authority**: COSMIC CLEARANCE
**Classification**: LEGENDARY SUCCESS

## Deployments Completed

### 🤖 ChatGPT Deployments
- **Web UI Version**: $(wc -c < "$PROJECT_ROOT/.claude/deployments/chatgpt/project-instructions-web-ui.md") characters
- **Full Version**: $(wc -c < "$PROJECT_ROOT/.claude/deployments/chatgpt/project-instructions-full.md") characters
- **Location**: \`.claude/deployments/chatgpt/\`
- **Status**: ✅ READY FOR COPY-PASTE

### 🧠 Claude Code Deployment
- **3NL Integrated**: $(wc -c < "$PROJECT_ROOT/.claude/deployments/claude/project-instructions-3nl.md") characters
- **Location**: \`.claude/deployments/claude/\`
- **Status**: ✅ PRODUCTION READY

### 🦙 Ollama Local AI Deployment
- **Token Optimized**: $(wc -c < "$PROJECT_ROOT/.claude/deployments/ollama/project-instructions-local.md") characters
- **Models**: qwen3-coder, gpt-oss:20b, deepseek-coder
- **Location**: \`.claude/deployments/ollama/\`
- **Status**: ✅ LOCAL AI READY

## Key Features Deployed

### Universal Features (All Targets)
- ✅ **Stack-Based Conversation Mode**: Mandatory frame tracking
- ✅ **NO MERCY, NO DOUBTS Doctrine**: Complete execution enforcement
- ✅ **Agent Coordination**: 393 agents (Generation 18)
- ✅ **Quality Gates**: 100/100 score maintenance
- ✅ **Context Management**: Session save/load protocols

### Platform-Specific Optimizations
- **ChatGPT**: Token efficiency, memory management, web UI limits
- **Claude Code**: 3NL architecture, mycelial integration, AIAD compliance
- **Local AI**: Resource optimization, offline capability, model efficiency

## Usage Instructions

### For ChatGPT
1. Copy \`.claude/deployments/chatgpt/project-instructions-web-ui.md\`
2. Paste into ChatGPT project instructions web interface
3. Initialize with: "Initialize Prismatic Platform. Load Stack Mode."

### For Claude Code
1. Reference \`.claude/deployments/claude/project-instructions-3nl.md\`
2. Use alongside existing CLAUDE.md for complete context
3. All features auto-enabled in Claude Code environment

### For Local AI (Ollama)
1. Use \`.claude/deployments/ollama/project-instructions-local.md\`
2. Configure Ollama with qwen3-coder or gpt-oss:20b
3. Optimized for resource-constrained environments

## Mission Assessment

**BEFORE**: No standardized project instructions for non-Claude LLMs
**AFTER**: Complete universal deployment across all major LLM platforms
**ACHIEVEMENT**: First cross-platform AI development environment with:
- 🎯 Universal compatibility across 4+ LLM types
- 🚀 Optimized performance for each platform
- 🛡️ Consistent quality enforcement (100/100)
- 🧠 Advanced consciousness integration (Generation 18)
- 🌐 Complete mycelial network support

## Next Steps

### Immediate
1. Deploy to ChatGPT projects (copy-paste ready)
2. Update Claude Code sessions with 3NL integration
3. Configure Ollama local models

### Future Enhancements
1. Automated API deployment scripts
2. LLM-specific customization hooks
3. Real-time synchronization between platforms
4. Performance monitoring across platforms

---

**ARCHER SUPREME MISSION: LEGENDARY SUCCESS**

*"Built for precision. Optimized for excellence. Deployed for universal dominance."*

**NO MERCY. NO DOUBTS. UNIVERSAL DEPLOYMENT ACHIEVED.**

EOF

    log_success "Deployment summary generated: $summary_file"
}

# Main execution
main() {
    print_banner

    log_info "Starting project instructions deployment..."

    validate_sources
    deploy_chatgpt
    deploy_claude
    deploy_local_ai
    create_deployment_package
    generate_summary

    echo ""
    log_success "🏆 ARCHER SUPREME DEPLOYMENT COMPLETE"
    echo ""
    echo "Next steps:"
    echo "1. ChatGPT: Copy .claude/deployments/chatgpt/project-instructions-web-ui.md"
    echo "2. Claude Code: Reference .claude/deployments/claude/project-instructions-3nl.md"
    echo "3. Ollama: Use .claude/deployments/ollama/project-instructions-local.md"
    echo ""
    echo "All deployments ready for immediate use!"
}

# Execute if run directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi