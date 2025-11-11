# Quality Policy

This policy defines quality standards and gates for AIAD operations.

## Compilation Standards

- **Zero warnings** in all compilation modes (dev/test/prod)
- All code must pass static analysis
- No deprecated API usage

## Testing Requirements

- Test coverage ≥ 85% for new code
- All tests must pass before merge
- Property-based tests for critical paths

## Code Style

- Follow language-specific style guides
- Use linters and formatters
- Consistent naming conventions

## Documentation

- All public APIs must be documented
- Complex logic requires inline comments
- Update CHANGELOG for user-facing changes

## Performance

- No blocking operations in hot paths
- Memory-safe patterns only
- Profile performance-critical code

## Security

- No secrets in code or logs
- Input validation on all boundaries
- Follow least-privilege principle

---

*This is a declarative policy. Enforcement is handled by quality gates and CI/CD.*
