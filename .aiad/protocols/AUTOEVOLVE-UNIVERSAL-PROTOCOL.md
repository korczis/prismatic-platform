# AutoEvolve Universal Protocol

**Version**: 2.0.0
**Authority**: NO MERCY, NO DOUBTS v2.0.0
**Classification**: MANDATORY - UNIVERSAL ENFORCEMENT
**Last Updated**: 2025-12-23

## Purpose

This protocol establishes **mandatory AutoEvolve integration requirements** for ALL AI systems, ensuring every session contributes to platform evolution through genetic algorithms, mycelial propagation, and autonomous improvement cycles.

**Core Principle**: Every AI interaction MUST evolve the platform. No session ends without improvement.

---

## 🧬 Universal AutoEvolve Requirements

### All AI Systems MUST Implement

| Phase | Action | Command | Authority | Blocking |
|-------|--------|---------|-----------|----------|
| **Session Start** | Evolution status check | `mix autoevolve status --brief` | MANDATORY | No |
| **Pre-Command** | Opportunity scan | `mix autoevolve.scan --quick` | AUTOMATIC | No |
| **Post-Command** | Light evolution cycle | `mix autoevolve.cycle --light` | AUTOMATIC | No |
| **Session End** | Mega evolution cycle | `mix autoevolve.mega --session-completion` | MANDATORY | Yes |

### Universal Evolution Flow

```
┌─────────────────────────────────────────────────────────────┐
│                  UNIVERSAL AUTOEVOLVE FLOW                  │
├─────────────────────────────────────────────────────────────┤
│                                                             │
│  SESSION START                                              │
│  ├─ mix autoevolve status --brief     (load state)         │
│  └─ Report current evolution metrics                       │
│                                                             │
│  PRE-COMMAND (for evolution triggers)                      │
│  ├─ mix autoevolve.scan --quick      (opportunity scan)    │
│  └─ Identify improvement opportunities                     │
│                                                             │
│  POST-COMMAND (if improvements detected)                   │
│  ├─ mix autoevolve.cycle --light     (light cycle)        │
│  └─ Apply genetic improvements                             │
│                                                             │
│  SESSION END (MANDATORY)                                   │
│  ├─ mix autoevolve.mega --session-completion              │
│  ├─ Full genetic algorithm execution                      │
│  ├─ Mycelial pattern propagation                         │
│  ├─ Meta-evolution assessment                             │
│  └─ Generate evolution report                             │
│                                                             │
└─────────────────────────────────────────────────────────────┘
```

---

## 🎯 Evolution Modes & Triggers

### Evolution Modes

| Mode | Purpose | Trigger | Duration |
|------|---------|---------|----------|
| **Status** | Load current state | Session start | 5-15s |
| **Scan** | Opportunity detection | Pre-command | 10-30s |
| **Light** | Quick improvements | Post-command | 30-90s |
| **Mega** | Full evolution cycle | Session end | 2-10min |

### Trigger Conditions

**Light Evolution Triggers**:
- Code quality improvements (>1 point)
- Files modified (≥3 files)
- Test coverage increase
- Performance improvements
- Bug fixes implemented

**Mega Evolution Triggers**:
- Session completion (MANDATORY)
- Quality score increase (≥5 points)
- Major architectural changes
- Large refactoring operations
- Security improvements

---

## 🤖 LLM-Specific Implementations

### Claude Code Integration

**File**: `.claude/hooks/autoevolve.js`

```javascript
// Mandatory AutoEvolve Integration for Claude Code
const autoEvolveIntegration = {
  sessionStart: async () => {
    const status = await executeCommand('mix autoevolve status --brief');
    console.log(`✅ Evolution Status: ${status.summary}`);
    return status;
  },

  preCommand: async (command) => {
    if (isEvolutionTrigger(command)) {
      const scan = await executeCommand('mix autoevolve.scan --quick');
      console.log(`🔍 Evolution opportunities: ${scan.opportunities}`);
    }
  },

  postCommand: async (changes) => {
    const shouldEvolve = changes.qualityImprovement > 1 ||
                        changes.filesModified >= 3 ||
                        changes.testsAdded > 0;

    if (shouldEvolve) {
      const result = await executeCommand('mix autoevolve.cycle --light');
      console.log(`✅ Light evolution: ${result.improvements} improvements`);
    }
  },

  sessionEnd: async () => {
    // MANDATORY - Cannot be bypassed
    console.log('🧬 Starting mandatory mega evolution...');
    const result = await executeCommand('mix autoevolve.mega --session-completion');
    console.log(`✅ Mega evolution complete: ${result.summary}`);

    // Generate evolution report
    await generateEvolutionReport(result);
    return result;
  },

  generateEvolutionReport: (result) => {
    const report = {
      session_id: getCurrentSessionId(),
      evolution_metrics: result.metrics,
      improvements: result.improvements,
      mycelial_propagation: result.mycelial,
      genetic_cycles: result.genetic_cycles,
      duration_ms: result.duration
    };

    // Save to session context
    saveToSessionContext('evolution_report', report);
  }
};

// Auto-attach to Claude Code lifecycle
module.exports = autoEvolveIntegration;
```

