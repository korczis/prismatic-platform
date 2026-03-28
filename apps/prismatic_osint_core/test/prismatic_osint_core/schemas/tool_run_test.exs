defmodule PrismaticOsintCore.Schemas.ToolRunTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Schemas.ToolRun

  describe "changeset/2" do
    test "valid changeset with required fields" do
      attrs = %{
        tool_slug: "czech-ares",
        tool_module: "PrismaticOsintSources.Adapters.Czech.Ares",
        query: "Navigara",
        status: "pending",
        started_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      changeset = ToolRun.changeset(%ToolRun{}, attrs)
      assert changeset.valid?
    end

    test "invalid changeset without required fields" do
      changeset = ToolRun.changeset(%ToolRun{}, %{})
      refute changeset.valid?
    end

    test "accepts entity_id and dd_case_id" do
      attrs = %{
        tool_slug: "czech-ares",
        tool_module: "PrismaticOsintSources.Adapters.Czech.Ares",
        query: "test",
        status: "pending",
        started_at: DateTime.utc_now() |> DateTime.truncate(:second),
        entity_id: Ecto.UUID.generate(),
        dd_case_id: "2026-03-28-test-case"
      }

      changeset = ToolRun.changeset(%ToolRun{}, attrs)
      assert changeset.valid?
      assert Ecto.Changeset.get_change(changeset, :entity_id)
      assert Ecto.Changeset.get_change(changeset, :dd_case_id) == "2026-03-28-test-case"
    end

    test "validates status inclusion" do
      attrs = %{
        tool_slug: "test",
        tool_module: "Test",
        query: "q",
        status: "invalid_status",
        started_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      changeset = ToolRun.changeset(%ToolRun{}, attrs)
      refute changeset.valid?
    end
  end

  describe "by_entity/2" do
    test "returns an Ecto query" do
      query = ToolRun.by_entity(Ecto.UUID.generate())
      assert %Ecto.Query{} = query
    end
  end

  describe "by_case/2" do
    test "returns an Ecto query" do
      query = ToolRun.by_case("test-case-id")
      assert %Ecto.Query{} = query
    end
  end

  describe "by_tool/1" do
    test "returns an Ecto query" do
      query = ToolRun.by_tool("czech-ares")
      assert %Ecto.Query{} = query
    end
  end
end
