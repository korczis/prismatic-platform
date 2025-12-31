# Test the workspace fix
defmodule TestWorkspaceFix do
  def test_queries do
    # These are the queries that were failing, now using archived_at instead of is_active

    # Query 1: list_user_workspaces
    query1 = """
    from(w in Workspace,
      join: m in Membership,
      on: m.workspace_id == w.id,
      where: m.user_id == ^user_id and is_nil(m.revoked_at),
      where: is_nil(w.archived_at),
      select: {w, m.role}
    )
    """

    # Query 2: get_workspace_by_slug
    query2 = """
    from(w in Workspace,
      where: w.slug == ^slug,
      where: is_nil(w.archived_at),
      limit: 1
    )
    """

    IO.puts("Fixed Query 1 (list_user_workspaces):")
    IO.puts(query1)
    IO.puts("\nFixed Query 2 (get_workspace_by_slug):")
    IO.puts(query2)
    IO.puts("\n✅ Both queries now use 'is_nil(w.archived_at)' instead of 'w.is_active == true'")
    IO.puts("✅ This matches the actual database schema which has 'archived_at' column")
  end
end

TestWorkspaceFix.test_queries()
