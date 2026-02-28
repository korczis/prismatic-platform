defmodule PrismaticAuditTest do
  use ExUnit.Case, async: true

  alias PrismaticAudit.Version

  describe "Version schema" do
    test "changeset validates required fields" do
      changeset = Version.changeset(%Version{}, %{})

      assert changeset.valid? == false
      assert "can't be blank" in errors_on(changeset, :event)
      assert "can't be blank" in errors_on(changeset, :item_type)
      assert "can't be blank" in errors_on(changeset, :item_id)
    end

    test "changeset validates event values" do
      changeset =
        Version.changeset(%Version{}, %{
          event: "invalid",
          item_type: "User",
          item_id: "123"
        })

      assert changeset.valid? == false
      assert "is invalid" in errors_on(changeset, :event)
    end

    test "changeset accepts valid events" do
      for event <- ~w(insert update delete restore) do
        changeset =
          Version.changeset(%Version{}, %{
            event: event,
            item_type: "User",
            item_id: "123"
          })

        assert changeset.valid? == true
      end
    end
  end

  describe "Version.build/3" do
    defmodule TestSchema do
      use Ecto.Schema

      @primary_key {:id, :binary_id, autogenerate: true}
      schema "test_items" do
        field :name, :string
        field :email, :string
      end
    end

    test "builds version attrs for insert" do
      model = %TestSchema{id: "test-123", name: "Alice", email: "alice@example.com"}
      changeset = Ecto.Changeset.change(model, %{name: "Alice"})

      attrs = Version.build(changeset, "insert", originator: %{id: "user-456"})

      assert attrs.event == "insert"
      assert attrs.item_type == "PrismaticAuditTest.TestSchema"
      assert attrs.originator_id == "user-456"
      assert is_map(attrs.item_changes)
    end

    test "builds version attrs for update" do
      model = %TestSchema{id: "test-123", name: "Alice", email: "alice@example.com"}
      changeset = Ecto.Changeset.change(model, %{name: "Bob"})

      attrs = Version.build(changeset, "update", origin: "admin_panel")

      assert attrs.event == "update"
      assert attrs.origin == "admin_panel"
      assert attrs.item_changes["name"] == "Bob"
    end
  end

  describe "Version.build_delete/2" do
    test "captures model data for delete" do
      model = %PrismaticAuditTest.TestSchema{
        id: "test-123",
        name: "Alice",
        email: "alice@example.com"
      }

      attrs = Version.build_delete(model, meta: %{reason: "deactivated"})

      assert attrs.event == "delete"
      assert attrs.item_changes["name"] == "Alice"
      assert attrs.item_changes["email"] == "alice@example.com"
      assert attrs.meta == %{reason: "deactivated"}
    end
  end

  describe "Version.diff/2" do
    test "calculates diff between versions" do
      v1 = %Version{item_changes: %{"name" => "Alice", "email" => "alice@example.com"}}
      v2 = %Version{item_changes: %{"name" => "Bob", "email" => "alice@example.com"}}

      diff = Version.diff(v1, v2)

      assert diff == %{"name" => {"Alice", "Bob"}}
    end

    test "handles new fields" do
      v1 = %Version{item_changes: %{"name" => "Alice"}}
      v2 = %Version{item_changes: %{"name" => "Alice", "role" => "admin"}}

      diff = Version.diff(v1, v2)

      assert diff == %{"role" => {nil, "admin"}}
    end

    test "handles removed fields" do
      v1 = %Version{item_changes: %{"name" => "Alice", "temp" => "value"}}
      v2 = %Version{item_changes: %{"name" => "Alice"}}

      diff = Version.diff(v1, v2)

      assert diff == %{"temp" => {"value", nil}}
    end
  end

  describe "Version.to_map/1" do
    test "converts version to plain map" do
      version = %Version{
        id: "v-123",
        event: "update",
        item_type: "User",
        item_id: "user-456",
        item_changes: %{"name" => "New Name"},
        originator_id: "admin-789",
        origin: "api",
        meta: %{ip: "127.0.0.1"},
        inserted_at: ~U[2024-01-01 12:00:00Z]
      }

      map = Version.to_map(version)

      assert map.id == "v-123"
      assert map.event == "update"
      assert map.item_type == "User"
      assert map.item_id == "user-456"
      assert map.item_changes == %{"name" => "New Name"}
      assert map.originator_id == "admin-789"
      assert map.origin == "api"
      assert map.meta == %{ip: "127.0.0.1"}
      assert map.inserted_at == ~U[2024-01-01 12:00:00Z]
    end
  end

  # Helper to extract errors from changeset
  defp errors_on(changeset, field) do
    changeset.errors
    |> Enum.filter(fn {k, _} -> k == field end)
    |> Enum.map(fn {_, {msg, _}} -> msg end)
  end
end
