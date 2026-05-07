defmodule Prismatic.OSINT.InvestigationsTest do
  doctest Prismatic.OSINT.Investigations

  @moduledoc """
  Comprehensive test suite for Investigations context.

  Tests all functionality including:
  - CRUD operations for investigations
  - Query filtering and pagination
  - Error handling and edge cases
  - Database associations and preloading
  - Complex queries with JSON metadata

  Following the principle: "what is not covered by test cannot be considered to be done"
  """

  use Prismatic.DataCase, async: true

  alias Prismatic.OSINT.Investigation
  alias Prismatic.OSINT.Investigations

  describe "create_investigation/1" do
    test "creates investigation with valid attributes" do
      attrs = %{
        investigation_id: "inv-test-#{System.unique_integer([:positive])}",
        target_name: "Test Company s.r.o.",
        investigation_type: "czech_legal",
        target_location: "Praha",
        status: "pending",
        started_at: DateTime.utc_now(),
        metadata: %{entity_id: "12345678"}
      }

      assert {:ok, %Investigation{} = investigation} = Investigations.create_investigation(attrs)
      assert investigation.investigation_id == attrs.investigation_id
      assert investigation.target_name == attrs.target_name
      assert investigation.investigation_type == attrs.investigation_type
      assert investigation.status == "pending"
    end

    test "creates investigation with default status" do
      attrs = %{
        investigation_id: "inv-test-#{System.unique_integer([:positive])}",
        target_name: "Test Company",
        investigation_type: "corporate"
      }

      assert {:ok, %Investigation{} = investigation} = Investigations.create_investigation(attrs)
      assert investigation.status == "pending"
    end

    test "returns error with missing required fields" do
      attrs = %{target_name: "Test Company"}

      assert {:error, changeset} = Investigations.create_investigation(attrs)
      assert %{investigation_id: ["can't be blank"]} = errors_on(changeset)
    end

    test "returns error with invalid investigation_type" do
      attrs = %{
        investigation_id: "inv-test-#{System.unique_integer([:positive])}",
        target_name: "Test Company",
        investigation_type: "invalid_type"
      }

      assert {:error, changeset} = Investigations.create_investigation(attrs)
      assert %{investigation_type: ["is invalid"]} = errors_on(changeset)
    end

    test "returns error with duplicate investigation_id" do
      attrs = %{
        investigation_id: "inv-duplicate-test",
        target_name: "Test Company",
        investigation_type: "czech_legal"
      }

      assert {:ok, _investigation} = Investigations.create_investigation(attrs)
      assert {:error, changeset} = Investigations.create_investigation(attrs)
      assert %{investigation_id: ["has already been taken"]} = errors_on(changeset)
    end
  end

  describe "update_investigation/2" do
    setup do
      {:ok, investigation} =
        Investigations.create_investigation(%{
          investigation_id: "inv-update-test-#{System.unique_integer([:positive])}",
          target_name: "Test Company",
          investigation_type: "czech_legal",
          status: "pending"
        })

      %{investigation: investigation}
    end

    test "updates investigation to completed status", %{investigation: investigation} do
      completed_at = DateTime.utc_now()

      attrs = %{
        status: "completed",
        completed_at: completed_at
      }

      assert {:ok, updated} = Investigations.update_investigation(investigation, attrs)
      assert updated.status == "completed"
      assert DateTime.diff(updated.completed_at, completed_at, :second) == 0
    end

    test "updates investigation to failed status with error message", %{
      investigation: investigation
    } do
      attrs = %{
        status: "failed",
        completed_at: DateTime.utc_now(),
        error_message: "Network timeout during data fetch"
      }

      assert {:ok, updated} = Investigations.update_investigation(investigation, attrs)
      assert updated.status == "failed"
      assert updated.error_message == "Network timeout during data fetch"
      assert updated.completed_at != nil
    end

    test "updates investigation to running status", %{investigation: investigation} do
      attrs = %{status: "running"}

      assert {:ok, updated} = Investigations.update_investigation(investigation, attrs)
      assert updated.status == "running"
    end

    test "returns error with invalid status", %{investigation: investigation} do
      attrs = %{status: "invalid_status"}

      assert {:error, changeset} = Investigations.update_investigation(investigation, attrs)
      assert %{status: ["is invalid"]} = errors_on(changeset)
    end
  end

  describe "get_investigation_with_results/1" do
    test "returns investigation with preloaded associations" do
      {:ok, investigation} =
        Investigations.create_investigation(%{
          investigation_id: "inv-get-test-#{System.unique_integer([:positive])}",
          target_name: "Test Company",
          investigation_type: "czech_legal"
        })

      assert {:ok, loaded} = Investigations.get_investigation_with_results(investigation.id)
      assert loaded.id == investigation.id
      # Verify associations are loaded (they will be empty lists but loaded)
      assert loaded.enforcement_proceedings == []
      assert loaded.court_cases == []
      assert loaded.isir_proceedings == []
    end

    test "returns error for non-existent investigation" do
      non_existent_id = Ecto.UUID.generate()

      assert {:error, :not_found} = Investigations.get_investigation_with_results(non_existent_id)
    end
  end

  describe "get_recent_investigations/2" do
    test "returns recent investigations for entity" do
      entity_id = "test-entity-#{System.unique_integer([:positive])}"

      # Create multiple investigations
      for i <- 1..3 do
        {:ok, _inv} =
          Investigations.create_investigation(%{
            investigation_id: "inv-recent-#{entity_id}-#{i}",
            target_name: "Test Company #{i}",
            investigation_type: "czech_legal",
            metadata: %{entity_id: entity_id}
          })
      end

      investigations = Investigations.get_recent_investigations(entity_id)

      assert length(investigations) == 3

      assert Enum.all?(investigations, fn inv ->
               inv.metadata["entity_id"] == entity_id
             end)
    end

    test "respects limit parameter" do
      entity_id = "test-entity-#{System.unique_integer([:positive])}"

      # Create 5 investigations
      for i <- 1..5 do
        {:ok, _inv} =
          Investigations.create_investigation(%{
            investigation_id: "inv-limit-#{entity_id}-#{i}",
            target_name: "Test Company #{i}",
            investigation_type: "czech_legal",
            metadata: %{entity_id: entity_id}
          })
      end

      investigations = Investigations.get_recent_investigations(entity_id, 3)

      assert length(investigations) == 3
    end

    test "returns empty list for entity with no investigations" do
      investigations = Investigations.get_recent_investigations("non-existent-entity")

      assert investigations == []
    end
  end

  describe "investigation_in_progress?/1" do
    test "returns investigation_id when entity has running investigation" do
      entity_id = "test-entity-#{System.unique_integer([:positive])}"
      investigation_id = "inv-running-#{entity_id}"

      {:ok, _inv} =
        Investigations.create_investigation(%{
          investigation_id: investigation_id,
          target_name: "Test Company",
          investigation_type: "czech_legal",
          status: "running",
          metadata: %{entity_id: entity_id}
        })

      assert {:ok, ^investigation_id} = Investigations.investigation_in_progress?(entity_id)
    end

    test "returns error when entity has no running investigation" do
      entity_id = "test-entity-#{System.unique_integer([:positive])}"

      {:ok, _inv} =
        Investigations.create_investigation(%{
          investigation_id: "inv-completed-#{entity_id}",
          target_name: "Test Company",
          investigation_type: "czech_legal",
          status: "completed",
          metadata: %{entity_id: entity_id}
        })

      assert {:error, :none} = Investigations.investigation_in_progress?(entity_id)
    end

    test "returns error for entity with no investigations" do
      assert {:error, :none} = Investigations.investigation_in_progress?("non-existent-entity")
    end
  end
end
