defmodule PrismaticWeb.LlmSocietiesTest do
  use PrismaticWeb.DataCase

  alias PrismaticWeb.Schemas.LlmSocieties

  describe "changeset/2" do
    @valid_attrs %{
      name: "Test Society",
      description: "A test society for LLM agents",
      tags: ["test", "development"],
      settings: %{"max_agents" => 10, "auto_approve" => true}
    }

    test "changeset with valid attributes" do
      changeset = LlmSocieties.changeset(%LlmSocieties{}, @valid_attrs)
      assert changeset.valid?
    end

    test "changeset requires name" do
      attrs = Map.delete(@valid_attrs, :name)
      changeset = LlmSocieties.changeset(%LlmSocieties{}, attrs)
      assert %{name: ["can't be blank"]} = errors_on(changeset)
    end

    test "changeset validates name length" do
      attrs = %{@valid_attrs | name: String.duplicate("a", 256)}
      changeset = LlmSocieties.changeset(%LlmSocieties{}, attrs)
      assert %{name: ["should be at most 255 character(s)"]} = errors_on(changeset)
    end

    test "changeset validates description length" do
      attrs = %{@valid_attrs | description: String.duplicate("a", 1001)}
      changeset = LlmSocieties.changeset(%LlmSocieties{}, attrs)
      assert %{description: ["should be at most 1000 character(s)"]} = errors_on(changeset)
    end

    test "changeset accepts empty tags" do
      attrs = %{@valid_attrs | tags: []}
      changeset = LlmSocieties.changeset(%LlmSocieties{}, attrs)
      assert changeset.valid?
    end

    test "changeset accepts empty settings" do
      attrs = %{@valid_attrs | settings: %{}}
      changeset = LlmSocieties.changeset(%LlmSocieties{}, attrs)
      assert changeset.valid?
    end

    test "changeset trims whitespace from name" do
      attrs = %{@valid_attrs | name: "  Test Society  "}
      changeset = LlmSocieties.changeset(%LlmSocieties{}, attrs)
      assert changeset.changes.name == "Test Society"
    end
  end

  describe "create_society/1" do
    test "creates society with valid attributes" do
      assert {:ok, society} = LlmSocieties.create_society(@valid_attrs)
      assert society.name == "Test Society"
      assert society.description == "A test society for LLM agents"
      assert society.tags == ["test", "development"]
      assert society.settings == %{"max_agents" => 10, "auto_approve" => true}
      assert society.is_active
    end

    test "returns error changeset with invalid attributes" do
      assert {:error, changeset} = LlmSocieties.create_society(%{})
      assert %{name: ["can't be blank"]} = errors_on(changeset)
    end
  end

  describe "update_society/2" do
    setup do
      {:ok, society} = LlmSocieties.create_society(@valid_attrs)
      %{society: society}
    end

    test "updates society with valid attributes", %{society: society} do
      update_attrs = %{name: "Updated Society", description: "Updated description"}
      assert {:ok, updated_society} = LlmSocieties.update_society(society, update_attrs)
      assert updated_society.name == "Updated Society"
      assert updated_society.description == "Updated description"
    end

    test "returns error changeset with invalid attributes", %{society: society} do
      assert {:error, changeset} = LlmSocieties.update_society(society, %{name: ""})
      assert %{name: ["can't be blank"]} = errors_on(changeset)
    end
  end

  describe "delete_society/1" do
    setup do
      {:ok, society} = LlmSocieties.create_society(@valid_attrs)
      %{society: society}
    end

    test "soft deletes society", %{society: society} do
      assert {:ok, deleted_society} = LlmSocieties.delete_society(society)
      refute deleted_society.is_active
    end
  end

  describe "list_active_societies/0" do
    test "returns only active societies" do
      {:ok, active_society} = LlmSocieties.create_society(@valid_attrs)

      {:ok, inactive_society} =
        LlmSocieties.create_society(%{@valid_attrs | name: "Inactive Society"})

      {:ok, _deleted} = LlmSocieties.delete_society(inactive_society)

      active_societies = LlmSocieties.list_active_societies()
      assert length(active_societies) == 1
      assert hd(active_societies).id == active_society.id
    end
  end

  describe "get_society!/1" do
    setup do
      {:ok, society} = LlmSocieties.create_society(@valid_attrs)
      %{society: society}
    end

    test "returns society with valid id", %{society: society} do
      found_society = LlmSocieties.get_society!(society.id)
      assert found_society.id == society.id
    end

    test "raises when society not found" do
      assert_raise Ecto.NoResultsError, fn ->
        LlmSocieties.get_society!(Ecto.UUID.generate())
      end
    end
  end
end
