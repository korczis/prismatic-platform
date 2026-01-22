defmodule SparklineWeb.Api.V1.StratifiedCounterfactualsTest do
  @moduledoc """
  Tests for stratified counterfactuals extension
  Verifies:
  1. Tier 1 content is concrete and actionable (not generic)
  2. Stratified.all is UI-ready flattened list
  3. Tier 2 maps signals to specific actions (not psychometric)
  4. Tier 3 uses safe content modality framing (not trait labels)
  """
  use SparklineWeb.ConnCase
  import Sparkline.Factory

  setup %{conn: conn} do
    # Create test user and workspace
    user = insert(:user)
    workspace = insert(:workspace, owner: user)

    # Generate JWT token
    {:ok, token, _} = Sparkline.Auth.Guardian.encode_and_sign(user)

    conn =
      conn
      |> put_req_header("authorization", "Bearer #{token}")
      |> put_req_header("x-workspace-id", workspace.id)
      |> put_req_header("content-type", "application/json")
      # Add workspace to assigns for controller access
      |> assign(:workspace, workspace)

    # Enable stratified counterfactuals
    System.put_env("STRATIFIED_COUNTERFACTUALS", "true")

    on_exit(fn ->
      System.delete_env("STRATIFIED_COUNTERFACTUALS")
    end)

    {:ok, conn: conn, user: user, workspace: workspace}
  end

  describe "Stratified Counterfactuals Contract" do
    test "Issue 1: Tier 1 content is concrete and specific", %{conn: conn} do
      analysis = create_analysis_with_counterfactuals(conn.assigns.workspace.id)

      conn = get(conn, "/api/v1/analyses/#{analysis.id}")
      response = json_response(conn, 200)

      tier_1 = get_in(response, ["extensions", "counterfactuals", "stratified", "tier_1"])

      assert is_list(tier_1)
      assert length(tier_1) > 0

      # Verify each Tier 1 item has concrete content
      Enum.each(tier_1, fn item ->
        content = item["content"]
        assert is_binary(content)

        # Content should be specific and actionable, not generic
        refute content =~ "enhance content engagement strategy",
               "Tier 1 content too generic: #{content}"

        # Should include specific metrics or actions
        assert content =~ ~r/(specific|number|bullet|hashtag|9-10am|Share if|280 char)/i or
                 content =~ ~r/\+\d+%/,
               "Tier 1 content lacks specifics: #{content}"
      end)
    end

    test "Issue 2: Stratified.all is UI-ready flattened list", %{conn: conn} do
      analysis = create_analysis_with_counterfactuals(conn.assigns.workspace.id)

      conn = get(conn, "/api/v1/analyses/#{analysis.id}")
      response = json_response(conn, 200)

      all_items = get_in(response, ["extensions", "counterfactuals", "stratified", "all"])
      contract = get_in(response, ["extensions", "counterfactuals", "contract"])

      # Contract explicitly states UI-ready format
      assert contract["all_format"] == "ui_ready_flattened_list"
      assert contract["all_description"] =~ "UI consumption"

      # All is a flat list
      assert is_list(all_items)

      # Each item has tier field for categorization
      Enum.each(all_items, fn item ->
        assert Map.has_key?(item, "tier")
        assert item["tier"] in ["fundamentals", "strategic", "experimental"]
      end)

      # Verify it's the concatenation of all tiers
      tier_1 = get_in(response, ["extensions", "counterfactuals", "stratified", "tier_1"]) || []
      tier_2 = get_in(response, ["extensions", "counterfactuals", "stratified", "tier_2"]) || []
      tier_3 = get_in(response, ["extensions", "counterfactuals", "stratified", "tier_3"]) || []

      expected_count = length(tier_1) + length(tier_2) + length(tier_3)

      assert length(all_items) == expected_count,
             "all should have #{expected_count} items, got #{length(all_items)}"
    end

    test "Issue 3: Tier 2 maps signals to actions (not psychometric)", %{conn: conn} do
      analysis = create_analysis_with_traits(conn.assigns.workspace.id)

      conn = get(conn, "/api/v1/analyses/#{analysis.id}")
      response = json_response(conn, 200)

      tier_2 = get_in(response, ["extensions", "counterfactuals", "stratified", "tier_2"])

      if tier_2 && length(tier_2) > 0 do
        Enum.each(tier_2, fn item ->
          content = item["content"]

          # Should NOT use psychometric language
          refute content =~ ~r/optimize (creativity|openness|conscientiousness)/i,
                 "Tier 2 uses psychometric language: #{content}"

          # Should include "signal → action" mapping
          assert content =~ "signal:" or content =~ "→ action:" or
                   content =~ ~r/(specific|add|include|insert|restructure)/i,
                 "Tier 2 lacks action mapping: #{content}"
        end)
      end
    end

    test "Issue 4: Tier 3 uses safe content modality framing", %{conn: conn} do
      analysis = create_analysis_with_traits(conn.assigns.workspace.id)

      conn = get(conn, "/api/v1/analyses/#{analysis.id}")
      response = json_response(conn, 200)

      tier_3 = get_in(response, ["extensions", "counterfactuals", "stratified", "tier_3"])

      if tier_3 && length(tier_3) > 0 do
        Enum.each(tier_3, fn item ->
          content = item["content"]
          type = item["type"]
          source = item["signal_source"]

          # Should NOT use trait labels
          refute content =~ ~r/neuroticism|extraversion|agreeableness/i,
                 "Tier 3 uses risky trait language: #{content}"

          # Type should be experimental_modality, not experimental_trait
          assert type == "experimental_modality" or type == "experimental_platform",
                 "Tier 3 type should be modality/platform, got: #{type}"

          # Source should be content_signals, not analysis_traits
          assert source =~ "content_signals" or source =~ "platform_intelligence",
                 "Tier 3 source should be content_signals, got: #{source}"

          # Should focus on content modalities
          assert content =~ ~r/(content|modality|performance|engagement|format|style)/i,
                 "Tier 3 should focus on content modalities: #{content}"
        end)
      end
    end
  end

  # Helper to create analysis with counterfactuals
  defp create_analysis_with_counterfactuals(workspace_id) do
    insert(:analysis,
      workspace_id: workspace_id,
      status: "completed",
      result_data: %{
        "analysis" => %{
          "decision" => "revise_content",
          "confidence" => 0.65
        },
        "counterfactuals" => [
          %{
            "type" => "headline",
            "content" => "Add number to headline",
            "delta" => 0.24,
            "confidence" => 0.86,
            "explanation" => "Headlines with numbers get 36% more engagement"
          },
          %{
            "type" => "format",
            "content" => "Use bullet points",
            "delta" => 0.19,
            "confidence" => 0.82
          },
          %{
            "type" => "timing",
            "content" => "Post at peak hours",
            "delta" => 0.15,
            "confidence" => 0.75
          }
        ]
      }
    )
  end

  # Helper to create analysis with traits and gates
  defp create_analysis_with_traits(workspace_id) do
    insert(:analysis,
      workspace_id: workspace_id,
      status: "completed",
      result_data: %{
        "analysis" => %{
          "decision" => "post",
          "confidence" => 0.72
        },
        "analysis_traits" => %{
          "trait_profile" => %{
            "emotional_hooks" => 0.45,
            "curiosity_gaps" => 0.52,
            "openness" => 0.6,
            "neuroticism" => 0.3
          },
          "virality_scores" => %{
            "viral_potential" => 0.48
          }
        },
        "platform_intelligence" => %{
          "decision_gates" => %{
            "x" => %{
              "gate_pass_probability" => 0.455,
              "threshold" => 0.6
            },
            "linkedin" => %{
              "gate_pass_probability" => 0.62,
              "threshold" => 0.6
            }
          }
        },
        "counterfactuals" => []
      }
    )
  end
end
