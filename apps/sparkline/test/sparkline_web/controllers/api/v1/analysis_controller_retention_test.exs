defmodule SparklineWeb.Api.V1.AnalysisControllerRetentionTest do
  use SparklineWeb.ConnCase
  import Ecto.Query

  alias Sparkline.Analysis.Analysis
  alias Sparkline.Auth
  alias Sparkline.Workspace

  setup %{conn: conn} do
    # Create workspace
    workspace = workspace_fixture()

    # Create API key for workspace
    {:ok, api_key, raw_key} =
      Auth.create_api_key(workspace.id, %{
        "name" => "Test Key",
        "permissions" => ["sparkline.analyze"]
      })

    conn =
      conn
      |> put_req_header("authorization", "Bearer #{raw_key}")
      |> put_req_header("content-type", "application/json")

    {:ok, conn: conn, workspace: workspace, api_key: api_key}
  end

  describe "POST /api/v1/analyses - permalink response" do
    test "returns id, status and permalink immediately", %{conn: conn} do
      params = %{
        "content" => "Test content for analysis",
        "platform" => "x"
      }

      conn = post(conn, ~p"/api/v1/analyses", params)

      assert %{
               "data" => %{
                 "id" => id,
                 "status" => status,
                 "permalink" => permalink
               }
             } = json_response(conn, 202)

      # Verify UUID format
      assert String.length(id) == 36
      assert String.contains?(id, "-")

      # Verify status
      assert status in ["pending", "processing"]

      # Verify permalink format
      assert permalink == "/api/v1/analyses/#{id}"
    end

    test "does not return result in create response", %{conn: conn} do
      params = %{
        "content" => "Test content",
        "platform" => "instagram"
      }

      conn = post(conn, ~p"/api/v1/analyses", params)
      response = json_response(conn, 202)

      # Should NOT have result fields
      refute Map.has_key?(response["data"], "result")
      refute Map.has_key?(response["data"], "result_data")
      refute Map.has_key?(response["data"], "input")
      refute Map.has_key?(response["data"], "processing")

      # Should only have minimal fields
      assert Map.keys(response["data"]) -- ["id", "status", "permalink"] == []
    end
  end

  describe "GET /api/v1/analyses/:id - permalink read" do
    test "retrieves analysis by UUID with full data", %{conn: conn, workspace: workspace} do
      # Create an analysis directly
      {:ok, analysis} =
        Sparkline.Analysis.create_analysis(%{
          "workspace_id" => workspace.id,
          "input_type" => "text",
          "input_content" => "Test content",
          "analysis_type" => "core",
          "status" => "completed",
          "result_data" => %{"test" => "data"},
          "confidence_score" => 0.85
        })

      conn = get(conn, ~p"/api/v1/analyses/#{analysis.id}")
      response = json_response(conn, 200)

      assert response["data"]["id"] == analysis.id
      assert response["data"]["permalink"] == "/api/v1/analyses/#{analysis.id}"
      assert response["data"]["status"] == "completed"
      assert response["data"]["result"] != nil
    end

    test "enforces workspace isolation", %{conn: conn} do
      # Create analysis for different workspace
      other_workspace = workspace_fixture()

      {:ok, analysis} =
        Sparkline.Analysis.create_analysis(%{
          "workspace_id" => other_workspace.id,
          "input_type" => "text",
          "input_content" => "Other workspace content",
          "analysis_type" => "core"
        })

      conn = get(conn, ~p"/api/v1/analyses/#{analysis.id}")
      assert json_response(conn, 404)
    end

    test "validates UUID format", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/analyses/not-a-uuid")

      response = json_response(conn, 400)
      assert response["error"]["message"] =~ "Invalid analysis ID format"
    end
  end

  describe "Retention enforcement" do
    test "creating 11th analysis archives oldest", %{conn: conn, workspace: workspace} do
      # Create 10 analyses via API
      for i <- 1..10 do
        params = %{
          "content" => "Analysis #{i}",
          "external_id" => "test-#{i}"
        }

        conn = post(conn, ~p"/api/v1/analyses", params)
        assert json_response(conn, 202)

        # Small delay to ensure different timestamps
        Process.sleep(10)
      end

      # Verify 10 active analyses
      active_before =
        Repo.all(
          from a in Analysis,
            where: a.workspace_id == ^workspace.id,
            where: is_nil(a.archived_at)
        )

      assert length(active_before) == 10

      # Create 11th analysis
      params = %{
        "content" => "Analysis 11",
        "external_id" => "test-11"
      }

      conn = post(conn, ~p"/api/v1/analyses", params)
      assert json_response(conn, 202)

      # Should still have exactly 10 active
      active_after =
        Repo.all(
          from a in Analysis,
            where: a.workspace_id == ^workspace.id,
            where: is_nil(a.archived_at),
            order_by: [desc: a.inserted_at]
        )

      assert length(active_after) == 10

      # The newest should be test-11
      newest = List.first(active_after)
      assert newest.external_id == "test-11"

      # The oldest (test-1) should be archived
      oldest =
        Repo.one(
          from a in Analysis,
            where: a.workspace_id == ^workspace.id,
            where: a.external_id == "test-1"
        )

      refute is_nil(oldest.archived_at)
    end

    test "list endpoint only shows non-archived analyses", %{conn: conn, workspace: workspace} do
      # Create 12 analyses
      for i <- 1..12 do
        {:ok, _} =
          Sparkline.Analysis.create_analysis(%{
            "workspace_id" => workspace.id,
            "input_type" => "text",
            "input_content" => "Content #{i}",
            "analysis_type" => "core"
          })

        Process.sleep(10)
      end

      # List should show max 10 (due to retention)
      conn = get(conn, ~p"/api/v1/analyses")
      response = json_response(conn, 200)

      assert length(response["data"]) <= 10

      # All returned should have nil archived_at
      ids = Enum.map(response["data"], & &1["id"])

      analyses =
        Repo.all(
          from a in Analysis,
            where: a.id in ^ids
        )

      assert Enum.all?(analyses, &is_nil(&1.archived_at))
    end
  end

  # Helper functions
  defp workspace_fixture(attrs \\ %{}) do
    {:ok, workspace} =
      attrs
      |> Enum.into(%{
        name: "Test Workspace #{System.unique_integer([:positive])}",
        slug: "test-#{System.unique_integer([:positive])}"
      })
      |> Workspace.create_workspace()

    workspace
  end
end
