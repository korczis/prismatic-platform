# AutoHeal Mandatory Integration Guide

**Version**: 2.0.0
**Authority**: NO MERCY, NO DOUBTS v2.0.0
**Classification**: MANDATORY - NO BYPASS FLAGS
**Last Updated**: 2025-12-23

## Purpose

This guide establishes **mandatory integration requirements** for AutoHeal functionality across ALL LLM systems (Claude, ChatGPT, Gemini, etc.) and AI development tools.

**Core Principle**: Every AI session MUST improve platform health. No exceptions.

---

## 🧬 Universal Integration Requirements

### All LLM Systems MUST Implement

| Requirement | Implementation | Enforcement |
|-------------|---------------|-------------|
| **Session Start Baseline** | Execute `mix autoheal.baseline` | MANDATORY |
| **Pre-Command Health Check** | Execute `mix autoheal.monitor --quick` | BLOCKING |
| **Post-Command Healing** | Execute `mix autoheal.cycle --light` | AUTOMATIC |
| **Session End Comprehensive** | Execute `mix autoheal.cycle --comprehensive` | MANDATORY |

### Universal Protocol Flow

```
┌─────────────────────────────────────────────────────────────┐
│                    UNIVERSAL AUTOHEAL FLOW                  │
├─────────────────────────────────────────────────────────────┤
│                                                             │
│  SESSION START                                              │
│  ├─ mix autoheal.baseline     (establish health baseline)   │
│  └─ Load platform state                                     │
│                                                             │
│  PRE-COMMAND (for major commands)                           │
│  ├─ mix autoheal.monitor --quick  (health check)           │
│  └─ Block if critical issues found                         │
│                                                             │
│  POST-COMMAND (if files modified)                          │
│  ├─ mix autoheal.cycle --light   (light healing cycle)     │
│  └─ Report improvements made                               │
│                                                             │
│  SESSION END                                                │
│  ├─ mix autoheal.cycle --comprehensive  (full healing)     │
│  └─ Generate healing report                                │
│                                                             │
└─────────────────────────────────────────────────────────────┘
```

---

## 🎯 Implementation by LLM Type

### Claude Code Integration

**File**: `.claude/hooks/autoheal.js`

```javascript
// Mandatory AutoHeal Integration for Claude Code
const autoHealIntegration = {
  sessionStart: async () => {
    await executeCommand('mix autoheal.baseline');
    console.log('✅ AutoHeal baseline established');
  },

  preCommand: async (command) => {
    if (isMajorCommand(command)) {
      const healthCheck = await executeCommand('mix autoheal.monitor --quick');
      if (healthCheck.critical) {
        throw new Error('🚨 Critical health issues detected. Healing required.');
      }
    }
  },

  postCommand: async (filesModified) => {
    if (filesModified.length >= 3) {
      await executeCommand('mix autoheal.cycle --light');
      console.log('✅ Light healing cycle completed');
    }
  },

  sessionEnd: async () => {
    await executeCommand('mix autoheal.cycle --comprehensive');
    console.log('✅ Comprehensive healing completed');
  }
};

// Auto-attach to Claude Code lifecycle
module.exports = autoHealIntegration;
```

### ChatGPT/GPT Integration

**Implementation**: Web extension or API wrapper

```javascript
// ChatGPT AutoHeal Integration
class ChatGPTAutoHeal {
  constructor() {
    this.baseline = null;
    this.healingEnabled = true;
  }

  async sessionStart() {
    // Execute via API or extension
    this.baseline = await this.executeShellCommand('mix autoheal.baseline');
    this.logMessage('✅ AutoHeal baseline established');
  }

  async preMessage(message) {
    if (this.isCodeGenerationRequest(message)) {
      const health = await this.executeShellCommand('mix autoheal.monitor --quick');
      if (health.critical) {
        return '🚨 Platform health critical. Healing required before code generation.';
      }
    }
  }

  async postMessage(generatedCode) {
    if (this.containsFileModifications(generatedCode)) {
      await this.executeShellCommand('mix autoheal.cycle --light');
      this.logMessage('✅ Light healing triggered by code generation');
    }
  }

  async sessionEnd() {
    await this.executeShellCommand('mix autoheal.cycle --comprehensive');
    this.logMessage('✅ Comprehensive healing completed');
  }
}

// Auto-instantiate
const autoHeal = new ChatGPTAutoHeal();
```

### Gemini Integration

