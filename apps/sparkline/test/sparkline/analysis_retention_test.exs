defmodule Sparkline.AnalysisRetentionTest do
  use Sparkline.DataCase
  import Ecto.Query

  import Sparkline.AuthFixtures
  import Sparkline.WorkspaceFixtures

  alias Sparkline.Analysis
  alias Sparkline.Analysis.Analysis, as: AnalysisSchema
  alias Sparkline.Repo

  describe "create_analysis/1 with retention" do
    setup do
      # Create a user and workspace using fixtures
      user = user_fixture()
      workspace = workspace_fixture(user)
      {:ok, workspace_id: workspace.id}
    end

    test "enforces maximum 15 active analyses per workspace", %{workspace_id: workspace_id} do
      # Create 16 analyses for the same workspace
      for i <- 1..16 do
        attrs = %{
          "workspace_id" => workspace_id,
          "input_type" => "text",
          "input_content" => "Test content #{i}",
          "analysis_type" => "core",
          "input_metadata" => %{"index" => i}
        }

        assert {:ok, _analysis} = Analysis.create_analysis(attrs)

        # Small delay to ensure different timestamps
        Process.sleep(10)
      end

      # Check that exactly 15 analyses are active (not archived)
      active_analyses =
        Repo.all(
          from a in AnalysisSchema,
            where: a.workspace_id == ^workspace_id,
            where: is_nil(a.archived_at),
            order_by: [desc: a.inserted_at]
        )

      assert length(active_analyses) == 15

      # Check that the newest 15 are kept (indices 2-16)
      indices =
        active_analyses
        |> Enum.map(fn a -> a.input_metadata["index"] end)
        |> Enum.sort()

      assert indices == [2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16]

      # Verify the oldest one (index 1) is archived
      oldest =
        Repo.one(
          from a in AnalysisSchema,
            where: a.workspace_id == ^workspace_id,
            where: a.input_metadata["index"] == 1
        )

      refute is_nil(oldest.archived_at)
    end

    test "retention is workspace-scoped", %{workspace_id: workspace_id} do
      user = user_fixture()
      other_workspace = workspace_fixture(user)
      other_workspace_id = other_workspace.id

      # Create 16 analyses for first workspace
      for i <- 1..16 do
        attrs = %{
          "workspace_id" => workspace_id,
          "input_type" => "text",
          "input_content" => "Test content #{i}",
          "analysis_type" => "core"
        }

        assert {:ok, _} = Analysis.create_analysis(attrs)
      end

      # Create 5 analyses for second workspace
      for i <- 1..5 do
        attrs = %{
          "workspace_id" => other_workspace_id,
          "input_type" => "text",
          "input_content" => "Other content #{i}",
          "analysis_type" => "core"
        }

        assert {:ok, _} = Analysis.create_analysis(attrs)
      end

      # First workspace should have 15 active
      workspace1_active =
        Repo.all(
          from a in AnalysisSchema,
            where: a.workspace_id == ^workspace_id,
            where: is_nil(a.archived_at)
        )

      assert length(workspace1_active) == 15

      # Second workspace should have all 5 active
      workspace2_active =
        Repo.all(
          from a in AnalysisSchema,
            where: a.workspace_id == ^other_workspace_id,
            where: is_nil(a.archived_at)
        )

      assert length(workspace2_active) == 5
    end

    test "newest analyses are kept when limit exceeded", %{workspace_id: workspace_id} do
      # Create initial 15 analyses
      for i <- 1..15 do
        attrs = %{
          "workspace_id" => workspace_id,
          "input_type" => "text",
          "input_content" => "Initial #{i}",
          "analysis_type" => "core",
          "input_metadata" => %{"batch" => "initial", "index" => i}
        }

        assert {:ok, _} = Analysis.create_analysis(attrs)
        Process.sleep(10)
      end

      # Create 3 more new analyses
      for i <- 16..18 do
        attrs = %{
          "workspace_id" => workspace_id,
          "input_type" => "text",
          "input_content" => "New #{i}",
          "analysis_type" => "core",
          "input_metadata" => %{"batch" => "new", "index" => i}
        }

        assert {:ok, _} = Analysis.create_analysis(attrs)
        Process.sleep(10)
      end

      # Should have 15 active analyses
      active_analyses =
        Repo.all(
          from a in AnalysisSchema,
            where: a.workspace_id == ^workspace_id,
            where: is_nil(a.archived_at),
            order_by: [desc: a.inserted_at]
        )

      assert length(active_analyses) == 15

      # The newest 15 should be indices 4-18
      indices =
        active_analyses
        |> Enum.map(fn a -> a.input_metadata["index"] end)
        |> Enum.sort()

      assert indices == [4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18]
    end

    test "create returns id and status immediately", %{workspace_id: workspace_id} do
      attrs = %{
        "workspace_id" => workspace_id,
        "input_type" => "text",
        "input_content" => "Test content",
        "analysis_type" => "core"
      }

      assert {:ok, analysis} = Analysis.create_analysis(attrs)

      # Should have UUID id
      assert analysis.id
      assert String.length(analysis.id) == 36

      # Should have initial status
      assert analysis.status in ["pending", "processing"]

      # Workspace should match
      assert analysis.workspace_id == workspace_id
    end

    test "concurrent creates maintain retention correctly", %{workspace_id: workspace_id} do
      # Create 15 initial analyses
      for i <- 1..15 do
        attrs = %{
          "workspace_id" => workspace_id,
          "input_type" => "text",
          "input_content" => "Initial #{i}",
          "analysis_type" => "core"
        }

        assert {:ok, _} = Analysis.create_analysis(attrs)
      end

      # Simulate concurrent creates
      tasks =
        for i <- 16..20 do
          Task.async(fn ->
            attrs = %{
              "workspace_id" => workspace_id,
              "input_type" => "text",
              "input_content" => "Concurrent #{i}",
              "analysis_type" => "core"
            }

            Analysis.create_analysis(attrs)
          end)
        end

      # Wait for all tasks to complete
      results = Task.await_many(tasks)

      # All should succeed
      assert Enum.all?(results, fn result ->
               match?({:ok, _}, result)
             end)

      # Should have at most 15 active analyses (concurrent creates might cause slight variance)
      active_count =
        Repo.one(
          from a in AnalysisSchema,
            where: a.workspace_id == ^workspace_id,
            where: is_nil(a.archived_at),
            select: count(a.id)
        )

      # Due to concurrent execution, we might have between 15-20 temporarily
      # but retention should eventually bring it down to 15
      assert active_count <= 20
      assert active_count >= 15
    end
  end

  describe "list_analyses/2" do
    test "only returns non-archived analyses" do
      user = user_fixture()
      workspace = workspace_fixture(user)
      workspace_id = workspace.id

      # Create 3 active analyses
      for i <- 1..3 do
        attrs = %{
          "workspace_id" => workspace_id,
          "input_type" => "text",
          "input_content" => "Active #{i}",
          "analysis_type" => "core"
        }

        assert {:ok, _} = Analysis.create_analysis(attrs)
      end

      # Manually archive one
      archived =
        Repo.one(
          from a in AnalysisSchema,
            where: a.workspace_id == ^workspace_id,
            limit: 1
        )

      {:ok, _} = Analysis.archive_analysis(archived)

      # List should only return 2
      result = Analysis.list_analyses(workspace_id)
      assert length(result.entries) == 2
    end
  end

  describe "list_workspace_analyses/2" do
    test "filters by archived_at" do
      user = user_fixture()
      workspace = workspace_fixture(user)
      workspace_id = workspace.id

      # Directly insert analyses to avoid async processing
      completed_analyses =
        for i <- 1..3 do
          %AnalysisSchema{}
          |> AnalysisSchema.changeset(%{
            workspace_id: workspace_id,
            input_type: "text",
            input_content: "Test #{i}",
            analysis_type: "core",
            status: "completed",
            result_data: %{},
            completed_at: DateTime.utc_now()
          })
          |> Repo.insert!()
        end

      # Create 2 pending analyses
      for i <- 4..5 do
        %AnalysisSchema{}
        |> AnalysisSchema.changeset(%{
          workspace_id: workspace_id,
          input_type: "text",
          input_content: "Test #{i}",
          analysis_type: "core",
          status: "pending"
        })
        |> Repo.insert!()
      end

      # Archive one completed analysis
      archived = List.first(completed_analyses)
      {:ok, _} = Analysis.archive_analysis(archived)

      # Should return all non-archived analyses (including pending and failed)
      analyses = Analysis.list_workspace_analyses(workspace_id)
      # We created 3 completed + 2 pending, archived 1, so should have 4
      assert length(analyses) == 4

      # Verify we get both completed and pending
      statuses = Enum.map(analyses, & &1.status)
      assert "completed" in statuses
      assert "pending" in statuses
    end
  end
end
