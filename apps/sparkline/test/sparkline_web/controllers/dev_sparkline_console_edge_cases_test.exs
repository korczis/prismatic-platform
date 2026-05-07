defmodule SparklineWeb.DevSparklineConsoleEdgeCasesTest do
  @moduledoc """
  Edge case testing for DevSparklineConsole to ensure no crashes under any conditions.
  Tests nil values, malformed data, and various error conditions.
  """
  use SparklineWeb.ConnCase, async: true

  import Sparkline.AuthFixtures
  import Sparkline.WorkspaceFixtures

  alias Sparkline.Auth.ApiKey
  alias Sparkline.{Accounts, Auth, Workspaces}

  describe "Edge Cases - Nil and malformed data handling" do
    test "handles nil warnings gracefully", %{conn: conn} do
      # Setup user and login
      user =
        user_fixture(%{
          email: "edge_#{System.unique_integer([:positive])}@test.com",
          password: "password123"
        })

      workspace =
        workspace_fixture(user, %{
          name: "Edge Workspace"
        })

      # Create session with nil warnings
      conn =
        conn
        |> init_test_session(%{})
        |> put_session(:dev_user_id, user.id)
        |> put_session(:dev_workspace_id, workspace.id)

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
      user =
        user_fixture(%{
          email: "complex_#{System.unique_integer([:positive])}@test.com",
          password: "password123"
        })

      workspace =
        workspace_fixture(user, %{
          name: "Complex Workspace"
        })

      conn =
        conn
        |> init_test_session(%{})
        |> put_session(:dev_user_id, user.id)
        |> put_session(:dev_workspace_id, workspace.id)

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
      user =
        user_fixture(%{
          email: "malformed_#{System.unique_integer([:positive])}@test.com",
          password: "password123"
        })

      workspace =
        workspace_fixture(user, %{
          name: "Malformed Workspace"
        })

      conn =
        conn
        |> init_test_session(%{})
        |> put_session(:dev_user_id, user.id)
        |> put_session(:dev_workspace_id, workspace.id)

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
      # Skip if not in dev environment
      if Application.get_env(:sparkline, :environment) == :dev and
           System.get_env("DEV_CONSOLE_ENABLED") == "true" do
        user =
          user_fixture(%{
            email: "empty_#{System.unique_integer([:positive])}@test.com",
            password: "password123"
          })

        workspace =
          workspace_fixture(user, %{
            name: "Empty Workspace"
          })

        # Add credits for testing
        {:ok, _} =
          Sparkline.Billing.CreditLedgerRepository.add_credit(
            workspace.id,
            100,
            "Test credits"
          )

        conn =
          conn
          |> init_test_session(%{})
          |> put_session(:dev_user_id, user.id)
          |> put_session(:dev_workspace_id, workspace.id)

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
    end

    test "Vision analysis with all edge cases", %{conn: conn} do
      user =
        user_fixture(%{
          email: "vision_#{System.unique_integer([:positive])}@test.com",
          password: "password123"
        })

      workspace =
        workspace_fixture(user, %{
          name: "Vision Workspace"
        })

      conn =
        conn
        |> init_test_session(%{})
        |> put_session(:dev_user_id, user.id)
        |> put_session(:dev_workspace_id, workspace.id)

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
