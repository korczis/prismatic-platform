defmodule SparklineWeb.Api.V1.DualVisionParityTest do
  @moduledoc """
  Test suite specifically for vision parity between single and dual endpoints.
  Verifies that image_url handling works identically in both endpoints.
  """

  use SparklineWeb.ConnCase, async: false

  import Sparkline.AuthFixtures
  import Sparkline.WorkspaceFixtures

  alias Sparkline.Billing.CreditLedger
  alias Sparkline.Repo
  alias Sparkline.Analysis.Analysis

  @cloudinary_test_image "https://res.cloudinary.com/dmvyewcrq/image/upload/v1767549606/syuitdaj127fksy219hr.jpg"

  setup %{conn: conn} do
    # Create user and workspace
    user = user_fixture()
    workspace = workspace_fixture(user)

    # Grant credits for testing
    {:ok, _} = CreditLedger.add_credits(workspace.id, 100, %{description: "test_setup"})

    # Create JWT token
    {:ok, token, _claims} = Sparkline.Auth.Guardian.encode_and_sign(user)

    conn =
      conn
      |> put_req_header("authorization", "Bearer #{token}")
      |> put_req_header("x-workspace-id", workspace.id)
      |> put_req_header("content-type", "application/json")

    {:ok, conn: conn, user: user, workspace: workspace}
  end

  describe "vision parity between single and dual endpoints" do
    test "single endpoint correctly processes image_url", %{conn: conn} do
      # Single endpoint request with image_url
      single_params = %{
        "platform" => "linkedin",
        "content" => "🚀 Excited to announce our new AI platform!",
        "image_url" => @cloudinary_test_image,
        "caption" => "Product launch announcement"
      }

      # Make async request to single endpoint
      conn = post(conn, "/api/v1/analyze_jwt?wait=false", single_params)

      assert json = json_response(conn, 202)
      assert json["id"]

      # Fetch the created analysis
      analysis = Repo.get!(Analysis, json["id"])

      # Verify input_type is correctly set
      assert analysis.input_type == "combined",
             "Single endpoint should set input_type to 'combined' when both content and image_url present"

      # Verify image_url is in metadata
      assert analysis.input_metadata["image_url"] == @cloudinary_test_image,
             "Single endpoint should store image_url in input_metadata"

      # Verify has_vision flag
      assert analysis.input_metadata["has_vision"] == true,
             "Single endpoint should set has_vision flag when image_url present"
    end

    test "dual endpoint should process post_a image_url identically to single", %{conn: conn} do
      # Dual endpoint request with image_url in post_a
      dual_params = %{
        "platform" => "linkedin",
        "post_a" => %{
          "caption" => "AI platform product launch",
          "content" => "🚀 Excited to announce our new AI platform!",
          "image_url" => @cloudinary_test_image,
          "metadata" => %{"campaign_id" => "launch-2025-a", "variant" => "excitement"}
        },
        "post_b" => %{
          "content" =>
            "💡 Introducing our game-changing AI solution that revolutionizes workflows",
          "metadata" => %{"campaign_id" => "launch-2025-b", "variant" => "direct"}
        }
      }

      # Make async request to dual endpoint
      conn = post(conn, "/api/v1/analyze_jwt_dual?wait=false", dual_params)

      assert json = json_response(conn, 202)

      # Extract analysis IDs from response
      assert json["post_a"]["data"]["id"], "Response should include post_a analysis ID"
      post_a_id = json["post_a"]["data"]["id"]

      # Fetch the created analysis for post_a
      analysis_a = Repo.get!(Analysis, post_a_id)

      # CRITICAL ASSERTIONS - These should pass with our fix
      assert analysis_a.input_type == "combined",
             "Dual endpoint post_a should set input_type to 'combined' when both content and image_url present. Got: #{analysis_a.input_type}"

      assert analysis_a.input_metadata["image_url"] == @cloudinary_test_image,
             "Dual endpoint post_a should store image_url in input_metadata. Got: #{inspect(analysis_a.input_metadata)}"

      assert analysis_a.input_metadata["has_vision"] == true,
             "Dual endpoint post_a should set has_vision flag when image_url present"
    end

    test "dual endpoint with only image_url (no content) should work", %{conn: conn} do
      # Test image-only analysis in dual endpoint
      dual_params = %{
        "platform" => "instagram",
        "post_a" => %{
          "image_url" => @cloudinary_test_image,
          "caption" => "Visual content test"
        },
        "post_b" => %{
          "content" => "Text-only comparison post"
        }
      }

      conn = post(conn, "/api/v1/analyze_jwt_dual?wait=false", dual_params)

      assert json = json_response(conn, 202)
      post_a_id = json["post_a"]["data"]["id"]

      analysis_a = Repo.get!(Analysis, post_a_id)

      # Should be "image" type when only image_url present
      assert analysis_a.input_type == "image",
             "Post with only image_url should have input_type='image'. Got: #{analysis_a.input_type}"

      assert analysis_a.input_metadata["image_url"] == @cloudinary_test_image
    end

    test "both posts with images should process correctly", %{conn: conn} do
      # Test both posts having images
      dual_params = %{
        "platform" => "instagram",
        "post_a" => %{
          "content" => "First post with image",
          "image_url" => @cloudinary_test_image
        },
        "post_b" => %{
          "content" => "Second post with different image",
          "image_url" => "https://example.com/other-image.jpg"
        }
      }

      conn = post(conn, "/api/v1/analyze_jwt_dual?wait=false", dual_params)

      assert json = json_response(conn, 202)

      post_a_id = json["post_a"]["data"]["id"]
      post_b_id = json["post_b"]["data"]["id"]

      analysis_a = Repo.get!(Analysis, post_a_id)
      analysis_b = Repo.get!(Analysis, post_b_id)

      # Both should be "combined" type
      assert analysis_a.input_type == "combined"
      assert analysis_b.input_type == "combined"

      # Both should have their respective images
      assert analysis_a.input_metadata["image_url"] == @cloudinary_test_image
      assert analysis_b.input_metadata["image_url"] == "https://example.com/other-image.jpg"

      # Both should have vision flags
      assert analysis_a.input_metadata["has_vision"] == true
      assert analysis_b.input_metadata["has_vision"] == true
    end
  end
end
