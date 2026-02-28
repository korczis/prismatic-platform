defmodule SparklineWeb.Api.V1.AnalysisCombinedInputRegressionTest do
  @moduledoc """
  Regression test for analysis_traits failure in combined input type (text + image).

  This test reproduces the production bug where combined input type fails with
  "bad argument in arithmetic expression" in merge_vision_traits function.
  """

  use SparklineWeb.ConnCase, async: false
  import SparklineWeb.SparklineApiTestHelpers

  @endpoint_path "/api/sparkline/v1/analyze"

  setup %{conn: conn} do
    # Set up authenticated connection with API key and credits
    conn = setup_authenticated_conn(conn, credits: 100)
    {:ok, conn: conn}
  end

  describe "Combined input type (text + image_url) analysis_traits bug" do
    @tag :skip
    test "reproduces arithmetic error in merge_vision_traits for combined input", %{conn: conn} do
      # This is the exact request that fails in production
      combined_analysis_params = %{
        "content" =>
          "Monthly Stack Overflow questions over time.\n\n3,710 questions last month — just slightly under the 3,749 from the first month of it being public.\n\nHuman software engineering had a good run.\nAnd now we've come full circle.",
        "platform" => "x",
        "image_url" =>
          "https://res.cloudinary.com/dmvyewcrq/image/upload/v1767549606/syuitdaj127fksy219hr.jpg"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, combined_analysis_params)

      response = json_response(conn, 200)

      # Core fields should be present
      assert Map.has_key?(response, "analysis")
      assert Map.has_key?(response, "interpretation")
      assert Map.has_key?(response, "platform_intelligence")
      assert Map.has_key?(response, "counterfactuals")

      # Vision should succeed
      assert response["meta"]["vision"]["status"] == "success"

      # The bug: analysis_traits should NOT contain arithmetic error
      analysis_traits = response["analysis_traits"]

      # Should not be a failed status with arithmetic error
      refute match?(
               %{
                 "error" => "bad argument in arithmetic expression",
                 "status" => "failed"
               },
               analysis_traits
             )

      # Should have successful analysis_traits
      assert analysis_traits["status"] in ["complete", "partial"]
      assert is_map(analysis_traits["trait_profile"])
      # virality_scores could be nil if PrismaticModalities unavailable, but should not error
      if analysis_traits["virality_scores"] do
        assert is_map(analysis_traits["virality_scores"])
      end
    end

    @tag :skip
    test "reproduces arithmetic error for linkedin platform with combined input", %{conn: conn} do
      # Same content but with LinkedIn platform - also fails
      combined_analysis_params = %{
        "content" =>
          "Monthly Stack Overflow questions over time.\n\n3,710 questions last month — just slightly under the 3,749 from the first month of it being public.\n\nHuman software engineering had a good run.\nAnd now we've come full circle.",
        "platform" => "linkedin",
        "image_url" =>
          "https://res.cloudinary.com/dmvyewcrq/image/upload/v1767549606/syuitdaj127fksy219hr.jpg"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, combined_analysis_params)

      response = json_response(conn, 200)

      # The bug: analysis_traits should NOT contain arithmetic error for any platform
      analysis_traits = response["analysis_traits"]

      refute match?(
               %{
                 "error" => "bad argument in arithmetic expression",
                 "status" => "failed"
               },
               analysis_traits
             )
    end

    test "text-only analysis should work fine (control test)", %{conn: conn} do
      # Control case - text only should work
      text_only_params = %{
        "content" =>
          "Monthly Stack Overflow questions over time. Human software engineering had a good run.",
        "platform" => "x"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, text_only_params)

      response = json_response(conn, 200)

      # Text-only should work fine
      analysis_traits = response["analysis_traits"]
      assert analysis_traits["status"] == "complete"
      assert is_map(analysis_traits["trait_profile"])
    end

    @tag :skip
    test "image-only analysis should work fine (control test)", %{conn: conn} do
      # Control case - image only should work
      image_only_params = %{
        "image_url" =>
          "https://res.cloudinary.com/dmvyewcrq/image/upload/v1767549606/syuitdaj127fksy219hr.jpg",
        "platform" => "x"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, image_only_params)

      response = json_response(conn, 200)

      # Image-only should work fine
      analysis_traits = response["analysis_traits"]
      # Image analysis might have different status but should not error
      refute match?(
               %{
                 "error" => "bad argument in arithmetic expression",
                 "status" => "failed"
               },
               analysis_traits
             )
    end
  end

  describe "Vision confidence contract enforcement" do
    @tag :skip
    test "meta.vision.confidence MUST be FLOAT for combined input", %{conn: conn} do
      combined_analysis_params = %{
        "content" => "Testing vision confidence contract",
        "platform" => "x",
        "image_url" =>
          "https://res.cloudinary.com/dmvyewcrq/image/upload/v1767549606/syuitdaj127fksy219hr.jpg"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, combined_analysis_params)

      response = json_response(conn, 200)

      # FINAL DECISION ENFORCEMENT: meta.vision.confidence MUST be FLOAT
      vision_confidence = response["meta"]["vision"]["confidence"]

      # Must be a FLOAT (not MAP/OBJECT)
      assert is_number(vision_confidence) or is_nil(vision_confidence),
             "meta.vision.confidence must be FLOAT or nil, got: #{inspect(vision_confidence)}"

      # If present, must be in valid range [0.0, 1.0]
      if vision_confidence do
        assert vision_confidence >= 0.0 and vision_confidence <= 1.0,
               "meta.vision.confidence must be in range [0.0, 1.0], got: #{vision_confidence}"
      end
    end

    @tag :skip
    test "trait_profile._vision_confidence MUST be FLOAT for combined input", %{conn: conn} do
      combined_analysis_params = %{
        "content" => "Testing trait vision confidence contract",
        "platform" => "x",
        "image_url" =>
          "https://res.cloudinary.com/dmvyewcrq/image/upload/v1767549606/syuitdaj127fksy219hr.jpg"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, combined_analysis_params)

      response = json_response(conn, 200)

      # Ensure analysis_traits completed successfully
      analysis_traits = response["analysis_traits"]
      assert analysis_traits["status"] in ["complete", "partial"]

      trait_profile = analysis_traits["trait_profile"]
      assert is_map(trait_profile)

      # REGRESSION TEST: trait_profile._vision_confidence MUST be FLOAT
      vision_confidence = trait_profile["_vision_confidence"]

      # Must be a FLOAT (not MAP/OBJECT)
      assert is_number(vision_confidence) or is_nil(vision_confidence),
             "trait_profile._vision_confidence must be FLOAT or nil, got: #{inspect(vision_confidence)}"

      # If present, must be in valid range [0.0, 1.0]
      if vision_confidence do
        assert vision_confidence >= 0.0 and vision_confidence <= 1.0,
               "trait_profile._vision_confidence must be in range [0.0, 1.0], got: #{vision_confidence}"
      end
    end
  end
end
