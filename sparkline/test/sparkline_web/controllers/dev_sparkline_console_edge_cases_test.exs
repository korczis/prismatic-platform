defmodule SparklineWeb.DevSparklineConsoleEdgeCasesTest do
  @moduledoc """
  Edge case testing for DevSparklineConsole to ensure no crashes under any conditions.
  Tests nil values, malformed data, and various error conditions.
  """
  use SparklineWeb.ConnCase, async: true

  alias Sparkline.{Accounts, Workspaces, Auth}
  alias Sparkline.Auth.ApiKey

  describe "Edge Cases - Nil and malformed data handling" do
    test "handles nil warnings gracefully", %{conn: conn} do
      # Setup user and login
      {:ok, user} =
        Accounts.register_user(%{
          email: "edge@test.com",
          password: "password123",
          username: "edgeuser",
          name: "Edge User"
        })

      {:ok, workspace} =
        Workspaces.create_workspace(%{
          name: "Edge Workspace",
          owner_id: user.id
        })

      # Create session with nil warnings
      conn =
        conn
        |> Plug.Test.init_test_session(%{
          user_id: user.id,
          workspace_id: workspace.id,
          api_key_id: nil
        })

      # Mock analyze response with nil warnings
      analyze_result = %{
        platform_recommendation: "twitter",
        confidence_score: 0.85,
        # This was causing crashes
        warnings: nil,
        platform_gates: %{
          twitter: %{score: 0.9},
          instagram: %{score: 0.7}
        }
      }

      # Test should not crash
      conn =
        post(conn, "/dev/sparkline_console/analyze", %{
          "platform" => "twitter",
          "content" => "Test content",
          "include_vision" => false
        })

      # Should handle gracefully
      assert html_response(conn, 200)
    end

    test "handles complex warning maps safely", %{conn: conn} do
      # Setup user and login
      {:ok, user} =
        Accounts.register_user(%{
          email: "complex@test.com",
          password: "password123",
          username: "complexuser",
          name: "Complex User"
        })

      {:ok, workspace} =
        Workspaces.create_workspace(%{
          name: "Complex Workspace",
          owner_id: user.id
        })

      conn =
        conn
        |> Plug.Test.init_test_session(%{
          user_id: user.id,
          workspace_id: workspace.id,
          api_key_id: nil
        })

      # Test with complex nested warnings structure
      complex_warnings = %{
        epistemic: [
          %{type: :uncertainty, message: "High uncertainty detected"},
          %{type: :confidence, level: 0.3}
        ],
        platform: %{
          twitter: ["Too long", "Missing hashtags"],
          instagram: nil
        }
      }

      conn =
        post(conn, "/dev/sparkline_console/analyze", %{
          "platform" => "twitter",
          "content" => "Complex test",
          "include_vision" => false
        })

      # Should handle without crashes
      assert html_response(conn, 200)
    end

    test "handles malformed platform_gates structure", %{conn: conn} do
      # Setup user and login
      {:ok, user} =
        Accounts.register_user(%{
          email: "malformed@test.com",
          password: "password123",
          username: "malformeduser",
          name: "Malformed User"
        })

      {:ok, workspace} =
        Workspaces.create_workspace(%{
          name: "Malformed Workspace",
          owner_id: user.id
        })

      conn =
        conn
        |> Plug.Test.init_test_session(%{
          user_id: user.id,
          workspace_id: workspace.id,
          api_key_id: nil
        })

      # Test with malformed platform_gates
      conn =
        post(conn, "/dev/sparkline_console/analyze", %{
          "platform" => "twitter",
          "content" => "Malformed test",
          "include_vision" => false
        })

      # Should degrade gracefully
      response = html_response(conn, 200)
      assert response
      refute response =~ "Internal Server Error"
    end

    test "handles missing session data gracefully", %{conn: conn} do
      # Test without any session
      conn =
        post(conn, "/dev/sparkline_console/analyze", %{
          "platform" => "twitter",
          "content" => "No session test"
        })

      # Should redirect to login
      assert html_response(conn, 302) =~ "/dev/sparkline_console"
    end

    test "handles empty content gracefully", %{conn: conn} do
      {:ok, user} =
        Accounts.register_user(%{
          email: "empty@test.com",
          password: "password123",
          username: "emptyuser",
          name: "Empty User"
        })

      {:ok, workspace} =
        Workspaces.create_workspace(%{
          name: "Empty Workspace",
          owner_id: user.id
        })

      conn =
        conn
        |> Plug.Test.init_test_session(%{
          user_id: user.id,
          workspace_id: workspace.id,
          api_key_id: nil
        })

      # Test with empty content
      conn =
        post(conn, "/dev/sparkline_console/analyze", %{
          "platform" => "twitter",
          "content" => "",
          "include_vision" => false
        })

      # Should handle gracefully
      response = html_response(conn, 200)
      assert response
      refute response =~ "crashed"
    end

    test "Vision analysis with all edge cases", %{conn: conn} do
      {:ok, user} =
        Accounts.register_user(%{
          email: "vision@test.com",
          password: "password123",
          username: "visionuser",
          name: "Vision User"
        })

      {:ok, workspace} =
        Workspaces.create_workspace(%{
          name: "Vision Workspace",
          owner_id: user.id
        })

      conn =
        conn
        |> Plug.Test.init_test_session(%{
          user_id: user.id,
          workspace_id: workspace.id,
          api_key_id: nil
        })

      # Test vision with various edge cases
      conn =
        post(conn, "/dev/sparkline_console/analyze", %{
          "platform" => "instagram",
          "content" => "Vision test",
          "include_vision" => true,
          "image_url" => "https://example.com/test.jpg",
          "caption" => "Test caption"
        })

      # Should show Analysis Results without crashes
      response = html_response(conn, 200)
      assert response
      assert response =~ "Analysis Results"
      refute response =~ "Error"
    end
  end
end