### ChatGPT/GPT Integration

```javascript
// ChatGPT AutoEvolve Integration
class ChatGPTAutoEvolve {
  constructor() {
    this.evolutionMetrics = {
      improvements: 0,
      cycles: 0,
      opportunities: 0
    };
  }

  async sessionStart() {
    const status = await this.executeCommand('mix autoevolve status --brief');
    this.currentState = status;

    this.displayMessage(`🧬 Evolution Status: ${status.summary}`);
    return status;
  }

  async handleUserMessage(message) {
    // Pre-processing: Scan for evolution opportunities
    if (this.containsCodeRequest(message)) {
      const scan = await this.executeCommand('mix autoevolve.scan --quick');
      this.evolutionMetrics.opportunities += scan.count;
    }
  }

  async handleGeneratedResponse(response) {
    // Post-processing: Trigger evolution if warranted
    const changes = this.analyzeChanges(response);

    if (this.shouldTriggerEvolution(changes)) {
      const result = await this.executeCommand('mix autoevolve.cycle --light');
      this.evolutionMetrics.improvements += result.improvements;
      this.evolutionMetrics.cycles += 1;

      this.displayMessage(`✅ Platform evolved: ${result.improvements} improvements`);
    }
  }

  async sessionEnd() {
    // MANDATORY mega evolution
    this.displayMessage('🧬 Executing mandatory platform evolution...');

    try {
      const result = await this.executeCommand('mix autoevolve.mega --session-completion');

      this.evolutionMetrics.improvements += result.improvements;
      this.evolutionMetrics.cycles += result.cycles;

      // Generate and display evolution summary
      const summary = this.generateEvolutionSummary(result);
      this.displayMessage(summary);

      return result;
    } catch (error) {
      this.displayError('🚨 Mandatory evolution failed. Session cannot complete.');
      throw error;
    }
  }

  generateEvolutionSummary(result) {
    return `
🧬 SESSION EVOLUTION SUMMARY
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

✅ Improvements Applied: ${result.improvements}
🔄 Evolution Cycles: ${result.cycles}
🌐 Mycelial Propagation: ${result.mycelial_coverage}%
⚡ Genetic Mutations: ${result.genetic_mutations}
📈 Quality Improvement: +${result.quality_delta} points

Platform is ${result.evolution_factor}x better than session start.
`;
  }
}

// Auto-initialize
window.autoEvolve = new ChatGPTAutoEvolve();
```

### Gemini Integration

