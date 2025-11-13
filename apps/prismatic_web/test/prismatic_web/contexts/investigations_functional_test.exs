defmodule PrismaticWeb.Contexts.InvestigationsFunctionalTest do
  use PrismaticWeb.DataCase

  alias PrismaticWeb.Contexts.Investigations
  alias PrismaticWeb.Schemas.Investigation

  describe "complete investigation lifecycle" do
    test "full workflow from creation to completion" do
      # Step 1: Create investigation
      attrs = %{
        "target" => "lifecycle@example.com",
        "type" => "email",
        "description" => "Complete lifecycle test",
        "priority" => "high"
      }

      assert {:ok, investigation} = Investigations.create_investigation(attrs)
      assert investigation.status == "active"
      assert investigation.progress == 0

      # Step 2: Start investigation
      assert {:ok, started} = Investigations.start_investigation(investigation, "test_user")
      assert started.status == "running"
      assert started.started_at

      # Step 3: Update progress
      assert {:ok, progress_50} =
               Investigations.update_investigation_progress(started, 50, %{"modified_by" => "system"})

      assert progress_50.progress == 50
      assert progress_50.status == "running"

      # Step 4: Complete investigation
      final_data = %{
        "results" => %{"findings" => ["Email verified"]},
        "confidence_score" => 0.92
      }

      assert {:ok, completed} = Investigations.complete_investigation(progress_50, final_data, "analyst")
      assert completed.status == "completed"
      assert completed.progress == 100
      assert completed.confidence_score == 0.92
    end
  end

  describe "email investigation compatibility" do
    test "save_investigation/3 works correctly" do
      analysis_id = "email_test_#{System.unique_integer()}"
      results = %{reputation_score: 85, risk_level: "medium"}
      metadata = %{target_email: "test@example.com"}

      assert {:ok, ^analysis_id} = Investigations.save_investigation(analysis_id, results, metadata)

      investigation = Investigations.get_investigation_by_analysis_id(analysis_id)
      assert investigation.analysis_id == analysis_id
      assert investigation.type == "email"
      assert investigation.target == "test@example.com"
    end
  end

  describe "search and filtering" do
    setup do
      {:ok, inv1} =
        Investigations.create_investigation(%{
          "target" => "search1@example.com",
          "type" => "email",
          "status" => "completed"
        })

      {:ok, inv2} =
        Investigations.create_investigation(%{
          "target" => "search2@domain.com",
          "type" => "domain",
          "status" => "active"
        })

      {:ok, investigations: [inv1, inv2]}
    end

    test "search by target works", %{investigations: [inv1, _inv2]} do
      results = Investigations.search_investigations("search1@example.com")
      assert length(results) >= 1
      found = Enum.find(results, fn inv -> inv.id == inv1.id end)
      assert found
    end

    test "filter by type works", %{investigations: [_inv1, inv2]} do
      domain_investigations = Investigations.list_investigations(type: "domain")
      found = Enum.find(domain_investigations, fn inv -> inv.id == inv2.id end)
      assert found
    end
  end

  describe "metrics and analytics" do
    test "get_investigation_metrics/0 returns correct data" do
      # Create test investigations
      {:ok, _active} =
        Investigations.create_investigation(%{
          "target" => "metrics_active@example.com",
          "type" => "email",
          "status" => "active"
        })

      {:ok, completed} =
        Investigations.create_investigation(%{
          "target" => "metrics_completed@example.com",
          "type" => "email",
          "status" => "active"
        })

      {:ok, _completed} = Investigations.complete_investigation(completed, %{}, "system")

      assert {:ok, metrics} = Investigations.get_investigation_metrics()
      assert metrics.total >= 2
      assert metrics.active >= 1
      assert metrics.completed >= 1
      assert is_float(metrics.success_rate)
    end
  end

  describe "pagination" do
    test "list_investigations_paginated/1 works correctly" do
      # Create multiple investigations
      for i <- 1..5 do
        {:ok, _} =
          Investigations.create_investigation(%{
            "target" => "page_test#{i}@example.com",
            "type" => "email"
          })
      end

      # Test pagination
      assert {:ok, page1} =
               Investigations.list_investigations_paginated(%{
                 page: 1,
                 page_size: 3,
                 sort_by: "created_at_desc"
               })

      assert length(page1.data) <= 3
      assert page1.page == 1
      assert page1.page_size == 3
      assert page1.total_count >= 5
    end
  end
end
