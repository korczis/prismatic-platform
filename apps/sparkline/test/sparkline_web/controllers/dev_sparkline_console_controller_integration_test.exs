defmodule SparklineWeb.DevSparklineConsoleController.IntegrationTest do
  @moduledoc """
  Integration test to ensure vision analysis with complex warning structures
  renders successfully without Phoenix.HTML.Safe protocol errors.
  """
  use SparklineWeb.ConnCase, async: true

  alias Sparkline.Auth
  alias Sparkline.Billing.CreditLedger
  alias Sparkline.Workspace

  @moduletag :dev_console

  # No skip - these are essential regression tests

  describe "analyze with image - Phoenix.HTML.Safe regression test" do
    setup [:create_user_with_workspace_and_credits]

    test "multipart upload with valid image + text does not crash", %{conn: conn, user: user} do
      # Login first
      conn =
        post(conn, ~p"/dev/sparkline_console/login", %{
          email: user.email,
          password: "Password123!"
        })

      # Mock successful vision analysis
      mock_result = %{
        "analysis" => %{
          "score" => 0.85,
          "confidence" => 0.9,
          "decision" => "strong_post",
          "epistemic_status" => "high_confidence"
        },
        "vision_analysis" => %{
          "status" => "completed",
          "perception" => %{
            "text_regions" => [
              %{"x" => 10, "y" => 20, "text" => "Detected text", "confidence" => 0.95}
            ],
            "scene_description" => "Professional image with clear content",
            "ocr_confidence" => 0.92,
            "vision_confidence" => 0.94
          },
          "warnings" => [],
          "confidence" => %{
            "base" => 0.85,
            "final" => 0.9,
            "adjustments" => []
          }
        },
        "metadata" => %{"has_vision" => true, "processing_time" => 1.5},
        "platform_intelligence" => %{
          "platform" => "linkedin",
          "optimal_platform" => "linkedin",
          "reach_probability" => 0.88
        }
      }

      Sparkline.Mocks.expect(Sparkline.Analysis.Analyzer, :analyze, fn _analysis ->
        mock_result
      end)

      # Submit multipart form with image and text
      conn =
        post(conn, ~p"/dev/sparkline_console/analyze", %{
          "platform" => "linkedin",
          "content" => "This is professional content with an image attachment",
          "image" => %Plug.Upload{
            path: "/tmp/professional.jpg",
            filename: "professional.jpg",
            content_type: "image/jpeg"
          }
        })

      # Should return 200 and not crash
      assert response = html_response(conn, 200)

      # Verify Analysis Results header is shown (no longer shows Vision Enhanced label)
      assert response =~ "Analysis Results"

      # Verify the scene description is rendered
      assert response =~ "Professional image with clear content"

      # Verify confidence scores are shown
      assert response =~ "0.9" or response =~ "90%"

      # Should show strong_post decision
      assert response =~ "strong_post" or response =~ "Strong Post"
    end

    test "handles vision analysis result with complex warning maps", %{
      conn: conn,
      user: user,
      workspace: workspace
    } do
      # Login first
      conn =
        post(conn, ~p"/dev/sparkline_console/login", %{
          email: user.email,
          password: "Password123!"
        })

      # Mock the analyzer to return a result with complex warning maps
      # that would previously cause Phoenix.HTML.Safe errors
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
            # This exact structure caused the error
            %{
              message: "Visual analysis reduced confidence from base level",
              type: :confidence_reduction,
              source: :confidence_fusion,
              severity: :medium
            },
            # Mix of structures to test robustness
            "Simple string warning",
            %{"message" => "String key warning", "type" => "vision_error"},
            %{no_message_key: "should be JSON encoded", data: %{nested: true}}
          ],
          "confidence" => %{
            "base" => 0.8,
            "final" => 0.6,
            "adjustments" => [
              %{
                reason: "Truth laundering risk detected",
                impact: -0.2,
                source: :truth_laundering
              }
            ]
          }
        },
        "metadata" => %{"has_vision" => true},
        "platform_intelligence" => %{"platform" => "x", "optimal_platform" => "linkedin"}
      }

      # Mock the Analyzer.analyze function to return our test result
      Sparkline.Mocks.expect(Sparkline.Analysis.Analyzer, :analyze, fn _analysis ->
        mock_result
      end)

      # Submit analyze form with image
      conn =
        post(conn, ~p"/dev/sparkline_console/analyze", %{
          platform: "x",
          content: "Test content with image",
          image: %Plug.Upload{
            path: "/tmp/test.jpg",
            filename: "test.jpg",
            content_type: "image/jpeg"
          }
        })

      # Should render successfully without Phoenix.HTML.Safe error
      assert html_response(conn, 200)
      response_body = html_response(conn, 200)

      # Verify the warnings are rendered as strings
      assert response_body =~
               "medium: Visual analysis reduced confidence from base level (confidence_reduction)"

      assert response_body =~ "Simple string warning"
      assert response_body =~ "String key warning"

      # Verify JSON fallback for maps without message
      assert response_body =~ "no_message_key"
    end

    test "handles empty or nil warnings gracefully", %{conn: conn, user: user} do
      # Login first
      conn =
        post(conn, ~p"/dev/sparkline_console/login", %{
          email: user.email,
          password: "Password123!"
        })

      # Mock result with various edge cases
      mock_result = %{
        "analysis" => %{
          "score" => 0.8,
          "confidence" => 0.9,
          "decision" => "strong_post"
        },
        "vision_analysis" => %{
          "status" => "completed",
          # This should be handled gracefully
          "warnings" => nil
        },
        "metadata" => %{"has_vision" => true}
      }

      Sparkline.Mocks.expect(Sparkline.Analysis.Analyzer, :analyze, fn _analysis ->
        mock_result
      end)

      conn =
        post(conn, ~p"/dev/sparkline_console/analyze", %{
          platform: "linkedin",
          content: "Test content",
          image: %Plug.Upload{
            path: "/tmp/test.jpg",
            filename: "test.jpg",
            content_type: "image/jpeg"
          }
        })

      # Should render successfully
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
    {:ok, _} = CreditLedger.add_credits(workspace.id, 100, %{description: "Test credits"})

    %{user: user, workspace: workspace}
  end
end