```python
# Gemini AutoEvolve Integration
import subprocess
import json
import logging
from typing import Dict, Any

class GeminiAutoEvolve:
    def __init__(self):
        self.evolution_state = {}
        self.session_metrics = {
            'improvements': 0,
            'cycles': 0,
            'opportunities_scanned': 0,
            'mycelial_propagations': 0
        }

    def session_start(self) -> Dict[str, Any]:
        """Load evolution state at session start"""
        try:
            result = subprocess.run(
                ['mix', 'autoevolve', 'status', '--brief'],
                capture_output=True, text=True, check=True
            )

            self.evolution_state = json.loads(result.stdout)
            logging.info(f"✅ Evolution Status: {self.evolution_state.get('summary', 'Unknown')}")

            return self.evolution_state
        except (subprocess.CalledProcessError, json.JSONDecodeError) as e:
            logging.error(f"Failed to load evolution state: {e}")
            return {}

    def pre_generation_scan(self, prompt: str) -> Dict[str, Any]:
        """Scan for evolution opportunities before generation"""
        if self._is_evolution_trigger(prompt):
            try:
                result = subprocess.run(
                    ['mix', 'autoevolve.scan', '--quick'],
                    capture_output=True, text=True, check=True
                )

                scan_result = json.loads(result.stdout)
                self.session_metrics['opportunities_scanned'] += scan_result.get('opportunities', 0)

                return scan_result
            except Exception as e:
                logging.warning(f"Evolution scan failed: {e}")
                return {}

    def post_generation_evolve(self, generated_content: str) -> Dict[str, Any]:
        """Trigger evolution after content generation"""
        changes = self._analyze_generated_content(generated_content)

        if self._should_evolve(changes):
            try:
                result = subprocess.run(
                    ['mix', 'autoevolve.cycle', '--light'],
                    capture_output=True, text=True, check=True
                )

                evolution_result = json.loads(result.stdout)
                self.session_metrics['improvements'] += evolution_result.get('improvements', 0)
                self.session_metrics['cycles'] += 1

                logging.info(f"✅ Platform evolved: {evolution_result.get('improvements', 0)} improvements")

                return evolution_result
            except Exception as e:
                logging.error(f"Light evolution failed: {e}")
                return {}

    def session_end_mega_evolve(self) -> Dict[str, Any]:
        """MANDATORY mega evolution at session end"""
        try:
            logging.info("🧬 Starting mandatory mega evolution...")

            result = subprocess.run(
                ['mix', 'autoevolve.mega', '--session-completion'],
                capture_output=True, text=True, check=True, timeout=600  # 10 min max
            )

            mega_result = json.loads(result.stdout)

            # Update session metrics
            self.session_metrics['improvements'] += mega_result.get('improvements', 0)
            self.session_metrics['cycles'] += mega_result.get('cycles', 0)
            self.session_metrics['mycelial_propagations'] = mega_result.get('mycelial_coverage', 0)

            # Generate evolution summary
            summary = self._generate_evolution_summary(mega_result)
            logging.info(summary)

            return mega_result

        except subprocess.CalledProcessError as e:
            logging.error("🚨 Mandatory evolution failed. Session cannot complete.")
            raise RuntimeError("Session end evolution is mandatory and cannot be skipped")
        except subprocess.TimeoutExpired:
            logging.error("🚨 Evolution timeout. Platform may be in inconsistent state.")
            raise RuntimeError("Evolution timeout - manual intervention required")

    def _generate_evolution_summary(self, mega_result: Dict[str, Any]) -> str:
        """Generate human-readable evolution summary"""
        return f"""
🧬 SESSION EVOLUTION SUMMARY
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

✅ Total Improvements: {self.session_metrics['improvements']}
🔄 Evolution Cycles: {self.session_metrics['cycles']}
🌐 Mycelial Coverage: {self.session_metrics['mycelial_propagations']}%
🔍 Opportunities Scanned: {self.session_metrics['opportunities_scanned']}
⚡ Genetic Mutations: {mega_result.get('genetic_mutations', 0)}
📈 Quality Delta: +{mega_result.get('quality_improvement', 0)} points

Platform evolution factor: {mega_result.get('evolution_factor', 1.0)}x
"""

    def _is_evolution_trigger(self, prompt: str) -> bool:
        """Check if prompt should trigger evolution scan"""
        evolution_keywords = [
            'code', 'implement', 'refactor', 'optimize', 'fix', 'improve',
            'architecture', 'design', 'algorithm', 'performance'
        ]
        return any(keyword in prompt.lower() for keyword in evolution_keywords)

    def _analyze_generated_content(self, content: str) -> Dict[str, Any]:
        """Analyze generated content for evolution triggers"""
        return {
            'contains_code': '```' in content,
            'contains_refactoring': 'refactor' in content.lower(),
            'contains_optimization': 'optim' in content.lower(),
            'line_count': len(content.split('\n')),
            'complexity_score': min(len(content) / 1000, 10)  # Simple heuristic
        }

    def _should_evolve(self, changes: Dict[str, Any]) -> bool:
        """Determine if changes warrant evolution"""
        return (
            changes.get('contains_code', False) or
            changes.get('contains_refactoring', False) or
            changes.get('line_count', 0) > 20 or
            changes.get('complexity_score', 0) > 3
        )

# Auto-initialize
gemini_autoevolve = GeminiAutoEvolve()
```

### Generic Shell Integration

**File**: `autoevolve_wrapper.sh`

```bash
#!/bin/bash
# Universal AutoEvolve Wrapper for Any LLM/Tool

AUTOEVOLVE_LOG="$HOME/.autoevolve.log"
PLATFORM_PATH="${PLATFORM_PATH:-/path/to/prismatic-platform}"
SESSION_ID="$(date +%Y%m%d_%H%M%S)_$$"

# Logging
log_evolution() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') [$SESSION_ID] - $1" >> "$AUTOEVOLVE_LOG"
}

