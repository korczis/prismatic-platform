# Feature-a-Day Workflow

**Philosophy**: "Feature a day keeps fuck-ups farther away" 🚀

A disciplined approach to feature development with automated scaffolding, quality gates, and daily accountability.

## Quick Start

```bash
# 1. Create new feature
mix feature.new my-awesome-feature

# 2. Implement the feature
# Edit: apps/prismatic_web/lib/prismatic_web/live/my_awesome_feature_live.ex

# 3. Run tests
mix test apps/prismatic_web/test/prismatic_web/live/my_awesome_feature_live_test.exs

# 4. Verify quality
mix feature.verify --slug my-awesome-feature

# 5. Generate report
mix feature.report --slug my-awesome-feature
```

## Mix Tasks

### `mix feature.new <slug>`

Scaffolds a complete feature with LiveView, tests, routes, and documentation.

**What it creates:**

- ✅ **LiveView module** - `apps/prismatic_web/lib/prismatic_web/live/<slug>_live.ex`
- ✅ **LiveView test** - `apps/prismatic_web/test/prismatic_web/live/<slug>_live_test.exs`
- ✅ **Route test** - `apps/prismatic_web/test/prismatic_web/routes/<slug>_route_test.exs`
- ✅ **Route registration** - Auto-added to `router.ex`
- ✅ **TODO file** - `.claude/todos/YYYY/MM/DD/YYYY-MM-DD-HH-mm-<slug>.md`
- ✅ **Documentation** - `docs/features/<slug>/README.md`

**Options:**

```bash
# Skip test generation
mix feature.new my-feature --no-tests

# Skip documentation
mix feature.new my-feature --no-docs

# Skip route registration
mix feature.new my-feature --no-route

# Custom route path
mix feature.new my-feature --path /custom/path
```

**Example:**

```bash
$ mix feature.new user-dashboard

🚀 Creating feature: user-dashboard
  📝 Creating LiveView module...
     ✓ Created apps/prismatic_web/lib/prismatic_web/live/user_dashboard_live.ex
  🧪 Creating tests...
     ✓ Created apps/prismatic_web/test/prismatic_web/live/user_dashboard_live_test.exs
     ✓ Created apps/prismatic_web/test/prismatic_web/routes/user-dashboard_route_test.exs
  🛣️  Adding route to router.ex...
     ✓ Added route to apps/prismatic_web/lib/prismatic_web/router.ex
  🧭 Adding navigation item...
     ⚠ Manual step: Add navigation item to navigation.ex
  📋 Creating TODO file...
     ✓ Created .claude/todos/2025/10/04/2025-10-04-21-30-user-dashboard.md
  📚 Creating documentation stub...
     ✓ Created docs/features/user-dashboard/README.md
✅ Feature 'user-dashboard' created successfully!
```

### `mix feature.verify --slug <slug>`

Runs quality gate checks for a feature.

**Quality Gates:**

1. ✅ **File exists** - LiveView module created
2. ✅ **Test exists** - Test file created
3. ✅ **Compiles cleanly** - Zero warnings in strict mode
4. ✅ **Tests pass** - All tests passing
5. ✅ **Documentation exists** - README created

**Options:**

```bash
# Verify single feature
mix feature.verify --slug my-feature

# Verify all features
mix feature.verify --all
```

**Exit codes:**

- `0` - All quality gates passed ✅
- `1` - One or more quality gates failed ❌

**Example:**

```bash
$ mix feature.verify --slug user-dashboard

🔍 Verifying feature: user-dashboard

  ✅ File exists
  ✅ Test exists
  ✅ Compiles cleanly
  ✅ Tests pass
  ✅ Documentation exists

✅ All quality gates passed!
```

### `mix feature.report --slug <slug>`

Generates comprehensive feature reports.

**Report sections:**

1. **Feature Overview** - Module name, creation date, files count
2. **Code Metrics** - Lines of code, test count
3. **Quality Status** - Compilation, tests, documentation status
4. **TODO Status** - Current TODO state

**Output formats:**

- `text` (default) - Human-readable console output
- `markdown` - Markdown format for documentation
- `json` - Machine-readable JSON format

**Options:**

```bash
# Single feature report (text)
mix feature.report --slug my-feature

# All features report (markdown)
mix feature.report --all --format markdown > FEATURES.md

# JSON format for CI/CD
mix feature.report --slug my-feature --format json
```

**Example (text format):**

```bash
$ mix feature.report --slug system-health-panel

📊 Feature Report: system-health-panel
══════════════════════════════════════

Module:          SystemHealthPanel
Created:         2025-10-04T21:23:18.908784Z
Files:           3/3
Lines of Code:   71
Tests:           2

Status:
  Compilation:   ✅ Pass
  Tests:         ✅ Pass
  Documentation: ✅ Exists
  TODO:          🏗️ In Progress
```

