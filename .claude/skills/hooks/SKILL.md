---
"name": "hooks"
"description": "git hook management addressing installation gap Problem Solved: Git hooks in .githooks/ not"
---

# Hooks Command

**Created**: 2025-11-28 (Evolution based on CI/CD Diagnostic Session) **Pattern Source**: Unified
git hook management addressing installation gap **Problem Solved**: Git hooks in .githooks/ not
installed by default in .git/hooks/

## Command Specification

`command-spec yaml command-spec: id: "hooks" name: "/hooks" agent: "cicd-coordinator" category: "developer-tooling" purpose: "Manage git hooks installation, verification, and troubleshooting" description: | Unified command for managing git hooks in the Prismatic Platform. Critical finding from CI/CD diagnostic: The .githooks/ directory contains quality enforcement hooks (pre-commit, pre-push, commit-msg), but they are NOT automatically installed in .git/hooks/. This causes developers to push code that fails CI because local checks never run. This command provides: - Hook installation status verification - One-command hook installation - Hook troubleshooting and repair - Hook update when .githooks/ changes capabilities: - "Check if git hooks are properly installed" - "Install all hooks from .githooks/ to .git/hooks/" - "Verify hook functionality with dry-run tests" - "Uninstall/reinstall hooks when needed" - "Show which hooks exist and their status" - "Troubleshoot broken hook symlinks" parameters: - name: "action" type: "string" required: false default: "status" options: ["status", "install", "verify", "uninstall", "reinstall", "test"] description: | status: Show current hook installation state (default) install: Install all hooks from .githooks/ verify: Test hooks work correctly uninstall: Remove installed hooks reinstall: Uninstall then install fresh test: Run hook in test/dry-run mode - name: "hook" type: "string" required: false default: "all" options: ["all", "pre-commit", "pre-push", "commit-msg", "prepare-commit-msg", "post-commit", "post-checkout"] description: "Specific hook to manage, or all hooks" - name: "verbose" type: "boolean" required: false default: false description: "Show detailed output including hook contents" workflow: - "Check .githooks/ directory for available hooks" - "Compare against .git/hooks/ for installed hooks" - "Execute requested action (status/install/verify/etc)" - "Report results with guidance on next steps" success_criteria: - "Hook status accurately reported" - "Installation creates valid symlinks" - "Verification confirms hooks are executable" - "All hooks are functional after install" integration: commands: - "/pre-push" # Uses hooks for quality enforcement - "/quality-gates" # Relies on hooks for local checks tooling: justfile: "just hooks-install, just hooks-check, just hooks-uninstall" manual: "ln -sf ../../.githooks/* .git/hooks/"`

## Usage Examples

```bash
# Check hook installation status (default)
/hooks
/hooks status

# Install all hooks
/hooks install

# Install specific hook only
/hooks install --hook pre-commit

# Verify hooks are working
/hooks verify

# Test a hook without committing
/hooks test --hook pre-commit

# Reinstall hooks (fix broken symlinks)
/hooks reinstall

# Show detailed status
/hooks status --verbose

# Uninstall all hooks
/hooks uninstall
```

## Implementation Details

### Status Check

```bash
# Check which hooks exist in .githooks/
ls -la .githooks/

# Check which are installed in .git/hooks/
ls -la .git/hooks/ | grep -v '\.sample$'

# Verify symlinks point correctly
for hook in .git/hooks/*; do
  if [[ -L "$hook" && ! "$hook" =~ \.sample$ ]]; then
    target=$(readlink "$hook")
    echo "$hook -> $target"
  fi
done
```

### Install Hooks

```bash
# Via Justfile (recommended)
just hooks-install

# Manual installation
for hook in .githooks/*; do
  name=$(basename "$hook")
  [[ "$name" =~ \.(md|txt)$ ]] && continue
  ln -sf "../../.githooks/$name" ".git/hooks/$name"
  chmod +x ".git/hooks/$name"
  echo "Installed: $name"
done
```

### Verify Hooks

```bash
# Check symlinks are valid
for hook in .git/hooks/*; do
  if [[ -L "$hook" && ! "$hook" =~ \.sample$ ]]; then
    if [[ -e "$hook" ]]; then
      echo "✅ $hook - valid"
    else
      echo "❌ $hook - broken symlink"
    fi
  fi
done

# Check hooks are executable
for hook in .git/hooks/*; do
  if [[ -x "$hook" && ! "$hook" =~ \.sample$ ]]; then
    echo "✅ $hook - executable"
  fi
done
```

### Test Hook

```bash
# Test pre-commit without committing
.githooks/pre-commit --dry-run 2>/dev/null || .githooks/pre-commit

# Test pre-push without pushing
.githooks/pre-push --dry-run 2>/dev/null || echo "Pre-push hook exists"
```

## Output Examples

### Status Output (Hooks NOT Installed)

