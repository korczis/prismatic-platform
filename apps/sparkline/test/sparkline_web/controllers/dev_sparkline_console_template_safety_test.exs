defmodule SparklineWeb.DevSparklineConsoleTemplateSafetyTest do
  @moduledoc """
  Template rendering safety tests for DevSparklineConsole.

  These tests ensure the console templates can safely render complex data structures
  without Phoenix.HTML.Safe protocol errors. Tests the normalization of warnings,
  perception data, and other complex nested structures.

  Previous issues fixed:
  - Phoenix.HTML.Safe protocol error with map warnings
  - Template crashes with nil warnings
  - Complex nested warning structures not being normalized
  - Perception data structs causing Access behavior errors
  """
  use SparklineWeb.ConnCase, async: true

  alias Sparkline.Auth
  alias Sparkline.Billing.CreditLedger
  alias Sparkline.Workspace

  @moduletag :dev_console

  # No skip - these are essential regression tests

  describe "warning map rendering - Phoenix.HTML.Safe regression" do
    setup [:create_user_with_workspace_and_credits]

    test "warning maps render as strings without HTML.Safe error", %{conn: conn, user: user} do
      # Login
      conn =
        post(conn, ~p"/dev/sparkline_console/login", %{
          email: user.email,
          password: "password123"
        })

      # Mock analyzer result with complex warning structures
      mock_result = create_complex_warning_result()

      Sparkline.Mocks.expect(Sparkline.Analysis.Analyzer, :analyze, fn _analysis ->
        mock_result
      end)

      # Submit analysis with image
      conn =
        post(conn, ~p"/dev/sparkline_console/analyze", %{
          platform: "x",
          content: "Test content",
          image: create_test_image_upload()
        })

      # Should render without errors
      html = html_response(conn, 200)

      # Verify warnings are rendered as strings
      assert html =~ "confidence_reduction"
      assert html =~ "Visual analysis reduced confidence"
      assert html =~ "truth_laundering"
      assert html =~ "epistemic_uncertainty"
    end

    test "template handles nil warnings gracefully", %{conn: conn, user: user} do
      # Login
      conn =
        post(conn, ~p"/dev/sparkline_console/login", %{
          email: user.email,
          password: "password123"
        })

      # Mock with nil warnings
      mock_result = %{
        "analysis" => %{
          "score" => 0.8,
          "confidence" => 0.9,
          "decision" => "strong_post"
        },
        "vision_analysis" => %{
          "status" => "completed",
          # nil warnings should not crash
          "warnings" => nil,
          # nil perception should not crash
          "perception" => nil
        },
        "metadata" => %{"has_vision" => true}
      }

      Sparkline.Mocks.expect(Sparkline.Analysis.Analyzer, :analyze, fn _analysis ->
        mock_result
      end)

      conn =
        post(conn, ~p"/dev/sparkline_console/analyze", %{
          platform: "linkedin",
          content: "Test",
          image: create_test_image_upload()
        })

      # Should render without errors
      assert html_response(conn, 200)
    end

    test "complex nested warning structures are normalized", %{conn: conn, user: user} do
      # Login
      conn =
        post(conn, ~p"/dev/sparkline_console/login", %{
          email: user.email,
          password: "password123"
        })

      # Create deeply nested warning structures
      mock_result = %{
        "analysis" => %{
          "score" => 0.7,
          "confidence" => 0.6,
          "decision" => "weak_post"
        },
        "vision_analysis" => %{
          "status" => "completed",
          "warnings" => [
            # Map with atom keys (caused original error)
            %{
              message: "Level 1 warning",
              type: :visual_analysis,
              details: %{
                nested: %{
                  deeply: %{
                    nested: "value"
                  }
                }
              }
            },
            # Map with string keys
            %{
              "message" => "String key warning",
              "type" => "analysis_error",
              "metadata" => %{"key" => "value"}
            },
            # Simple string warning
            "Simple string warning",
            # List of warnings
            ["Nested", "List", "Warning"],
            # Map without message key
            %{data: "should be JSON encoded", no_message: true},
            # Number (edge case)
            42,
            # Atom (edge case)
            :symbol_warning,
            # nil in list
            nil
          ]
        }
      }

      Sparkline.Mocks.expect(Sparkline.Analysis.Analyzer, :analyze, fn _analysis ->
        mock_result
      end)

      conn =
        post(conn, ~p"/dev/sparkline_console/analyze", %{
          platform: "x",
          content: "Test",
          image: create_test_image_upload()
        })

      html = html_response(conn, 200)

      # Should render all warnings safely
      assert html =~ "Level 1 warning"
      assert html =~ "String key warning"
      assert html =~ "Simple string warning"
      # JSON fallback for non-message maps
      assert html =~ "data"
    end

    test "perception data renders safely as maps", %{conn: conn, user: user} do
      # Login
      conn =
        post(conn, ~p"/dev/sparkline_console/login", %{
          email: user.email,
          password: "password123"
        })

      # Mock with perception struct data
      mock_result = %{
        "analysis" => %{
          "score" => 0.8,
          "confidence" => 0.85,
          "decision" => "post"
        },
        "vision_analysis" => %{
          "status" => "completed",
          "perception" => %{
            "text_regions" => [
              %{"x" => 10, "y" => 20, "text" => "Region 1", "confidence" => 0.95},
              %{"x" => 50, "y" => 60, "text" => "Region 2", "confidence" => 0.90}
            ],
            "scene_description" => "A complex scene with multiple elements",
            "ocr_confidence" => 0.92,
            "vision_confidence" => 0.88,
            "cost_breakdown" => %{
              "ocr" => 0.0,
              "vision" => 0.03,
              "total" => 0.03
            },
            "provider_metadata" => %{
              "ocr" => %{"provider" => "tesseract"},
              "vision" => %{"provider" => "openai", "model" => "gpt-4o"}
            }
          },
          "warnings" => []
        },
        "metadata" => %{"has_vision" => true}
      }

      Sparkline.Mocks.expect(Sparkline.Analysis.Analyzer, :analyze, fn _analysis ->
        mock_result
      end)

      conn =
        post(conn, ~p"/dev/sparkline_console/analyze", %{
          platform: "instagram",
          content: "Test",
          image: create_test_image_upload()
        })

      html = html_response(conn, 200)

      # Perception data should render
      assert html =~ "A complex scene with multiple elements"
      assert html =~ "Region 1"
      assert html =~ "Region 2"
      assert html =~ "OCR Confidence"
      assert html =~ "Vision Confidence"
    end

    test "handles empty warning lists", %{conn: conn, user: user} do
      # Login
      conn =
        post(conn, ~p"/dev/sparkline_console/login", %{
          email: user.email,
          password: "password123"
        })

      mock_result = %{
        "analysis" => %{
          "score" => 0.9,
          "confidence" => 0.95,
          "decision" => "strong_post"
        },
        "vision_analysis" => %{
          "status" => "completed",
          # Empty list should be fine
          "warnings" => [],
          "perception" => %{"scene_description" => "Test scene"}
        }
      }

      Sparkline.Mocks.expect(Sparkline.Analysis.Analyzer, :analyze, fn _analysis ->
        mock_result
      end)

      conn =
        post(conn, ~p"/dev/sparkline_console/analyze", %{
          platform: "x",
          content: "Test",
          image: create_test_image_upload()
        })

      # Should render without errors
      html = html_response(conn, 200)
      assert html =~ "Test scene"
      # No warnings section or "No warnings" message
      refute html =~ "<li>warning"
    end

    test "handles mixed warning types in same list", %{conn: conn, user: user} do
      # Login
      conn =
        post(conn, ~p"/dev/sparkline_console/login", %{
          email: user.email,
          password: "password123"
        })

      mock_result = %{
        "analysis" => %{
          "score" => 0.75,
          "confidence" => 0.7,
          "decision" => "post"
        },
        "vision_analysis" => %{
          "status" => "completed",
          "warnings" => [
            # Every possible warning type mixed together
            %{message: "Atom key map", severity: :high},
            %{"message" => "String key map", "severity" => "low"},
            "Plain string",
            42,
            3.14,
            true,
            false,
            nil,
            :atom,
            [:list, :of, :atoms],
            %{no_message: "map without message key"},
            {"tuple", "warning"},
            %{
              complex: %{
                nested: %{
                  structure: "with many levels"
                }
              }
            }
          ]
        }
      }

      Sparkline.Mocks.expect(Sparkline.Analysis.Analyzer, :analyze, fn _analysis ->
        mock_result
      end)

      conn =
        post(conn, ~p"/dev/sparkline_console/analyze", %{
          platform: "x",
          content: "Test",
          image: create_test_image_upload()
        })

      # Should handle all types without crashing
      html = html_response(conn, 200)
      assert html =~ "Atom key map"
      assert html =~ "String key map"
      assert html =~ "Plain string"
    end

    test "renders confidence adjustments safely", %{conn: conn, user: user} do
      # Login
      conn =
        post(conn, ~p"/dev/sparkline_console/login", %{
          email: user.email,
          password: "password123"
        })

      mock_result = %{
        "analysis" => %{
          "score" => 0.6,
          "confidence" => 0.5,
          "decision" => "review"
        },
        "vision_analysis" => %{
          "status" => "completed",
          "confidence" => %{
            "base" => 0.8,
            "final" => 0.5,
            "adjustments" => [
              %{
                reason: "Visual content ambiguity",
                impact: -0.15,
                source: :visual_analysis
              },
              %{
                "reason" => "Truth laundering detected",
                "impact" => -0.15,
                "source" => "epistemic_check"
              }
            ]
          },
          "warnings" => [
            %{
              message: "Confidence reduced due to visual ambiguity",
              severity: :medium
            }
          ]
        }
      }

      Sparkline.Mocks.expect(Sparkline.Analysis.Analyzer, :analyze, fn _analysis ->
        mock_result
      end)

      conn =
        post(conn, ~p"/dev/sparkline_console/analyze", %{
          platform: "x",
          content: "Test",
          image: create_test_image_upload()
        })

      html = html_response(conn, 200)

      # Confidence adjustments should render
      assert html =~ "Visual content ambiguity"
      assert html =~ "Truth laundering detected"
      assert html =~ "-0.15" or html =~ "0.15"
    end

    test "handles special characters in warnings", %{conn: conn, user: user} do
      # Login
      conn =
        post(conn, ~p"/dev/sparkline_console/login", %{
          email: user.email,
          password: "password123"
        })

      mock_result = %{
        "analysis" => %{
          "score" => 0.8,
          "confidence" => 0.8,
          "decision" => "post"
        },
        "vision_analysis" => %{
          "status" => "completed",
          "warnings" => [
            # HTML special characters that need escaping
            "<script>alert('XSS')</script>",
            "Warning with \"quotes\" and 'apostrophes'",
            "Warning with & ampersand",
            "Warning with < and > brackets",
            %{message: "Map with <html> content", severity: :high},
            %{
              message: "Unicode: 你好 🚀 ñ é ü",
              type: :unicode_test
            }
          ]
        }
      }

      Sparkline.Mocks.expect(Sparkline.Analysis.Analyzer, :analyze, fn _analysis ->
        mock_result
      end)

      conn =
        post(conn, ~p"/dev/sparkline_console/analyze", %{
          platform: "x",
          content: "Test",
          image: create_test_image_upload()
        })

      html = html_response(conn, 200)

      # Special characters should be escaped
      # Should be escaped
      refute html =~ "<script>"
      # Escaped version
      assert html =~ "&lt;script&gt;" or html =~ "script"
      assert html =~ "quotes" or html =~ "&quot;"
      assert html =~ "ampersand" or html =~ "&amp;"
      # Unicode should work
      assert html =~ "Unicode" or html =~ "你好" or html =~ "🚀"
    end

    test "renders large number of warnings without performance issues", %{conn: conn, user: user} do
      # Login
      conn =
        post(conn, ~p"/dev/sparkline_console/login", %{
          email: user.email,
          password: "password123"
        })

      # Generate many warnings
      warnings =
        for i <- 1..100 do
          case rem(i, 3) do
            0 -> "String warning #{i}"
            1 -> %{message: "Map warning #{i}", index: i}
            2 -> %{"message" => "String key warning #{i}", "index" => i}
          end
        end

      mock_result = %{
        "analysis" => %{
          "score" => 0.7,
          "confidence" => 0.7,
          "decision" => "post"
        },
        "vision_analysis" => %{
          "status" => "completed",
          "warnings" => warnings
        }
      }

      Sparkline.Mocks.expect(Sparkline.Analysis.Analyzer, :analyze, fn _analysis ->
        mock_result
      end)

      conn =
        post(conn, ~p"/dev/sparkline_console/analyze", %{
          platform: "x",
          content: "Test",
          image: create_test_image_upload()
        })

      # Should render without timeout or errors
      html = html_response(conn, 200)

      # Check a few warnings rendered
      assert html =~ "warning 1"
      assert html =~ "warning 50"
      assert html =~ "warning 100"
    end

    test "handles malformed vision_analysis structure", %{conn: conn, user: user} do
      # Login
      conn =
        post(conn, ~p"/dev/sparkline_console/login", %{
          email: user.email,
          password: "password123"
        })

      test_cases = [
        # vision_analysis is nil
        %{"analysis" => %{"score" => 0.8}, "vision_analysis" => nil},

        # vision_analysis is a string
        %{"analysis" => %{"score" => 0.8}, "vision_analysis" => "error string"},

        # vision_analysis is a list
        %{"analysis" => %{"score" => 0.8}, "vision_analysis" => [1, 2, 3]},

        # vision_analysis missing expected keys
        %{"analysis" => %{"score" => 0.8}, "vision_analysis" => %{}},

        # Nested nil values
        %{
          "analysis" => %{"score" => 0.8},
          "vision_analysis" => %{
            "status" => nil,
            "warnings" => nil,
            "perception" => nil,
            "confidence" => nil
          }
        }
      ]

      for mock_result <- test_cases do
        Sparkline.Mocks.expect(Sparkline.Analysis.Analyzer, :analyze, fn _analysis ->
          mock_result
        end)

        conn =
          post(conn, ~p"/dev/sparkline_console/analyze", %{
            platform: "x",
            content: "Test",
            image: create_test_image_upload()
          })

        # Should not crash
        assert html_response(conn, 200)
      end
    end
  end

  # Helper functions

  defp create_user_with_workspace_and_credits(_context) do
    {:ok, user} =
      Auth.register_user(%{
        email: "test@example.com",
        password: "password123",
        password_confirmation: "password123"
      })

    {:ok, workspace} = Workspace.create_workspace(user, %{name: "Test Workspace"})
    {:ok, _} = CreditLedger.add_credits(workspace.id, 100, %{description: "Test credits"})

    %{user: user, workspace: workspace}
  end

  defp create_test_image_upload do
    %Plug.Upload{
      path: "/tmp/test.jpg",
      filename: "test.jpg",
      content_type: "image/jpeg"
    }
  end

  defp create_complex_warning_result do
    %{
      "analysis" => %{
        "score" => 0.7,
        "confidence" => 0.6,
        "decision" => "weak_post",
        "epistemic_status" => "medium_confidence"
      },
      "vision_analysis" => %{
        "status" => "completed",
        "perception" => %{
          "scene_description" => "Test image with complex warnings"
        },
        "warnings" => [
          # The exact structure that caused the Phoenix.HTML.Safe error
          %{
            message: "Visual analysis reduced confidence from base level",
            type: :confidence_reduction,
            source: :confidence_fusion,
            severity: :medium
          },
          %{
            message: "Truth laundering risk detected in visual content",
            type: :truth_laundering,
            severity: :high,
            details: %{
              risk_score: 0.8,
              factors: ["ambiguous_visual", "misleading_context"]
            }
          },
          %{
            message: "Epistemic uncertainty in scene interpretation",
            type: :epistemic_uncertainty,
            confidence_impact: -0.2
          },
          # Edge cases
          "Simple string warning",
          %{"message" => "String key warning", "type" => "vision_error"},
          %{no_message_key: "should be JSON encoded", data: %{nested: true}}
        ],
        "confidence" => %{
          "base" => 0.8,
          "final" => 0.6,
          "adjustments" => [
            %{
              reason: "Truth laundering risk",
              impact: -0.2,
              source: :truth_laundering
            }
          ]
        }
      },
      "metadata" => %{"has_vision" => true},
      "platform_intelligence" => %{
        "platform" => "x",
        "optimal_platform" => "linkedin"
      }
    }
  end
end
