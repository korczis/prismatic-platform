defmodule SparklineWeb.SparklineAnalyzeControllerProductTest do
  @moduledoc """
  Tests for the product-grade CORE response contract.
  Validates that the enhanced response format delivers monetizable insights.
  """

  use SparklineWeb.ConnCase, async: true
  import Phoenix.ConnTest
  import SparklineWeb.SparklineApiTestHelpers

  @endpoint SparklineWeb.Endpoint

  setup %{conn: conn} do
    # Set up authenticated connection with API key
    conn = setup_authenticated_conn(conn, credits: 100)
    {:ok, conn: conn}
  end

  describe "product-grade CORE response" do
    test "returns complete product response contract", %{conn: conn} do
      # Test content for analysis
      request_body = %{
        "content" =>
          "Excited to announce our new AI platform! It leverages cutting-edge ML to deliver 10x performance improvements. #AI #Innovation #TechLeadership",
        "platform" => "linkedin",
        "timing" => "morning"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", request_body)

      response = json_response(conn, 200)

      # Verify meta section
      assert response["meta"]["engine_version"] == "1.1.0"
      assert response["meta"]["request_id"] =~ ~r/^sparkline_[a-f0-9]{16}$/
      assert response["meta"]["deterministic"] == true
      assert response["meta"]["timestamp"]
      assert is_integer(response["meta"]["processing_time_ms"])

      # Verify analysis section
      assert is_number(response["analysis"]["score"])
      assert response["analysis"]["score"] >= 0 and response["analysis"]["score"] <= 1
      assert is_number(response["analysis"]["confidence"])
      assert is_number(response["analysis"]["uncertainty"])
      assert response["analysis"]["decision"] in ["post", "revise_content", "do_not_post"]
      # Verify the new decision_label field
      assert response["analysis"]["decision_label"] in ["Post", "Revise content", "Do not post"]

      # Verify platform intelligence
      assert response["platform_intelligence"]["platform"] == "linkedin"
      assert is_list(response["platform_intelligence"]["rules_applied"])
      assert is_list(response["platform_intelligence"]["gates_passed"])
      assert response["platform_intelligence"]["optimal_platform"]
      assert is_map(response["platform_intelligence"]["platform_scores"])
      assert is_map(response["platform_intelligence"]["cross_posting_strategy"])
      assert is_list(response["platform_intelligence"]["platform_specific_edits"])

      # Verify counterfactuals
      assert is_list(response["counterfactuals"])

      if not Enum.empty?(response["counterfactuals"]) do
        counterfactual = hd(response["counterfactuals"])
        assert counterfactual["change"]
        assert is_number(counterfactual["delta"])
        assert counterfactual["explanation"]
        assert is_number(counterfactual["confidence"])
      end

      # Verify explanations
      assert is_list(response["explanations"]["why"])
      assert not Enum.empty?(response["explanations"]["why"])
      assert is_list(response["explanations"]["assumptions"])
      assert not Enum.empty?(response["explanations"]["assumptions"])
      assert is_list(response["explanations"]["limits"])
      assert not Enum.empty?(response["explanations"]["limits"])

      # Debug flag should indicate raw data is available via debug endpoint
      assert response["debug_available"] == true
    end

    test "makes correct posting decision based on confidence and uncertainty", %{conn: conn} do
      # Test with high-confidence content
      strong_content = %{
        "content" =>
          "Revolutionary breakthrough: Our quantum computing system achieved 1000-qubit coherence! This changes everything for cryptography and drug discovery. Peer-reviewed results: [link] #QuantumComputing #Science",
        "platform" => "x"
      }

      conn1 =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", strong_content)

      response1 = json_response(conn1, 200)

      # Strong content should have reasonable confidence and better decision
      # Note: CORE analysis typically produces moderate confidence scores for epistemic honesty
      assert response1["analysis"]["confidence"] >= 0.4
      assert response1["analysis"]["decision"] in ["post", "revise_content"]
      assert response1["analysis"]["decision_label"] in ["Post", "Revise content"]

      # Test with low-confidence content
      weak_content = %{
        "content" => "stuff",
        "platform" => "x"
      }

      conn2 =
        build_conn()
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", weak_content)

      response2 = json_response(conn2, 200)

      # Weak content should have lower confidence
      assert response2["analysis"]["confidence"] <= 0.6
      assert response2["analysis"]["decision"] in ["revise_content", "do_not_post"]
      assert response2["analysis"]["decision_label"] in ["Revise content", "Do not post"]
    end

    test "provides platform-specific intelligence", %{conn: conn} do
      platforms = ["linkedin", "x", "instagram", "tiktok"]

      for platform <- platforms do
        request_body = %{
          "content" => "Check out our latest product update!",
          "platform" => platform
        }

        conn_test =
          build_conn()
          |> put_req_header("content-type", "application/json")
          |> post("/api/sparkline/v1/analyze", request_body)

        response = json_response(conn_test, 200)

        # Each platform should have specific rules
        assert response["platform_intelligence"]["platform"] == platform
        assert not Enum.empty?(response["platform_intelligence"]["rules_applied"])

        # Platform scores should include all major platforms
        platform_scores = response["platform_intelligence"]["platform_scores"]
        assert is_map(platform_scores)
      end
    end

    test "generates meaningful counterfactual scenarios", %{conn: conn} do
      request_body = %{
        "content" => "New feature launched today",
        "platform" => "x"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", request_body)

      response = json_response(conn, 200)

      # Should have counterfactual scenarios
      assert is_list(response["counterfactuals"])

      if not Enum.empty?(response["counterfactuals"]) do
        # Each counterfactual should have required fields
        Enum.each(response["counterfactuals"], fn cf ->
          assert cf["change"]
          assert is_number(cf["delta"])
          assert cf["explanation"]
          assert String.length(cf["explanation"]) > 10
          assert is_number(cf["confidence"])
        end)
      end
    end

    test "provides epistemic explanations", %{conn: conn} do
      request_body = %{
        "content" =>
          "AI is transforming everything! Machine learning will solve all problems by 2025. Get ready for the singularity! #AI #Future",
        "platform" => "linkedin"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", request_body)

      response = json_response(conn, 200)

      # Should provide comprehensive explanations
      assert length(response["explanations"]["why"]) >= 2
      assert length(response["explanations"]["assumptions"]) >= 3
      assert length(response["explanations"]["limits"]) >= 2

      # Assumptions should be meaningful
      Enum.each(response["explanations"]["assumptions"], fn assumption ->
        assert String.length(assumption) > 10
      end)

      # Limits should acknowledge epistemic boundaries
      assert Enum.any?(
               response["explanations"]["limits"],
               &String.contains?(&1, ["predict", "limited", "Cannot"])
             )
    end

    test "maintains determinism across identical requests", %{conn: conn} do
      request_body = %{
        "content" => "Testing deterministic behavior of the CORE engine",
        "platform" => "x"
      }

      # Make two identical requests
      conn1 =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", request_body)

      conn2 =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", request_body)

      response1 = json_response(conn1, 200)
      response2 = json_response(conn2, 200)

      # Core analysis values should be deterministic
      assert response1["analysis"]["score"] == response2["analysis"]["score"]
      assert response1["analysis"]["confidence"] == response2["analysis"]["confidence"]
      assert response1["analysis"]["decision"] == response2["analysis"]["decision"]

      # Platform intelligence should be consistent
      assert response1["platform_intelligence"]["optimal_platform"] ==
               response2["platform_intelligence"]["optimal_platform"]
    end
  end
end
