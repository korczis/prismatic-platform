# Version Management System

Automatic semantic versioning for Prismatic Platform with GitLab CI integration.

## Overview

The platform uses **semantic versioning** (major.minor.patch) with automatic version bumping on every merge to the main branch. The version is managed in `mix.exs` and propagated throughout the platform.

## Current Implementation

### Version Source
- **Primary**: `mix.exs` version field (currently `0.6.0`)
- **UI Display**: `Prismatic.Version.to_display()` → Shows "v0.6.0 (fra)" in production
- **API**: `/health` endpoint includes version in JSON response

### Mix Tasks

#### Basic Commands
```bash
# Show current version
mix version.current

# Manual version bumps
mix version.bump patch    # 0.6.0 → 0.6.1
mix version.bump minor    # 0.6.0 → 0.7.0
mix version.bump major    # 0.6.0 → 1.0.0

# Commit version changes
mix version.commit        # Creates commit + git tag

# Auto-bump based on commit messages
mix version.auto
```

#### Advanced Workflows
```bash
# Complete patch release workflow
mix version.bump patch && mix version.commit && git push origin main --tags

# Test version system
scripts/test-version-bump.sh
```

## GitLab CI Integration

### Automatic Version Bumping

Every merge to `main` triggers automatic version analysis:

1. **Commit Analysis**: Scans git commits since last version tag
2. **Bump Type Detection**:
   - `feat(...)` or `feature(...)` → **minor** bump
   - `fix(...)` or `bugfix(...)` → **patch** bump
   - `BREAKING CHANGE` or `!:` → **major** bump
3. **Automatic Commit**: Creates version bump commit with tag
4. **Push**: Pushes changes back to main branch
5. **Deployment Trigger**: Optionally triggers deployment pipeline

### Pipeline Configuration

Located in `.gitlab-ci/version-management.yml`:

- **Auto Version Bump**: Runs on every merge to main
- **Manual Bumps**: Available as manual GitLab CI jobs
- **Version Loop Prevention**: Detects and skips version bump commits

### Manual GitLab Jobs

Available in GitLab CI/CD → Pipelines → Manual Jobs:

- `manual-patch-bump`: Force patch version bump
- `manual-minor-bump`: Force minor version bump
- `manual-major-bump`: Force major version bump

## Commit Message Conventions

To trigger automatic version bumps, use conventional commits:

### Patch Bumps (0.6.0 → 0.6.1)
```
fix(auth): resolve login timeout issue
fix: dashboard loading performance
bugfix(api): handle null user data
hotfix: emergency production fix
```

### Minor Bumps (0.6.0 → 0.7.0)
```
feat(dashboard): add new analytics widgets
feat: user preference management
feature(api): new OSINT endpoints
```

### Major Bumps (0.6.0 → 1.0.0)
```
feat!: redesign authentication system

BREAKING CHANGE: Old auth tokens no longer supported

feat(api)!: new API version with breaking changes
```

## Version Display Locations

### UI Locations
1. **Topbar Navigation**: Emerald badge linking to changelog
2. **Admin System Section**: Version information displays
3. **Footer**: Platform version reference (if implemented)

### API Endpoints
1. **Health Check**: `GET /health` → `{"version": "0.6.0"}`
2. **Version API**: `GET /api/version` → Complete version metadata
3. **Deployment Info**: Fly.io metadata included in production

## Implementation Details

### Version Module Structure
```elixir
# apps/prismatic/lib/prismatic/version.ex
defmodule Prismatic.Version do
  @version Mix.Project.config()[:version]  # ← Reads from mix.exs

  def current, do: @version
  def to_display, do: format_with_deployment_info()
  def info, do: complete_metadata_map()
end
```

### Mix.exs Integration
```elixir
# mix.exs - Single source of truth
def project do
  [
    version: "0.6.0",  # ← Master version
    # ... other config
  ]
end
```

### GitLab CI Version Detection
```yaml
script:
  - CURRENT_VERSION=$(mix version.current | grep -o '[0-9]\+\.[0-9]\+\.[0-9]\+')
  - mix version.auto
  - NEW_VERSION=$(mix version.current | grep -o '[0-9]\+\.[0-9]\+\.[0-9]\+')
  - if [ "$CURRENT_VERSION" != "$NEW_VERSION" ]; then
      git push origin HEAD:main --tags
    fi
```

## Testing

### Local Testing
```bash
# Test the complete version system
scripts/test-version-bump.sh

# Test specific bumps
mix version.bump patch
mix version.current
# Restore: git checkout mix.exs
```

### CI Testing
1. Create feature branch with conventional commits
2. Merge to main via GitLab MR
3. Observe automatic version bump in pipeline
4. Verify new version in UI and API

## Security & Best Practices

### Git Configuration
- CI commits signed by "GitLab CI" user
- Version bump commits include conventional format
- Automatic git tagging for release tracking

### Loop Prevention
- Version bump commits are detected and skipped
- Manual bypass available for emergency bumps
- Full git history required (`GIT_DEPTH: 0`)

### Access Control
- Only main branch merges trigger version bumps
- Manual jobs require GitLab permissions
- Version tags are protected in repository settings

## Troubleshooting

### Common Issues

#### 1. Version Not Updating in UI
```bash
# Check version source
mix version.current

# Verify compilation
mix compile --force

# Restart server
mix phx.server
```

#### 2. GitLab CI Loop
```bash
# Check recent commits for version bump commits
git log --oneline -10

# If stuck in loop, manual intervention:
git revert HEAD  # Revert problematic commit
```

#### 3. Version Mismatch
```bash
# Ensure all version references match
grep -r "version.*0\." mix.exs
grep -r "@version" apps/prismatic/lib/prismatic/version.ex
```

### Manual Recovery
```bash
# Reset to specific version
mix version.bump patch  # or minor/major
git add mix.exs
git commit -m "fix(version): manual version correction"
git push origin main
```

## Future Enhancements

### Planned Features
1. **Changelog Generation**: Auto-generate from commit messages
2. **Release Notes**: Integrate with GitLab releases
3. **Version Dashboard**: Admin UI for version history
4. **Deployment Tracking**: Link versions to deployment status

### Integration Opportunities
1. **Fly.io Integration**: Include version in deployment metadata
2. **Monitoring**: Track version performance metrics
3. **Rollback Support**: Version-based deployment rollbacks
4. **API Versioning**: Coordinate with API version headers

---

## Quick Reference

| Command | Purpose | Example Output |
|---------|---------|---------------|
| `mix version.current` | Show version | `0.6.0` |
| `mix version.bump patch` | Patch bump | `0.6.0 → 0.6.1` |
| `mix version.commit` | Commit & tag | Creates git commit + tag |
| `mix version.auto` | Smart bump | Analyzes commits → bumps |
| `scripts/test-version-bump.sh` | Test system | Comprehensive test |

| Commit Prefix | Bump Type | Example |
|---------------|-----------|---------|
| `fix:` | patch | `0.6.0 → 0.6.1` |
| `feat:` | minor | `0.6.0 → 0.7.0` |
| `feat!:` | major | `0.6.0 → 1.0.0` |

| UI Location | Version Display | Link |
|-------------|-----------------|------|
| Topbar | `v0.6.0 (fra)` | → Changelog |
| API | `{"version": "0.6.0"}` | `/health` |
| Admin | Version metadata | System section |

---

**Status**: ✅ **FULLY IMPLEMENTED**
**Integration**: GitLab CI + Mix Tasks + UI Display
**Automation**: Complete merge-to-main version bumping
**Testing**: Comprehensive test script available