defmodule SparklineWeb.Controllers.API.V1.JWTCanonicalContractFinalTest do
  use SparklineWeb.ConnCase, async: false

  alias Sparkline.Auth
  alias Sparkline.Workspace

  describe "JWT Canonical Contract Final - Perfect Contract Validation" do
    setup do
      # Create test user and workspace
      {:ok, user} =
        Auth.register_user(%{
          email: "user-#{Ecto.UUID.generate()}@example.com",
          password: "Password123!",
          name: "Test User"
        })

      {:ok, workspace} =
        Workspace.create_workspace(%{
          name: "Test Workspace",
          owner_id: user.id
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

    test "validates perfect canonical contract structure", %{conn: conn} do
      response =
        conn
        |> post("/api/v1/analyze_jwt", %{
          "content" => "Excited to announce our new AI-powered analytics platform! #innovation",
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

      # INVARIANT 2: Single Source of Truth - posting_decision
      assert Map.has_key?(data["analysis"], "decision")
      refute Map.has_key?(data["meta"], "decision")
      refute Map.has_key?(data["platform_intelligence"], "decision")

      # INVARIANT 3: Single Source of Truth - decision_confidence
      assert Map.has_key?(data["analysis"], "confidence")
      # Removed duplicate
      refute Map.has_key?(data["analysis"], "decision_confidence")
      refute Map.has_key?(data["meta"], "confidence")

      # INVARIANT 4: Single Source of Truth - viral_probability
      assert get_in(data, ["analysis_traits", "virality_scores", "viral_potential"]) != nil
      refute Map.has_key?(data["analysis"], "viral_potential")
      refute Map.has_key?(data["meta"], "viral_potential")

      # INVARIANT 5: Single Source of Truth - platform_recommendation
      assert Map.has_key?(data["platform_intelligence"], "optimal_platform")
      refute Map.has_key?(data["analysis"], "optimal_platform")
      refute Map.has_key?(data["meta"], "optimal_platform")

      # INVARIANT 6: Cross-domain contamination prevention
      # meta should only contain request/processing metadata
      meta_allowed_keys = [
        "request_id",
        "processing_time_ms",
        "input_type",
        "api_version",
        "timestamp",
        "counterfactuals_total"
      ]

      meta_keys = Map.keys(data["meta"])
      unauthorized_meta = meta_keys -- meta_allowed_keys

      assert unauthorized_meta == [],
             "meta contains unauthorized keys: #{inspect(unauthorized_meta)}"

      # analysis should only contain core decision + confidence
      analysis_allowed_keys = [
        "score",
        "confidence",
        "uncertainty",
        "decision",
        "decision_label",
        "epistemic_status",
        "decision_basis"
      ]

      analysis_keys = Map.keys(data["analysis"])
      unauthorized_analysis = analysis_keys -- analysis_allowed_keys

      assert unauthorized_analysis == [],
             "analysis contains unauthorized keys: #{inspect(unauthorized_analysis)}"

      # INVARIANT 7: extensions must be empty (canonical contract)
      assert data["extensions"] == %{}

      # INVARIANT 8: debug_available must be boolean
      assert is_boolean(data["debug_available"])
    end

    test "enforces semantic alignment invariants", %{conn: conn} do
      # Test with content that should trigger revise_content
      response =
        conn
        |> post("/api/v1/analyze_jwt", %{
          # Simple content likely to trigger revision
          "content" => "bad post",
          "platform" => "linkedin"
        })

      assert %{"data" => data} = json_response(response, 200)

      decision = data["analysis"]["decision"]
      failure_reasons = data["interpretation"]["failure_reasons"]

      # INVARIANT: decision alignment with interpretation
      case decision do
        "revise_content" ->
          assert is_list(failure_reasons) and length(failure_reasons) > 0,
                 "revise_content decision should have non-empty failure_reasons"

        "approve_content" ->
          assert is_list(failure_reasons) and length(failure_reasons) == 0,
                 "approve_content decision should have empty failure_reasons"

        _ ->
          # Other decisions acceptable
          :ok
      end
    end

    test "enforces platform intelligence consistency", %{conn: conn} do
      response =
        conn
        |> post("/api/v1/analyze_jwt", %{
          "content" => "Professional update about quarterly results and strategic initiatives.",
          "platform" => "linkedin"
        })

      assert %{"data" => data} = json_response(response, 200)

      platform_intel = data["platform_intelligence"]

      # INVARIANT: gates_passed consistency
      if Map.has_key?(platform_intel, "decision_gates") and
           Map.has_key?(platform_intel, "gates_passed") do
        decision_gates = platform_intel["decision_gates"]
        gates_passed = platform_intel["gates_passed"]

        # All platforms in gates_passed must have passes_gate: true
        Enum.each(gates_passed, fn platform ->
          gate_info = Enum.find(decision_gates, fn gate -> gate["platform"] == platform end)

          assert gate_info != nil,
                 "Platform #{platform} in gates_passed but not in decision_gates"

          assert gate_info["passes_gate"] == true,
                 "Platform #{platform} in gates_passed but passes_gate != true"
        end)
      end

      # INVARIANT: viral threshold transparency
      if Map.has_key?(platform_intel, "decision_gates_summary") do
        summary = platform_intel["decision_gates_summary"]

        assert Map.has_key?(summary, "viral_detection_threshold"),
               "decision_gates_summary must include viral_detection_threshold for transparency"
      end
    end

    test "validates analysis_traits canonical structure", %{conn: conn} do
      response =
        conn
        |> post("/api/v1/analyze_jwt", %{
          "content" => "Exciting news about our product launch! Looking forward to feedback.",
          "platform" => "linkedin"
        })

      assert %{"data" => data} = json_response(response, 200)

      traits = data["analysis_traits"]

      # CANONICAL: Must have structured virality_scores
      assert Map.has_key?(traits, "virality_scores")
      virality = traits["virality_scores"]
      assert Map.has_key?(virality, "viral_potential")
      assert is_number(virality["viral_potential"])

      # CANONICAL: Must have trait_detection_reliability (not trait_confidence)
      assert Map.has_key?(traits, "trait_detection_reliability")
      assert is_number(traits["trait_detection_reliability"])
      # Old field removed
      refute Map.has_key?(traits, "trait_confidence")

      # CANONICAL: Must have content_type
      assert Map.has_key?(traits, "content_type")
      assert is_binary(traits["content_type"])

      # CANONICAL: Must have content_characteristics
      if Map.has_key?(traits, "content_characteristics") do
        characteristics = traits["content_characteristics"]
        assert is_map(characteristics)
        # Should have standard characteristics
        expected_chars = ["authenticity", "clarity", "relevance"]
        present_chars = Map.keys(characteristics)
        common_chars = MapSet.intersection(MapSet.new(expected_chars), MapSet.new(present_chars))
        assert MapSet.size(common_chars) > 0, "Should have at least some standard characteristics"
      end
    end

    test "validates data types and format requirements", %{conn: conn} do
      response =
        conn
        |> post("/api/v1/analyze_jwt", %{
          "content" => "Professional update about team achievements and growth.",
          "platform" => "linkedin"
        })

      assert %{"data" => data} = json_response(response, 200)

      # INVARIANT: All confidence scores between 0.0 and 1.0
      analysis_confidence = data["analysis"]["confidence"]
      assert is_number(analysis_confidence)
      assert analysis_confidence >= 0.0 and analysis_confidence <= 1.0

      if Map.has_key?(data["analysis_traits"], "trait_detection_reliability") do
        trait_reliability = data["analysis_traits"]["trait_detection_reliability"]
        assert is_number(trait_reliability)
        assert trait_reliability >= 0.0 and trait_reliability <= 1.0
      end

      # INVARIANT: Arrays must be non-null (empty acceptable)
      assert is_list(data["counterfactuals"])
      assert is_list(data["interpretation"]["failure_reasons"])

      # INVARIANT: Counterfactuals should have at least 3 scenarios
      assert length(data["counterfactuals"]) >= 3

      # INVARIANT: Timestamps must be present in meta
      assert Map.has_key?(data["meta"], "processing_time_ms")
      assert is_number(data["meta"]["processing_time_ms"])
    end

    test "regression test - no duplicate or ambiguous fields", %{conn: conn} do
      response =
        conn
        |> post("/api/v1/analyze_jwt", %{
          "content" => "Strategic partnership announcement with key industry players.",
          "platform" => "linkedin"
        })

      assert %{"data" => data} = json_response(response, 200)

      # Check that we don't have the old problematic fields that caused ambiguity
      # Duplicate of confidence
      refute Map.has_key?(data["analysis"], "decision_confidence")
      # Renamed to trait_detection_reliability
      refute Map.has_key?(data["analysis_traits"], "trait_confidence")
      # Should be in virality_scores.viral_potential
      refute Map.has_key?(data["analysis_traits"], "virality_score")

      # Check that platform recommendations are unified
      if Map.has_key?(data["platform_intelligence"], "optimal_platform") and
           Map.has_key?(data["platform_intelligence"], "decision_gates_summary") do
        optimal = data["platform_intelligence"]["optimal_platform"]
        summary = data["platform_intelligence"]["decision_gates_summary"]

        # If both exist, they should be consistent
        if Map.has_key?(summary, "best_platform") do
          assert optimal == summary["best_platform"],
                 "optimal_platform and best_platform must be consistent: #{optimal} != #{summary["best_platform"]}"
        end
      end
    end

    test "zero ambiguity rule - frontend engineer proof", %{conn: conn} do
      response =
        conn
        |> post("/api/v1/analyze_jwt", %{
          "content" =>
            "Major product update with enhanced security features and improved user experience.",
          "platform" => "linkedin"
        })

      assert %{"data" => data} = json_response(response, 200)

      # Frontend engineers should never ask "which one should I trust?"

      # DECISION: Only one place to find posting decision
      decision_locations =
        [
          get_in(data, ["analysis", "decision"]),
          get_in(data, ["meta", "decision"]),
          get_in(data, ["platform_intelligence", "decision"])
        ]
        |> Enum.filter(&(&1 != nil))

      assert length(decision_locations) == 1,
             "Decision found in multiple locations: #{inspect(decision_locations)}"

      # CONFIDENCE: Only one place to find decision confidence
      confidence_locations =
        [
          get_in(data, ["analysis", "confidence"]),
          get_in(data, ["analysis", "decision_confidence"]),
          get_in(data, ["meta", "confidence"])
        ]
        |> Enum.filter(&(&1 != nil))

      assert length(confidence_locations) == 1,
             "Confidence found in multiple locations: #{inspect(confidence_locations)}"

      # VIRAL PROBABILITY: Only one place to find viral potential
      viral_locations =
        [
          get_in(data, ["analysis_traits", "virality_scores", "viral_potential"]),
          get_in(data, ["analysis_traits", "virality_score"]),
          get_in(data, ["analysis", "viral_potential"])
        ]
        |> Enum.filter(&(&1 != nil))

      assert length(viral_locations) == 1,
             "Viral potential found in multiple locations: #{inspect(viral_locations)}"

      # PLATFORM RECOMMENDATION: Only one place to find optimal platform
      platform_locations =
        [
          get_in(data, ["platform_intelligence", "optimal_platform"]),
          get_in(data, ["analysis", "optimal_platform"]),
          get_in(data, ["meta", "optimal_platform"])
        ]
        |> Enum.filter(&(&1 != nil))

      assert length(platform_locations) == 1,
             "Platform recommendation found in multiple locations: #{inspect(platform_locations)}"
    end
  end
end
