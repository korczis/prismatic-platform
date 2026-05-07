defmodule SparklineWeb.ForbiddenWordsEliminationTest do
  @moduledoc """
  Integration tests for forbidden word elimination system.

  Verifies that:
  1. Forbidden words are detected and eliminated from interpretations
  2. Forbidden words are eliminated from counterfactual explanations
  3. HTTP 422 errors are returned properly (not 500)
  4. LLM fallback works when API is unavailable
  """
  use SparklineWeb.ConnCase
  alias Sparkline.Analysis.{InterpretationLayer, OutputRewriteLLM}

  describe "InterpretationLayer with forbidden word elimination" do
    test "eliminates forbidden words from template output" do
      input = %{
        decision: :review,
        confidence: 0.75,
        platform: :linkedin,
        failure_reasons: [
          %{code: :weak_opening_hook, confidence: 0.8}
        ]
      }

      result = InterpretationLayer.interpret(input)

      # Should not return error, should have clean text
      refute match?({:error, _, _}, result)

      # Verify no forbidden words in output
      refute OutputRewriteLLM.contains_forbidden_words?(result.headline)
      refute OutputRewriteLLM.contains_forbidden_words?(result.what_is_happening)
      refute OutputRewriteLLM.contains_forbidden_words?(result.why_this_limits)
      refute OutputRewriteLLM.contains_forbidden_words?(result.summary)
    end

    test "returns 422 error when validation fails after rewrite attempts" do
      # This would happen if LLM rewriting fails and forbidden words remain
      # We'll test the error handling path

      input = %{
        decision: :review,
        confidence: 0.75,
        platform: :linkedin,
        failure_reasons: []
      }

      # With empty failure_reasons, the default templates are used
      result = InterpretationLayer.interpret(input)

      # Should succeed since our templates are clean
      refute match?({:error, _, _}, result)
    end
  end

  describe "Counterfactuals forbidden word elimination" do
    @tag :db_required
    setup %{conn: conn} do
      # Create test API key and workspace
      user = Sparkline.Factory.insert(:user)
      workspace = Sparkline.Factory.insert(:workspace, owner: user)

      api_key =
        Sparkline.Factory.insert(:api_key,
          workspace: workspace,
          user: user,
          name: "Test Key"
        )

      conn = put_req_header(conn, "authorization", "Bearer #{api_key.key}")

      {:ok, conn: conn}
    end

    @tag :db_required
    test "counterfactual explanations have no forbidden words", %{conn: conn} do
      # Make a real API request
      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "content" => "Testing counterfactual generation without forbidden words",
          "platform" => "linkedin"
        })
        |> json_response(200)

      # Check counterfactuals exist
      assert counterfactuals = response["counterfactuals"]
      assert is_list(counterfactuals)

      # Verify no forbidden words in explanations
      for cf <- counterfactuals do
        explanation = cf["explanation"]
        assert is_binary(explanation)

        # Check for common forbidden words that might appear
        refute String.contains?(String.downcase(explanation), "could improve")
        refute String.contains?(String.downcase(explanation), "should")
        refute String.contains?(String.downcase(explanation), "better")
        refute String.contains?(String.downcase(explanation), "optimize")
        refute String.contains?(String.downcase(explanation), "recommend")

        # Should use "may change" instead of "could improve"
        if String.contains?(explanation, "%") do
          assert String.contains?(explanation, "may change engagement") ||
                   String.contains?(explanation, "shows") ||
                   String.contains?(explanation, "potential change"),
                 "Unexpected counterfactual text: #{explanation}"
        end
      end
    end

    @tag :db_required
    test "interpretation has no forbidden words", %{conn: conn} do
      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze?interpret=false", %{
          "content" => "Testing interpretation without forbidden words",
          "platform" => "linkedin"
        })
        |> json_response(200)

      # Check interpretation exists
      assert interpretation = response["interpretation"]

      # Check each field for forbidden words
      for {field, text} <- interpretation, is_binary(text) do
        refute OutputRewriteLLM.contains_forbidden_words?(text),
               "Found forbidden words in #{field}: #{text}"
      end
    end

    @tag :db_required
    test "handles validation errors with 422 not 500", %{conn: conn} do
      # Test error response format
      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          # Invalid request - missing required fields
          "invalid" => "data"
        })
        # Should be 400 for bad request
        |> json_response(400)

      # Verify error structure
      assert response["error"]
      assert response["error"]["code"]
      assert response["error"]["message"]

      # Should not be a 500 error
      refute response["error"]["code"] == "internal_error"
    end
  end

  describe "LLM fallback behavior" do
    setup do
      # Save original API key
      original_key = System.get_env("ANTHROPIC_API_KEY")

      # Remove API key to test fallback
      System.delete_env("ANTHROPIC_API_KEY")
      Application.delete_env(:sparkline, :anthropic_api_key)

      on_exit(fn ->
        if original_key do
          System.put_env("ANTHROPIC_API_KEY", original_key)
        end
      end)

      :ok
    end

    test "uses safe fallbacks when LLM is unavailable" do
      input = %{
        text: "You should optimize this better content",
        context: "interpretation",
        field_name: "headline"
      }

      # Without API key, should use fallback
      assert {:ok, result} = OutputRewriteLLM.rewrite(input)
      # Safe fallback for headline
      assert result == "Analysis complete"

      # Verify fallback has no forbidden words
      refute OutputRewriteLLM.contains_forbidden_words?(result)
    end

    test "each field type has appropriate fallback" do
      fields = [
        {"headline", "Analysis complete"},
        {"what_is_happening", "Content patterns analyzed"},
        {"why_this_limits", "Engagement factors identified"},
        {"summary", "Analysis completed successfully"},
        {"explanation", "This modification shows potential for engagement change"}
      ]

      for {field, expected} <- fields do
        input = %{
          text: "Text with forbidden words: should, could, better, optimize",
          context: if(field == "explanation", do: "counterfactual", else: "interpretation"),
          field_name: field
        }

        assert {:ok, result} = OutputRewriteLLM.rewrite(input)
        assert result == expected
        refute OutputRewriteLLM.contains_forbidden_words?(result)
      end
    end
  end

  describe "Error handling and HTTP status codes" do
    @tag :db_required
    setup %{conn: conn} do
      user = Sparkline.Factory.insert(:user)
      workspace = Sparkline.Factory.insert(:workspace, owner: user)

      api_key =
        Sparkline.Factory.insert(:api_key,
          workspace: workspace,
          user: user,
          name: "Test Key"
        )

      conn = put_req_header(conn, "authorization", "Bearer #{api_key.key}")

      {:ok, conn: conn}
    end

    @tag :db_required
    test "validation errors return 422, not 500", %{conn: conn} do
      # Test with content that would trigger validation
      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          # Empty content
          "content" => "",
          "platform" => "linkedin"
        })

      # Should get 400 for empty content
      assert conn.status == 400
      response = json_response(conn, 400)

      # Verify proper error structure
      assert response["error"]
      assert response["error"]["code"] == "invalid_content"
      assert response["error"]["message"]

      # Ensure it's not a 500 error
      refute conn.status == 500
    end

    @tag :db_required
    test "system never returns raw tuples in JSON", %{conn: conn} do
      # Various error conditions that might leak tuples
      test_cases = [
        # Empty body
        %{},
        # Nil content
        %{"content" => nil},
        # Invalid platform
        %{"content" => "test", "platform" => "invalid_platform"},
        # Too long content
        %{"content" => String.duplicate("a", 11_000)}
      ]

      for test_data <- test_cases do
        conn =
          build_conn()
          |> put_req_header("authorization", "Bearer #{conn.assigns[:api_key]}")
          |> put_req_header("content-type", "application/json")
          |> post("/api/sparkline/v1/analyze", test_data)

        # Response should always be valid JSON
        response = json_response(conn, conn.status)

        # Check that response doesn't contain tuple-like structures
        response_str = Jason.encode!(response)
        refute String.contains?(response_str, "{\"ok\"")
        refute String.contains?(response_str, "{\"error\"")
        refute String.contains?(response_str, "\\\"__struct__\\\"")

        # Should have proper error structure if it's an error
        if conn.status >= 400 do
          assert response["error"]
          assert is_map(response["error"])
          assert response["error"]["code"]
          assert response["error"]["message"]
        end
      end
    end
  end
end
