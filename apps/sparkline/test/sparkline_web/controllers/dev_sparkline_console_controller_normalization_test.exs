defmodule SparklineWeb.DevSparklineConsoleController.NormalizationTest do
  @moduledoc """
  Integration test to verify Phoenix.HTML.Safe protocol errors are prevented
  by ensuring all vision analysis warnings/notices are normalized to strings.
  """
  use SparklineWeb.ConnCase, async: true

  alias Sparkline.Auth
  alias Sparkline.Billing.CreditLedgerRepository
  alias Sparkline.Workspace

  @moduletag :dev_console

  setup do
    # Enable dev console for testing
    original_env = System.get_env("DEV_CONSOLE_ENABLED")
    System.put_env("DEV_CONSOLE_ENABLED", "true")

    on_exit(fn ->
      if original_env do
        System.put_env("DEV_CONSOLE_ENABLED", original_env)
      else
        System.delete_env("DEV_CONSOLE_ENABLED")
      end
    end)

    :ok
  end

  describe "Phoenix.HTML.Safe protocol error regression test" do
    setup [:create_user_with_workspace_and_credits]

    test "handles complex warning maps without Phoenix.HTML.Safe errors", %{
      conn: conn,
      user: user
    } do
      # Login first
      conn =
        post(conn, ~p"/dev/sparkline_console/login", %{
          email: user.email,
          password: "Password123!"
        })

      # Mock analyzer to return problematic map structures that caused the original error
      mock_result = %{
        "analysis" => %{
          "score" => 0.7,
          "confidence" => 0.6,
          "decision" => "weak_post",
          "epistemic_status" => "medium_confidence"
        },
        "vision_analysis" => %{
          "status" => "completed",
          "perception" => %{"scene_description" => "Test image"},
          "warnings" => [
            # This exact structure caused the Phoenix.HTML.Safe error
            %{
              message: "Visual analysis reduced confidence from base level",
              type: :confidence_reduction,
              source: :confidence_fusion,
              severity: :medium
            },
            # Additional test cases
            "Simple string warning",
            %{"message" => "String key warning", "type" => "vision_error"},
            %{no_message_key: "should be JSON encoded", data: %{nested: true}}
          ]
        },
        "metadata" => %{"has_vision" => true}
      }

      # Mock the analyzer
      Sparkline.Mocks.expect(Sparkline.Analysis.Analyzer, :analyze, fn _analysis ->
        mock_result
      end)

      # Submit analyze form - this should NOT raise Phoenix.HTML.Safe error
      conn =
        post(conn, ~p"/dev/sparkline_console/analyze", %{
          platform: "x",
          content: "Test content with image"
        })

      # Should render successfully (200 status) without protocol errors
      response = html_response(conn, 200)

      # Verify warnings are rendered as strings (not maps)
      assert response =~
               "medium: Visual analysis reduced confidence from base level (confidence_reduction)"

      assert response =~ "Simple string warning"
      assert response =~ "String key warning"

      # Should contain JSON for complex maps without message
      assert response =~ "no_message_key"
    end

    test "handles nil and empty warnings gracefully", %{conn: conn, user: user} do
      # Login
      conn =
        post(conn, ~p"/dev/sparkline_console/login", %{
          email: user.email,
          password: "Password123!"
        })

      # Mock result with edge cases
      mock_result = %{
        "analysis" => %{
          "score" => 0.8,
          "confidence" => 0.9,
          "decision" => "strong_post"
        },
        "vision_analysis" => %{
          "status" => "completed",
          # Should handle nil gracefully
          "warnings" => nil
        },
        "metadata" => %{"has_vision" => false}
      }

      Sparkline.Mocks.expect(Sparkline.Analysis.Analyzer, :analyze, fn _analysis ->
        mock_result
      end)

      conn =
        post(conn, ~p"/dev/sparkline_console/analyze", %{
          platform: "linkedin",
          content: "Test content"
        })

      # Should render successfully
      assert html_response(conn, 200)
    end

    test "handles empty warnings list", %{conn: conn, user: user} do
      # Login
      conn =
        post(conn, ~p"/dev/sparkline_console/login", %{
          email: user.email,
          password: "Password123!"
        })

      mock_result = %{
        "analysis" => %{"score" => 0.9, "confidence" => 0.8, "decision" => "strong_post"},
        "vision_analysis" => %{
          "status" => "completed",
          # Empty list
          "warnings" => []
        },
        "metadata" => %{"has_vision" => false}
      }

      Sparkline.Mocks.expect(Sparkline.Analysis.Analyzer, :analyze, fn _analysis ->
        mock_result
      end)

      conn =
        post(conn, ~p"/dev/sparkline_console/analyze", %{
          platform: "instagram",
          content: "Test content"
        })

      assert html_response(conn, 200)
    end
  end

  defp create_user_with_workspace_and_credits(_context) do
    # Create user
    {:ok, user} =
      Auth.register_user(%{
        # Unique email
        email: "test#{:rand.uniform(10000)}@example.com",
        password: "Password123!",
        password_confirmation: "Password123!"
      })

    # Create workspace
    {:ok, workspace} = Workspace.create_workspace(user, %{name: "Test Workspace"})

    # Grant credits
    {:ok, _} = CreditLedgerRepository.add_credits(workspace.id, 100, "Test credits")

    %{user: user, workspace: workspace}
  end
end
