# Manipulation Detection Commands

**Version**: 1.0.0
**Status**: Active
**Classification**: Defensive Security

---

## Command Specification

```yaml
command-spec:
  name: manipulation
  version: 1.0.0
  category: security
  subcategory: defense
  authority: analyst

  description: |
    Manipulation detection and defense commands.
    DEFENSIVE ONLY - detects and protects against manipulation patterns.

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory

  subcommands:
    - name: detect
      description: Detect manipulation patterns in content
      usage: /manipulation detect <content>
      options:
        - name: --categories
          type: list
          description: Categories to check (cognitive, emotional, social, informational, technical)
        - name: --min-confidence
          type: float
          default: 0.5
          description: Minimum confidence threshold
        - name: --format
          type: string
          default: text
          description: Output format (text, json, detailed)
      examples:
        - /manipulation detect "Buy now! Limited time only!"
        - /manipulation detect --categories emotional,cognitive "Urgent message"
        - /manipulation detect --min-confidence 0.7 --format json "content"

    - name: protect
      description: Analyze content and add protection annotations
      usage: /manipulation protect <content>
      options:
        - name: --level
          type: string
          default: standard
          description: Protection level (minimal, standard, comprehensive)
        - name: --education
          type: boolean
          default: true
          description: Include educational content

    - name: alert
      description: Generate alert for detected manipulation
      usage: /manipulation alert <detection_result>
      options:
        - name: --severity
          type: string
          description: Override calculated severity

    - name: techniques
      description: List available manipulation techniques
      usage: /manipulation techniques [--category <cat>]
      options:
        - name: --category
          type: string
          description: Filter by category
        - name: --severity
          type: string
          description: Filter by minimum severity

    - name: countermeasures
      description: Get countermeasures for a technique
      usage: /manipulation countermeasures <technique_id>

    - name: health
      description: Check manipulation detection system health
      usage: /manipulation health

    - name: stats
      description: Get detection statistics
      usage: /manipulation stats

    - name: dashboard
      description: Open manipulation detection dashboard
      usage: /manipulation dashboard
```

---

## Usage Examples

### Basic Detection

```bash
# Detect manipulation in content
/manipulation detect "Act now! This limited time offer expires in 24 hours!"

# Expected output:
# MANIPULATION DETECTED
# Confidence: 85.3%
# Primary Technique: emotional.urgency
# Category: Emotional
# Recommendations:
#   - Take time before making decisions
#   - Verify claims independently
```

### Protection

```bash
# Add protection annotations
/manipulation protect "Trust me, everyone is doing it!"

# Output includes:
# - Original content
# - Detected techniques
# - Countermeasures
# - Educational context
```

### Technique Browser

```bash
# List all techniques
/manipulation techniques

# Filter by category
/manipulation techniques --category cognitive

# Get countermeasures for specific technique
/manipulation countermeasures emotional.urgency
```

### System Status

```bash
# Check system health
/manipulation health

# Get statistics
/manipulation stats
```

---

## Safety Guarantees

All manipulation commands operate under strict safety constraints:

1. **WHITE Variant Only**: All commands operate in defensive mode
2. **No Creation**: Commands detect and protect, never create manipulation
3. **No Deployment**: Commands cannot be used against targets
4. **Full Audit Trail**: All operations are logged
5. **Rate Limiting**: Abuse prevention through request throttling
6. **Trinity Gate**: All operations pass formal verification

---

## Agent Integration

The manipulation detection system integrates with:

- **Orchestrator**: Available via `/orchestrate` for coordinated detection
- **Safety Agents**: Integration with prismatic_safety for enhanced protection
- **OSINT Pipeline**: Manipulation detection in intelligence gathering

---

## Related Documentation

- [Manipulation Architecture](../../docs/architecture/PRISMATIC_MANIPULATION_ARCHITECTURE.md)
- [Safety Systems](../../apps/prismatic_safety/CLAUDE.md)
- [Agent Registry](../../.claude/AGENT_REGISTRY.md)

---

**NO MERCY, NO DOUBTS** - Detect and defend. Never create or deploy.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
