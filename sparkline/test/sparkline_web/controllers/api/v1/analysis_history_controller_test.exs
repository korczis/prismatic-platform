defmodule SparklineWeb.Api.V1.AnalysisHistoryControllerTest do
  use SparklineWeb.ConnCase

  import Sparkline.Factory

  alias Sparkline.Analysis
  alias Sparkline.Auth

  setup %{conn: conn} do
    # Create a test user and workspace
    user = insert(:user)
    workspace = insert(:workspace, owner_id: user.id)

    # Create an API key for authentication
    {api_key, api_key_string} =
      case Auth.create_api_key(workspace.id, %{
             name: "Test API Key",
             permissions: ["read", "write"]
           }) do
        {:ok, key_struct, key_string} -> {key_struct, key_string}
        {:ok, key_struct} -> {key_struct, key_struct.key}  # Fallback
      end

    # Create test analyses
    analyses =
      for i <- 1..15 do
        attrs = %{
          workspace_id: workspace.id,
          input_type: "text",
          input_content: "Test content #{i}",
          input_metadata: %{"platform" => "linkedin"},
          status: "completed",
          confidence_score: 0.5 + i * 0.03,
          result_summary: "Test summary #{i}",
          processing_time_ms: 1000 + i * 100,
          inserted_at:
            NaiveDateTime.utc_now() |> NaiveDateTime.add(i * 3600, :second)
        }

        {:ok, analysis} =
          %Analysis.Analysis{}
          |> Analysis.Analysis.changeset(attrs)
          |> Sparkline.Repo.insert()

        analysis
      end

    conn = put_req_header(conn, "authorization", "Bearer #{api_key_string}")

    {:ok, conn: conn, analyses: analyses, workspace: workspace}
  end

  describe "GET /api/sparkline/v1/history" do
    test "returns list of analyses with default limit", %{conn: conn, analyses: analyses} do
      conn = get(conn, "/api/sparkline/v1/history")

      assert %{
               "data" => data,
               "meta" => %{
                 "count" => 10,
                 "limit" => 10
               }
             } = json_response(conn, 200)

      # Should return 10 most recent (indices 14 down to 5)
      assert length(data) == 10

      # Check they're ordered by created_at desc
      [first | rest] = data
      assert first["id"] == Enum.at(analyses, 14).id

      # Verify fields are present
      assert Map.has_key?(first, "input_type")
      assert Map.has_key?(first, "input_content")
      assert Map.has_key?(first, "platform")
      assert Map.has_key?(first, "confidence_score")
      assert Map.has_key?(first, "result_summary")
      assert Map.has_key?(first, "processing_time_ms")
      assert Map.has_key?(first, "created_at")
    end

    test "respects custom limit parameter", %{conn: conn} do
      conn = get(conn, "/api/sparkline/v1/history?limit=5")

      assert %{
               "data" => data,
               "meta" => %{
                 "count" => 5,
                 "limit" => 5
               }
             } = json_response(conn, 200)

      assert length(data) == 5
    end

    test "handles invalid limit gracefully", %{conn: conn} do
      conn = get(conn, "/api/sparkline/v1/history?limit=invalid")

      assert %{
               "data" => data,
               "meta" => %{
                 "count" => 10,
                 "limit" => 10
               }
             } = json_response(conn, 200)

      # Falls back to default limit
      assert length(data) == 10
    end

    test "enforces maximum limit", %{conn: conn} do
      conn = get(conn, "/api/sparkline/v1/history?limit=200")

      assert %{
               "data" => _data,
               "meta" => %{
                 "limit" => 100
               }
             } = json_response(conn, 200)
    end

    test "returns empty list for workspace with no analyses", %{conn: conn} do
      # Create new workspace with no analyses
      empty_user = insert(:user)
      empty_workspace = insert(:workspace, owner_id: empty_user.id)

      {_api_key, api_key_string} =
        case Auth.create_api_key(empty_workspace.id, %{
               name: "Empty API Key",
               permissions: ["read", "write"]
             }) do
          {:ok, key_struct, key_string} -> {key_struct, key_string}
          {:ok, key_struct} -> {key_struct, key_struct.key}
        end

      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{api_key_string}")
        |> get("/api/sparkline/v1/history")

      assert %{
               "data" => [],
               "meta" => %{
                 "count" => 0,
                 "limit" => 10
               }
             } = json_response(conn, 200)
    end

    test "requires authentication", %{} do
      conn =
        build_conn()
        |> get("/api/sparkline/v1/history")

      assert %{
               "error" => %{
                 "code" => "missing_api_key"
               }
             } = json_response(conn, 401)
    end
  end

  describe "DELETE /api/sparkline/v1/history/:id" do
    test "deletes analysis from workspace", %{conn: conn, analyses: analyses} do
      analysis = List.first(analyses)
      conn = delete(conn, "/api/sparkline/v1/history/#{analysis.id}")

      assert response(conn, 204) == ""

      # Verify analysis is deleted
      assert Analysis.get_analysis(analysis.id) == nil
    end

    test "returns 404 for non-existent analysis", %{conn: conn} do
      fake_id = Ecto.UUID.generate()
      conn = delete(conn, "/api/sparkline/v1/history/#{fake_id}")

      assert %{
               "error" => %{
                 "code" => "not_found",
                 "message" => "Analysis not found or does not belong to this workspace"
               }
             } = json_response(conn, 404)
    end

    test "prevents deleting analysis from different workspace", %{conn: conn, analyses: analyses} do
      # Create another workspace
      other_user = insert(:user)
      other_workspace = insert(:workspace, owner_id: other_user.id)

      {_other_api_key, other_api_key_string} =
        case Auth.create_api_key(other_workspace.id, %{
               name: "Other API Key",
               permissions: ["read", "write"]
             }) do
          {:ok, key_struct, key_string} -> {key_struct, key_string}
          {:ok, key_struct} -> {key_struct, key_struct.key}
        end

      analysis = List.first(analyses)

      # Try to delete with different workspace's API key
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{other_api_key_string}")
        |> delete("/api/sparkline/v1/history/#{analysis.id}")

      assert %{
               "error" => %{
                 "code" => "not_found",
                 "message" => "Analysis not found or does not belong to this workspace"
               }
             } = json_response(conn, 404)

      # Verify analysis still exists
      assert Analysis.get_analysis(analysis.id) != nil
    end

    test "requires authentication", %{analyses: analyses} do
      analysis = List.first(analyses)

      conn =
        build_conn()
        |> delete("/api/sparkline/v1/history/#{analysis.id}")

      assert %{
               "error" => %{
                 "code" => "missing_api_key"
               }
             } = json_response(conn, 401)
    end
  end
end