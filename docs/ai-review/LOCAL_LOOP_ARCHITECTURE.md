# Local Loop Architecture - AI Review System

**Version**: 1.0.0
**Author**: Tomáš Korcak (korczis)
**Status**: Production Ready
**Last Updated**: 2026-03-16

## Overview

Local Loop Architecture implements a robust post-change hook system with Codex review integration for immediate feedback on code changes. This system provides deterministic, production-ready AI-powered code review directly integrated into the git workflow.

## Architecture

```mermaid
graph LR
    A[Claude Code Change] --> B[Post-Change Hook]
    B --> C[Codex Review]
    C --> D[JSON Output]
    D --> E[Gate Decision]
    E --> F{Result}
    F -->|PASS| G[Continue]
    F -->|FAIL P0/P1| H[Fix Required]
    F -->|FAIL + Override| I[Justify Override]
    H --> J[Fix Issues]
    I --> K[Create Override]
    J --> A
    K --> E
```

## Components

### 1. Core AI Review Script (`scripts/ai_review.sh`)

**Purpose**: Main review orchestration engine
**Features**:
- Deterministic P0/P1/P2 severity classification
- JSON-structured output for machine processing
- Override mechanism with justification requirements
- Comprehensive error handling and logging
- API timeout and rate limiting

**Usage**:
```bash
# Basic review
./scripts/ai_review.sh

# Review specific commit with override capability
./scripts/ai_review.sh --allow-override --commit abc123

# Dry run to preview what would be reviewed
./scripts/ai_review.sh --dry-run

# Skip AI and return PASS (development only)
./scripts/ai_review.sh --skip-ai
```

### 2. Codex Review Prompt (`.claude/prompts/codex_review.md`)

**Purpose**: Structured prompt template for consistent AI review
**Features**:
- Focused review policy (no bikeshedding)
- Deterministic blocker taxonomy
- JSON response schema enforcement
- Elixir/Phoenix-specific patterns

**Blocker Taxonomy**:
- **P0 (HARD BLOCK)**: Correctness & Security issues
- **P1 (HARD BLOCK)**: Regression & Test quality gaps
- **P2 (WARNING ONLY)**: Maintainability concerns

### 3. Git Hook Integration

#### Post-Commit Hook (`.githooks/post-commit-ai-review`)
**Purpose**: Immediate feedback after commits
**Behavior**: Informational only, does not block commits
**Integration**: Automatically called by existing post-commit hook

#### Pre-Push Hook (`.githooks/pre-push-ai-review`)
**Purpose**: Quality gate enforcement before remote push
**Behavior**: BLOCKS pushes with P0/P1 issues
**Integration**: Integrated into Trinity pre-push pipeline

### 4. Result Parser (`scripts/ai_review_parser.sh`)

**Purpose**: Structured processing of AI review JSON outputs
**Features**:
- Colored, human-readable output formatting
- Multiple export formats (CSV, Markdown, JSON)
- Statistical analysis and categorization
- Actionable next steps generation

### 5. Override Mechanism

**Purpose**: Allow justified bypasses for emergency situations
**Features**:
- Time-limited overrides (5 minutes)
- Required explicit justification
- Audit trail with reviewer information
- Single-use consumption model

**Override File Structure**:
```json
{
  "reason": "Emergency production fix - critical security patch",
  "reviewer": "John Doe",
  "timestamp": "2026-03-16T14:30:00Z",
  "commit": "abc123456"
}
```

## Decision Matrix

| Findings | Review Status | allow_merge | Action Required |
|----------|---------------|-------------|-----------------|
| None | PASS | true | Proceed |
| P2 only | WARNING | true | Optional improvements |
| P1 or P0 | FAIL | false | Fix or override |

## Configuration

### Environment Variables

```bash
# API Configuration
export ANTHROPIC_API_KEY="***REMOVED***"

# Review Control (current)
export DEBUG="1"                          # Enable debug logging
export AIAD_GATE_AI_TIMEOUT="90"          # AI review timeout (seconds)
export AIAD_GATE_DOCTRINE_TIMEOUT="180"   # Doctrine layer timeout

# Override (used ONLY in conjunction with commit-message trailers; see contract §5)
export AIAD_ALLOW_COMMIT_OVERRIDE=1       # Enable override evaluation
```

**Deprecated** (contract §5.4 — ignored by all hooks, logged on use):

```bash
SKIP_AI_REVIEW=1     # No effect — see contract §5.4
AI_REVIEW_BYPASS=1   # No effect — see contract §5.4
EMERGENCY_PUSH=1     # No effect — see contract §5.4
```

### Cache Structure

```
.cache/ai_review/
├── review.log              # Complete review history
├── last_review.json        # Most recent review result
├── override.json           # Active override (time-limited, 5min TTL)
├── override.json.template  # Override template for convenience
└── prompt.txt              # Last prompt sent (debugging)
```

## Justfile Integration

The system integrates with the project's justfile for convenient access:

```bash
# Core commands
just ai-review                      # Review latest commit
just ai-review-override            # Review with override capability
just ai-review-show                # Display last review results

# Management commands
just ai-review-validate            # Validate system configuration
just ai-review-test                # Test system with dry run
just ai-review-stats               # Show usage statistics

# Export and reporting
just ai-review-export csv findings.csv   # Export findings to CSV
just ai-review-override-create "reason"  # Create override with reason
```

## Quality Policy

### Review Focus (NO BIKESHEDDING)

