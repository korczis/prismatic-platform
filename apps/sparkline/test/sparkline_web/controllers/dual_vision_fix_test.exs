defmodule SparklineWeb.Controllers.DualVisionFixTest do
  @moduledoc """
  Tests for vision pipeline fixes in dual endpoint.
  Verifies that image_url parameters are properly handled in dual analysis.
  """
  use SparklineWeb.ConnCase

  alias Sparkline.Auth.Guardian
  alias Sparkline.TestHelper

  setup do
    # Create test user and workspace with unique identifiers
    timestamp = System.unique_integer([:positive, :monotonic])

    {:ok, user} =
      TestHelper.create_test_user(%{email: "test_dual_vision_#{timestamp}@example.com"})

    {:ok, workspace} =
      TestHelper.create_test_workspace(user, %{name: "Test Vision Workspace #{timestamp}"})

    # Add test credits to workspace using the CreditLedgerRepository
    # This ensures proper balance tracking for tests
    {:ok, _} =
      Sparkline.Billing.CreditLedgerRepository.add_credit(
        workspace.id,
        Decimal.new("100"),
        "Test credits for dual vision fix tests",
        %{
          # Valid reference type for tests
          reference_type: "adjustment",
          metadata: %{test: true, reason: "automated_test"}
        }
      )

    # Generate JWT token
    {:ok, token, _claims} = Guardian.encode_and_sign(user, %{}, token_type: "access")

    %{
      user: user,
      workspace: workspace,
      token: token,
      conn: build_conn()
    }
  end

  describe "dual endpoint vision parameter handling" do
    test "processes image_url in post_a correctly", %{
      conn: conn,
      token: token,
      workspace: workspace
    } do
      # Test that image_url is properly extracted from post_a params
      # Use more substantial content to pass ValidityGate
      params = %{
        "post_a" => %{
          "content" =>
            "Check out this amazing sunset photo I captured at the beach today! The colors were absolutely stunning with vibrant oranges and purples painting the sky. Perfect end to a wonderful day.",
          "image_url" => "https://example.com/sunset.jpg"
        },
        "post_b" => %{
          "content" =>
            "Today was incredibly productive! Finished three major projects and still had time for a relaxing evening walk. Feeling accomplished and grateful."
        }
      }

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze_jwt_dual", params)

      assert %{"post_a" => post_a_result} = json_response(conn, 200)

      # Verify vision was attempted (not skipped with pipeline error)
      assert get_in(post_a_result, ["data", "result", "meta", "vision", "rejection_reason"]) !=
               "vision_pipeline_error"

      # Should have correct input_type
      input_type = get_in(post_a_result, ["data", "result", "meta", "input_type"])
      assert input_type in ["image", "combined", "image_degraded", "text_with_rejected_image"]
    end

    test "processes image_url in both posts correctly", %{
      conn: conn,
      token: token,
      workspace: workspace
    } do
      params = %{
        "post_a" => %{
          "content" =>
            "Captured this breathtaking sunset at the beach! The way the light reflected off the water was magical. Nature never ceases to amaze me with its beauty.",
          "image_url" => "https://example.com/sunset.jpg"
        },
        "post_b" => %{
          "content" =>
            "Early morning sunrise from the mountain top was worth the 4am wake up call! The golden hour lighting made everything look ethereal and peaceful.",
          "image_url" => "https://example.com/sunrise.jpg"
        }
      }

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze_jwt_dual", params)

      response = json_response(conn, 200)

      # Both posts should have vision metadata
      post_a_vision = get_in(response, ["post_a", "data", "result", "meta", "vision"])
      post_b_vision = get_in(response, ["post_b", "data", "result", "meta", "vision"])

      # Neither should have pipeline error
      assert post_a_vision["rejection_reason"] != "vision_pipeline_error"
      assert post_b_vision["rejection_reason"] != "vision_pipeline_error"

      # Both should have attempted vision (status not "skipped" unless truly no image)
      assert post_a_vision["status"] in ["success", "failed", "error"]
      assert post_b_vision["status"] in ["success", "failed", "error"]
    end

    test "handles nested data structure from client", %{
      conn: conn,
      token: token,
      workspace: workspace
    } do
      # Some clients might send data nested under "data" key
      params = %{
        "post_a" => %{
          "data" => %{
            "content" =>
              "Nested content with substantial text for validation. This is a longer piece of content that should pass the content validation requirements.",
            "image_url" => "https://example.com/image.jpg"
          }
        },
        "post_b" => %{
          "content" =>
            "Direct content with substantial text for validation. This is a longer piece of content that should pass the content validation requirements."
        }
      }

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze_jwt_dual", params)

      # Should still process correctly with helper function
      assert %{"post_a" => _post_a} = json_response(conn, 200)
    end
  end

  describe "confidence semantics consistency" do
    test "trait_confidence aligns with analysis_traits status", %{
      conn: conn,
      token: token,
      workspace: workspace
    } do
      params = %{
        "post_a" => %{
          "content" => "Amazing viral content with great engagement potential!"
        },
        "post_b" => %{
          "content" => "Another engaging post"
        }
      }

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze_jwt_dual", params)

      response = json_response(conn, 200)
      post_a = get_in(response, ["post_a", "data", "result"])

      # Get analysis traits status
      traits_status = get_in(post_a, ["analysis_traits", "status"])

      # Get confidence semantics
      trait_confidence = get_in(post_a, ["analysis", "confidence_semantics", "trait_confidence"])

      # If traits were analyzed, confidence should have a value
      if traits_status == "complete" do
        assert trait_confidence["value"] != nil,
               "trait_confidence should have value when traits status is complete"

        assert trait_confidence["meaning"] != "Trait detection not performed",
               "trait_confidence meaning contradicts complete status"
      end

      # Analysis confidence should always be present
      analysis_confidence =
        get_in(post_a, ["analysis", "confidence_semantics", "analysis_confidence"])

      assert analysis_confidence["value"] != nil
    end

    test "confidence semantics paths are correctly extracted", %{
      conn: conn,
      token: token,
      workspace: workspace
    } do
      params = %{
        "post_a" => %{
          "content" => "Test post for confidence extraction"
        },
        "post_b" => %{
          "content" => "Another test post"
        }
      }

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze_jwt_dual", params)

      response = json_response(conn, 200)

      # Verify both confidence types are present
      semantics_a =
        get_in(response, ["post_a", "data", "result", "analysis", "confidence_semantics"])

      semantics_b =
        get_in(response, ["post_b", "data", "result", "analysis", "confidence_semantics"])

      # Both should have the semantic structure
      assert Map.has_key?(semantics_a, "analysis_confidence")
      assert Map.has_key?(semantics_a, "trait_confidence")
      assert Map.has_key?(semantics_b, "analysis_confidence")
      assert Map.has_key?(semantics_b, "trait_confidence")

      # Each confidence should have proper fields
      assert Map.has_key?(semantics_a["analysis_confidence"], "value")
      assert Map.has_key?(semantics_a["analysis_confidence"], "meaning")
      assert Map.has_key?(semantics_a["analysis_confidence"], "usage")
    end
  end

  describe "single vs dual parity" do
    test "same content produces equivalent results", %{
      conn: conn,
      token: token,
      workspace: workspace
    } do
      test_content = "This is a test post with interesting content!"
      test_image = "https://example.com/test.jpg"

      # Single endpoint request
      single_params = %{
        "content" => test_content,
        "image_url" => test_image
      }

      single_conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze_jwt", single_params)

      single_response = json_response(single_conn, 200)

      # Dual endpoint request (with same content in post_a)
      dual_params = %{
        "post_a" => %{
          "content" => test_content,
          "image_url" => test_image
        },
        "post_b" => %{
          "content" => "Different content"
        }
      }

      # New conn to avoid interference
      dual_conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze_jwt_dual", dual_params)

      dual_response = json_response(dual_conn, 200)
      post_a_result = get_in(dual_response, ["post_a", "data", "result"])

      # Key fields should match (excluding request-specific metadata)
      # Check vision handling
      single_vision = get_in(single_response, ["meta", "vision", "status"])
      dual_vision = get_in(post_a_result, ["meta", "vision", "status"])

      # Both should handle vision the same way
      assert single_vision == dual_vision,
             "Vision status should match: single=#{single_vision}, dual=#{dual_vision}"

      # Check input type determination
      single_input_type = get_in(single_response, ["meta", "input_type"])
      dual_input_type = get_in(post_a_result, ["meta", "input_type"])

      assert single_input_type == dual_input_type,
             "Input types should match: single=#{single_input_type}, dual=#{dual_input_type}"
    end
  end
end
