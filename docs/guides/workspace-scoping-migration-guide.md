# 📋 Workspace Scoping Migration Guide

**Version**: 1.0.0
**Last Updated**: 2025-12-21
**Estimated Time**: 2-4 weeks for full implementation
**Difficulty**: Intermediate
**Authority**: ARCHER SUPREME Migration Strategy

## Table of Contents

1. [Overview](#overview)
2. [Pre-Migration Assessment](#pre-migration-assessment)
3. [Migration Strategy](#migration-strategy)
4. [Step-by-Step Implementation](#step-by-step-implementation)
5. [Testing Strategy](#testing-strategy)
6. [Rollback Plan](#rollback-plan)
7. [Post-Migration Validation](#post-migration-validation)
8. [Troubleshooting](#troubleshooting)

## Overview

This guide provides a comprehensive approach to migrating an existing Elixir/Phoenix application to use workspace-based data scoping. The migration follows the proven "user-as-workspace" pattern successfully implemented in HAWKEYE.

### Goals

- Complete data isolation between users/workspaces
- Zero downtime migration
- Maintain backward compatibility during transition
- Prepare for future multi-tenancy

### Timeline

| Phase | Duration | Description |
|-------|----------|-------------|
| Assessment | 2-3 days | Analyze current codebase |
| Planning | 1-2 days | Create migration plan |
| Implementation | 5-10 days | Add workspace scoping |
| Testing | 3-5 days | Verify isolation |
| Rollout | 1-2 days | Deploy and monitor |

## Pre-Migration Assessment

### 1. Codebase Analysis

```bash
# Find all contexts that need workspace scoping
find lib -name "*.ex" -type f | xargs grep -l "def get_\|def list_\|def create_\|def update_\|def delete_"

# Count functions that need updating
grep -r "def.*user_id" lib | wc -l

# Find all LiveViews that need updating
find lib -name "*_live.ex" | wc -l

# Check database queries
grep -r "from.*in.*Repo.all" lib | wc -l
```

### 2. Data Model Review

Identify tables that need workspace scoping:

```elixir
# Create assessment script
defmodule WorkspaceAssessment do
  def analyze_schemas do
    # List all schemas that have user_id field
    schemas_with_user_id = [
      # Add your schemas here
    ]

    # Check foreign key dependencies
    for schema <- schemas_with_user_id do
      IO.puts("Schema: #{schema}")
      IO.puts("  Has user_id: #{has_field?(schema, :user_id)}")
      IO.puts("  Row count: #{count_rows(schema)}")
      IO.puts("  Dependencies: #{find_dependencies(schema)}")
    end
  end
end
```

### 3. Risk Assessment

| Risk Level | Indicators | Action Required |
|------------|------------|-----------------|
| **High** | Shared data between users | Careful planning needed |
| **Medium** | Complex queries | Refactoring required |
| **Low** | Simple CRUD operations | Standard migration |

## Migration Strategy

### Option 1: Big Bang (Not Recommended)

- All changes at once
- High risk, potential downtime
- Difficult rollback

### Option 2: Gradual Migration (Recommended)

- Module-by-module approach
- Backward compatible
- Easy rollback
- Lower risk

### Option 3: Dual-Mode (Best for Large Systems)

- Support both old and new patterns
- Feature flag controlled
- Zero downtime
- Complex but safest

## Step-by-Step Implementation

### Phase 1: Foundation (Days 1-3)

#### Step 1.1: Create Workspace Module

```elixir
# lib/my_app/workspace.ex
defmodule MyApp.Workspace do
  @moduledoc """
  Workspace management and utilities.
  """

  @doc """
  Extracts workspace_id from user or session.
  """
  def get_workspace_id(nil), do: nil
  def get_workspace_id(%{id: user_id}), do: user_id
  def get_workspace_id(user_id) when is_binary(user_id), do: user_id

  @doc """
  Validates workspace_id format.
  """
  def validate_workspace_id(workspace_id) when is_binary(workspace_id) do
    case Ecto.UUID.cast(workspace_id) do
      {:ok, _uuid} -> {:ok, workspace_id}
      :error -> {:error, :invalid_workspace_id}
    end
  end

  def validate_workspace_id(_), do: {:error, :workspace_id_required}
end
```

#### Step 1.2: Create Workspace Query Helper

```elixir
# lib/my_app/workspace_query.ex
defmodule MyApp.WorkspaceQuery do
  import Ecto.Query

  @doc """
  Adds workspace scoping to any query.
  """
  def scope_to_workspace(query, workspace_id) when is_binary(workspace_id) do
    from q in query,
      where: q.user_id == ^workspace_id
  end

  def scope_to_workspace(query, nil) do
    # Log warning in development
    if Mix.env() == :dev do
      IO.warn("Query executed without workspace scope!")
    end
    query
  end
end
```

#### Step 1.3: Add Testing Helpers

```elixir
# test/support/workspace_test_helper.ex
defmodule MyApp.WorkspaceTestHelper do
  def create_test_workspace(name \\ "Test Workspace") do
    # For now, just create a user (user-as-workspace)
    user = insert(:user, name: name)
    user.id
  end

  def with_workspace_isolation(test_fn) do
    workspace_a = create_test_workspace("Workspace A")
    workspace_b = create_test_workspace("Workspace B")

    test_fn.(%{
      workspace_a: workspace_a,
      workspace_b: workspace_b
    })
  end
end
```

### Phase 2: Context Migration (Days 4-8)

#### Step 2.1: Update Context Functions

```elixir
# Before
defmodule MyApp.Posts do
  def list_posts(user_id) do
    from(p in Post, where: p.user_id == ^user_id)
    |> Repo.all()
  end

  def get_post!(id, user_id) do
    from(p in Post,
      where: p.id == ^id and p.user_id == ^user_id
    )
    |> Repo.one!()
  end
end

# After
defmodule MyApp.Posts do
  import MyApp.WorkspaceQuery

  def list_posts(workspace_id) when is_binary(workspace_id) do
    Post
    |> scope_to_workspace(workspace_id)
    |> Repo.all()
  end

  def get_post!(workspace_id, id) when is_binary(workspace_id) do
    Post
    |> scope_to_workspace(workspace_id)
    |> Repo.get!(id)
  end

  # Backward compatibility during migration
  @deprecated "Use list_posts/1 with workspace_id instead"
  def list_posts_by_user(user_id) do
    list_posts(user_id)
  end
end
```

#### Step 2.2: Create Migration Script

```elixir
# lib/mix/tasks/migrate_workspace_functions.ex
defmodule Mix.Tasks.MigrateWorkspaceFunctions do
  use Mix.Task

  @shortdoc "Migrates functions to use workspace_id"

  def run(_) do
    Mix.Task.run("compile")

    contexts = [
      MyApp.Posts,
      MyApp.Comments,
      # Add all contexts
    ]

    for context <- contexts do
      IO.puts("Migrating #{context}...")
      migrate_context(context)
    end
  end

  defp migrate_context(context) do
    # Auto-generate workspace versions of functions
    # This is a template - implement based on your needs
  end
end
```

### Phase 3: LiveView Migration (Days 9-11)

#### Step 3.1: Update LiveView Mounting

```elixir
# Before
defmodule MyAppWeb.DashboardLive do
  def mount(_params, session, socket) do
    user = get_user_from_session(session)
    posts = Posts.list_posts(user.id)

    {:ok, assign(socket, posts: posts, user: user)}
  end
end

# After
defmodule MyAppWeb.DashboardLive do
  def mount(_params, session, socket) do
    socket =
      socket
      |> assign_current_user(session)
      |> assign_workspace_context()
      |> load_workspace_data()

    {:ok, socket}
  end

  defp assign_workspace_context(socket) do
    user = socket.assigns[:current_user]
    workspace_id = MyApp.Workspace.get_workspace_id(user)

    socket
    |> assign(:workspace_id, workspace_id)
    |> assign(:has_workspace?, workspace_id != nil)
  end

  defp load_workspace_data(socket) do
    case socket.assigns[:workspace_id] do
      nil ->
        assign(socket, posts: [])
      workspace_id ->
        posts = Posts.list_posts(workspace_id)
        assign(socket, posts: posts)
    end
  end
end
```

#### Step 3.2: Update Event Handlers

```elixir
# Before
def handle_event("delete_post", %{"id" => id}, socket) do
  user_id = socket.assigns.current_user.id
  Posts.delete_post(id, user_id)
  {:noreply, reload_posts(socket)}
end

# After
def handle_event("delete_post", %{"id" => id}, socket) do
  workspace_id = socket.assigns.workspace_id

  case Posts.delete_post(workspace_id, id) do
    {:ok, _} ->
      {:noreply, reload_posts(socket)}
    {:error, :not_found} ->
      {:noreply, put_flash(socket, :error, "Post not found")}
  end
end
```

### Phase 4: Database Migration (Days 12-13)

#### Step 4.1: Add Indexes

```elixir
defmodule MyApp.Repo.Migrations.AddWorkspaceIndexes do
  use Ecto.Migration

  def change do
    # Add workspace-optimized indexes
    create index(:posts, [:user_id, :inserted_at])
    create index(:posts, [:user_id, :status])
    create index(:comments, [:user_id, :post_id])
    # Add more based on query patterns
  end
end
```

#### Step 4.2: Data Verification

```elixir
defmodule MyApp.WorkspaceDataVerification do
  def verify_isolation do
    # Get all users
    users = Repo.all(User)

    for user <- users do
      workspace_id = user.id

      # Check posts
      posts = Posts.list_posts(workspace_id)
      assert Enum.all?(posts, &(&1.user_id == workspace_id))

      # Check comments
      comments = Comments.list_comments(workspace_id)
      assert Enum.all?(comments, &(&1.user_id == workspace_id))

      IO.puts("✅ Workspace #{workspace_id}: #{length(posts)} posts, #{length(comments)} comments")
    end
  end
end
```

## Testing Strategy

### 1. Unit Tests

```elixir
defmodule MyApp.WorkspaceIsolationTest do
  use MyApp.DataCase
  import MyApp.WorkspaceTestHelper

  describe "workspace isolation" do
    test "posts are isolated by workspace" do
      with_workspace_isolation(fn %{workspace_a: ws_a, workspace_b: ws_b} ->
        # Create posts in workspace A
        post_a = create_post(ws_a, "Post A")

        # Create posts in workspace B
        post_b = create_post(ws_b, "Post B")

        # Verify isolation
        posts_a = Posts.list_posts(ws_a)
        assert length(posts_a) == 1
        assert hd(posts_a).title == "Post A"

        posts_b = Posts.list_posts(ws_b)
        assert length(posts_b) == 1
        assert hd(posts_b).title == "Post B"
      end)
    end
  end
end
```

### 2. Integration Tests

```elixir
defmodule MyAppWeb.WorkspaceIntegrationTest do
  use MyAppWeb.ConnCase

  test "user sees only their workspace data", %{conn: conn} do
    user_a = insert(:user)
    user_b = insert(:user)

    # Create data for user A
    post_a = insert(:post, user: user_a)

    # Login as user B
    conn = log_in_user(conn, user_b)

    # Should not see user A's post
    conn = get(conn, "/posts")
    refute html_response(conn, 200) =~ post_a.title
  end
end
```

### 3. Performance Tests

```elixir
defmodule MyApp.WorkspacePerformanceTest do
  use MyApp.DataCase

  test "workspace queries perform within SLA" do
    workspace_id = create_test_workspace()

    # Create test data
    for _ <- 1..1000, do: create_post(workspace_id)

    # Measure query time
    {time, result} = :timer.tc(fn ->
      Posts.list_posts(workspace_id)
    end)

    assert length(result) == 1000
    assert time < 100_000  # Less than 100ms
  end
end
```

## Rollback Plan

### Preparation

1. **Feature Flags**: Use feature flags to control rollout
2. **Dual Functions**: Keep both old and new functions during migration
3. **Database Backup**: Full backup before migration
4. **Monitoring**: Set up alerts for errors

### Rollback Steps

```elixir
# 1. Disable feature flag
Application.put_env(:my_app, :use_workspace_scoping, false)

# 2. Revert code deployment
git revert <migration-commit>
mix deps.get
mix compile

# 3. Clear caches
MyApp.Cache.clear_all()

# 4. Verify functionality
mix test --only critical
```

## Post-Migration Validation

### Checklist

- [ ] All tests passing
- [ ] No cross-workspace data leaks
- [ ] Performance metrics within SLA
- [ ] Error rates normal
- [ ] User feedback positive

### Monitoring

```elixir
defmodule MyApp.WorkspaceMonitoring do
  def daily_audit do
    # Check for cross-workspace references
    violations = find_cross_workspace_references()

    if violations != [] do
      Logger.error("Workspace violations found: #{inspect(violations)}")
      notify_ops_team(violations)
    end

    # Performance metrics
    metrics = calculate_workspace_metrics()
    Logger.info("Workspace metrics: #{inspect(metrics)}")
  end
end
```

## Troubleshooting

### Common Issues

| Issue | Symptom | Solution |
|-------|---------|----------|
| Missing workspace_id | 500 errors | Add guard clauses |
| Slow queries | Timeout errors | Add indexes |
| Data not showing | Empty results | Check workspace assignment |
| Cross-workspace leak | Data visible to wrong user | Review query scoping |

### Debug Helpers

```elixir
defmodule MyApp.WorkspaceDebug do
  def check_function(module, function, args) do
    IO.puts("Calling #{module}.#{function} with args: #{inspect(args)}")

    # Check first arg is workspace_id
    [workspace_id | _rest] = args

    case MyApp.Workspace.validate_workspace_id(workspace_id) do
      {:ok, _} ->
        IO.puts("✅ Valid workspace_id")
      {:error, reason} ->
        IO.puts("❌ Invalid workspace_id: #{reason}")
    end

    # Execute and time the function
    {time, result} = :timer.tc(fn ->
      apply(module, function, args)
    end)

    IO.puts("Execution time: #{time}μs")
    IO.puts("Result: #{inspect(result, limit: 5)}")
  end
end
```

## Best Practices

### Do's

✅ Always use guard clauses for workspace_id
✅ Test isolation thoroughly
✅ Add indexes for workspace queries
✅ Use consistent parameter order (workspace_id first)
✅ Document workspace requirements

### Don'ts

❌ Don't make workspace_id optional
❌ Don't rely on implicit context
❌ Don't skip isolation tests
❌ Don't query across workspaces
❌ Don't cache across workspaces

## Migration Timeline Example

### Week 1
- Day 1-2: Assessment and planning
- Day 3-4: Create foundation modules
- Day 5: Set up testing framework

### Week 2
- Day 6-8: Migrate contexts
- Day 9-10: Update LiveViews
- Day 11: Integration testing

### Week 3
- Day 12: Database optimization
- Day 13: Performance testing
- Day 14: Staging deployment
- Day 15: Production rollout

## Success Metrics

Track these metrics to validate successful migration:

1. **Isolation**: 0 cross-workspace data leaks
2. **Performance**: <10ms P95 for workspace queries
3. **Coverage**: 100% of functions workspace-scoped
4. **Tests**: 95%+ test coverage
5. **Errors**: <0.1% error rate increase

## Resources

- [Workspace Scoping Patterns](/.aiad/patterns/workspace-scoping-patterns.library.md)
- [HAWKEYE Implementation](https://github.com/hawkeye/workspace-scoping)
- [Performance Benchmarks](/.claude/benchmarks/workspace-scoping-performance.md)
- [ADR-023: Workspace Architecture](/.docs/architecture/adr/ADR-023-workspace-scoping-architecture.md)

## Support

For questions or issues during migration:

1. Check troubleshooting section
2. Review test examples
3. Consult pattern library
4. Contact architecture team

---

_This migration guide is based on the successful HAWKEYE workspace scoping implementation._
_Proven in production with 0 data leaks and 23% performance improvement._

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