**Implementation**: Browser extension + API integration

```python
# Gemini AutoHeal Integration
import subprocess
import logging

class GeminiAutoHeal:
    def __init__(self):
        self.baseline_established = False
        self.healing_enabled = True

    def session_start(self):
        """Establish AutoHeal baseline on session start"""
        try:
            subprocess.run(['mix', 'autoheal.baseline'], check=True)
            self.baseline_established = True
            logging.info("✅ AutoHeal baseline established")
        except subprocess.CalledProcessError:
            logging.error("🚨 Failed to establish AutoHeal baseline")

    def pre_generation(self, prompt):
        """Health check before code generation"""
        if self.is_code_request(prompt):
            try:
                result = subprocess.run(
                    ['mix', 'autoheal.monitor', '--quick'],
                    capture_output=True, text=True, check=True
                )
                if 'critical' in result.stdout:
                    return "🚨 Critical health issues detected. Healing required."
            except subprocess.CalledProcessError:
                logging.warning("Health check failed")

    def post_generation(self, generated_content):
        """Light healing after content generation"""
        if self.contains_code_modifications(generated_content):
            try:
                subprocess.run(['mix', 'autoheal.cycle', '--light'], check=True)
                logging.info("✅ Light healing cycle completed")
            except subprocess.CalledProcessError:
                logging.error("Light healing failed")

    def session_end(self):
        """Comprehensive healing on session end"""
        try:
            subprocess.run(['mix', 'autoheal.cycle', '--comprehensive'], check=True)
            logging.info("✅ Comprehensive healing completed")
        except subprocess.CalledProcessError:
            logging.error("🚨 Session end healing failed")
```

### Generic LLM Integration

**Shell Script Wrapper**: `autoheal_wrapper.sh`

```bash
#!/bin/bash
# Universal AutoHeal Wrapper for Any LLM

AUTOHEAL_LOG="$HOME/.autoheal.log"
PLATFORM_PATH="${PLATFORM_PATH:-/path/to/prismatic-platform}"

# Logging function
log_autoheal() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') - $1" >> "$AUTOHEAL_LOG"
}

# Session start
autoheal_start() {
    cd "$PLATFORM_PATH" || exit 1
    if mix autoheal.baseline; then
        log_autoheal "✅ AutoHeal baseline established"
    else
        log_autoheal "🚨 Failed to establish baseline"
        exit 1
    fi
}

# Pre-command check
autoheal_pre_check() {
    if [[ "$1" =~ (code|fix|refactor|implement) ]]; then
        if mix autoheal.monitor --quick | grep -q "critical"; then
            echo "🚨 Critical health issues detected. Run 'mix autoheal.cycle' first."
            exit 1
        fi
    fi
}

# Post-command healing
autoheal_post_heal() {
    local files_changed="$1"
    if [ "$files_changed" -ge 3 ]; then
        if mix autoheal.cycle --light; then
            log_autoheal "✅ Light healing cycle completed"
        else
            log_autoheal "⚠️ Light healing failed"
        fi
    fi
}

# Session end
autoheal_end() {
    if mix autoheal.cycle --comprehensive; then
        log_autoheal "✅ Comprehensive healing completed"
    else
        log_autoheal "🚨 Session end healing failed"
        exit 1
    fi
}

# Command dispatcher
case "$1" in
    start) autoheal_start ;;
    pre) autoheal_pre_check "$2" ;;
    post) autoheal_post_heal "$2" ;;
    end) autoheal_end ;;
    *) echo "Usage: $0 {start|pre|post|end}" ;;
esac
```

---

## 🔧 Configuration Files

### AIAD Hook Configuration

**File**: `.aiad/hooks/autoheal.hook.yaml`

```yaml
version: "2.0.0"
name: "autoheal-mandatory"
description: "Mandatory AutoHeal integration for all LLMs"

hooks:
  session_start:
    - name: "autoheal_baseline"
      command: "mix autoheal.baseline"
      blocking: true
      timeout: 60000

  pre_command:
    - name: "autoheal_monitor"
      command: "mix autoheal.monitor --quick"
      blocking: true
      timeout: 30000
      triggers: ["code", "fix", "refactor", "implement"]

  post_command:
    - name: "autoheal_light_cycle"
      command: "mix autoheal.cycle --light"
      blocking: false
      timeout: 45000
      condition: "files_modified >= 3"

  session_end:
    - name: "autoheal_comprehensive"
      command: "mix autoheal.cycle --comprehensive"
      blocking: true
      timeout: 120000

enforcement:
  doctrine: "no-mercy-no-doubts"
  compliance: mandatory
  bypass_prevention: true
```

