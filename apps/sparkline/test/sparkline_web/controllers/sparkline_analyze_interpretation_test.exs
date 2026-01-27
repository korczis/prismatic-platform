defmodule SparklineWeb.SparklineAnalyzeInterpretationTest do
  @moduledoc """
  Tests for LLM-based interpretation feature in SparklineAnalyzeController.

  Validates:
  - interpret=false (default) uses deterministic template interpretation
  - interpret=true triggers LLM call
  - LLM failures gracefully fallback with warning
  - Backward compatibility maintained
  """
  use SparklineWeb.ConnCase
  import Sparkline.TestHelpers

  @analyze_endpoint "/api/sparkline/v1/analyze"

  setup do
    # Clean up any test environment variables
    on_exit(fn ->
      Application.delete_env(:sparkline, :test_mock_analysis)
      Application.delete_env(:sparkline, :anthropic_api_key)
      Application.delete_env(:sparkline, :http_client)
    end)

    :ok
  end

  describe "interpret=false (default behavior)" do
    test "returns template-based interpretation when interpret parameter is not provided", %{
      conn: conn
    } do
      # Mock the analysis result
      mock_result = build_mock_analysis_result()

      with_mocked_analysis mock_result do
        conn =
          post(conn, @analyze_endpoint, %{
            "content" => "Test content for analysis",
            "platform" => "x"
          })

        assert %{
                 "meta" => meta,
                 "analysis" => analysis,
                 "interpretation" => interpretation
               } = json_response(conn, 200)

        # Should have deterministic template interpretation
        assert interpretation["headline"] =~ "Analysis complete"
        assert interpretation["what_is_happening"]
        assert interpretation["why_this_limits"]
        assert interpretation["summary"]

        # No interpretation warning should be present
        warnings = Map.get(meta, "warnings", [])
        refute Enum.any?(warnings, fn w -> w["code"] == "interpretation_fallback" end)
      end
    end

    test "returns template interpretation when interpret=false is explicitly set", %{conn: conn} do
      mock_result = build_mock_analysis_result()

      with_mocked_analysis mock_result do
        conn =
          post(conn, @analyze_endpoint <> "?interpret=false", %{
            "content" => "Test content",
            "platform" => "linkedin"
          })

        assert %{
                 "interpretation" => interpretation,
                 "meta" => %{"warnings" => warnings}
               } = json_response(conn, 200)

        # Deterministic template response
        assert interpretation["headline"] =~ "Analysis complete"

        # No LLM warning
        refute Enum.any?(warnings, fn w -> w["code"] == "interpretation_fallback" end)
      end
    end
  end

  describe "interpret=true (LLM interpretation)" do
    test "returns LLM interpretation when API key is configured and call succeeds", %{conn: conn} do
      # Set up a mock API key
      Application.put_env(:sparkline, :anthropic_api_key, "test-key")

      # Create a mock HTTP client module for testing
      defmodule MockHTTPClient do
        def post(_url, opts) do
          # Verify the request structure
          assert opts[:json]["model"] == "claude-3-haiku-20240307"
          assert opts[:json]["max_tokens"] == 300

          # Return a successful Claude response
          {:ok,
           %{
             status: 200,
             body: %{
               "content" => [
                 %{
                   "text" => """
                   {
                     "headline": "LLM generated headline for high confidence post",
                     "what_is_happening": "Strong engagement signals detected across multiple dimensions",
                     "why_this_limits": "These patterns historically drive 3x engagement rates",
                     "summary": "Content is optimized for viral reach on platform"
                   }
                   """
                 }
               ]
             }
           }}
        end
      end

      # Configure the test to use our mock HTTP client
      Application.put_env(:sparkline, :http_client, MockHTTPClient)

      mock_result = build_mock_analysis_result()

      with_mocked_analysis mock_result do
        conn =
          post(conn, @analyze_endpoint <> "?interpret=true", %{
            "content" => "Amazing AI breakthrough just announced!",
            "platform" => "x"
          })

        assert %{
                 "interpretation" => interpretation,
                 "meta" => %{"warnings" => warnings}
               } = json_response(conn, 200)

        # Should have LLM-generated interpretation
        assert interpretation["headline"] == "LLM generated headline for high confidence post"

        assert interpretation["what_is_happening"] ==
                 "Strong engagement signals detected across multiple dimensions"

        assert interpretation["why_this_limits"] ==
                 "These patterns historically drive 3x engagement rates"

        assert interpretation["summary"] == "Content is optimized for viral reach on platform"

        # No fallback warning
        refute Enum.any?(warnings, fn w -> w["code"] == "interpretation_fallback" end)
      end
    after
      Application.delete_env(:sparkline, :http_client)
      Application.delete_env(:sparkline, :anthropic_api_key)
    end

    test "falls back to template interpretation when API key is missing", %{conn: conn} do
      # Ensure no API key is set
      Application.delete_env(:sparkline, :anthropic_api_key)
      System.delete_env("ANTHROPIC_API_KEY")

      mock_result = build_mock_analysis_result()

      with_mocked_analysis mock_result do
        conn =
          post(conn, @analyze_endpoint <> "?interpret=true", %{
            "content" => "Test content",
            "platform" => "linkedin"
          })

        assert %{
                 "interpretation" => interpretation,
                 "meta" => %{"warnings" => warnings}
               } = json_response(conn, 200)

        # Should have fallback template interpretation
        assert interpretation["headline"] =~ "Analysis complete"

        # Should have warning about fallback
        assert Enum.any?(warnings, fn w ->
                 w["code"] == "interpretation_fallback" &&
                   w["details"]["reason"] == "API key not configured"
               end)
      end
    end

    test "falls back gracefully when LLM call times out", %{conn: conn} do
      Application.put_env(:sparkline, :anthropic_api_key, "test-key")

      # Mock HTTP client that simulates timeout
      defmodule TimeoutHTTPClient do
        def post(_url, _opts) do
          {:error, %Mint.TransportError{reason: :timeout}}
        end
      end

      Application.put_env(:sparkline, :http_client, TimeoutHTTPClient)

      mock_result = build_mock_analysis_result()

      with_mocked_analysis mock_result do
        conn =
          post(conn, @analyze_endpoint <> "?interpret=true", %{
            "content" => "Test content",
            "platform" => "instagram"
          })

        assert %{
                 "interpretation" => interpretation,
                 "meta" => %{"warnings" => warnings}
               } = json_response(conn, 200)

        # Should have fallback interpretation
        assert interpretation["headline"] =~ "Analysis complete"

        # Should have timeout warning
        assert Enum.any?(warnings, fn w ->
                 w["code"] == "interpretation_fallback" &&
                   w["details"]["reason"] == "Request timeout"
               end)
      end
    after
      Application.delete_env(:sparkline, :http_client)
      Application.delete_env(:sparkline, :anthropic_api_key)
    end

    test "handles invalid JSON response from LLM gracefully", %{conn: conn} do
      Application.put_env(:sparkline, :anthropic_api_key, "test-key")

      defmodule InvalidJSONHTTPClient do
        def post(_url, _opts) do
          {:ok,
           %{
             status: 200,
             body: %{
               "content" => [
                 %{
                   "text" => "This is not JSON, just plain text"
                 }
               ]
             }
           }}
        end
      end

      Application.put_env(:sparkline, :http_client, InvalidJSONHTTPClient)

      mock_result = build_mock_analysis_result()

      with_mocked_analysis mock_result do
        conn =
          post(conn, @analyze_endpoint <> "?interpret=true", %{
            "content" => "Test content",
            "platform" => "tiktok"
          })

        assert %{
                 "interpretation" => interpretation
               } = json_response(conn, 200)

        # Should still have valid interpretation (fallback)
        assert is_binary(interpretation["headline"])
        assert is_binary(interpretation["what_is_happening"])
        assert is_binary(interpretation["why_this_limits"])
        assert is_binary(interpretation["summary"])
      end
    after
      Application.delete_env(:sparkline, :http_client)
      Application.delete_env(:sparkline, :anthropic_api_key)
    end
  end

  describe "backward compatibility" do
    test "existing API consumers see no change when not using interpret param", %{conn: conn} do
      mock_result = build_mock_analysis_result()

      with_mocked_analysis mock_result do
        # First request without interpret param
        conn1 =
          post(conn, @analyze_endpoint, %{
            "content" => "Test content",
            "platform" => "x"
          })

        response1 = json_response(conn1, 200)

        # All existing fields should be present
        assert Map.has_key?(response1, "meta")
        assert Map.has_key?(response1, "analysis")
        assert Map.has_key?(response1, "interpretation")
        assert Map.has_key?(response1, "platform_intelligence")
        assert Map.has_key?(response1, "counterfactuals")
        assert Map.has_key?(response1, "explanations")

        # Interpretation should be deterministic template
        assert response1["interpretation"]["headline"] =~ "Analysis complete"
      end
    end

    test "interpretation field structure remains unchanged", %{conn: conn} do
      mock_result = build_mock_analysis_result()

      with_mocked_analysis mock_result do
        conn =
          post(conn, @analyze_endpoint, %{
            "content" => "Test content",
            "platform" => "x"
          })

        assert %{"interpretation" => interpretation} = json_response(conn, 200)

        # All required fields must be present
        assert Map.has_key?(interpretation, "headline")
        assert Map.has_key?(interpretation, "what_is_happening")
        assert Map.has_key?(interpretation, "why_this_limits")
        assert Map.has_key?(interpretation, "summary")

        # All values must be strings
        assert is_binary(interpretation["headline"])
        assert is_binary(interpretation["what_is_happening"])
        assert is_binary(interpretation["why_this_limits"])
        assert is_binary(interpretation["summary"])
      end
    end
  end

  describe "interpret parameter validation" do
    test "handles various interpret parameter formats", %{conn: conn} do
      mock_result = build_mock_analysis_result()

      with_mocked_analysis mock_result do
        # String "true"
        conn1 = post(conn, @analyze_endpoint <> "?interpret=true", %{"content" => "Test"})
        assert json_response(conn1, 200)

        # String "false"
        conn2 =
          post(build_conn(), @analyze_endpoint <> "?interpret=false", %{"content" => "Test"})

        assert json_response(conn2, 200)

        # Invalid value treated as false
        conn3 =
          post(build_conn(), @analyze_endpoint <> "?interpret=maybe", %{"content" => "Test"})

        response = json_response(conn3, 200)
        # Should use default behavior (no LLM)
        warnings = get_in(response, ["meta", "warnings"]) || []
        refute Enum.any?(warnings, fn w -> w["code"] == "interpretation_fallback" end)
      end
    end

    test "interpret parameter in request body is ignored", %{conn: conn} do
      mock_result = build_mock_analysis_result()

      with_mocked_analysis mock_result do
        # interpret in body should be ignored - only query param matters
        conn =
          post(conn, @analyze_endpoint, %{
            "content" => "Test content",
            "platform" => "x",
            # This should be ignored
            "interpret" => true
          })

        response = json_response(conn, 200)

        # Should use default (no LLM) since query param not set
        warnings = get_in(response, ["meta", "warnings"]) || []
        refute Enum.any?(warnings, fn w -> w["code"] == "interpretation_fallback" end)
      end
    end
  end

  # Helper functions

  defp build_mock_analysis_result do
    %{
      confidence_score: 0.85,
      decision: "post",
      processing_time_ms: 1234,
      deterministic_seed: 42,
      epistemic_metadata: %{
        epistemic_status: :high_confidence
      },
      distribution_simulation: %{
        viral_probability: 0.75
      },
      platform_gates: %{
        platform_scores: %{
          "x" => 0.85,
          "linkedin" => 0.92
        },
        primary_platform: "linkedin"
      },
      audience_resonance: %{
        primary_archetype: "professional"
      },
      counterfactuals: %{
        scenarios: [
          %{
            modification_type: "add_data",
            predicted_improvement: 0.15,
            specific_changes: ["Include metrics"],
            confidence: 0.8
          }
        ]
      },
      weak_signals: [],
      top_reasons: ["Strong hook", "Trending topic"]
    }
  end
end
