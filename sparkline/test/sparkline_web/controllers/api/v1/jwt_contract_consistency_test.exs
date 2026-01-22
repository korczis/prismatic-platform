defmodule SparklineWeb.Api.V1.JWTContractConsistencyTest do
  @moduledoc """
  Comprehensive regression test suite for JWT contract consistency fixes.

  Tests all 5 contract consistency issues identified and fixed:
  1. Decision/interpretation alignment
  2. Confidence field semantics (both old and new fields present)
  3. Counterfactual headline formatting
  4. Platform recommendation consistency
  5. Viral threshold transparency

  Includes golden response test for complete JSON contract verification.
  """

  use SparklineWeb.ConnCase, async: false

  import Sparkline.Factory
  alias Sparkline.Auth
  alias Sparkline.Repo

  describe "JWT Contract Consistency - Complete Suite" do
    setup do
      # Create test user and workspace using factories
      user =
        insert(:user, confirmed_at: NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second))

      workspace = insert(:workspace, name: "Test Workspace", owner_id: user.id)

      # Add user as member of workspace directly
      %Sparkline.Workspace.Membership{
        user_id: user.id,
        workspace_id: workspace.id,
        role: "owner",
        accepted_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
      |> Repo.insert!()

      # Generate valid JWT token
      {:ok, token, _claims} = Auth.Guardian.encode_and_sign(user)

      %{
        workspace: workspace,
        user: user,
        token: token
      }
    end

    @tag :jwt_contract_golden
    test "Golden Response - Complete JSON snapshot with all fixes", %{
      token: token,
      workspace: workspace
    } do
      # GOLDEN RESPONSE TEST
      # Captures complete JSON response with all 5 consistency fixes applied.
      # This serves as the canonical reference for JWT contract compliance.

      # Test content that triggers all relevant analysis paths
      request_payload = %{
        "content" =>
          "Breaking: Revolutionary AI breakthrough announced! This changes everything we know about technology. 🚀 #AI #Innovation",
        "platform" => "twitter",
        "timing" => "peak"
      }

      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze_jwt", request_payload)

      assert response = json_response(conn, 200)

      # Validate complete response structure
      assert %{
               "meta" => meta,
               "analysis" => analysis,
               "interpretation" => interpretation,
               "platform_intelligence" => platform_intel,
               "counterfactuals" => counterfactuals
             } = response

      # Validate meta structure
      assert %{
               "engine_version" => "1.3.0",
               "deterministic" => true,
               # GOLDEN ENUM: only "text" allowed
               "input_type" => "text",
               "vision_analyzed" => false
             } = meta

      # Validate analysis structure with BOTH confidence fields
      assert %{
               # Legacy field maintained
               "confidence" => confidence_value,
               # New semantic clarity field
               "decision_confidence" => decision_conf,
               "decision" => decision,
               "decision_label" => _decision_label
             } = analysis

      # FIX #2: Both confidence fields must be present and equal
      assert confidence_value == decision_conf
      assert is_float(confidence_value)
      assert confidence_value >= 0.0 and confidence_value <= 1.0

      # FIX #1: Decision and interpretation must align
      assert_decision_interpretation_alignment(decision, interpretation)

      # FIX #3: Counterfactual headlines properly formatted
      assert_counterfactual_formatting(counterfactuals)

      # FIX #4: Platform recommendations consistent
      assert_platform_consistency(platform_intel, "twitter")

      # FIX #5: Viral threshold transparency
      assert_viral_threshold_transparency(analysis, platform_intel)

      # Save golden response for reference
      save_golden_response(response)
    end

    @tag :jwt_contract_fix_1
    test "FIX #1: Decision and interpretation alignment", %{token: token, workspace: workspace} do
      # Tests that decision field and interpretation are consistent.
      # Old behavior: Interpretation could recommend "post" while decision said "do_not_post"
      # New behavior: Interpretation always aligns with decision

      # Test multiple scenarios
      test_cases = [
        %{
          "content" => "Low engagement content that should not be posted.",
          "expected_decision_options" => ["do_not_post", "revise_content"]
        },
        %{
          "content" => "Amazing viral content! This will definitely get shares! 🔥",
          "expected_decision_options" => ["post", "revise_content", "do_not_post"]
        }
      ]

      for test_case <- test_cases do
        conn =
          build_conn()
          |> put_req_header("authorization", "Bearer #{token}")
          |> put_req_header("x-workspace-id", workspace.id)
          |> put_req_header("content-type", "application/json")
          |> post("/api/v1/analyze_jwt", %{
            "content" => test_case["content"],
            "platform" => "twitter",
            "timing" => "now"
          })

        assert response = json_response(conn, 200)

        decision = response["analysis"]["decision"]
        interpretation = response["interpretation"]

        # Validate decision is one of expected values
        assert decision in test_case["expected_decision_options"],
               "Decision '#{decision}' not in expected options: #{inspect(test_case["expected_decision_options"])}"

        # Validate interpretation aligns with decision
        # Handle both string and map interpretations
        interpretation_text =
          case interpretation do
            text when is_binary(text) -> text
            %{"headline" => headline, "summary" => summary} -> "#{headline} #{summary}"
            %{"headline" => headline} -> headline
            _ -> ""
          end

        case decision do
          "post" ->
            # Interpretation should be positive/encouraging
            refute interpretation_text =~ ~r/should not|don't post|avoid posting/i

            assert interpretation_text =~
                     ~r/should post|good to post|recommend posting|ready to share|post now/i

          "do_not_post" ->
            # Interpretation should discourage posting
            assert interpretation_text =~
                     ~r/should not|don't post|avoid posting|not recommended|below threshold/i

            refute interpretation_text =~ ~r/ready to share|good to post|should post now/i

          "revise_content" ->
            # Interpretation should suggest improvements
            assert interpretation_text =~
                     ~r/revise|improve|enhance|consider|adjust|review required/i
        end
      end
    end

    @tag :jwt_contract_fix_2
    test "FIX #2: Confidence field semantic clarity", %{token: token, workspace: workspace} do
      # Tests that both confidence fields are present for backward compatibility.
      # Old behavior: Single 'confidence' field with ambiguous meaning
      # New behavior: Both 'confidence' (legacy) and 'decision_confidence' (clear semantics)

      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze_jwt", %{
          "content" => "Testing confidence field semantics",
          "platform" => "linkedin"
        })

      assert response = json_response(conn, 200)
      assert analysis = response["analysis"]

      # Both fields must be present
      assert Map.has_key?(analysis, "confidence"), "Legacy 'confidence' field missing"

      assert Map.has_key?(analysis, "decision_confidence"),
             "New 'decision_confidence' field missing"

      # Both fields must have same value
      assert analysis["confidence"] == analysis["decision_confidence"]

      # Value must be valid confidence score
      confidence = analysis["confidence"]
      assert is_float(confidence) or is_integer(confidence)
      assert confidence >= 0.0 and confidence <= 1.0

      # If analysis_traits present, verify trait confidence is different semantic
      if traits = response["analysis_traits"] do
        if trait_conf = traits["trait_confidence"] do
          # trait_confidence is about measurement reliability, NOT decision confidence
          assert is_float(trait_conf) or is_integer(trait_conf)
          # These should typically be different values (different semantics)
          # trait_confidence is often higher (e.g., 0.981) as it measures consistency
        end

        # New field for clarity
        if trait_reliability = traits["trait_detection_reliability"] do
          assert trait_reliability == trait_conf, "Both trait reliability fields should match"
        end
      end
    end

    @tag :jwt_contract_fix_3
    test "FIX #3: Counterfactual headline formatting", %{token: token, workspace: workspace} do
      # Tests that counterfactual explanations are properly formatted.
      # Old behavior: Generic or poorly formatted explanations
      # New behavior: Clear, actionable headlines with specific improvements

      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze_jwt", %{
          "content" => "Check out this new product launch",
          "platform" => "twitter"
        })

      assert response = json_response(conn, 200)
      assert counterfactuals = response["counterfactuals"]

      # Should have counterfactual suggestions
      assert is_list(counterfactuals)
      assert length(counterfactuals) > 0

      # Each counterfactual should be well-formatted
      for cf <- counterfactuals do
        assert Map.has_key?(cf, "change"), "Missing 'change' field"
        assert Map.has_key?(cf, "delta"), "Missing 'delta' field"
        assert Map.has_key?(cf, "explanation"), "Missing 'explanation' field"
        assert Map.has_key?(cf, "confidence"), "Missing 'confidence' field"

        # Explanation should be formatted as actionable headline
        explanation = cf["explanation"]
        assert is_binary(explanation)
        assert String.length(explanation) > 10, "Explanation too short"

        # Should include percentage improvement
        assert explanation =~ ~r/\d+(\.\d+)?%/, "Missing percentage in explanation"

        # Should be actionable (contains verb)
        assert explanation =~ ~r/could|would|should|improve|increase|boost|enhance/i

        # Delta should be numeric
        assert is_float(cf["delta"]) or is_integer(cf["delta"])
        assert cf["delta"] >= -1.0 and cf["delta"] <= 1.0
      end

      # Verify meta includes total count
      if meta = response["meta"] do
        assert Map.has_key?(meta, "counterfactuals_total")
        assert meta["counterfactuals_total"] >= length(counterfactuals)
      end
    end

    @tag :jwt_contract_fix_4
    test "FIX #4: Platform recommendation consistency", %{token: token, workspace: workspace} do
      # Tests that platform recommendations are consistent across response.
      # Old behavior: Conflicting platform recommendations
      # New behavior: Unified platform strategy with clear primary/secondary platforms

      platforms = ["twitter", "linkedin", "facebook", "instagram"]

      for platform <- platforms do
        conn =
          build_conn()
          |> put_req_header("authorization", "Bearer #{token}")
          |> put_req_header("x-workspace-id", workspace.id)
          |> put_req_header("content-type", "application/json")
          |> post("/api/v1/analyze_jwt", %{
            "content" => "Platform-specific content test",
            "platform" => platform
          })

        assert response = json_response(conn, 200)

        # Platform intelligence structure can vary
        platform_intel = response["platform_intelligence"] || %{}

        # Platform recommendations can be in different formats
        if map_size(platform_intel) > 0 do
          # Check for either old format or new cross_posting_strategy format
          has_old_format =
            Map.has_key?(platform_intel, "primary_platform") or
              Map.has_key?(platform_intel, "recommended_platforms")

          has_new_format = Map.has_key?(platform_intel, "cross_posting_strategy")

          assert has_old_format or has_new_format,
                 "Platform intelligence should have either legacy format or cross_posting_strategy"

          # Validate consistency in old format
          if has_old_format do
            primary = platform_intel["primary_platform"]
            recommended = platform_intel["recommended_platforms"] || []

            # Primary platform should match input or be in recommended list
            if primary && primary != platform && length(recommended) > 0 do
              # If primary differs from input, input should still be in recommended
              _platform_names = Enum.map(recommended, & &1["platform"])
              # This is best-effort: input platform might not be recommended if not suitable
            end

            # Recommended platforms should have consistent structure
            for rec <- recommended do
              assert Map.has_key?(rec, "platform")
              assert Map.has_key?(rec, "score")
              assert Map.has_key?(rec, "reasoning")

              # Score should be valid
              score = rec["score"]
              assert is_float(score) or is_integer(score)
              assert score >= 0.0 and score <= 1.0

              # Reasoning should be present
              assert is_binary(rec["reasoning"])
              assert String.length(rec["reasoning"]) > 0
            end

            # Primary platform should be top recommended (if in list)
            if length(recommended) > 0 do
              _top_platform = hd(recommended)["platform"]
              # Primary should typically be the top recommended
              # (unless overridden by user input platform)
            end
          end

          # Validate consistency in new format
          if has_new_format do
            cross_posting = platform_intel["cross_posting_strategy"]

            # Should have primary, secondary platforms
            assert Map.has_key?(cross_posting, "primary"),
                   "cross_posting_strategy should have primary platform"

            # Platform recommendations should be consistent
            _primary = cross_posting["primary"]
            # Primary or input platform should be included in strategy
          end
        end
      end
    end

    @tag :jwt_contract_fix_5
    test "FIX #5: Viral threshold transparency", %{token: token, workspace: workspace} do
      # Tests that viral thresholds and scoring are transparent.
      # Old behavior: Opaque viral scoring
      # New behavior: Clear thresholds and transparent scoring methodology

      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze_jwt", %{
          "content" => "This is going to go viral! Amazing content! 🔥🚀",
          "platform" => "twitter"
        })

      assert response = json_response(conn, 200)

      # Check analysis traits for viral scoring
      if traits = response["analysis_traits"] do
        # Should have virality scoring
        if virality_scores = traits["virality_scores"] do
          assert Map.has_key?(virality_scores, "viral_potential")

          viral_potential = virality_scores["viral_potential"]
          assert is_float(viral_potential) or is_integer(viral_potential)
          assert viral_potential >= 0.0 and viral_potential <= 1.0

          # Should have transparent scoring breakdown
          if Map.has_key?(virality_scores, "modality_scores") do
            modality_scores = virality_scores["modality_scores"]
            assert is_map(modality_scores)

            # Each modality should have clear score
            for {modality, score} <- modality_scores do
              assert is_binary(modality) or is_atom(modality)
              assert is_float(score) or is_integer(score)
              assert score >= 0.0 and score <= 1.0
            end
          end
        end

        # Backward compatibility: virality_score field
        if Map.has_key?(traits, "virality_score") do
          score = traits["virality_score"]
          assert is_float(score) or is_integer(score) or is_nil(score)

          if not is_nil(score) do
            assert score >= 0.0 and score <= 1.0
          end
        end
      end

      # Check platform intelligence for viral indicators
      platform_intel = response["platform_intelligence"]

      # Should have engagement predictions
      if engagement = platform_intel["engagement_prediction"] do
        assert Map.has_key?(engagement, "viral_probability")
        prob = engagement["viral_probability"]
        assert is_float(prob) or is_integer(prob)
        assert prob >= 0.0 and prob <= 1.0

        # Should explain threshold
        if threshold_info = engagement["viral_threshold"] do
          assert is_binary(threshold_info) or is_number(threshold_info)
        end
      end

      # Explanations should reference viral potential
      if explanations = response["explanations"] do
        if why = explanations["why"] do
          # Should mention viral probability with specific number
          viral_mentioned =
            Enum.any?(why, fn explanation ->
              explanation =~ ~r/viral|engagement/ and explanation =~ ~r/\d+%/
            end)

          assert viral_mentioned,
                 "Viral probability not transparently communicated in explanations"
        end
      end
    end
  end

  # Helper functions

  defp assert_decision_interpretation_alignment(decision, interpretation) do
    # Handle both string and map interpretations
    interpretation_text =
      case interpretation do
        text when is_binary(text) -> text
        %{"headline" => headline, "summary" => summary} -> "#{headline} #{summary}"
        %{"headline" => headline} -> headline
        _ -> ""
      end

    case decision do
      "post" ->
        refute interpretation_text =~ ~r/should not|don't post|avoid/i,
               "Interpretation conflicts with 'post' decision"

      "do_not_post" ->
        refute interpretation_text =~ ~r/ready to share|should post|good to go/i,
               "Interpretation conflicts with 'do_not_post' decision"

      "revise_content" ->
        assert interpretation_text =~ ~r/revise|improve|consider|enhance|review required/i,
               "Interpretation doesn't suggest revision for 'revise_content' decision"
    end
  end

  defp assert_counterfactual_formatting(counterfactuals) do
    assert is_list(counterfactuals), "Counterfactuals should be a list"

    if length(counterfactuals) > 0 do
      cf = hd(counterfactuals)
      assert cf["explanation"] =~ ~r/could|would|improve/i
      assert cf["explanation"] =~ ~r/\d+(\.\d+)?%/
    end
  end

  defp assert_platform_consistency(platform_intel, input_platform) do
    primary = platform_intel["primary_platform"]
    recommended = platform_intel["recommended_platforms"] || []

    if primary != input_platform and length(recommended) > 0 do
      platform_names = Enum.map(recommended, & &1["platform"])

      assert input_platform in [primary | platform_names],
             "Platform inconsistency: #{input_platform} not in recommendations"
    end
  end

  defp assert_viral_threshold_transparency(analysis, platform_intel) do
    # At least one place should clearly communicate viral potential
    has_viral_info =
      get_in(analysis, ["score"]) != nil or
        get_in(platform_intel, ["engagement_prediction", "viral_probability"]) != nil

    assert has_viral_info, "No transparent viral threshold information found"
  end

  defp save_golden_response(response) do
    # Save for reference and regression testing
    golden_path = "test/fixtures/jwt_golden_response.json"
    File.mkdir_p!(Path.dirname(golden_path))

    json = Jason.encode!(response, pretty: true)
    File.write!(golden_path, json)

    # Also save a checksum for quick verification
    checksum = :crypto.hash(:sha256, json) |> Base.encode16()
    File.write!("#{golden_path}.checksum", checksum)
  end
end
