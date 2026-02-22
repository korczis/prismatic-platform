module.exports = {
  // Branches that trigger releases
  branches: [
    'main',
    'master',
    { name: 'beta', prerelease: true },
    { name: 'alpha', prerelease: true }
  ],

  // Plugins for semantic-release
  plugins: [
    // 1. Analyze commits using conventional commits
    ['@semantic-release/commit-analyzer', {
      preset: 'conventionalcommits',
      releaseRules: [
        // Breaking changes = major version bump
        { breaking: true, release: 'major' },
        // Features = minor version bump
        { type: 'feat', release: 'minor' },
        { type: 'feature', release: 'minor' },
        // Fixes = patch version bump
        { type: 'fix', release: 'patch' },
        { type: 'bugfix', release: 'patch' },
        // Performance improvements = patch
        { type: 'perf', release: 'patch' },
        // Security fixes = patch
        { type: 'security', release: 'patch' },
        // Reverts = patch
        { type: 'revert', release: 'patch' },
        // Documentation updates don't trigger releases
        { type: 'docs', release: false },
        { type: 'doc', release: false },
        // Style/formatting changes don't trigger releases
        { type: 'style', release: false },
        // Refactoring = patch (code changes but no feature/fix)
        { type: 'refactor', release: 'patch' },
        // Tests don't trigger releases by default
        { type: 'test', release: false },
        // Chores don't trigger releases by default
        { type: 'chore', release: false },
        // CI changes don't trigger releases
        { type: 'ci', release: false },
        // Build changes = patch (affects build output)
        { type: 'build', release: 'patch' },
        // Custom Prismatic release rules
        { type: 'agent', release: 'minor' },     // New AIAD agents = minor
        { type: 'quality', release: 'patch' },   // Quality improvements = patch
        { type: 'evolution', release: 'minor' }, // Platform evolution = minor
        { type: 'doctrine', release: 'major' },  // Doctrine changes = major
        { scope: 'BREAKING', release: 'major' }, // Explicit breaking scope = major
        { scope: 'breaking', release: 'major' }
      ],
      parserOpts: {
        noteKeywords: ['BREAKING CHANGE', 'BREAKING CHANGES', 'BREAKING']
      }
    }],

    // 2. Generate release notes from commits
    ['@semantic-release/release-notes-generator', {
      preset: 'conventionalcommits',
      presetConfig: {
        types: [
          { type: 'feat', section: '✨ Features' },
          { type: 'feature', section: '✨ Features' },
          { type: 'fix', section: '🐛 Bug Fixes' },
          { type: 'bugfix', section: '🐛 Bug Fixes' },
          { type: 'perf', section: '⚡ Performance' },
          { type: 'security', section: '🔒 Security' },
          { type: 'revert', section: '⏪ Reverts' },
          { type: 'refactor', section: '♻️ Code Refactoring' },
          { type: 'build', section: '📦 Build System' },
          // Prismatic-specific sections
          { type: 'agent', section: '🤖 AIAD Agents' },
          { type: 'quality', section: '📈 Quality Improvements' },
          { type: 'evolution', section: '🧬 Platform Evolution' },
          { type: 'doctrine', section: '📜 Doctrine Updates' },
          // Hidden sections (won't appear in changelog)
          { type: 'docs', hidden: true },
          { type: 'doc', hidden: true },
          { type: 'style', hidden: true },
          { type: 'test', hidden: true },
          { type: 'chore', hidden: true },
          { type: 'ci', hidden: true }
        ]
      },
      writerOpts: {
        // Commit linking for GitLab
        commitUrlFormat: '{{host}}/{{owner}}/{{repository}}/-/commit/{{hash}}',
        compareUrlFormat: '{{host}}/{{owner}}/{{repository}}/-/compare/{{previousTag}}...{{currentTag}}',
        issueUrlFormat: '{{host}}/{{owner}}/{{repository}}/-/issues/{{id}}',
        // Custom footer
        footer: `
---

**Built with precision. Ready for the future.**
*Version {{version}} | Claude Opus 4.6 | {{date}}*

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](LICENSE.md)
- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform)
`
      }
    }],

    // 3. Update CHANGELOG.md file
    ['@semantic-release/changelog', {
      changelogFile: 'CHANGELOG.md',
      changelogTitle: '# Changelog\n\nAll notable changes to the Prismatic Platform will be documented in this file.\n\nThe format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).\n'
    }],

    // 4. Custom plugin to update Elixir mix.exs files
    ['./scripts/semantic-release-elixir.js', {
      // Main umbrella mix.exs
      files: [
        {
          path: 'mix.exs',
          type: 'elixir-umbrella'
        },
        // Update all app mix.exs files
        {
          path: 'apps/*/mix.exs',
          type: 'elixir-app',
          glob: true
        }
      ]
    }],

    // 5. Git commit and tag the release
    ['@semantic-release/git', {
      assets: [
        'CHANGELOG.md',
        'mix.exs',
        'apps/*/mix.exs',
        'package.json',
        'package-lock.json'
      ],
      message: 'chore(release): ${nextRelease.version} [skip ci]\n\n${nextRelease.notes}'
    }],

    // 6. Create GitLab release
    ['@semantic-release/gitlab', {
      gitlabUrl: process.env.CI_SERVER_URL || 'https://gitlab.com',
      assets: [
        // Build artifacts
        {
          path: '_build/prod/rel/prismatic/releases/*/prismatic.tar.gz',
          name: 'prismatic-${nextRelease.version}.tar.gz',
          label: 'Production Release (Linux)'
        },
        // Documentation
        {
          path: 'doc/**/*',
          name: 'documentation-${nextRelease.version}.zip',
          label: 'API Documentation'
        },
        // Changelog
        {
          path: 'CHANGELOG.md',
          name: 'CHANGELOG.md',
          label: 'Changelog'
        }
      ],
      // Release description template
      releaseBodyTemplate: `## What's Changed

{{#each releases}}
{{#if title}}
### {{title}}
{{/if}}
{{#each commits}}
- {{#if scope}}**{{scope}}**: {{/if}}{{subject}} {{#if hash}}([{{hash}}]({{@root.repositoryUrl}}/commit/{{hash}})){{/if}}
{{/each}}
{{/each}}

## Installation

\`\`\`bash
# Docker (Recommended)
docker pull registry.gitlab.com/korczis/prismatic-platform:{{version}}
docker run -p 4000:4000 registry.gitlab.com/korczis/prismatic-platform:{{version}}

# Release Binary
wget https://gitlab.com/korczis/prismatic-platform/-/releases/{{version}}/downloads/prismatic-{{version}}.tar.gz
tar -xzf prismatic-{{version}}.tar.gz
./prismatic/bin/prismatic start
\`\`\`

## Documentation

- 📚 [Full Documentation](https://korczis.github.io/prismatic-promo)
- 🏗️ [Architecture Guide](https://korczis.github.io/prismatic-promo/architecture/)
- 🚀 [Quick Start](https://korczis.github.io/prismatic-promo/quickstart/)

## Support

- 🐛 [Report Issues]({{repositoryUrl}}/-/issues)
- 💬 [Discussions]({{repositoryUrl}}/-/issues)
- 📧 [Contact](mailto:korczis@gmail.com)

---

**ABSOLUTE SUPREME | NO MERCY, NO DOUBTS**
*Platform Statistics*: {{platform_stats}} | Quality {{quality_score}}/100 | {{generation}} ({{fitness}} fitness)`
    }],

    // 7. Notify services (optional)
    ['@semantic-release/exec', {
      publishCmd: 'scripts/post-release-notify.sh ${nextRelease.version} "${nextRelease.notes}"'
    }]
  ],

  // Global options
  preset: 'conventionalcommits',

  // Success/failure conditions
  success: [
    '@semantic-release/github',
    '@semantic-release/gitlab'
  ],

  fail: [
    '@semantic-release/gitlab'
  ],

  // Debugging (set SEMANTIC_RELEASE_DEBUG=true)
  debug: process.env.SEMANTIC_RELEASE_DEBUG === 'true',

  // Dry run (set DRY_RUN=true)
  dryRun: process.env.DRY_RUN === 'true',

  // CI environment detection
  ci: process.env.CI === 'true'
};