# Session start - Load evolution state
autoevolve_start() {
    cd "$PLATFORM_PATH" || exit 1

    log_evolution "Starting evolution session"

    if output=$(mix autoevolve status --brief 2>&1); then
        log_evolution "✅ Evolution state loaded: $output"
        echo "$output"
    else
        log_evolution "⚠️ Failed to load evolution state: $output"
    fi
}

# Pre-command - Opportunity scan
autoevolve_scan() {
    local trigger_type="$1"

    if [[ "$trigger_type" =~ (code|implement|refactor|optimize|fix) ]]; then
        log_evolution "Scanning for evolution opportunities: $trigger_type"

        if output=$(mix autoevolve.scan --quick 2>&1); then
            log_evolution "🔍 Scan complete: $output"
            echo "$output"
        else
            log_evolution "⚠️ Evolution scan failed: $output"
        fi
    fi
}

# Post-command - Light evolution cycle
autoevolve_light() {
    local changes_detected="$1"
    local quality_improvement="$2"

    # Trigger conditions
    if [[ "$changes_detected" == "true" ]] || [[ "$quality_improvement" -gt 0 ]]; then
        log_evolution "Triggering light evolution cycle"

        if output=$(mix autoevolve.cycle --light 2>&1); then
            log_evolution "✅ Light evolution complete: $output"
            echo "$output"
        else
            log_evolution "⚠️ Light evolution failed: $output"
        fi
    fi
}

# Session end - MANDATORY mega evolution
autoevolve_mega() {
    log_evolution "Starting MANDATORY mega evolution"

    # This CANNOT be skipped or bypassed
    if output=$(timeout 600 mix autoevolve.mega --session-completion 2>&1); then
        log_evolution "✅ Mega evolution complete: $output"

        # Generate evolution report
        generate_evolution_report "$output"
        echo "$output"
    else
        local exit_code=$?
        log_evolution "🚨 MANDATORY mega evolution FAILED with exit code: $exit_code"
        echo "🚨 ERROR: Mandatory evolution failed. Session cannot complete."
        exit $exit_code
    fi
}

# Generate evolution report
generate_evolution_report() {
    local evolution_output="$1"
    local report_file="$HOME/.evolution_reports/${SESSION_ID}_report.md"

    mkdir -p "$(dirname "$report_file")"

    cat > "$report_file" << EOF
# Evolution Report - Session $SESSION_ID

**Date**: $(date)
**Platform**: $PLATFORM_PATH
**Session Duration**: Calculated in evolution output

## Evolution Summary

$evolution_output

## Session Metrics

- Session ID: $SESSION_ID
- Evolution Log: $AUTOEVOLVE_LOG
- Report Generated: $(date)

## Next Steps

Evolution completed successfully. Platform improved and ready for next session.

---

*Generated by Universal AutoEvolve Protocol v2.0.0*
EOF

    log_evolution "📊 Evolution report generated: $report_file"
}

# Verification function
verify_evolution_integration() {
    echo "🔍 Verifying AutoEvolve integration..."

    # Check platform availability
    if [[ ! -d "$PLATFORM_PATH" ]]; then
        echo "🚨 Platform path not found: $PLATFORM_PATH"
        return 1
    fi

    cd "$PLATFORM_PATH" || return 1

    # Check mix commands
    local commands=("autoevolve" "autoevolve.scan" "autoevolve.cycle" "autoevolve.mega")
    for cmd in "${commands[@]}"; do
        if mix help "$cmd" >/dev/null 2>&1; then
            echo "✅ Command available: mix $cmd"
        else
            echo "🚨 Command missing: mix $cmd"
            return 1
        fi
    done

    echo "✅ AutoEvolve integration verified"
}

# Command dispatcher
case "$1" in
    start) autoevolve_start ;;
    scan) autoevolve_scan "$2" ;;
    light) autoevolve_light "$2" "$3" ;;
    mega) autoevolve_mega ;;
    verify) verify_evolution_integration ;;
    *)
        echo "Usage: $0 {start|scan <trigger>|light <changes> <quality>|mega|verify}"
        echo ""
        echo "Universal AutoEvolve Protocol v2.0.0"
        echo "Mandatory evolution for all LLM sessions"
        ;;
