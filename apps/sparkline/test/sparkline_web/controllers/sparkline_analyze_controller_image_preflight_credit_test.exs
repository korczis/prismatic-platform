defmodule SparklineWeb.SparklineAnalyzeControllerImagePreflightCreditTest do
  @moduledoc """
  Tests for credit billing fix specifically for image preflight technical rejections:
  1. No credit charged on image preflight technical reject (image_too_large / resize_timeout / fetch fail)
  2. Credit charged only after preflight success or text-only path
  3. Repeated technical rejects -> HTTP 429 with retry_after_seconds
  """

  use SparklineWeb.ConnCase

  alias Sparkline.Auth.TechnicalRejectRateLimiter
  alias Sparkline.Billing.LedgerIntegration
  alias Sparkline.Image.IngestorMock
  alias Sparkline.Vision.AnalyzerMock

  import Mox
  setup :verify_on_exit!

  setup do
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Sparkline.Repo)
    Ecto.Adapters.SQL.Sandbox.mode(Sparkline.Repo, {:shared, self()})

    # Use proper fixtures
    import Sparkline.AuthFixtures
    import Sparkline.WorkspaceFixtures

    # Create test workspace and user
    unique_suffix = :os.system_time(:nanosecond)
    user = user_fixture(%{email: "image_preflight_credit_test_#{unique_suffix}@test.local"})

    workspace =
      workspace_fixture(user, %{
        slug: "image-preflight-credit-test-#{unique_suffix}",
        name: "Image Preflight Credit Test #{unique_suffix}"
      })

    # Create workspace membership
    {:ok, _membership} = Sparkline.Workspace.create_membership(workspace, user, "owner")

    # Generate API key for testing
    {:ok, api_key, api_key_value} =
      Sparkline.Auth.create_api_key(workspace.id, %{
        "name" => "Test API Key"
      })

    # Initialize credit balance using credit purchase
    payment_id = "test_image_preflight_credits_#{unique_suffix}"

    {:ok, _} =
      LedgerIntegration.credit_purchase!(
        workspace.id,
        :basic,
        payment_id,
        provider: "test"
      )

    # Clear any rate limiting state
    TechnicalRejectRateLimiter.reset(workspace.id)

    {:ok, workspace: workspace, api_key_value: api_key_value, user: user}
  end

  describe "image preflight technical rejections - no credit charged" do
    test "does NOT charge credit for image_too_large technical rejection", %{
      api_key_value: api_key_value,
      workspace: workspace
    } do
      # Mock image ingestor to simulate image_too_large error
      IngestorMock
      |> expect(:ingest, fn _url, _options ->
        {:error, :image_too_large}
      end)

      # Get initial balance
      {:ok, initial_balance} = LedgerIntegration.get_balance(workspace.id)

      # Make request with image that's "too large"
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{api_key_value}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "content" => "This is content with an image",
          "platform" => "instagram",
          "image_url" => "https://example.com/large_image.jpg"
        })

      # Should return 400 with image_too_large error
      response = json_response(conn, 400)
      assert response["error"]["code"] == "image_too_large_bytes"
      assert response["error"]["message"] =~ "Image exceeds"

      # NO credit should be charged
      {:ok, new_balance} = LedgerIntegration.get_balance(workspace.id)
      assert Decimal.compare(new_balance, initial_balance) == :eq
    end

    test "does NOT charge credit for resize_timeout technical rejection", %{
      api_key_value: api_key_value,
      workspace: workspace
    } do
      # Mock image ingestor to simulate resize timeout
      IngestorMock
      |> expect(:ingest, fn _url, _options ->
        {:error, :resize_timeout}
      end)

      # Get initial balance
      {:ok, initial_balance} = LedgerIntegration.get_balance(workspace.id)

      # Make request with image that times out during resize
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{api_key_value}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "content" => "Content with problematic image",
          "platform" => "instagram",
          "image_url" => "https://example.com/timeout_image.jpg"
        })

      # Should return 500 with technical error
      response = json_response(conn, 500)
      assert response["error"]["code"] == "image_processing_failed"
      assert response["error"]["message"] =~ "timeout"

      # NO credit should be charged
      {:ok, new_balance} = LedgerIntegration.get_balance(workspace.id)
      assert Decimal.compare(new_balance, initial_balance) == :eq
    end

    test "does NOT charge credit for fetch_fail technical rejection", %{
      api_key_value: api_key_value,
      workspace: workspace
    } do
      # Mock image ingestor to simulate fetch failure
      IngestorMock
      |> expect(:ingest, fn _url, _options ->
        {:error, :fetch_failed}
      end)

      # Get initial balance
      {:ok, initial_balance} = LedgerIntegration.get_balance(workspace.id)

      # Make request with image that fails to fetch
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{api_key_value}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "content" => "Content with unfetchable image",
          "platform" => "instagram",
          "image_url" => "https://example.com/nonexistent_image.jpg"
        })

      # Should return 400 with fetch error
      response = json_response(conn, 400)
      assert response["error"]["code"] == "image_fetch_failed"
      assert response["error"]["message"] =~ "Failed to fetch"

      # NO credit should be charged
      {:ok, new_balance} = LedgerIntegration.get_balance(workspace.id)
      assert Decimal.compare(new_balance, initial_balance) == :eq
    end
  end

  describe "image preflight success - credit charged after preflight" do
    test "DOES charge credit after successful image preflight", %{
      api_key_value: api_key_value,
      workspace: workspace
    } do
      # Mock successful image processing
      IngestorMock
      |> expect(:ingest, fn _url, _options ->
        {:ok, "binary_image_data"}
      end)

      # Mock vision analysis - return map not struct
      AnalyzerMock
      |> expect(:analyze, fn _content, _options ->
        {:ok,
         %{
           decision: "post_immediately",
           confidence: 0.85,
           reasoning: "Good content with appropriate image"
         }}
      end)

      # Get initial balance
      {:ok, initial_balance} = LedgerIntegration.get_balance(workspace.id)

      # Make request with valid image
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{api_key_value}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "content" => "Valid content with good image",
          "platform" => "instagram",
          "image_url" => "https://example.com/valid_image.jpg"
        })

      # Should return 200 with analysis result
      response = json_response(conn, 200)
      assert response["analysis"]["decision"] in ["post", "revise_content", "do_not_post"]

      # Credit SHOULD be charged after successful preflight
      {:ok, new_balance} = LedgerIntegration.get_balance(workspace.id)
      assert Decimal.compare(new_balance, Decimal.sub(initial_balance, 1)) == :eq
    end
  end

  describe "repeated technical rejections - rate limiting with 429" do
    test "returns 429 after 10 image technical rejections with retry_after_seconds", %{
      api_key_value: api_key_value,
      workspace: workspace
    } do
      # Mock repeated image processing failures
      IngestorMock
      |> stub(:ingest, fn _url, _options ->
        {:error, :resize_timeout}
      end)

      # Generate 10 technical rejections
      for _i <- 1..10 do
        build_conn()
        |> put_req_header("authorization", "Bearer #{api_key_value}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "content" => "Content with failing image",
          "platform" => "instagram",
          "image_url" => "https://example.com/failing_image.jpg"
        })
        # Should be 500 for technical failures
        |> json_response(500)
      end

      # 11th request should be rate limited
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{api_key_value}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "content" => "Content that will be rate limited",
          "platform" => "instagram",
          "image_url" => "https://example.com/rate_limited_image.jpg"
        })

      # Should return 429 with exact schema
      response = json_response(conn, 429)
      assert response["error"]["code"] == "too_many_technical_rejects"
      assert response["error"]["message"] =~ "Too many failed image processing attempts"
      assert response["error"]["retry_after_seconds"] == 300
    end
  end
end