**INCLUDE**:
- Correctness issues (logic errors, wrong algorithms)
- Security vulnerabilities (injection, auth bypass)
- Contract violations (API breakage, signature changes)
- Test gaps (missing tests, weak assertions)
- Regression risks (breaking changes)
- Performance cliffs (N+1 queries, memory leaks)

**EXCLUDE**:
- Style preferences (spacing, naming if consistent)
- Architecture discussions
- Non-critical performance optimizations
- Refactoring suggestions
- Documentation updates (unless critical API docs)

### Deterministic Decision Making

```
P0/P1 findings = AUTOMATIC FAIL
P2 findings only = WARNING (allow merge)
No findings = PASS
Override = REQUIRES EXPLICIT JUSTIFICATION
```

## Error Handling & Resilience

### API Failures
- Automatic timeout protection (60s default)
- Graceful degradation to mock review on API unavailability
- Retry logic for transient failures
- Clear error messages for configuration issues

### Git Hook Failures
- Non-blocking configuration errors
- Informational post-commit reviews
- Strict pre-push enforcement with bypass options
- Comprehensive logging for debugging

### Edge Cases
- Merge commits (automatically skipped)
- Empty commits (no review needed)
- Large diffs (automatic truncation)
- Binary files (filtered out)

## Security Considerations

### API Key Protection
- Environment variable storage only
- No hardcoded API keys
- Automatic detection of CI environments
- API timeout enforcement

### Override Security
- Time-limited validity (5 minutes)
- Required explicit justification
- Single-use consumption
- Full audit trail with commit hashes

### Data Privacy
- Local processing only (no data sent to external services except AI API)
- Configurable review content filtering
- Automatic cleanup of transient cache files

## Performance Characteristics

### Response Times
- **AI Review**: 10-60 seconds (depending on diff size)
- **Local Processing**: < 1 second
- **Git Hook Overhead**: < 2 seconds
- **Parser Output**: < 0.5 seconds

### Resource Usage
- **Memory**: < 50MB peak usage
- **Disk**: < 10MB cache size
- **CPU**: Minimal (mostly I/O bound)
- **Network**: Only for AI API calls

## Monitoring & Observability

### Logging
- Structured logging with timestamps
- Separate debug output
- Error categorization
- Performance metrics

### Metrics
- Review success/failure rates
- Average review times
- Finding categorization
- Override usage patterns

### Alerting
- Configuration validation failures
- API connectivity issues
- Persistent review failures
- Override abuse detection

## Common Usage Patterns

### Development Workflow
```bash
# Normal development
git add .
git commit -m "feat: add new feature"
# → Pre-commit AI review gate runs BEFORE the commit object is created.
# → If review fails, commit is blocked. No commit object exists.
# → Post-commit sentinel verifies a passing-gate marker was recorded.

git push
# → Pre-push marker sentinel verifies every commit has a passing-gate marker.
# → Pre-push AI review re-checks each commit. Both are blocking.
```

### Emergency Fixes (rare, audited)

There is no env-var shortcut. The only path is the four-trailer override
described in contract §5. It is rejected on protected branches and forbidden
for security / doctrine scopes.

### Review Analysis
```bash
# Analyze recent findings
just ai-review-show

# Export for reporting
just ai-review-export markdown review_report.md

# Check system health
just ai-review-validate
```

### Override Scenarios
```bash
# Create justified override
just ai-review-override-create "Critical security patch deployment"

# Re-run review with override capability
just ai-review-override
```

## Troubleshooting

### Common Issues

#### "Claude CLI call failed or timed out"
- Check API key: `echo $ANTHROPIC_API_KEY`
- Test connectivity: `curl -s https://api.anthropic.com`
- Increase timeout: `export CLAUDE_REVIEW_TIMEOUT=120`

#### "Invalid JSON response from AI review"
- Enable debug mode: `export DEBUG=1`
- Check prompt content in `.cache/ai_review/prompt.txt`
- Verify diff size isn't too large

#### "No changes found for commit"
- Check commit exists: `git show HEAD`
- Verify file permissions on git repository
- Check for empty commits or merge commits

#### "AI review hook not available"
- Verify script permissions: `chmod +x scripts/ai_review.sh`
- Check hook installation: `ls -la .githooks/`
- Validate git hooks setup: `git config core.hooksPath`

### Debug Mode

Enable comprehensive debugging:
```bash
export DEBUG=1
just ai-review-test
```

This will show:
- Detailed execution flow
- API request/response content
- Git command output
- File system operations

## Future Enhancements

### Planned Features
- [ ] Integration with more AI providers (OpenAI, Claude)
- [ ] Customizable review policies per project/branch
- [ ] Machine learning-based false positive reduction
- [ ] Team-wide review analytics dashboard
- [ ] Integration with issue tracking systems

### Architecture Evolution
- [ ] Distributed review caching
- [ ] Multi-reviewer consensus
- [ ] Real-time review streaming
- [ ] Integration with IDE/editor plugins

## Contributing

### Adding New Review Rules
1. Modify `.claude/prompts/codex_review.md`
2. Update blocker taxonomy documentation
3. Add test cases for new rule types
4. Validate with `just ai-review-test`

### Extending Export Formats
1. Add new format to `ai_review_parser.sh`
2. Update help documentation
3. Add format validation
4. Test export functionality

### Adding New Hooks
1. Create hook script in `.githooks/`
2. Make executable with `chmod +x`
3. Update integration points
4. Test hook execution

## License & Support

**License**: GHL (Same as Prismatic Platform)
**Support**: Create issues in the main repository
**Documentation**: This file and inline code comments
**Examples**: See `scripts/tests/` directory for usage examples