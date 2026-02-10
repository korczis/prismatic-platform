defmodule PrismaticDd.Case.StoreTest do
  use ExUnit.Case

  alias PrismaticDd.Case
  alias PrismaticDd.Case.Store

  setup do
    # Clean up before each test (with increased timeout for slow disk I/O)
    Enum.each(Store.list(), fn case_data ->
      try do
        Store.delete(case_data.id)
      catch
        :exit, _ -> :ok
      end
    end)

    :ok
  end

  describe "save/1 and get/1" do
    test "saves and retrieves case" do
      case_data = Case.new("Test Case")
      {:ok, saved} = Store.save(case_data)

      assert saved.id == case_data.id

      {:ok, retrieved} = Store.get(case_data.id)
      assert retrieved.name == "Test Case"
    end

    test "returns not_found for missing case" do
      assert {:error, :not_found} = Store.get("nonexistent")
    end

    test "updates existing case" do
      case_data = Case.new("Original")
      {:ok, _} = Store.save(case_data)

      updated = Case.set_status(case_data, :active)
      {:ok, saved} = Store.save(updated)

      assert saved.status == :active
    end
  end

  describe "list/1" do
    test "lists all cases" do
      {:ok, _} = Store.save(Case.new("Case 1"))
      {:ok, _} = Store.save(Case.new("Case 2"))

      cases = Store.list()
      assert length(cases) >= 2
    end

    test "filters by status" do
      {:ok, _} = Store.save(Case.new("Draft Case"))
      {:ok, _} = Store.save(Case.new("Active Case", %{status: :active}))

      drafts = Store.list(:draft)
      assert Enum.all?(drafts, &(&1.status == :draft))

      actives = Store.list(:active)
      assert Enum.all?(actives, &(&1.status == :active))
    end
  end

  describe "delete/1" do
    test "deletes case" do
      case_data = Case.new("To Delete")
      {:ok, _} = Store.save(case_data)

      assert :ok = Store.delete(case_data.id)
      assert {:error, :not_found} = Store.get(case_data.id)
    end
  end

  describe "search/1" do
    test "finds cases by name" do
      {:ok, _} = Store.save(Case.new("Alpha Investigation"))
      {:ok, _} = Store.save(Case.new("Beta Investigation"))

      results = Store.search("Investigation")
      assert length(results) >= 2

      results = Store.search("Alpha")
      assert length(results) >= 1
    end

    test "case-insensitive search" do
      {:ok, _} = Store.save(Case.new("UPPERCASE CASE"))

      results = Store.search("uppercase")
      assert length(results) >= 1
    end
  end

  describe "markdown file operations" do
    setup do
      case_data = Case.new("md-ops-#{System.unique_integer([:positive])}")
      {:ok, saved} = Store.save(case_data)

      on_exit(fn ->
        try do
          Store.delete(saved.id)
        catch
          :exit, _ -> :ok
        end
      end)

      {:ok, case_data: saved}
    end

    test "get_readme/1 reads README.md", %{case_data: case_data} do
      {:ok, content} = Store.get_readme(case_data.id)
      assert is_binary(content) and byte_size(content) > 0
    end

    test "put_readme/2 updates README.md", %{case_data: case_data} do
      new_content = "# Custom README\n\nCustom content here."
      :ok = Store.put_readme(case_data.id, new_content)

      {:ok, content} = Store.get_readme(case_data.id)
      assert content == new_content
    end

    test "get_agents_md/1 reads AGENTS.md", %{case_data: case_data} do
      {:ok, content} = Store.get_agents_md(case_data.id)
      assert String.contains?(content, "Agent Notes")
    end

    test "put_agents_md/2 updates AGENTS.md", %{case_data: case_data} do
      new_content = "# Agent Findings\n\nDiscovered suspicious activity."
      :ok = Store.put_agents_md(case_data.id, new_content)

      {:ok, content} = Store.get_agents_md(case_data.id)
      assert content == new_content
    end

    test "get_claude_md/1 reads CLAUDE.md", %{case_data: case_data} do
      {:ok, content} = Store.get_claude_md(case_data.id)
      assert String.contains?(content, "Case Context")
    end

    test "put_claude_md/2 updates CLAUDE.md", %{case_data: case_data} do
      new_content = "# Session Notes\n\nInvestigation progress."
      :ok = Store.put_claude_md(case_data.id, new_content)

      {:ok, content} = Store.get_claude_md(case_data.id)
      assert content == new_content
    end
  end
end