**Example (markdown format):**

```bash
$ mix feature.report --slug system-health-panel --format markdown

# Feature Report: system-health-panel

## Overview

- **Module**: `PrismaticWeb.SystemHealthPanelLive`
- **Created**: 2025-10-04T21:23:18.908784Z
- **Files**: 3/3
- **Lines of Code**: 71
- **Tests**: 2

## Status

| Check | Status |
|-------|--------|
| Compilation | ✅ Pass |
| Tests | ✅ Pass |
| Documentation | ✅ Exists |
| TODO | 🏗️ In Progress |
```

## CI/CD Integration

The feature-a-day workflow includes automated CI/CD via GitHub Actions.

### Workflow: `.github/workflows/feature-day.yml`

**Triggers:**

1. **Pull Requests** - Verifies all features on PR to main/develop
2. **Push to main** - Daily feature check and summary
3. **Manual dispatch** - Verify specific feature on-demand

**Jobs:**

#### 1. Feature Verification

Runs on every PR and verifies:
- ✅ All features compile cleanly
- ✅ All tests pass
- ✅ Documentation exists

#### 2. Quality Gates

Checks quality gate results:
- ❌ Fails CI if any quality gate fails
- ✅ Passes CI if all gates pass

#### 3. Daily Feature Check

Runs on push to main:
- 📅 Checks for features created today
- ⚠️ Warns if no features created
- 📈 Generates daily summary report

**PR Comments:**

The workflow automatically comments on PRs with feature reports:

```markdown
## 📊 Feature-a-Day Report

| Feature | Tests | LOC | Status |
|---------|-------|-----|--------|
| user-dashboard | 5 | 234 | ✅ Pass |
| admin-panel | 8 | 456 | ✅ Pass |

**Total Features**: 2
**Total Tests**: 13
**Total LOC**: 690
```

**Artifacts:**

- `feature-report.md` - Comprehensive feature report (30-day retention)
- `daily-summary.md` - Daily feature summary (365-day retention)

## Slug Naming Convention

Features use **kebab-case** slugs that auto-convert to proper module names:

| Slug | Module Name | File Name |
|------|-------------|-----------|
| `user-dashboard` | `UserDashboard` | `user_dashboard_live.ex` |
| `system-health-panel` | `SystemHealthPanel` | `system_health_panel_live.ex` |
| `admin-settings` | `AdminSettings` | `admin_settings_live.ex` |

**Rules:**

- ✅ Lowercase letters, hyphens only
- ✅ Start with letter
- ❌ No underscores, spaces, or special characters

**Examples:**

```bash
# Good
mix feature.new user-profile
mix feature.new data-export-tool
mix feature.new real-time-chat

# Bad
mix feature.new UserProfile    # No camelCase
mix feature.new user_profile   # No underscores
mix feature.new 123-feature    # Can't start with number
```

## Daily Workflow

### Morning Routine

1. **Choose today's feature** based on roadmap/backlog
2. **Create feature scaffold**: `mix feature.new <slug>`
3. **Review generated TODO** in `.claude/todos/`

### During Development

1. **Implement feature** in LiveView module
2. **Write tests** (aim for ≥80% coverage)
3. **Verify continuously**: `mix feature.verify --slug <slug>`
4. **Fix issues** until all quality gates pass

### Before Commit

1. **Final verification**: `mix feature.verify --slug <slug>`
2. **Generate report**: `mix feature.report --slug <slug>`
3. **Update TODO** - Mark completed tasks
4. **Commit with report** in commit message

### End of Day

1. **Update TODO status** to "Completed" or "In Progress"
2. **Generate daily report**: `mix feature.report --all --format markdown`
3. **Push to trigger CI/CD**
4. **Review daily summary** artifact

## Quality Standards

### Definition of Done

A feature is "done" when:

- ✅ All quality gates pass
- ✅ Tests have ≥80% coverage
- ✅ Documentation is complete
- ✅ Navigation item added (if applicable)
- ✅ Zero compilation warnings
- ✅ PR approved and merged

### Coverage Requirements

- **Minimum**: 80% line coverage
- **Target**: 90% line coverage
- **Ideal**: 95%+ line coverage

### Performance Targets

- **Page load**: <200ms
- **Test execution**: <5s per feature
- **Build time**: <30s incremental

## Best Practices

### 1. **Visible Progress**

Every feature should have:
- Clear visual output (UI element, chart, form)
- Tangible user value
- Demonstrable functionality

### 2. **Non-Hacky Implementation**

