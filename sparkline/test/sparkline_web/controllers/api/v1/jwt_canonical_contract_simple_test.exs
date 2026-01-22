defmodule SparklineWeb.Controllers.API.V1.JWTCanonicalContractSimpleTest do
  use SparklineWeb.ConnCase, async: false

  alias Sparkline.Auth
  alias Sparkline.Workspace

  describe "JWT Canonical Contract - Simple Validation" do
    setup do
      # Create test user and workspace
      {:ok, user} =
        Auth.register_user(%{
          email: "user-#{Ecto.UUID.generate()}@example.com",
          password: "Password123!",
          name: "Test User"
        })

      {:ok, workspace} =
        Workspace.create_workspace(user, %{
          name: "Test Workspace #{Ecto.UUID.generate()}"
        })

      # Generate JWT token for authentication
      {:ok, token, _claims} = Sparkline.Auth.Guardian.encode_and_sign(user)

      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")

      {:ok, conn: conn, user: user, workspace: workspace}
    end

    test "validates basic canonical contract structure", %{conn: conn} do
      response =
        conn
        |> post("/api/v1/analyze_jwt", %{
          "content" => "Excited to share our new product launch! #innovation",
          "platform" => "linkedin"
        })

      assert %{"data" => data} = json_response(response, 200)

      # INVARIANT 1: Exactly 10 top-level keys (Golden CORE + extensions)
      assert map_size(data) == 10

      required_keys = [
        "meta",
        "analysis",
        "analysis_traits",
        "platform_intelligence",
        "interpretation",
        "counterfactuals",
        "counterfactuals_all",
        "explanations",
        "debug_available",
        "extensions"
      ]

      assert MapSet.new(Map.keys(data)) == MapSet.new(required_keys)

      # INVARIANT 2: extensions must be empty (canonical contract)
      assert data["extensions"] == %{}

      # INVARIANT 3: Single Source of Truth - posting_decision
      assert Map.has_key?(data["analysis"], "decision")
      refute Map.has_key?(data["meta"], "decision")
      refute Map.has_key?(data["platform_intelligence"], "decision")

      # INVARIANT 4: analysis_traits has canonical virality structure
      traits = data["analysis_traits"]
      assert Map.has_key?(traits, "virality_scores")
      virality = traits["virality_scores"]
      assert Map.has_key?(virality, "viral_potential")
      assert is_number(virality["viral_potential"])

      # INVARIANT 5: No duplicate confidence fields
      # Duplicate removed
      refute Map.has_key?(data["analysis"], "decision_confidence")
      # Old field removed
      refute Map.has_key?(data["analysis_traits"], "trait_confidence")

      IO.inspect(data, label: "CANONICAL CONTRACT RESPONSE", limit: :infinity)
    end
  end
end
