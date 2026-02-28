defmodule SparklineWeb.Controllers.Api.SwaggerUIIntegrationTest do
  @moduledoc """
  Comprehensive integration test suite for Swagger UI API endpoints.

  Tests all endpoints shown in the Sparkline Swagger UI screenshot:
  - User Management endpoints
  - Sparkline CORE Analysis
  - Billing Sandbox endpoints
  - Development endpoints
  - Billing Webhooks

  This test suite ensures all API endpoints function correctly and provide
  proper OpenAPI documentation.
  """

  use SparklineWeb.ConnCase
  use ExUnitProperties

  import Mox

  alias Sparkline.Accounts
  alias Sparkline.Billing

  # Enable async testing
  use ExUnit.Case, async: true

  setup :verify_on_exit!
  setup :set_mox_from_context

  describe "User Management API endpoints" do
    setup do
      user = insert(:user, confirmed_at: DateTime.utc_now())
      %{user: user, conn: build_conn()}
    end

    test "PUT /api/v1/me/password - Change password", %{conn: conn, user: user} do
      conn = authenticate(conn, user)

      password_change = %{
        "current_password" => "validpassword123",
        "new_password" => "newsecurepassword456"
      }

      conn = put(conn, ~p"/api/v1/me/password", password_change)

      assert %{
               "status" => "success",
               "message" => "Password changed successfully"
             } = json_response(conn, 200)
    end

    test "PUT /api/v1/me/password - Invalid current password", %{conn: conn, user: user} do
      conn = authenticate(conn, user)

      password_change = %{
        "current_password" => "wrongpassword",
        "new_password" => "newsecurepassword456"
      }

      conn = put(conn, ~p"/api/v1/me/password", password_change)

      assert %{
               "error" => %{
                 "code" => "invalid_credentials",
                 "message" => "Current password is incorrect"
               }
             } = json_response(conn, 400)
    end

    test "DELETE /api/v1/me - Delete user account", %{conn: conn, user: user} do
      conn = authenticate(conn, user)

      conn = delete(conn, ~p"/api/v1/me")

      assert %{
               "status" => "success",
               "message" => "Account deleted successfully"
             } = json_response(conn, 200)

      # Verify user is actually deleted
      refute Accounts.get_user(user.id)
    end

    test "GET /api/v1/me - Get current user profile", %{conn: conn, user: user} do
      conn = authenticate(conn, user)

      conn = get(conn, ~p"/api/v1/me")

      assert %{
               "id" => user_id,
               "email" => email,
               "profile" => %{}
             } = json_response(conn, 200)

      assert user_id == user.id
      assert email == user.email
    end

    test "PUT /api/v1/me - Update user profile", %{conn: conn, user: user} do
      conn = authenticate(conn, user)

      profile_update = %{
        "first_name" => "John",
        "last_name" => "Doe",
        "company" => "Test Corp"
      }

      conn = put(conn, ~p"/api/v1/me", profile_update)

      assert %{
               "id" => user_id,
               "first_name" => "John",
               "last_name" => "Doe",
               "company" => "Test Corp"
             } = json_response(conn, 200)

      assert user_id == user.id
    end

    test "Unauthorized access returns 401", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/me")

      assert %{
               "error" => %{
                 "code" => "unauthorized",
                 "message" => "Authentication required"
               }
             } = json_response(conn, 401)
    end
  end

  describe "Sparkline CORE Analysis API" do
    setup do
      user = insert(:user, confirmed_at: DateTime.utc_now())
      %{user: user, conn: build_conn()}
    end

    test "POST /api/sparkline/v1/analyze - Text-only analysis", %{conn: conn} do
      analysis_request = %{
        "content" =>
          "🚀 Just launched our new AI-powered content optimization platform! After 18 months of development, we're finally ready to help content creators 10x their engagement.",
        "platform" => "linkedin"
      }

      conn = post(conn, ~p"/api/sparkline/v1/analyze", analysis_request)

      assert %{
               "meta" => %{
                 "engine_version" => "1.3.0",
                 "request_id" => request_id,
                 "deterministic" => true,
                 "timestamp" => timestamp,
                 "processing_time_ms" => processing_time,
                 "input_type" => "text_only",
                 "vision_analyzed" => false
               },
               "analysis" => %{
                 "score" => score,
                 "confidence" => confidence,
                 "uncertainty" => uncertainty,
                 "decision" => decision,
                 "decision_label" => decision_label,
                 "epistemic_status" => epistemic_status
               },
               "analysis_traits" => traits,
               "platform_intelligence" => platform_intel,
               "counterfactuals" => counterfactuals,
               "explanations" => %{
                 "why" => explanations,
                 "assumptions" => assumptions,
                 "limits" => limits
               }
             } = json_response(conn, 200)

      # Validate meta information
      assert is_binary(request_id)
      assert is_binary(timestamp)
      assert is_integer(processing_time) and processing_time > 0

      # Validate analysis results
      assert is_float(score) and score >= 0.0 and score <= 1.0
      assert is_float(confidence) and confidence >= 0.0 and confidence <= 1.0
      assert is_float(uncertainty) and uncertainty >= 0.0 and uncertainty <= 1.0
      assert decision in ["post", "revise_content", "do_not_post"]
      assert is_binary(decision_label)

      assert epistemic_status in [
               "insufficient_signal",
               "low_confidence",
               "moderate_confidence",
               "high_confidence"
             ]

      # Validate traits (can be nil)
      if traits do
        assert is_map(traits)

        assert Map.has_key?(traits, "personality_traits") or
                 Map.has_key?(traits, "virality_score")
      end

      # Validate platform intelligence
      assert is_map(platform_intel)

      # Validate counterfactuals
      assert is_list(counterfactuals)

      # Validate explanations
      assert is_list(explanations)
      assert is_list(assumptions)
      assert is_list(limits)
    end

    test "POST /api/sparkline/v1/analyze - Image URL analysis", %{conn: conn} do
      analysis_request = %{
        "image_url" => "https://images.unsplash.com/photo-1516035069371-29a1b244cc32",
        "platform" => "instagram"
      }

      conn = post(conn, ~p"/api/sparkline/v1/analyze", analysis_request)

      response = json_response(conn, 200)

      assert %{
               "meta" => %{
                 "input_type" => "image_only",
                 "vision_analyzed" => _vision_analyzed,
                 "vision" => vision_meta,
                 "image" => image_meta
               }
             } = response

      # Vision metadata validation
      if vision_meta do
        assert is_map(vision_meta)
        assert Map.has_key?(vision_meta, "status")
      end

      # Image metadata validation
      if image_meta do
        assert is_map(image_meta)
        assert Map.has_key?(image_meta, "limits_applied")
        assert Map.has_key?(image_meta, "source")
        assert image_meta["source"] == "url"
      end
    end

    test "POST /api/sparkline/v1/analyze - Combined text and image", %{conn: conn} do
      analysis_request = %{
        "content" =>
          "Check out this amazing sunset from my latest adventure! 🌅 Nature never ceases to amaze me.",
        "image_url" => "https://images.unsplash.com/photo-1506905925346-21bda4d32df4",
        "platform" => "instagram",
        "timing" => "evening"
      }

      conn = post(conn, ~p"/api/sparkline/v1/analyze", analysis_request)

      response = json_response(conn, 200)

      assert %{
               "meta" => %{
                 "input_type" => "text_and_image",
                 "vision_analyzed" => vision_analyzed
               }
             } = response

      # Should have processed both text and image
      assert is_boolean(vision_analyzed)
    end

    test "POST /api/sparkline/v1/analyze - Invalid content error", %{conn: conn} do
      analysis_request = %{
        # Empty content
        "content" => "",
        "platform" => "linkedin"
      }

      conn = post(conn, ~p"/api/sparkline/v1/analyze", analysis_request)

      assert %{
               "error" => %{
                 "code" => "invalid_content",
                 "message" => "Content field is required and must be a non-empty string",
                 "details" => "Provide content text between 1 and 10,000 characters"
               }
             } = json_response(conn, 400)
    end

    test "POST /api/sparkline/v1/analyze - Invalid platform error", %{conn: conn} do
      analysis_request = %{
        "content" => "Test content",
        "platform" => "invalidplatform"
      }

      conn = post(conn, ~p"/api/sparkline/v1/analyze", analysis_request)

      assert %{
               "error" => %{
                 "code" => "invalid_platform",
                 "message" =>
                   "Platform must be one of: linkedin, x, instagram, tiktok, facebook, threads"
               }
             } = json_response(conn, 400)
    end

    test "POST /api/sparkline/v1/analyze - Content too long error", %{conn: conn} do
      # Exceeds 10,000 char limit
      long_content = String.duplicate("A", 10_001)

      analysis_request = %{
        "content" => long_content,
        "platform" => "linkedin"
      }

      conn = post(conn, ~p"/api/sparkline/v1/analyze", analysis_request)

      assert %{
               "error" => %{
                 "code" => "content_too_long",
                 "message" => "Content exceeds maximum length",
                 "details" => "Content must be 10,000 characters or less"
               }
             } = json_response(conn, 400)
    end

    test "POST /api/sparkline/v1/analyze - Invalid image URL", %{conn: conn} do
      analysis_request = %{
        "image_url" => "invalid-url",
        "platform" => "instagram"
      }

      conn = post(conn, ~p"/api/sparkline/v1/analyze", analysis_request)

      assert %{
               "error" => %{
                 "code" => "invalid_image_url",
                 "message" => "Invalid image URL provided",
                 "details" => "URL must be valid HTTPS and publicly accessible"
               }
             } = json_response(conn, 400)
    end
  end

  describe "Billing Sandbox API endpoints" do
    setup do
      user = insert(:user, confirmed_at: DateTime.utc_now())
      conn = authenticate(build_conn(), user)
      %{user: user, conn: conn}
    end

    test "POST /api/v1/dev/billing/generate_invoice - Generate test invoice", %{conn: conn} do
      invoice_request = %{
        # $29.99
        "amount" => 2999,
        "description" => "Test invoice generation",
        "customer_email" => "test@example.com"
      }

      conn = post(conn, ~p"/api/v1/dev/billing/generate_invoice", invoice_request)

      assert %{
               "invoice" => %{
                 "id" => invoice_id,
                 "amount" => 2999,
                 "description" => "Test invoice generation",
                 "status" => "draft"
               }
             } = json_response(conn, 200)

      assert is_binary(invoice_id)
    end

    test "GET /api/v1/dev/billing/test_cards - Get test credit cards", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/dev/billing/test_cards")

      assert %{
               "test_cards" => test_cards
             } = json_response(conn, 200)

      assert is_list(test_cards)
      assert length(test_cards) > 0

      # Check first test card structure
      first_card = List.first(test_cards)

      assert %{
               "number" => number,
               "brand" => brand,
               "description" => description
             } = first_card

      assert is_binary(number)
      assert is_binary(brand)
      assert is_binary(description)
    end

    test "POST /api/v1/dev/billing/simulate_payment - Simulate payment completion", %{conn: conn} do
      payment_request = %{
        # $19.99
        "amount" => 1999,
        "payment_method" => "card_visa",
        "customer_id" => "test_customer_123"
      }

      conn = post(conn, ~p"/api/v1/dev/billing/simulate_payment", payment_request)

      assert %{
               "payment" => %{
                 "id" => payment_id,
                 "amount" => 1999,
                 "status" => "succeeded",
                 "payment_method" => "card_visa"
               }
             } = json_response(conn, 200)

      assert is_binary(payment_id)
    end

    test "POST /api/v1/dev/billing/reset_subscription - Reset subscription to initial state", %{
      conn: conn,
      user: user
    } do
      reset_request = %{
        "user_id" => user.id,
        "plan" => "starter"
      }

      conn = post(conn, ~p"/api/v1/dev/billing/reset_subscription", reset_request)

      assert %{
               "subscription" => %{
                 "status" => "active",
                 "plan" => "starter",
                 "user_id" => user_id
               }
             } = json_response(conn, 200)

      assert user_id == user.id
    end

    test "POST /api/v1/dev/billing/simulate_usage - Simulate usage data", %{
      conn: conn,
      user: user
    } do
      usage_request = %{
        "user_id" => user.id,
        "api_calls" => 150,
        "analysis_requests" => 25
      }

      conn = post(conn, ~p"/api/v1/dev/billing/simulate_usage", usage_request)

      assert %{
               "usage" => %{
                 "api_calls" => 150,
                 "analysis_requests" => 25,
                 "period" => period
               }
             } = json_response(conn, 200)

      assert is_binary(period)
    end
  end

  describe "Development API endpoints" do
    setup do
      %{conn: build_conn()}
    end

    test "GET /api/v1/dev/confirmation_token - Get confirmation token for development testing", %{
      conn: conn
    } do
      # Unconfirmed user
      user = insert(:user, confirmed_at: nil)

      conn = get(conn, ~p"/api/v1/dev/confirmation_token?email=#{user.email}")

      assert %{
               "token" => token,
               "email" => email,
               "expires_at" => expires_at
             } = json_response(conn, 200)

      assert is_binary(token)
      assert email == user.email
      assert is_binary(expires_at)
    end

    test "GET /api/v1/dev/confirmation_token - User not found", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/dev/confirmation_token?email=nonexistent@example.com")

      assert %{
               "error" => %{
                 "code" => "user_not_found",
                 "message" => "User with email not found"
               }
             } = json_response(conn, 404)
    end

    test "GET /api/v1/dev/reset_token - Get password reset token for development testing", %{
      conn: conn
    } do
      user = insert(:user, confirmed_at: DateTime.utc_now())

      conn = get(conn, ~p"/api/v1/dev/reset_token?email=#{user.email}")

      assert %{
               "token" => token,
               "email" => email,
               "expires_at" => expires_at
             } = json_response(conn, 200)

      assert is_binary(token)
      assert email == user.email
      assert is_binary(expires_at)
    end

    test "GET /api/v1/dev/reset_token - User not found", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/dev/reset_token?email=nonexistent@example.com")

      assert %{
               "error" => %{
                 "code" => "user_not_found",
                 "message" => "User with email not found"
               }
             } = json_response(conn, 404)
    end
  end

  describe "Billing Webhooks API" do
    setup do
      %{conn: build_conn()}
    end

    test "POST /api/v1/billing/webhooks/dodo - Process Dodo payment webhook", %{conn: conn} do
      webhook_payload = %{
        "event_type" => "payment.completed",
        "payment" => %{
          "id" => "pay_test_123",
          "amount" => 2999,
          "status" => "succeeded"
        },
        "customer" => %{
          "id" => "cus_test_456",
          "email" => "test@example.com"
        }
      }

      # Add webhook signature (in real scenario this would be computed)
      conn = put_req_header(conn, "x-dodo-signature", "test_signature")

      conn = post(conn, ~p"/api/v1/billing/webhooks/dodo", webhook_payload)

      assert %{
               "status" => "processed",
               "event_id" => event_id
             } = json_response(conn, 200)

      assert is_binary(event_id)
    end

    test "POST /api/v1/billing/webhooks/dodo - Invalid webhook signature", %{conn: conn} do
      webhook_payload = %{
        "event_type" => "payment.completed",
        "payment" => %{
          "id" => "pay_test_123"
        }
      }

      # No signature header
      conn = post(conn, ~p"/api/v1/billing/webhooks/dodo", webhook_payload)

      assert %{
               "error" => %{
                 "code" => "invalid_signature",
                 "message" => "Webhook signature verification failed"
               }
             } = json_response(conn, 400)
    end

    test "POST /api/v1/billing/webhooks/dodo - Unsupported event type", %{conn: conn} do
      webhook_payload = %{
        "event_type" => "unknown.event",
        "data" => %{}
      }

      conn = put_req_header(conn, "x-dodo-signature", "test_signature")
      conn = post(conn, ~p"/api/v1/billing/webhooks/dodo", webhook_payload)

      assert %{
               "status" => "ignored",
               "reason" => "unsupported_event_type"
             } = json_response(conn, 200)
    end
  end

  describe "OpenAPI documentation endpoints" do
    setup do
      %{conn: build_conn()}
    end

    test "GET /api/openapi - Returns OpenAPI specification", %{conn: conn} do
      conn = get(conn, ~p"/api/openapi")

      assert %{
               "openapi" => "3.0.0",
               "info" => %{
                 "title" => title,
                 "version" => version
               },
               "paths" => paths
             } = json_response(conn, 200)

      assert is_binary(title)
      assert is_binary(version)
      assert is_map(paths)

      # Verify key endpoints are documented
      assert Map.has_key?(paths, "/api/sparkline/v1/analyze")
      assert Map.has_key?(paths, "/api/v1/me")
    end

    test "GET /api/swaggerui - Returns Swagger UI page", %{conn: conn} do
      conn = get(conn, ~p"/api/swaggerui")

      assert response(conn, 200)
      assert get_resp_header(conn, "content-type") |> List.first() =~ "text/html"
    end
  end

  # Property-based tests for robustness
  describe "Property-based API tests" do
    property "Sparkline analysis handles various content lengths" do
      check all(
              content <- string(:printable, min_length: 1, max_length: 1000),
              platform <- member_of(~w[linkedin x instagram tiktok threads])
            ) do
        conn = build_conn()

        analysis_request = %{
          "content" => content,
          "platform" => platform
        }

        response = post(conn, ~p"/api/sparkline/v1/analyze", analysis_request)

        # Should either succeed with analysis or fail with validation error
        case response.status do
          200 ->
            result = json_response(response, 200)
            assert Map.has_key?(result, "meta")
            assert Map.has_key?(result, "analysis")

          400 ->
            error = json_response(response, 400)
            assert Map.has_key?(error, "error")
            assert Map.has_key?(error["error"], "code")

          _ ->
            flunk("Unexpected response status: #{response.status}")
        end
      end
    end

    property "User management endpoints handle various email formats" do
      check all(
              local <- string(:alphanumeric, min_length: 1, max_length: 20),
              domain <- string(:alphanumeric, min_length: 1, max_length: 20),
              tld <- member_of(~w[com org net edu])
            ) do
        email = "#{local}@#{domain}.#{tld}"

        # Valid email length
        if String.length(email) <= 254 do
          user = insert(:user, email: email, confirmed_at: DateTime.utc_now())
          conn = authenticate(build_conn(), user)

          response = get(conn, ~p"/api/v1/me")

          assert response.status == 200
          result = json_response(response, 200)
          assert result["email"] == email
        end
      end
    end
  end

  # Helper functions

  defp authenticate(conn, user) do
    {:ok, token} = SparklineWeb.Guardian.encode_and_sign(user)
    put_req_header(conn, "authorization", "Bearer #{token}")
  end

  defp insert(factory, attrs \\ []) do
    # Mock factory function for testing
    case factory do
      :user ->
        %{
          id: System.unique_integer([:positive]),
          email: attrs[:email] || "test@example.com",
          confirmed_at: attrs[:confirmed_at]
        }
    end
  end
end