- Use Flowbite components (no inline styles)
- Follow Phoenix LiveView best practices
- Proper error handling
- Clean, maintainable code

### 3. **Rock-Solid Stability**

- Comprehensive test coverage
- Error boundary handling
- Graceful degradation
- User feedback on all actions

### 4. **Documentation First**

- Document before implementing
- Keep docs in sync with code
- Include usage examples
- Explain "why" not just "what"

## Troubleshooting

### Issue: Quality gate "Compiles cleanly" fails

**Solution:**
```bash
# Check warnings
mix compile --warnings-as-errors

# Fix warnings in reported files
# Re-verify
mix feature.verify --slug <slug>
```

### Issue: Tests fail

**Solution:**
```bash
# Run specific test with verbose output
mix test apps/prismatic_web/test/prismatic_web/live/<slug>_live_test.exs --trace

# Fix failing assertions
# Re-verify
mix feature.verify --slug <slug>
```

### Issue: Route not accessible

**Solution:**
```bash
# Check router.ex for route
grep "<slug>" apps/prismatic_web/lib/prismatic_web/router.ex

# If missing, manually add:
# live "/<slug>", <Module>Live, :index
```

### Issue: Module name incorrect

**Solution:**
```bash
# Remove generated files
rm apps/prismatic_web/lib/prismatic_web/live/<slug>_live.ex
rm apps/prismatic_web/test/prismatic_web/live/<slug>_live_test.exs

# Recreate with correct slug format (kebab-case)
mix feature.new correct-slug-format
```

## Examples

### Example 1: Simple Dashboard

```bash
# Create feature
mix feature.new sales-dashboard --path /dashboard/sales

# Implement (edit sales_dashboard_live.ex)
defmodule PrismaticWeb.SalesDashboardLive do
  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Sales Dashboard")
     |> assign(:metrics, load_sales_metrics())}
  end

  defp load_sales_metrics do
    %{
      total_sales: 150_000,
      growth: 12.5,
      orders: 1_234
    }
  end
end

# Verify
mix feature.verify --slug sales-dashboard

# Report
mix feature.report --slug sales-dashboard
```

### Example 2: Interactive Form

```bash
# Create feature
mix feature.new contact-form

# Implement with form handling
defmodule PrismaticWeb.ContactFormLive do
  use PrismaticWeb, :live_view

  @impl true
  def handle_event("submit", %{"contact" => params}, socket) do
    case create_contact(params) do
      {:ok, contact} ->
        {:noreply,
         socket
         |> put_flash(:info, "Contact created!")
         |> push_navigate(to: ~p"/contacts/#{contact.id}")}

      {:error, changeset} ->
        {:noreply, assign(socket, :changeset, changeset)}
    end
  end
end

# Test
mix test apps/prismatic_web/test/prismatic_web/live/contact_form_live_test.exs

# Verify
mix feature.verify --slug contact-form
```

### Example 3: Real-time Updates

```bash
# Create feature
mix feature.new live-notifications

# Implement with PubSub
defmodule PrismaticWeb.LiveNotificationsLive do
  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(MyApp.PubSub, "notifications")
    end

    {:ok, assign(socket, :notifications, [])}
  end

  @impl true
  def handle_info({:new_notification, notif}, socket) do
    {:noreply,
     update(socket, :notifications, &[notif | &1])}
  end
end

# Verify
mix feature.verify --slug live-notifications
```

## Metrics & Analytics

### Track Your Progress

```bash
# Generate weekly report
mix feature.report --all --format markdown > reports/week-$(date +%U).md

# Count features per month
ls .claude/todos/2025/10/*/*.md | wc -l

# Average LOC per feature
mix feature.report --all --format json | jq '.total_loc / .total_features'
```

### Team Metrics

- **Features per week**: Target 5-7
- **Quality gate pass rate**: Target 95%+
- **Test coverage**: Target 90%+
- **Average LOC**: Target 100-300 per feature

## Integration with Existing Workflow

The feature-a-day workflow integrates seamlessly with:

- ✅ **Git workflow** - Feature branches → PR → Merge
- ✅ **TODO tracking** - Automatic TODO file creation
- ✅ **Documentation** - Auto-generated docs stubs
- ✅ **CI/CD** - Automated verification on PR
- ✅ **Code review** - Quality gates enforce standards

## Resources

- **Mix Tasks**: `apps/prismatic/lib/mix/tasks/feature/`
- **CI Workflow**: `.github/workflows/feature-day.yml`
- **Examples**: `docs/features/*/README.md`
- **TODO Templates**: `.claude/todos/README.md`

---

**Remember**: Feature a day keeps fuck-ups farther away! 🚀

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