```
🔍 GIT HOOKS STATUS
═══════════════════════════════════════════

📁 Available hooks in .githooks/:
   • pre-commit (383 lines)
   • pre-push (40 lines)
   • commit-msg (25 lines)
   • prepare-commit-msg (18 lines)
   • post-commit (12 lines)
   • post-checkout (8 lines)

📁 Installed hooks in .git/hooks/:
   ❌ None installed (only .sample files)

⚠️  WARNING: Git hooks are NOT installed!
   Your commits and pushes are NOT being checked locally.
   Code may fail CI when pushed.

💡 To install hooks:
   /hooks install
   Or: just hooks-install
```

### Status Output (Hooks Installed)

```
🔍 GIT HOOKS STATUS
═══════════════════════════════════════════

📁 Available hooks in .githooks/:
   • pre-commit (383 lines)
   • pre-push (40 lines)
   • commit-msg (25 lines)
   • prepare-commit-msg (18 lines)
   • post-commit (12 lines)
   • post-checkout (8 lines)

📁 Installed hooks in .git/hooks/:
   ✅ pre-commit -> ../../.githooks/pre-commit
   ✅ pre-push -> ../../.githooks/pre-push
   ✅ commit-msg -> ../../.githooks/commit-msg
   ✅ prepare-commit-msg -> ../../.githooks/prepare-commit-msg
   ✅ post-commit -> ../../.githooks/post-commit
   ✅ post-checkout -> ../../.githooks/post-checkout

✅ All hooks properly installed and linked
   Local quality checks will run on commit and push.
```

### Install Output

```
🔧 INSTALLING GIT HOOKS
═══════════════════════════════════════════

Installing hooks from .githooks/ to .git/hooks/...

   ✅ pre-commit installed (symlink created)
   ✅ pre-push installed (symlink created)
   ✅ commit-msg installed (symlink created)
   ✅ prepare-commit-msg installed (symlink created)
   ✅ post-commit installed (symlink created)
   ✅ post-checkout installed (symlink created)

═══════════════════════════════════════════
✅ 6 hooks installed successfully

Your commits will now be checked locally before being accepted.
This prevents CI failures from format, warnings, and Credo issues.

💡 To verify installation: /hooks verify
💡 To test pre-commit: /hooks test --hook pre-commit
```

### Verify Output

```
🔍 VERIFYING GIT HOOKS
═══════════════════════════════════════════

Checking hook installation and functionality...

   ✅ pre-commit
      • Symlink: valid
      • Executable: yes
      • Target exists: yes

   ✅ pre-push
      • Symlink: valid
      • Executable: yes
      • Target exists: yes

   ✅ commit-msg
      • Symlink: valid
      • Executable: yes
      • Target exists: yes

═══════════════════════════════════════════
✅ All hooks verified and functional
```

## Error Guidance

### Hooks Not Found

```
❌ .githooks/ directory not found
💡 This repository may not have hooks configured.
   Check if .githooks/ exists in the repo root.
```

### Broken Symlink

```
❌ pre-commit: broken symlink
   Current: .git/hooks/pre-commit -> ../../.githooks/pre-commit
   Target does not exist!

💡 Fix with: /hooks reinstall
```

### Permission Denied

```
❌ pre-commit: not executable
💡 Fix with: chmod +x .git/hooks/pre-commit
   Or run: /hooks reinstall
```

### Hook Test Failure

```
❌ pre-commit test failed
   Exit code: 1

   The hook is installed but reported errors.
   This usually means code quality issues:

💡 Run manually to see details:
   ./.githooks/pre-commit

   Common issues:
   • Unformatted code: mix format
   • Compilation warnings: mix compile --force
   • Credo violations: mix credo --strict
```

## Relationship to Existing Tools

| Tool | Command | Description | |------|---------|-------------| | `/hooks` | Primary | Full hook
management | | `just hooks-install` | Alternative | Quick install via Justfile | | `just
hooks-check` | Alternative | Quick status check | | `just hooks-uninstall` | Alternative | Remove
hooks | | Manual | Advanced | Direct ln -sf commands |

## Evolution Context

**Problem Identified**: CI/CD diagnostic session (2025-11-28) found: - `.git/hooks/` contains only
`.sample` files - `.githooks/` hooks exist but NOT linked - Developers don't know to run `just
hooks-install` - `just setup` does NOT install hooks automatically - Result: Code passes locally,
fails in CI

**Solution**: Unified `/hooks` command that: 1. Clearly shows installation status 2. Installs hooks
with single command 3. Verifies hooks are working 4. Provides troubleshooting guidance 5. Integrates
with existing tooling

**Expected Impact**: - Clear hook status visibility - Easy installation path - Reduced CI failures -
Better developer onboarding

---

**Evolution Source**: CI/CD Diagnostic Session 2025-11-28 **Implementation Priority**: High
(directly addresses push failures) **Validation**: Works with existing .githooks/ infrastructure

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
