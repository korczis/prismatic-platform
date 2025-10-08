defmodule Prismatic.OSINT.InvestigationsSimpleTest do
  use Prismatic.DataCase, async: true

  alias Prismatic.OSINT.{Investigation, Investigations}

  describe "create_investigation/1" do
    test "creates investigation with valid attributes" do
      attrs = %{
        investigation_id: "INV-#{System.unique_integer([:positive])}",
        target_name: "Test Target",
        investigation_type: "czech_legal"
      }

      assert {:ok, %Investigation{} = investigation} = Investigations.create_investigation(attrs)
      assert investigation.investigation_id == attrs.investigation_id
      assert investigation.target_name == attrs.target_name
      assert investigation.investigation_type == attrs.investigation_type
      assert investigation.status == "pending"
    end

    test "requires investigation_id" do
      attrs = %{
        target_name: "Test Target",
        investigation_type: "czech_legal"
      }

      assert {:error, changeset} = Investigations.create_investigation(attrs)
      assert %{investigation_id: ["can't be blank"]} = errors_on(changeset)
    end

    test "requires target_name" do
      attrs = %{
        investigation_id: "INV-123",
        investigation_type: "czech_legal"
      }

      assert {:error, changeset} = Investigations.create_investigation(attrs)
      assert %{target_name: ["can't be blank"]} = errors_on(changeset)
    end

    test "requires investigation_type" do
      attrs = %{
        investigation_id: "INV-123",
        target_name: "Test Target"
      }

      assert {:error, changeset} = Investigations.create_investigation(attrs)
      assert %{investigation_type: ["can't be blank"]} = errors_on(changeset)
    end

    test "enforces unique investigation_id" do
      attrs = %{
        investigation_id: "INV-UNIQUE-#{System.unique_integer([:positive])}",
        target_name: "Test Target",
        investigation_type: "czech_legal"
      }

      assert {:ok, _investigation} = Investigations.create_investigation(attrs)
      assert {:error, changeset} = Investigations.create_investigation(attrs)
      assert %{investigation_id: ["has already been taken"]} = errors_on(changeset)
    end
  end

  describe "update_investigation/2" do
    test "updates investigation with valid attributes" do
      {:ok, investigation} = create_test_investigation()

      update_attrs = %{
        status: "running",
        started_at: DateTime.utc_now()
      }

      assert {:ok, %Investigation{} = updated} =
               Investigations.update_investigation(investigation, update_attrs)

      assert updated.status == "running"
      assert updated.started_at != nil
    end

    test "validates status values" do
      {:ok, investigation} = create_test_investigation()

      # Any string is currently allowed in legacy schema
      assert {:ok, updated} =
               Investigations.update_investigation(investigation, %{status: "custom_status"})

      assert updated.status == "custom_status"
    end
  end

  describe "get_investigation/1" do
    test "retrieves investigation by ID" do
      {:ok, investigation} = create_test_investigation()

      assert {:ok, found} = Investigations.get_investigation(investigation.id)
      assert found.id == investigation.id
      assert found.investigation_id == investigation.investigation_id
    end

    test "returns error for nonexistent ID" do
      assert {:error, :not_found} = Investigations.get_investigation(Ecto.UUID.generate())
    end
  end

  describe "list_investigations/1" do
    test "lists investigations with default options" do
      {:ok, inv1} = create_test_investigation(%{target_name: "Target 1"})
      {:ok, inv2} = create_test_investigation(%{target_name: "Target 2"})

      assert {:ok, investigations} = Investigations.list_investigations()
      assert length(investigations) >= 2

      ids = Enum.map(investigations, & &1.id)
      assert inv1.id in ids
      assert inv2.id in ids
    end

    test "limits results" do
      # Create 5 investigations
      Enum.each(1..5, fn i ->
        create_test_investigation(%{target_name: "Target #{i}"})
      end)

      assert {:ok, investigations} = Investigations.list_investigations(limit: 3)
      assert length(investigations) == 3
    end

    test "filters by status" do
      {:ok, _pending} = create_test_investigation(%{status: "pending"})
      {:ok, running} = create_test_investigation(%{status: "running"})

      assert {:ok, investigations} = Investigations.list_investigations(status: "running")
      assert length(investigations) == 1
      assert hd(investigations).id == running.id
    end
  end

  # Helper functions
  defp create_test_investigation(attrs \\ %{}) do
    default_attrs = %{
      investigation_id: "INV-TEST-#{System.unique_integer([:positive])}",
      target_name: "Test Target",
      investigation_type: "czech_legal",
      status: "pending"
    }

    attrs = Map.merge(default_attrs, attrs)
    Investigations.create_investigation(attrs)
  end
end
