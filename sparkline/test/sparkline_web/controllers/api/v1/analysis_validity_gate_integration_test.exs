defmodule SparklineWeb.Api.V1.AnalysisValidityGateIntegrationTest do
  use SparklineWeb.ConnCase, async: false
  import Phoenix.ConnTest
  import Sparkline.AuthFixtures

  @analyze_endpoint "/api/v1/analyze"

  describe "ValidityGate with LLM integration" do
    setup do
      # Create test user and API key
      user = user_fixture()
      api_key = api_key_fixture(user)

      # Ensure ValidityGate is enabled
      Application.put_env(:sparkline, :validity_gate_enabled, true)

      # Disable API key for predictable testing with fallback
      System.delete_env("CLAUDE_API_KEY")
      System.delete_env("ANTHROPIC_API_KEY")

      on_exit(fn ->
        Application.delete_env(:sparkline, :validity_gate_enabled)
      end)

      conn =
        build_conn()
        |> put_req_header("x-api-key", api_key.key)

      {:ok, conn: conn, user: user, api_key: api_key}
    end

    test "blocks gibberish content with LLM classification", %{conn: conn} do
      gibberish_examples = [
        "qwfqwfqw afgegweg wfqwefqwe",
        "asfdasfasfasf",
        "blhbhlbkb",
        "zzzzzzzzzzz"
      ]

      for gibberish <- gibberish_examples do
        response =
          conn
          |> put_req_header("content-type", "application/json")
          |> post(@analyze_endpoint, %{
            "input_content" => gibberish,
            "input_metadata" => %{"platform" => "test"}
          })
          |> json_response(400)

        # Verify the gate blocked it
        assert response["error"]["code"] == "INVALID_CONTENT"
        assert response["error"]["message"] =~ "Content validation failed"

        # Check validation details
        validation = response["error"]["validation_details"]
        assert validation["valid"] == false
        assert validation["stage"] == "llm_validation"
        assert validation["failure_code"] in ["nonsensical", "noise"]
        assert validation["confidence"] <= 0.3

        # Verify telemetry data
        assert response["telemetry"]["validity_gate"]["failed_at"] == "llm_validation"
        assert response["telemetry"]["validity_gate"]["llm_validation"]["valid"] == false
      end
    end

    test "allows valid content through LLM validation", %{conn: conn} do
      valid_examples = [
        "This is a great product that I would recommend",
        "I love how this app makes my life easier",
        "The weather today is absolutely beautiful",
        "Can someone help me understand this concept?"
      ]

      for content <- valid_examples do
        response =
          conn
          |> put_req_header("content-type", "application/json")
          |> post(@analyze_endpoint, %{
            "input_content" => content,
            "input_metadata" => %{"platform" => "test"}
          })
          |> json_response(200)

        # Verify successful analysis
        assert response["confidence"] > 0
        assert is_list(response["evidence"])

        # Check that validity gate passed
        telemetry = response["telemetry"]
        assert telemetry["validity_gate"]["passed"] == true
        assert telemetry["validity_gate"]["stages_completed"] >= 3

        # Verify LLM validation was performed and passed
        llm_validation = telemetry["validity_gate"]["llm_validation"]
        assert llm_validation["valid"] == true
        assert llm_validation["confidence"] >= 0.6
      end
    end

    test "validate_only mode returns validation result without analysis", %{conn: conn} do
      # Test with gibberish
      gibberish_response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@analyze_endpoint, %{
          "input_content" => "qwfqwfqw afgegweg",
          "input_metadata" => %{"platform" => "test"},
          "validate_only" => true
        })
        |> json_response(200)

      assert gibberish_response["validation"]["valid"] == false
      assert gibberish_response["validation"]["stage"] == "llm_validation"
      assert gibberish_response["validation"]["failure_code"] in ["nonsensical", "noise"]
      # No analysis performed
      assert is_nil(gibberish_response["confidence"])

      # Test with valid content
      valid_response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@analyze_endpoint, %{
          "input_content" => "This is meaningful content",
          "input_metadata" => %{"platform" => "test"},
          "validate_only" => true
        })
        |> json_response(200)

      assert valid_response["validation"]["valid"] == true
      assert valid_response["validation"]["stage"] == "complete"
      assert is_nil(valid_response["validation"]["failure_code"])
      # No analysis performed
      assert is_nil(valid_response["confidence"])
    end

    test "handles edge cases in LLM classification", %{conn: conn} do
      edge_cases = [
        # Empty string
        {"", "too_short"},
        # Whitespace only
        {" ", "too_short"},
        # Single character
        {"a", "too_short"},
        # Only punctuation
        {"!!!!!!", "nonsensical"},
        # Repetitive numbers
        {"123123123", "noise"},
        # Keyboard pattern
        {"qwerty", "nonsensical"}
      ]

      for {content, expected_code} <- edge_cases do
        response =
          conn
          |> put_req_header("content-type", "application/json")
          |> post(@analyze_endpoint, %{
            "input_content" => content,
            "input_metadata" => %{"platform" => "test"}
          })
          |> json_response(400)

        assert response["error"]["code"] == "INVALID_CONTENT"
        validation = response["error"]["validation_details"]
        assert validation["valid"] == false

        # Some edge cases might be caught by early checks
        if validation["stage"] == "llm_validation" do
          assert validation["failure_code"] == expected_code ||
                   validation["failure_code"] in ["nonsensical", "noise", "unclear_intent"]
        end
      end
    end

    test "conservative classification for uncertain content", %{conn: conn} do
      uncertain_content = [
        # Mixed valid and gibberish
        "hello qwfqwfqw world",
        # Mixed content
        "the asdfasdf is good",
        # Some repetition
        "nice qqqqq day"
      ]

      for content <- uncertain_content do
        response =
          conn
          |> put_req_header("content-type", "application/json")
          |> post(@analyze_endpoint, %{
            "input_content" => content,
            "input_metadata" => %{"platform" => "test"}
          })

        # Conservative approach: uncertain content should be blocked
        if response.status == 400 do
          json = json_response(response, 400)
          assert json["error"]["code"] == "INVALID_CONTENT"
          validation = json["error"]["validation_details"]

          # If it made it to LLM validation
          if validation["stage"] == "llm_validation" do
            # Below threshold
            assert validation["confidence"] < 0.6
          end
        else
          # If it passed, ensure high confidence
          json = json_response(response, 200)
          telemetry = json["telemetry"]["validity_gate"]

          if telemetry["llm_validation"] do
            assert telemetry["llm_validation"]["confidence"] >= 0.6
          end
        end
      end
    end

    test "telemetry tracks full validation pipeline", %{conn: conn} do
      # Test with valid content that passes all stages
      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@analyze_endpoint, %{
          "input_content" => "This is a comprehensive test of the validity gate system",
          "input_metadata" => %{"platform" => "test"}
        })
        |> json_response(200)

      telemetry = response["telemetry"]["validity_gate"]

      # Verify all stages were completed
      assert telemetry["passed"] == true
      assert telemetry["stages_completed"] >= 3
      assert telemetry["total_duration_ms"] > 0

      # Check individual stage results
      assert telemetry["character_check"]["passed"] == true
      assert telemetry["pattern_check"]["passed"] == true
      assert telemetry["llm_validation"]["valid"] == true
      assert telemetry["llm_validation"]["confidence"] >= 0.6

      # Test with invalid content that fails at LLM stage
      error_response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@analyze_endpoint, %{
          "input_content" => "qwfqwfqw afgegweg wfqwefqwe",
          "input_metadata" => %{"platform" => "test"}
        })
        |> json_response(400)

      error_telemetry = error_response["telemetry"]["validity_gate"]

      assert error_telemetry["passed"] == false
      assert error_telemetry["failed_at"] == "llm_validation"
      assert error_telemetry["llm_validation"]["valid"] == false
      assert error_telemetry["llm_validation"]["failure_code"] in ["nonsensical", "noise"]
    end
  end

  describe "ValidityGate disabled" do
    setup do
      # Create test user and API key
      user = user_fixture()
      api_key = api_key_fixture(user)

      # Explicitly disable ValidityGate
      Application.put_env(:sparkline, :validity_gate_enabled, false)

      on_exit(fn ->
        Application.delete_env(:sparkline, :validity_gate_enabled)
      end)

      conn =
        build_conn()
        |> put_req_header("x-api-key", api_key.key)

      {:ok, conn: conn}
    end

    test "processes gibberish when gate is disabled", %{conn: conn} do
      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@analyze_endpoint, %{
          "input_content" => "qwfqwfqw afgegweg wfqwefqwe",
          "input_metadata" => %{"platform" => "test"}
        })
        |> json_response(200)

      # Should get analysis results even for gibberish
      assert response["confidence"] >= 0
      assert is_list(response["evidence"])

      # Validity gate should be skipped
      assert response["telemetry"]["validity_gate"]["enabled"] == false
      assert response["telemetry"]["validity_gate"]["skipped"] == true
    end
  end
end
