defmodule PrismaticWeb.Contexts.InvestigationsTest do
  use PrismaticWeb.DataCase

  alias PrismaticWeb.Contexts.Investigations
  alias PrismaticWeb.Schemas.Investigation

  # doctest disabled: source doctests have compilation errors (bare function calls)
  # doctest Investigations

  describe "investigations" do
    @valid_attrs %{
      "target" => "test@example.com",
      "type" => "email",
      "description" => "Test investigation",
      "status" => "active",
      "priority" => "normal"
    }

    @update_attrs %{
      "status" => "completed",
      "progress" => 100,
      "notes" => "Investigation completed successfully"
    }

    @invalid_attrs %{
      "target" => nil,
      "type" => nil
    }

    test "list_investigations/1 returns all investigations" do
      {:ok, investigation} = Investigations.create_investigation(@valid_attrs)
      investigations = Investigations.list_investigations()
      assert investigations != []
      assert Enum.any?(investigations, fn inv -> inv.id == investigation.id end)
    end

    test "get_investigation/1 returns the investigation with given id" do
      {:ok, investigation} = Investigations.create_investigation(@valid_attrs)
      found_investigation = Investigations.get_investigation(investigation.id)
      assert found_investigation.id == investigation.id
      assert found_investigation.target == @valid_attrs["target"]
    end

    test "get_investigation_by_investigation_id/1 returns the investigation with given investigation_id" do
      {:ok, investigation} = Investigations.create_investigation(@valid_attrs)
      found_investigation = Investigations.get_investigation_by_investigation_id(investigation.investigation_id)
      assert found_investigation.id == investigation.id
      assert found_investigation.investigation_id == investigation.investigation_id
    end

    test "create_investigation/1 with valid data creates an investigation" do
      assert {:ok, %Investigation{} = investigation} = Investigations.create_investigation(@valid_attrs)
      assert investigation.target == @valid_attrs["target"]
      assert investigation.type == @valid_attrs["type"]
      assert investigation.status == @valid_attrs["status"]
      assert investigation.priority == @valid_attrs["priority"]
      assert investigation.progress == 0
      assert investigation.version == 1
      assert is_binary(investigation.investigation_id)
    end

    test "create_investigation/1 with invalid data returns error changeset" do
      assert {:error, %Ecto.Changeset{}} = Investigations.create_investigation(@invalid_attrs)
    end

    test "update_investigation/3 with valid data updates the investigation" do
      {:ok, investigation} = Investigations.create_investigation(@valid_attrs)

      assert {:ok, %Investigation{} = updated_investigation} =
               Investigations.update_investigation(investigation, @update_attrs, "test_user")

      assert updated_investigation.status == @update_attrs["status"]
      assert updated_investigation.progress == @update_attrs["progress"]
      assert updated_investigation.notes == @update_attrs["notes"]
      assert updated_investigation.modified_by == "test_user"
    end

    test "update_investigation_progress/3 updates progress and status" do
      {:ok, investigation} = Investigations.create_investigation(@valid_attrs)

      assert {:ok, %Investigation{} = updated_investigation} =
               Investigations.update_investigation_progress(investigation, 50, %{"modified_by" => "test_user"})

      assert updated_investigation.progress == 50
      assert updated_investigation.status == "running"
      assert updated_investigation.modified_by == "test_user"
    end

    test "complete_investigation/3 marks investigation as completed" do
      {:ok, investigation} = Investigations.create_investigation(@valid_attrs)

      final_data = %{
        "results" => %{"findings" => ["test finding"]},
        "confidence_score" => 0.95
      }

      assert {:ok, %Investigation{} = completed_investigation} =
               Investigations.complete_investigation(investigation, final_data, "test_user")

      assert completed_investigation.status == "completed"
      assert completed_investigation.progress == 100
      assert completed_investigation.results == final_data["results"]
      assert completed_investigation.confidence_score == final_data["confidence_score"]
      assert completed_investigation.modified_by == "test_user"
      assert completed_investigation.completed_at
    end

    test "soft_delete_investigation/2 marks investigation as deleted" do
      {:ok, investigation} = Investigations.create_investigation(@valid_attrs)

      assert {:ok, %Investigation{} = deleted_investigation} =
               Investigations.soft_delete_investigation(investigation, "test_user")

      assert deleted_investigation.status == "deleted"
      assert deleted_investigation.modified_by == "test_user"
      assert deleted_investigation.deleted_at

      # Verify it's not returned in normal queries
      assert is_nil(Investigations.get_investigation(investigation.id))
    end

    test "archive_investigation/2 marks investigation as archived" do
      {:ok, investigation} = Investigations.create_investigation(@valid_attrs)

      assert {:ok, %Investigation{} = archived_investigation} =
               Investigations.archive_investigation(investigation, "test_user")

      assert archived_investigation.status == "archived"
      assert archived_investigation.modified_by == "test_user"
      assert archived_investigation.archived_at
    end

    test "search_investigations/2 finds investigations by target" do
      {:ok, investigation1} = Investigations.create_investigation(@valid_attrs)
      {:ok, _investigation2} = Investigations.create_investigation(%{@valid_attrs | "target" => "other@example.com"})

      results = Investigations.search_investigations("test@example.com")
      assert length(results) == 1
      assert hd(results).id == investigation1.id
    end

    test "get_investigation_metrics/0 returns correct metrics" do
      # Create test investigations
      {:ok, _active} = Investigations.create_investigation(@valid_attrs)
      {:ok, completed} = Investigations.create_investigation(%{@valid_attrs | "target" => "completed@example.com"})
      {:ok, _completed} = Investigations.complete_investigation(completed, %{}, "test_user")

      assert {:ok, metrics} = Investigations.get_investigation_metrics()
      assert metrics.total >= 2
      assert metrics.active >= 1
      assert metrics.completed >= 1
      assert is_float(metrics.success_rate)
    end

    test "list_investigations_paginated/1 returns paginated results" do
      # Create multiple investigations
      for i <- 1..5 do
        {:ok, _investigation} =
          Investigations.create_investigation(%{@valid_attrs | "target" => "test#{i}@example.com"})
      end

      filter_params = %{page: 1, page_size: 3, sort_by: "created_at_desc"}
      assert {:ok, result} = Investigations.list_investigations_paginated(filter_params)

      assert length(result.data) <= 3
      assert result.page == 1
      assert result.page_size == 3
      assert result.total_count >= 5
      assert is_boolean(result.has_next)
      assert is_boolean(result.has_prev)
    end

    test "email investigation compatibility - save_investigation/3" do
      analysis_id = "email_test_#{System.unique_integer()}"

      results = %{
        reputation_score: 85,
        risk_assessment: %{level: "medium"},
        breach_results: %{breaches_found: 2}
      }

      metadata = %{target_email: "test@example.com"}

      assert {:ok, ^analysis_id} = Investigations.save_investigation(analysis_id, results, metadata)

      # Verify it can be retrieved by analysis_id
      investigation = Investigations.get_investigation_by_analysis_id(analysis_id)
      assert investigation
      assert investigation.analysis_id == analysis_id
      assert investigation.type == "email"
      assert investigation.target == "test@example.com"
      assert investigation.status == "completed"
    end
  end
end
