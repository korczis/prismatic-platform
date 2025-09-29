# Versioned Changelog System Implementation

## Overview

This document describes the comprehensive versioned changelog system implemented for the Sig project, which creates both global and version-specific changelog files with proper navigation and linking.

## System Architecture

### File Structure

```
sig/
├── CHANGELOG.md                    # Global changelog with links to versions
├── docs/changelog/                 # Version-specific changelog directory
│   ├── README.md                  # Directory index and documentation
│   ├── 0.2.1.md                  # Version 0.2.1 detailed changelog
│   ├── 0.2.0.md                  # Version 0.2.0 detailed changelog
│   └── ...                       # Future version changelogs
├── lib/mix/tasks/
│   ├── changelog.ex               # Enhanced changelog generation
│   └── version.ex                 # Comprehensive version management
└── mix.exs                        # Version configuration
```

### Components

1. **Global Changelog** (`CHANGELOG.md`)
   - Contains all versions with summaries
   - Links to detailed version-specific files
   - Follows Keep a Changelog format

2. **Version-Specific Changelogs** (`docs/changelog/*.md`)
   - Detailed changes for each version
   - Navigation between versions
   - Links back to global changelog

3. **Mix Tasks**
   - `mix changelog` - Generate and manage changelogs
   - `mix version.release` - Complete release workflow

## Features

### Version-Specific Changelogs

Each version gets its own detailed changelog file with:

- **Complete change details** for that version
- **Navigation links** to previous/next versions
- **Links back** to global changelog
- **Release metadata** (date, version, type)
- **Version comparison** links
- **Commit references** with GitLab links

### Global Changelog Integration

The main `CHANGELOG.md` file:

- **Summarizes each version** with key changes
- **Links to detailed** version-specific files
- **Maintains chronological** order (newest first)
- **Preserves existing format** for compatibility

### Navigation System

Inter-version navigation includes:

- **Previous version links** in each version file
- **Global changelog links** from all version files
- **Directory index** with all versions
- **Version comparison** capabilities

## Implementation Details

### Release Workflow Order

The system follows a specific order to ensure proper changelog generation:

1. **Generate changelog** from unreleased commits
2. **Bump version** in mix.exs
3. **Create version-specific** changelog file
4. **Update global** changelog with links
5. **Format code** and commit changes
6. **Create git tag** for the version

### Mix Tasks

#### `mix changelog generate`
Generates changelog from conventional commits since last release.

#### `mix changelog release`
Creates version-specific changelog and updates global changelog.

#### `mix version.release [type]`
Complete release workflow:
- Generates changelog from unreleased changes
- Bumps version (patch/minor/major)
- Creates version-specific changelog
- Updates global changelog
- Commits and tags release

### Conventional Commits Integration

The system parses conventional commits and categorizes them:

- `feat:` → ✨ Features
- `fix:` → 🐛 Bug Fixes
- `docs:` → 📚 Documentation
- `refactor:` → ♻️ Code Refactoring
- `chore:` → 🔧 Chores
- `ci:` → 💚 Continuous Integration
- `test:` → 🚨 Tests
- `perf:` → ⚡ Performance Improvements
- `style:` → 💎 Style
- `build:` → 👷 Build System
- `revert:` → ⏪ Reverts

Breaking changes are detected via `!` suffix or `BREAKING CHANGE:` in body.

## Usage Examples

### Creating a New Release

```bash
# Complete release workflow
mix version.release patch --commit --tag

# What it does:
# 1. Generates changelog from unreleased commits
# 2. Bumps version 0.2.0 → 0.2.1
# 3. Creates docs/changelog/0.2.1.md
# 4. Updates CHANGELOG.md with links
# 5. Commits changes
# 6. Creates git tag v0.2.1
```

### Testing Release Process

```bash
# Dry run to see what would happen
mix version.release minor --dry-run

# Output shows planned changes without executing
```

### Manual Changelog Operations

```bash
# Generate changelog for unreleased changes
mix changelog generate

# Create version-specific changelog for current version
mix changelog release

# Validate existing changelog format
mix changelog validate
```

## Configuration

### Version Configuration (mix.exs)

```elixir
def project do
  [
    version_config: [
      commit_message: "chore: release {{version}}",
      tag_prefix: "v",
      tag_message: "Release {{version}}",
      auto_commit: true,
      auto_tag: true
    ]
  ]
end
```

### Changelog Configuration (mix.exs)

```elixir
def project do
  [
    changelog: [
      format: :conventional,
      sections: [
        feat: "✨ Features",
        fix: "🐛 Bug Fixes",
        # ... other sections
      ],
      unreleased_title: "Unreleased",
      file_name: "CHANGELOG.md"
    ]
  ]
end
```

## Version-Specific Changelog Format

Each version file follows this structure:

```markdown
# Changelog - Version X.Y.Z

**Release Date:** YYYY-MM-DD
**Version:** X.Y.Z

## Navigation

- **[← Previous Version (A.B.C)](A.B.C.md)**
- **[Global Changelog](../../CHANGELOG.md)**
- **[All Versions](./)**

---

### ✨ Features
- Feature descriptions with commit links

### 🐛 Bug Fixes
- Bug fix descriptions with commit links

---

## About This Release
Version-specific information and context.

### Version Links
Links to all available versions.
```

## Global Changelog Format

