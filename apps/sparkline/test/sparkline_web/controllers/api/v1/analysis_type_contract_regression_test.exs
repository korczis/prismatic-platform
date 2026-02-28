defmodule SparklineWeb.Api.V1.AnalysisTypeContractRegressionTest do
  @moduledoc """
  Regression tests for API response type contract enforcement.

  Following mycelial pattern propagation from vision confidence tests,
  this ensures critical numeric fields return proper FLOAT types
  instead of MAP/OBJECT types that could break client integrations.
  """

  use SparklineWeb.ConnCase, async: false
  import SparklineWeb.SparklineApiTestHelpers

  @endpoint_path "/api/sparkline/v1/analyze"

  setup %{conn: conn} do
    # Set up authenticated connection with API key and credits
    conn = setup_authenticated_conn(conn, credits: 100)
    {:ok, conn: conn}
  end

  describe "Platform gate probability contract enforcement" do
    test "decision_gates.*.gate_pass_probability MUST be FLOAT", %{conn: conn} do
      # Test with complex content to trigger platform gates
      params = %{
        "content" =>
          "Testing gate probability type contract. This is viral content that should trend! #trending #viral @mentions",
        "platform" => "x"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, params)

      response = json_response(conn, 200)

      # Check if decision_gates exist in platform_intelligence
      if platform_intel = response["platform_intelligence"] do
        if decision_gates = platform_intel["decision_gates"] do
          # Validate each platform's gate_pass_probability
          Enum.each(decision_gates, fn {platform, gate_data} ->
            if probability = gate_data["gate_pass_probability"] do
              # Must be a FLOAT (not MAP/OBJECT)
              assert is_number(probability),
                     "decision_gates.#{platform}.gate_pass_probability must be FLOAT, got: #{inspect(probability)}"

              # If present, must be in valid range [0.0, 1.0]
              assert probability >= 0.0 and probability <= 1.0,
                     "decision_gates.#{platform}.gate_pass_probability must be in range [0.0, 1.0], got: #{probability}"
            end
          end)
        end
      end
    end

    test "decision_gates.*.expected_reach_multiplier MUST be FLOAT", %{conn: conn} do
      params = %{
        "content" => "Testing reach multiplier type contract",
        "platform" => "linkedin"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, params)

      response = json_response(conn, 200)

      if platform_intel = response["platform_intelligence"] do
        if decision_gates = platform_intel["decision_gates"] do
          Enum.each(decision_gates, fn {platform, gate_data} ->
            if multiplier = gate_data["expected_reach_multiplier"] do
              # Must be a FLOAT (not MAP/OBJECT)
              assert is_number(multiplier),
                     "decision_gates.#{platform}.expected_reach_multiplier must be FLOAT, got: #{inspect(multiplier)}"

              # Multiplier should be positive
              assert multiplier > 0,
                     "decision_gates.#{platform}.expected_reach_multiplier must be positive, got: #{multiplier}"
            end
          end)
        end
      end
    end
  end

  describe "Decision gates summary contract enforcement" do
    test "decision_gates_summary.average_gate_probability MUST be FLOAT", %{conn: conn} do
      params = %{
        "content" => "Testing average probability type contract",
        "platform" => "x"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, params)

      response = json_response(conn, 200)

      if platform_intel = response["platform_intelligence"] do
        if summary = platform_intel["decision_gates_summary"] do
          if avg_probability = summary["average_gate_probability"] do
            # Must be a FLOAT (not MAP/OBJECT)
            assert is_number(avg_probability),
                   "decision_gates_summary.average_gate_probability must be FLOAT, got: #{inspect(avg_probability)}"

            # Must be in valid range [0.0, 1.0]
            assert avg_probability >= 0.0 and avg_probability <= 1.0,
                   "decision_gates_summary.average_gate_probability must be in range [0.0, 1.0], got: #{avg_probability}"
          end
        end
      end
    end

    test "decision_gates_summary.best_platform_probability MUST be FLOAT", %{conn: conn} do
      params = %{
        "content" =>
          "Testing best platform probability contract. Beautiful photo of the sunset! #photography #instagood #photooftheday",
        "platform" => "instagram"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, params)

      response = json_response(conn, 200)

      if platform_intel = response["platform_intelligence"] do
        if summary = platform_intel["decision_gates_summary"] do
          if best_probability = summary["best_platform_probability"] do
            # Must be a FLOAT (not MAP/OBJECT)
            assert is_number(best_probability),
                   "decision_gates_summary.best_platform_probability must be FLOAT, got: #{inspect(best_probability)}"

            # Must be in valid range [0.0, 1.0]
            assert best_probability >= 0.0 and best_probability <= 1.0,
                   "decision_gates_summary.best_platform_probability must be in range [0.0, 1.0], got: #{best_probability}"
          end
        end
      end
    end
  end

  describe "Analysis traits virality scores contract enforcement" do
    test "virality_scores.viral_potential MUST be FLOAT", %{conn: conn} do
      params = %{
        "content" => "Testing viral potential type contract #trending #viral",
        "platform" => "tiktok"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, params)

      response = json_response(conn, 200)

      if analysis_traits = response["analysis_traits"] do
        if virality_scores = analysis_traits["virality_scores"] do
          if viral_potential = virality_scores["viral_potential"] do
            # Must be a FLOAT (not MAP/OBJECT)
            assert is_number(viral_potential),
                   "virality_scores.viral_potential must be FLOAT, got: #{inspect(viral_potential)}"

            # Must be in valid range [0.0, 1.0]
            assert viral_potential >= 0.0 and viral_potential <= 1.0,
                   "virality_scores.viral_potential must be in range [0.0, 1.0], got: #{viral_potential}"
          end
        end
      end
    end

    test "virality_scores.engagement_prediction MUST be FLOAT", %{conn: conn} do
      params = %{
        "content" =>
          "Testing engagement prediction contract with engaging content! This will get SO MANY likes! 🔥🔥🔥 RT if you agree!",
        "platform" => "x"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, params)

      response = json_response(conn, 200)

      if analysis_traits = response["analysis_traits"] do
        if virality_scores = analysis_traits["virality_scores"] do
          if engagement = virality_scores["engagement_prediction"] do
            # Must be a FLOAT (not MAP/OBJECT)
            assert is_number(engagement),
                   "virality_scores.engagement_prediction must be FLOAT, got: #{inspect(engagement)}"

            # Must be in valid range [0.0, 1.0]
            assert engagement >= 0.0 and engagement <= 1.0,
                   "virality_scores.engagement_prediction must be in range [0.0, 1.0], got: #{engagement}"
          end
        end
      end
    end
  end
end