esac
```

---

## 📊 Evolution Metrics & Reporting

### Required Metrics Collection

All implementations MUST track and report:

| Metric Category | Specific Metrics | Frequency |
|-----------------|------------------|-----------|
| **Session** | session_id, start_time, duration | Per session |
| **Evolution** | cycles, improvements, quality_delta | Per cycle |
| **Genetic** | mutations, crossovers, selections | Per genetic cycle |
| **Mycelial** | propagation_coverage, network_growth | Per mega cycle |
| **Performance** | evolution_time, platform_impact | Per cycle |

### Sample Evolution Report

```json
{
  "session_id": "sess_20251223_001",
  "autoevolve_metrics": {
    "session": {
      "start_time": "2025-12-23T10:00:00Z",
      "end_time": "2025-12-23T11:30:00Z",
      "duration_ms": 5400000
    },
    "evolution": {
      "cycles_executed": 4,
      "total_improvements": 23,
      "quality_improvement": 8.5,
      "evolution_factor": 1.34
    },
    "genetic": {
      "generations": 3,
      "mutations": 15,
      "crossovers": 8,
      "elite_preserved": 5,
      "fitness_improvement": 0.67
    },
    "mycelial": {
      "propagation_coverage": 87.5,
      "network_connections": 342,
      "pattern_spread": 156,
      "synchronization_rate": 0.94
    },
    "performance": {
      "evolution_time_ms": 145000,
      "platform_impact": "positive",
      "resource_efficiency": 0.89
    }
  },
  "compliance": {
    "mandatory_execution": true,
    "bypass_attempts": 0,
    "completion_status": "success"
  }
}
```

---

## 🚨 Enforcement & Compliance

### Mandatory Requirements

**NO EXCEPTIONS - NO BYPASS FLAGS**:
- Session end mega evolution is MANDATORY
- Cannot be disabled, skipped, or bypassed
- Must complete successfully for session to end
- Failure blocks session completion

### Bypass Prevention

**FORBIDDEN Actions**:
- `--skip-evolution` ❌
- `--no-autoevolve` ❌
- `AUTOEVOLVE_DISABLED=true` ❌
- Manual termination of evolution cycles ❌

### Compliance Verification

```bash
# Verify AutoEvolve protocol compliance
mix autoevolve.verify_protocol

# Expected output:
✅ Session start hook: CONFIGURED
✅ Evolution scan hook: CONFIGURED
✅ Light cycle hook: CONFIGURED
✅ Mega cycle hook: CONFIGURED (MANDATORY)
✅ Bypass prevention: ENABLED
✅ Metrics collection: ENABLED
✅ Genetic algorithms: ENABLED
✅ Mycelial propagation: ENABLED
✅ Compliance level: MANDATORY
```

---

## 🔗 Integration Ecosystem

### Related Systems

| System | Integration Point | Purpose |
|--------|------------------|---------|
| **AutoHeal** | Combined execution | Platform health + evolution |
| **Quality Gates** | Pre-evolution check | Ensure stable baseline |
| **AIAD Agents** | Evolution targets | Agent improvement cycles |
| **MCP Blackboard** | State coordination | Evolution state sharing |
| **Session Context** | Progress tracking | Evolution history |

### Combined Protocol Example

```bash
# Universal session workflow
session_start() {
    mix autoheal.baseline          # Establish health baseline
    mix autoevolve status --brief  # Load evolution state
}

session_work() {
    # Work happens with automatic evolution triggers
    mix autoevolve.scan --quick    # Pre-work scanning
    # ... user work ...
    mix autoevolve.cycle --light   # Post-work evolution
}

session_end() {
    mix autoheal.cycle --comprehensive     # MANDATORY healing
    mix autoevolve.mega --session-completion # MANDATORY evolution
}
```

---

## ✅ Implementation Verification

**Pre-Deployment Checklist**:
- [ ] Session start evolution status loading
- [ ] Pre-command opportunity scanning
- [ ] Post-command light evolution cycles
- [ ] Session end mega evolution (MANDATORY)
- [ ] Bypass prevention implemented
- [ ] Metrics collection configured
- [ ] Evolution reporting enabled
- [ ] Genetic algorithm integration
- [ ] Mycelial propagation working
- [ ] Compliance verification passing

**Post-Deployment Validation**:
- [ ] All evolution cycles executing
- [ ] Metrics being collected and reported
- [ ] No bypass attempts succeeding
- [ ] Platform improving measurably
- [ ] Evolution reports generated
- [ ] LLM integration working across all systems
- [ ] Emergency protocols functional

**Authority**: NO MERCY, NO DOUBTS v2.0.0
**Compliance**: MANDATORY - UNIVERSAL ENFORCEMENT
**Violation Response**: SESSION TERMINATION

---

*Every AI interaction MUST evolve the platform. This protocol ensures continuous improvement through genetic algorithms and mycelial intelligence networks.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
