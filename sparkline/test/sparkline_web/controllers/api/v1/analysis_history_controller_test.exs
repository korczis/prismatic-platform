defmodule SparklineWeb.Api.V1.AnalysisHistoryControllerTest do
  use SparklineWeb.ConnCase

  import Sparkline.Factory

  alias Sparkline.Analysis
  alias Sparkline.Auth

  setup %{conn: conn} do
    # Create a test user and workspace
    user = insert(:user)
    workspace = insert(:workspace, owner_id: user.id)

    # Create workspace membership
    %Sparkline.Workspace.Membership{}
    |> Sparkline.Workspace.Membership.changeset(%{
      user_id: user.id,
      workspace_id: workspace.id,
      role: "owner"
    })
    |> Sparkline.Repo.insert!()

    # Generate JWT token for authentication
    {:ok, jwt_token, _refresh_token} = Sparkline.Auth.Guardian.generate_tokens(user)

    # Create test analyses with different statuses
    analyses =
      for i <- 1..15 do
        # Rotate through different statuses
        status =
          case rem(i, 4) do
            0 -> "completed"
            1 -> "pending"
            2 -> "processing"
            3 -> "failed"
          end

        attrs = %{
          workspace_id: workspace.id,
          input_type: "text",
          input_content: "Test content #{i}",
          input_metadata: %{"platform" => "linkedin"},
          status: status,
          confidence_score: 0.5 + i * 0.03,
          result_summary: "Test summary #{i}",
          processing_time_ms: 1000 + i * 100,
          inserted_at: NaiveDateTime.utc_now() |> NaiveDateTime.add(i * 3600, :second)
        }

        {:ok, analysis} =
          %Analysis.Analysis{}
          |> Analysis.Analysis.changeset(attrs)
          |> Sparkline.Repo.insert()

        analysis
      end

    conn = put_req_header(conn, "authorization", "Bearer #{jwt_token}")

    {:ok, conn: conn, analyses: analyses, workspace: workspace}
  end

  describe "GET /api/v1/history" do
    test "returns list of analyses with default limit", %{conn: conn, analyses: analyses} do
      conn = get(conn, "/api/v1/history")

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
      assert Map.has_key?(first, "status")

      # Verify new fields are present
      assert Map.has_key?(first, "permalink")
      assert Map.has_key?(first, "has_vision")
      assert Map.has_key?(first, "image_url")

      # Verify permalink format
      assert first["permalink"] == "/api/v1/analyses/#{first["id"]}"

      # Verify vision fields (should be false/nil for text-only analyses)
      assert first["has_vision"] == false
      assert first["image_url"] == nil

      # Verify we get all statuses (not just completed)
      statuses = Enum.map(data, & &1["status"]) |> Enum.uniq()
      # Should have multiple statuses
      assert length(statuses) > 1
    end

    test "respects custom limit parameter", %{conn: conn} do
      conn = get(conn, "/api/v1/history?limit=5")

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
      conn = get(conn, "/api/v1/history?limit=invalid")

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
      conn = get(conn, "/api/v1/history?limit=200")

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

      # Create workspace membership
      %Sparkline.Workspace.Membership{}
      |> Sparkline.Workspace.Membership.changeset(%{
        user_id: empty_user.id,
        workspace_id: empty_workspace.id,
        role: "owner"
      })
      |> Sparkline.Repo.insert!()

      # Generate JWT token for the new user
      {:ok, jwt_token, _refresh_token} = Sparkline.Auth.Guardian.generate_tokens(empty_user)

      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> get("/api/v1/history")

      assert %{
               "data" => [],
               "meta" => %{
                 "count" => 0,
                 "limit" => 10
               }
             } = json_response(conn, 200)
    end

    test "includes vision fields for image analyses", %{conn: conn, workspace: workspace} do
      # Create analyses with vision data
      vision_analysis =
        %Analysis.Analysis{}
        |> Analysis.Analysis.changeset(%{
          workspace_id: workspace.id,
          input_type: "image",
          input_content: "Image analysis",
          input_metadata: %{
            "platform" => "twitter",
            "has_vision" => true,
            "image_url" => "https://example.com/test-image.jpg"
          },
          status: "completed",
          confidence_score: 0.95,
          result_summary: "Vision analysis result"
        })
        |> Sparkline.Repo.insert!()

      combined_analysis =
        %Analysis.Analysis{}
        |> Analysis.Analysis.changeset(%{
          workspace_id: workspace.id,
          input_type: "combined",
          input_content: "Text with image",
          input_metadata: %{
            "platform" => "instagram",
            "has_vision" => true,
            "image_url" => "https://example.com/combined-image.png",
            "vision_caption" => "Test caption"
          },
          status: "completed",
          confidence_score: 0.88
        })
        |> Sparkline.Repo.insert!()

      conn = get(conn, "/api/v1/history?limit=20")
      response = json_response(conn, 200)

      # Find the vision analyses in the response
      vision_item = Enum.find(response["data"], &(&1["id"] == vision_analysis.id))
      combined_item = Enum.find(response["data"], &(&1["id"] == combined_analysis.id))

      # Verify vision analysis fields
      assert vision_item["has_vision"] == true
      assert vision_item["image_url"] == "https://example.com/test-image.jpg"
      assert vision_item["permalink"] == "/api/v1/analyses/#{vision_analysis.id}"

      # Verify combined analysis fields
      assert combined_item["has_vision"] == true
      assert combined_item["image_url"] == "https://example.com/combined-image.png"
      assert combined_item["permalink"] == "/api/v1/analyses/#{combined_analysis.id}"
    end

    test "requires authentication", %{} do
      conn =
        build_conn()
        |> get("/api/v1/history")

      assert %{
               "error" => %{
                 "code" => "unauthorized"
               }
             } = json_response(conn, 401)
    end
  end

  describe "workspace context validation" do
    test "GET /api/v1/history returns 403 when workspace_id is nil", %{conn: conn} do
      # Create a user without any workspace membership
      user_without_workspace = insert(:user)

      {:ok, jwt_token, _refresh_token} =
        Sparkline.Auth.Guardian.generate_tokens(user_without_workspace)

      # Make request with a user who has no workspace
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> get("/api/v1/history")

      assert %{"error" => error} = json_response(conn, 403)
      assert error["code"] == "workspace_required"
      assert error["message"] =~ "No workspace context available"
    end

    test "DELETE /api/v1/history/:id returns 403 when workspace_id is nil", %{conn: conn} do
      # Create a user without any workspace membership
      user_without_workspace = insert(:user)

      {:ok, jwt_token, _refresh_token} =
        Sparkline.Auth.Guardian.generate_tokens(user_without_workspace)

      analysis_id = Ecto.UUID.generate()

      # Make request with a user who has no workspace
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> delete("/api/v1/history/#{analysis_id}")

      assert %{"error" => error} = json_response(conn, 403)
      assert error["code"] == "workspace_required"
      assert error["message"] =~ "No workspace context available"
    end
  end

  describe "DELETE /api/v1/history/:id" do
    test "deletes analysis from workspace", %{conn: conn, analyses: analyses} do
      analysis = List.first(analyses)
      conn = delete(conn, "/api/v1/history/#{analysis.id}")

      assert response(conn, 204) == ""

      # Verify analysis is deleted
      assert Analysis.get_analysis(analysis.id) == nil
    end

    test "returns 404 for non-existent analysis", %{conn: conn} do
      fake_id = Ecto.UUID.generate()
      conn = delete(conn, "/api/v1/history/#{fake_id}")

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

      # Create workspace membership for the other user
      %Sparkline.Workspace.Membership{}
      |> Sparkline.Workspace.Membership.changeset(%{
        user_id: other_user.id,
        workspace_id: other_workspace.id,
        role: "owner"
      })
      |> Sparkline.Repo.insert!()

      # Generate JWT token for the other user
      {:ok, other_jwt_token, _refresh_token} = Sparkline.Auth.Guardian.generate_tokens(other_user)

      analysis = List.first(analyses)

      # Try to delete with different workspace's JWT token
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{other_jwt_token}")
        |> delete("/api/v1/history/#{analysis.id}")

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
        |> delete("/api/v1/history/#{analysis.id}")

      assert %{
               "error" => %{
                 "code" => "unauthorized"
               }
             } = json_response(conn, 401)
    end
  end
end
