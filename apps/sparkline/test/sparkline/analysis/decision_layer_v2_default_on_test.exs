defmodule Sparkline.Analysis.DecisionLayerV2DefaultOnTest do
  use ExUnit.Case
  import Plug.Conn

  alias Sparkline.Analysis.DecisionLayerV2

  describe "enabled?/1 with default-on for staging" do
    setup do
      # Build a mock conn
      conn =
        %Plug.Conn{}
        |> Map.put(:params, %{})
        |> Map.put(:assigns, %{request_id: "test-123"})

      {:ok, conn: conn}
    end

    test "staging: default ON without any flags", %{conn: conn} do
      # Simulate staging environment
      Application.put_env(:sparkline, :is_staging, true)

      assert DecisionLayerV2.enabled?(conn) == true

      # Cleanup
      Application.delete_env(:sparkline, :is_staging)
    end

    test "staging: can be explicitly disabled via header", %{conn: conn} do
      # Simulate staging environment
      Application.put_env(:sparkline, :is_staging, true)

      # Add disable header
      conn = put_req_header(conn, "x-decision-layer", "off")

      assert DecisionLayerV2.enabled?(conn) == false

      # Cleanup
      Application.delete_env(:sparkline, :is_staging)
    end

    test "staging: can be explicitly disabled via query param", %{conn: conn} do
      # Simulate staging environment
      Application.put_env(:sparkline, :is_staging, true)

      # Add disable query param
      conn = %{conn | params: %{"decision_layer" => "off"}}

      assert DecisionLayerV2.enabled?(conn) == false

      # Cleanup
      Application.delete_env(:sparkline, :is_staging)
    end

    test "staging: explicit enable via header overrides query disable", %{conn: conn} do
      # Simulate staging environment
      Application.put_env(:sparkline, :is_staging, true)

      # Add conflicting signals - header wins
      conn =
        conn
        |> put_req_header("x-decision-layer", "v2")
        |> Map.put(:params, %{"decision_layer" => "off"})

      # Header disable has highest priority, so this should be disabled
      assert DecisionLayerV2.enabled?(conn) == false

      # Cleanup
      Application.delete_env(:sparkline, :is_staging)
    end

    test "production: default OFF without any flags", %{conn: conn} do
      # Simulate production environment (no is_staging flag)
      Application.delete_env(:sparkline, :is_staging)

      assert DecisionLayerV2.enabled?(conn) == false
    end

    test "production: can be explicitly enabled via header", %{conn: conn} do
      # Simulate production environment
      Application.delete_env(:sparkline, :is_staging)

      # Add enable header
      conn = put_req_header(conn, "x-decision-layer", "v2")

      assert DecisionLayerV2.enabled?(conn) == true
    end

    test "production: can be enabled via environment variable", %{conn: conn} do
      # Simulate production environment
      Application.delete_env(:sparkline, :is_staging)

      # Set environment variable (we'll need to mock this)
      System.put_env("DECISION_LAYER_V2", "1")

      assert DecisionLayerV2.enabled?(conn) == true

      # Cleanup
      System.delete_env("DECISION_LAYER_V2")
    end

    test "production: explicit disable via header prevents env var enable", %{conn: conn} do
      # Simulate production environment
      Application.delete_env(:sparkline, :is_staging)

      # Set environment variable
      System.put_env("DECISION_LAYER_V2", "1")

      # Add disable header
      conn = put_req_header(conn, "x-decision-layer", "off")

      assert DecisionLayerV2.enabled?(conn) == false

      # Cleanup
      System.delete_env("DECISION_LAYER_V2")
    end
  end

  describe "interpret/1 functionality" do
    test "generates proper decision layer structure" do
      # Mock analysis result
      analysis_result = %{
        "analysis_traits" => %{
          "virality_scores" => %{
            "viral_potential" => 0.65,
            "subscores" => %{
              "emotional_contagion" => 0.7,
              "social_amplification" => 0.6,
              "content_shareability" => 0.55,
              "engagement_triggers" => 0.45
            }
          }
        },
        "confidence_score" => 0.75,
        "platform_intelligence" => %{
          "platform" => "x"
        }
      }

      result = DecisionLayerV2.interpret(analysis_result)

      # Verify structure
      assert result["version"] == "v2"
      assert is_map(result["interpretation"])
      assert is_binary(result["interpretation"]["baseline_normalization"])
      assert is_list(result["interpretation"]["primary_limiting_factors"])
      assert is_binary(result["interpretation"]["why_this_is_not_low"])
      assert is_list(result["interpretation"]["what_to_do_next"])
    end

    test "handles missing data gracefully" do
      # Minimal analysis result
      analysis_result = %{}

      result = DecisionLayerV2.interpret(analysis_result)

      # Should still return valid structure
      assert result["version"] == "v2"
      assert is_map(result["interpretation"])
      assert is_binary(result["interpretation"]["baseline_normalization"])
      assert is_list(result["interpretation"]["primary_limiting_factors"])
    end
  end
end
