# Version-Specific Changelogs

This directory contains detailed changelog files for each version of the Sig project.

## Overview

Each version has its own dedicated changelog file that provides:

- **Detailed changes** for that specific version
- **Navigation links** to previous/next versions
- **Links back** to the global changelog
- **Release metadata** (date, version info)
- **Complete feature lists** with commit links

## Directory Structure

```
docs/changelog/
├── README.md           # This file
├── 0.2.0.md           # Version 0.2.0 changelog
├── 0.1.1.md           # Version 0.1.1 changelog
├── 0.1.0.md           # Version 0.1.0 changelog
└── ...                # Future versions
```

## Available Versions

| Version | Release Date | Type | Description |
|---------|--------------|------|-------------|
| [0.2.0](0.2.0.md) | 2024-12-19 | Minor | Comprehensive development environment & tooling |
| [0.1.1](0.1.1.md) | 2024-12-19 | Patch | Documentation updates and bug fixes |
| [0.1.0](0.1.0.md) | 2024-12-19 | Initial | Initial release with Phoenix application |

## Quick Navigation

### Latest Release
- **[Latest Version (0.2.0)](0.2.0.md)** - Most recent release

### Documentation
- **[Global Changelog](../../CHANGELOG.md)** - Complete project changelog
- **[Release Management Guide](../../lib/mix/TOOLING.md#release-management)** - How releases are created
- **[Contributing Guidelines](../../README.md#contributing)** - How to contribute

### Version Types

- **Major (X.0.0)** - Breaking changes, significant new features
- **Minor (0.X.0)** - New features, backwards compatible
- **Patch (0.0.X)** - Bug fixes, small improvements

## How Changelogs Are Generated

Version-specific changelogs are automatically generated using:

```bash
mix changelog release    # Create version-specific changelog
mix version bump [type]  # Bump version and update changelog
```

### Generation Process

1. **Collect Changes** - Gather commits since last release using conventional commits
2. **Create Version File** - Generate `docs/changelog/VERSION.md` with detailed changes
3. **Update Global** - Update main `CHANGELOG.md` with summary and links
4. **Add Navigation** - Include links between versions and back to global changelog

## Changelog Format

Each version-specific changelog includes:

### Header Section
- Version number and release date
- Navigation links to previous version and global changelog

### Changes Section
- **✨ Features** - New functionality
- **🐛 Bug Fixes** - Problem resolutions
- **📚 Documentation** - Documentation improvements
- **♻️ Code Refactoring** - Code restructuring
- **🔧 Chores** - Maintenance tasks
- **⚠️ BREAKING CHANGES** - Breaking changes (if any)

### Footer Section
- Release metadata
- Links to related versions
- Generation information

## Conventional Commits

The project uses [Conventional Commits](https://www.conventionalcommits.org/) for automatic changelog generation:

```
feat: add new feature
fix: resolve bug
docs: update documentation
refactor: restructure code
chore: maintenance task
```

### Commit Types

- `feat:` → ✨ Features
- `fix:` → 🐛 Bug Fixes
- `docs:` → 📚 Documentation
- `style:` → 💎 Style
- `refactor:` → ♻️ Code Refactoring
- `perf:` → ⚡ Performance Improvements
- `test:` → 🚨 Tests
- `build:` → 👷 Build System
- `ci:` → 💚 Continuous Integration
- `chore:` → 🔧 Chores
- `revert:` → ⏪ Reverts

## Release Process

The complete release process follows this order:

1. **Development** - Make changes using conventional commits
2. **Quality Checks** - Run `mix precommit` and `mix check.all`
3. **Version Bump** - Use `mix version bump [type]` to update version
4. **Changelog Generation** - Run `mix changelog generate` for unreleased changes
5. **Release Creation** - Use `mix changelog release` to create version-specific changelog
6. **Tagging** - Create git tag with `mix version tag`
7. **Publishing** - Push changes and create GitLab release

## Maintenance

### Adding New Versions

New versions are automatically added when:
- Version is bumped using `mix version bump`
- Release changelog is created using `mix changelog release`

### Updating Existing Versions

Generally, published version changelogs should not be modified. If corrections are needed:
1. Make corrections in the version-specific file
2. Update the global changelog if necessary
3. Note the correction in the next version's changelog

### Navigation Updates

Navigation links are automatically generated and include:
- Link to previous version (chronological)
- Link to global changelog
- List of all available versions

---

*This directory structure and automation follows the project's ADR-0001 (Core System Instructions) and ADR-0002 (Project Instructions & Workflow) for maintainable documentation practices.*

**Last Updated**: December 19, 2024
**Current Version**: 0.2.0
**Total Versions**: 3

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
