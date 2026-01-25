defmodule SparklineWeb.Api.V1.DualAnalysisVnextTest do
  @moduledoc """
  Regression tests for dual analysis vNext with stratified counterfactuals parity.
  """

  use SparklineWeb.ConnCase, async: false
  import Sparkline.AuthFixtures
  import Sparkline.WorkspaceFixtures
  alias Sparkline.Billing.CreditLedgerRepository

  describe "dual analysis vNext" do
    setup do
      user = user_fixture()
      workspace = workspace_fixture(user)

      # Grant credits for testing
      CreditLedgerRepository.add_credit(workspace.id, 100, "Test setup credits")

      # Get JWT token
      {:ok, access_token, _refresh_token} = Sparkline.Auth.Guardian.generate_tokens(user)

      # Enable stratified counterfactuals for tests
      System.put_env("STRATIFIED_COUNTERFACTUALS", "true")

      on_exit(fn ->
        System.delete_env("STRATIFIED_COUNTERFACTUALS")
      end)

      {:ok,
       user: user,
       workspace: workspace,
       token: access_token,
       workspace_id: workspace.id}
    end

    test "dual analysis includes stratified counterfactuals extensions", %{
      conn: conn,
      token: token,
      workspace_id: workspace_id
    } do
      response =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace_id)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze_jwt_dual", %{
          "post_a" => %{
            "content" => "Just launched our AI-powered content optimizer! Results are incredible.",
            "platform" => "linkedin"
          },
          "post_b" => %{
            "content" => "Revolutionary AI content tool is live! Early users see 300% engagement boost.",
            "platform" => "linkedin"
          },
          "wait" => true
        })

      assert response.status == 200
      result = json_response(response, 200)

      # Verify dual-level structure
      assert Map.has_key?(result, "post_a")
      assert Map.has_key?(result, "post_b")
      assert Map.has_key?(result, "comparison")
      assert Map.has_key?(result, "meta")

      # Verify meta shows vNext version
      assert result["meta"]["version"] == "vNext"
      assert result["meta"]["engine_version"] == "1.6.1"
      assert "stratified_counterfactuals" in result["meta"]["dual_features"]

      # Test post_a has stratified counterfactuals
      post_a_result = result["post_a"]["data"]["result"]
      assert Map.has_key?(post_a_result, "extensions")
      assert Map.has_key?(post_a_result["extensions"], "counterfactuals")

      counterfactuals_ext_a = post_a_result["extensions"]["counterfactuals"]
      assert counterfactuals_ext_a["enabled"] == true
      assert counterfactuals_ext_a["version"] == "v1.6.1"
      assert counterfactuals_ext_a["status"] == "production"

      # Verify stratified structure
      assert Map.has_key?(counterfactuals_ext_a, "stratified")
      stratified_a = counterfactuals_ext_a["stratified"]
      assert Map.has_key?(stratified_a, "tier_1")
      assert Map.has_key?(stratified_a, "tier_2")
      assert Map.has_key?(stratified_a, "tier_3")
      assert Map.has_key?(stratified_a, "all")

      # Verify tiers are arrays
      assert is_list(stratified_a["tier_1"])
      assert is_list(stratified_a["tier_2"])
      assert is_list(stratified_a["tier_3"])
      assert is_list(stratified_a["all"])

      # Test post_b has same structure
      post_b_result = result["post_b"]["data"]["result"]
      counterfactuals_ext_b = post_b_result["extensions"]["counterfactuals"]
      assert counterfactuals_ext_b["enabled"] == true
      assert counterfactuals_ext_b["version"] == "v1.6.1"
    end

    test "dual analysis includes deprecation warnings", %{
      conn: conn,
      token: token,
      workspace_id: workspace_id
    } do
      response =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace_id)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze_jwt_dual", %{
          "post_a" => %{
            "content" => "Testing deprecation warnings in dual analysis.",
            "platform" => "x"
          },
          "post_b" => %{
            "content" => "Another test post for deprecation validation.",
            "platform" => "x"
          },
          "wait" => true
        })

      assert response.status == 200
      result = json_response(response, 200)

      # Check post_a deprecations
      post_a_result = result["post_a"]["data"]["result"]
      assert Map.has_key?(post_a_result, "meta")
      assert Map.has_key?(post_a_result["meta"], "deprecations")

      deprecations_a = post_a_result["meta"]["deprecations"]
      assert Map.has_key?(deprecations_a, "counterfactuals")
      assert Map.has_key?(deprecations_a, "counterfactuals_all")

      assert deprecations_a["counterfactuals"]["status"] == "deprecated"
      assert deprecations_a["counterfactuals"]["use_instead"] == "extensions.counterfactuals.stratified.all"
    end

    test "dual analysis has no empty content fields", %{
      conn: conn,
      token: token,
      workspace_id: workspace_id
    } do
      response =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace_id)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze_jwt_dual", %{
          "post_a" => %{
            "content" => "Quality assurance test for empty content field prevention.",
            "platform" => "instagram"
          },
          "post_b" => %{
            "content" => "Comprehensive validation of content field population.",
            "platform" => "instagram"
          },
          "wait" => true
        })

      assert response.status == 200
      result = json_response(response, 200)

      # Check both posts for empty content fields
      for post_key <- ["post_a", "post_b"] do
        post_result = result[post_key]["data"]["result"]

        # Check legacy counterfactuals (if present)
        if Map.has_key?(post_result, "counterfactuals") do
          Enum.each(post_result["counterfactuals"], fn item ->
            assert item["content"] != "", "Empty content in legacy counterfactuals"
            assert is_binary(item["content"])
          end)
        end

        # Check stratified counterfactuals
        stratified = get_in(post_result, ["extensions", "counterfactuals", "stratified"])
        if stratified do
          for tier_key <- ["tier_1", "tier_2", "tier_3", "all"] do
            tier_items = stratified[tier_key] || []
            Enum.each(tier_items, fn item ->
              assert item["content"] != "", "Empty content in #{tier_key}"
              assert is_binary(item["content"])
            end)
          end
        end
      end
    end
  end

  describe "dual analysis feature flag behavior" do
    setup do
      user = user_fixture()
      workspace = workspace_fixture(user)
      CreditLedgerRepository.add_credit(workspace.id, 100, "Test setup credits")
      {:ok, access_token, _refresh_token} = Sparkline.Auth.Guardian.generate_tokens(user)

      {:ok,
       user: user,
       workspace: workspace,
       token: access_token,
       workspace_id: workspace.id}
    end

    test "dual analysis without stratified counterfactuals when disabled", %{
      conn: conn,
      token: token,
      workspace_id: workspace_id
    } do
      # Ensure stratified counterfactuals are disabled
      System.delete_env("STRATIFIED_COUNTERFACTUALS")

      response =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace_id)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze_jwt_dual", %{
          "post_a" => %{
            "content" => "Test with stratified counterfactuals disabled.",
            "platform" => "x"
          },
          "post_b" => %{
            "content" => "Should not include extensions.counterfactuals field.",
            "platform" => "x"
          },
          "wait" => true
        })

      assert response.status == 200
      result = json_response(response, 200)

      # Verify no stratified counterfactuals extension when disabled
      post_a_result = result["post_a"]["data"]["result"]
      extensions_a = post_a_result["extensions"] || %{}
      assert !Map.has_key?(extensions_a, "counterfactuals")

      post_b_result = result["post_b"]["data"]["result"]
      extensions_b = post_b_result["extensions"] || %{}
      assert !Map.has_key?(extensions_b, "counterfactuals")
    end
  end
end