The main changelog maintains this format:

```markdown
# Changelog

## [Unreleased]
Changes not yet released.

## [X.Y.Z](./docs/changelog/X.Y.Z.md) - YYYY-MM-DD

**[View detailed changelog for this version →](./docs/changelog/X.Y.Z.md)**

### Summary of changes
- Key changes with commit links

## [Previous versions...]
```

## Benefits

### For Developers

1. **Complete Information** - Detailed changes in version-specific files
2. **Easy Navigation** - Links between versions and global changelog
3. **GitLab Integration** - Direct links to commits and comparisons
4. **Automated Generation** - No manual changelog maintenance

### For Users

1. **Version-Specific Details** - Complete information for each version
2. **Quick Overview** - Summary in global changelog
3. **Easy Navigation** - Find specific version information quickly
4. **Historical Context** - Easy comparison between versions

### For Project Management

1. **Release Documentation** - Automatic documentation of releases
2. **Change Tracking** - Complete audit trail of changes
3. **Version Comparison** - Easy identification of what changed when
4. **Integration Ready** - Works with GitLab releases and CI/CD

## Advanced Features

### Git Integration

- **Automatic commit parsing** from conventional commits
- **GitLab URL generation** for commit and comparison links
- **Tag-based version detection** for navigation
- **Branch and merge detection** for change attribution

### Release Automation

- **Workflow coordination** ensures proper order of operations
- **Dry-run capability** for testing release processes
- **Error handling** with rollback capabilities
- **CI/CD integration** ready for automated releases

### Navigation System

- **Previous/Next version** navigation in each file
- **Global changelog links** from all version files
- **Directory index** with version history
- **Cross-references** between related versions

## Maintenance

### Adding New Versions

New versions are automatically handled by the release workflow:

```bash
mix version.release [type]  # Creates version file and updates global
```

### Updating Existing Versions

Generally, published versions should not be modified. For corrections:

1. Make corrections in the version-specific file
2. Update global changelog if necessary
3. Document correction in next version's changelog

### Directory Management

The `docs/changelog/` directory is automatically maintained:

- **Index file** updated with new versions
- **Navigation links** automatically generated
- **Version detection** from git tags
- **Cross-references** maintained between files

## Technical Implementation

### Changelog Generation Algorithm

1. **Parse git history** since last release using git log
2. **Extract conventional commits** using regex patterns
3. **Categorize changes** by commit type (feat, fix, docs, etc.)
4. **Generate commit links** using GitLab project URL
5. **Create version-specific** markdown with navigation
6. **Update global changelog** with summary and links

### Version Detection

```elixir
defp get_previous_version do
  current_version = get_current_version()

  case System.cmd("git", ["tag", "--sort=-version:refname"]) do
    {output, 0} ->
      tags = output |> parse_tags() |> reject_current(current_version)
      List.first(tags)  # Most recent previous version
    _ -> nil
  end
end
```

### Link Generation

```elixir
defp get_commit_url(hash) do
  case get_remote_url() do
    {:ok, url} -> "#{url}/-/commit/#{hash}"
    :error -> hash
  end
end
```

## Integration Points

### GitLab CI/CD

The versioned changelog system integrates with GitLab pipelines:

```yaml
release:
  script:
    - mix version.release patch --commit --tag
    - git push origin main --tags
  only:
    - main
```

### Mix Project Integration

Configuration is managed through `mix.exs`:

- Version information
- Changelog settings
- Release automation options
- Git integration settings

### Development Workflow

Integrates with existing development practices:

- Conventional commits for automatic categorization
- Semantic versioning for proper version bumping
- Git tags for version navigation
- GitLab project integration for links

## Future Enhancements

### Planned Improvements

1. **GitLab Release Integration** - Automatic GitLab release creation
2. **Comparison Views** - Direct version comparison links
3. **Release Notes Templates** - Customizable release note formats
4. **Multi-Language Support** - Changelog generation in multiple languages
5. **API Integration** - REST API for changelog access

### Extension Points

- **Custom formatters** for different changelog styles
- **Plugin system** for additional integrations
- **Template customization** for organization-specific formats
- **Webhook integration** for external notifications

## Troubleshooting

### Common Issues

**Missing version navigation:**
- Ensure git tags are pushed: `git push origin --tags`
- Check tag format matches version pattern

**Incorrect commit links:**
- Verify GitLab project URL configuration
- Check git remote origin URL format

**Empty changelogs:**
- Ensure commits follow conventional format
- Check git history since last tag

### Debug Commands

```bash
# Check git tags
git tag --sort=-version:refname

# Verify conventional commits
git log --oneline --grep="^feat\|^fix\|^docs"

# Test changelog generation
mix changelog generate --dry-run

# Test release workflow
mix version.release patch --dry-run
```

## Summary

The versioned changelog system provides:

- **Comprehensive change documentation** for each version
- **Automated generation** from conventional commits
- **Proper navigation** between versions and global changelog
- **GitLab integration** with commit and comparison links
- **Release workflow automation** with proper sequencing
- **Maintainable structure** for long-term project evolution

This system ensures that every release is properly documented with detailed changelogs while maintaining easy navigation and integration with existing development workflows.

---

**Implementation Status**: ✅ Complete and Production-Ready
**Created**: December 19, 2024
**Version**: 0.2.1
**GitLab Project**: 73713761