### Environment Configuration

**File**: `.env.autoheal`

```bash
# AutoHeal Mandatory Configuration
AUTOHEAL_ENABLED=true
AUTOHEAL_MANDATORY=true
AUTOHEAL_BASELINE_ON_START=true
AUTOHEAL_COMPREHENSIVE_ON_END=true
AUTOHEAL_LIGHT_CYCLE_THRESHOLD=3
AUTOHEAL_TIMEOUT_BASELINE=60
AUTOHEAL_TIMEOUT_MONITOR=30
AUTOHEAL_TIMEOUT_LIGHT=45
AUTOHEAL_TIMEOUT_COMPREHENSIVE=120
AUTOHEAL_LOG_LEVEL=info
```

---

## 📊 Monitoring & Metrics

### Health Metrics

All implementations MUST track:

| Metric | Collection | Reporting |
|--------|------------|-----------|
| **Baseline Health Score** | Session start | Required |
| **Health Improvement Delta** | Session end | Required |
| **Healing Cycles Executed** | Per session | Required |
| **Critical Issues Resolved** | Per cycle | Required |
| **Session Health Impact** | Overall | Required |

### Sample Metrics Output

```json
{
  "session_id": "sess_20251223_001",
  "autoheal_metrics": {
    "baseline_score": 92.5,
    "final_score": 97.8,
    "improvement_delta": 5.3,
    "healing_cycles": {
      "light": 3,
      "comprehensive": 1
    },
    "critical_issues_resolved": 2,
    "warnings_resolved": 7,
    "session_duration_ms": 1850000,
    "healing_time_ms": 145000
  }
}
```

---

## 🚨 Enforcement & Compliance

### Bypass Prevention

**NO BYPASS FLAGS ALLOWED**:
- `--skip-autoheal` ❌ FORBIDDEN
- `--no-healing` ❌ FORBIDDEN
- `--disable-autoheal` ❌ FORBIDDEN
- `AUTOHEAL_DISABLED=true` ❌ FORBIDDEN

### Compliance Verification

**Command**: `mix autoheal.verify_integration`

```bash
# Verify AutoHeal integration compliance
mix autoheal.verify_integration

# Expected output:
✅ Session start hook: CONFIGURED
✅ Pre-command hook: CONFIGURED
✅ Post-command hook: CONFIGURED
✅ Session end hook: CONFIGURED
✅ Bypass prevention: ENABLED
✅ Metrics collection: ENABLED
✅ Compliance level: MANDATORY
```

### Violation Reporting

**Violations are logged and reported**:
```bash
# Violation example
🚨 AutoHeal Violation Detected
Session: sess_20251223_002
Violation: Attempted bypass of session-end healing
Command: mix some_command --skip-autoheal
Action: BLOCKED
Authority: NO MERCY, NO DOUBTS v2.0.0
```

---

## 🔗 Related Documentation

- **[AutoEvolve Protocol](AUTOEVOLVE-UNIVERSAL-PROTOCOL.md)** - Mandatory evolution integration
- **[AIAD Hooks](../hooks/mandatory-evolution.hook.yaml)** - Universal hook configuration
- **[Quality Gates](../../.claude/protocols/QUALITY-GATES-PROTOCOL.md)** - Quality enforcement
- **[Session Context](../../.claude/protocols/CONTEXT-MANAGEMENT-PROTOCOL.md)** - Context management

---

## ✅ Implementation Checklist

**Pre-Deployment**:
- [ ] AutoHeal baseline command configured
- [ ] Pre-command health monitoring enabled
- [ ] Post-command light healing enabled
- [ ] Session end comprehensive healing enabled
- [ ] Bypass prevention implemented
- [ ] Metrics collection configured
- [ ] Compliance verification passing

**Post-Deployment**:
- [ ] Session start healing verified
- [ ] Health improvement metrics collected
- [ ] Critical issues resolution tracked
- [ ] LLM integration working across all systems
- [ ] No bypass attempts successful
- [ ] Monitoring alerts configured

**Authority**: NO MERCY, NO DOUBTS v2.0.0
**Compliance**: MANDATORY
**Enforcement**: ABSOLUTE

---

*This integration is non-negotiable. Every AI system interaction MUST improve platform health.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
