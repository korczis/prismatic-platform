defmodule SparklineWeb.Api.V1.CanonicalParityEnforcementTest do
  @moduledoc """
  CRITICAL: Enforce 1:1 parity between sync and async analysis pipelines.

  This test ensures GET /api/v1/analyses/:id returns the EXACT SAME canonical JSON
  structure that the old sync POST /api/v1/analyze_jwt returned.

  NON-NEGOTIABLE: async MUST run the exact same formatting pipeline as sync.
  """

  use SparklineWeb.ConnCase, async: false
  import Sparkline.Factory
  alias Sparkline.Analysis

  @golden_required_keys %{
    # Top-level keys
    top_level:
      ~w(meta interpretation platform_intelligence analysis_traits explanations debug_available counterfactuals_all counterfactuals analysis),

    # meta keys
    meta:
      ~w(deterministic timestamp warnings request_id input_type processing_time_ms deterministic_seed vision engine_version vision_analyzed counterfactuals_total),

    # interpretation keys
    interpretation: ~w(summary headline what_is_happening why_this_limits),

    # platform_intelligence keys
    platform_intelligence:
      ~w(cross_posting_strategy decision_gates decision_gates_available decision_gates_summary gates_passed optimal_platform platform platform_gates_mode platform_scores platform_specific_edits rules_applied),

    # analysis_traits keys
    analysis_traits: ~w(status method insights trait_profile virality_scores),

    # virality_scores keys
    virality_scores:
      ~w(version _version semantics viral_potential confidence subscores share_score risk_score reach_score limitations dominant_category comment_score active_modalities modality_scores weights_applied),

    # explanations keys
    explanations: ~w(limits why assumptions),

    # analysis keys
    analysis: ~w(decision uncertainty confidence score epistemic_status decision_label)
  }

  describe "canonical parity enforcement" do
    setup do
      workspace = build(:workspace) |> Sparkline.Repo.insert!()
      user = build(:user) |> Sparkline.Repo.insert!()
      {:ok, _membership} = Sparkline.Workspaces.create_membership(workspace, user, "owner")

      api_key = build(:api_key, workspace_id: workspace.id) |> Sparkline.Repo.insert!()

      # Test content that should trigger full analysis
      test_content =
        "How to make viral content for social media platforms? I need engagement strategies that work across different demographics and time zones."

      %{
        workspace: workspace,
        user: user,
        api_key: api_key,
        test_content: test_content
      }
    end

    test "async analysis generates same canonical structure as golden reference", %{
      workspace: workspace,
      api_key: api_key,
      test_content: test_content
    } do
      # Create async analysis with interpret=true (to match golden JSON)
      params = %{
        "analysis" => %{
          "input_content" => test_content,
          "input_type" => "text",
          "analysis_type" => "core",
          "platform" => "x"
        },
        "interpret" => "true"
      }

      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")

      # Create async analysis
      resp = post(conn, "/api/v1/analyses", params)
      assert %{"data" => %{"id" => analysis_id}} = json_response(resp, 202)

      # Wait for completion (with timeout)
      completed_analysis = wait_for_analysis_completion(analysis_id, workspace.id)
      assert completed_analysis.status == "completed"

      # Get result via GET endpoint
      get_resp = get(conn, "/api/v1/analyses/#{analysis_id}")
      assert get_resp.status == 200

      result = json_response(get_resp, 200)["data"]["result"]

      # CRITICAL: Verify recursive key presence against golden reference
      verify_golden_keys_present(result, @golden_required_keys)

      # CRITICAL: Verify no placeholder contamination
      verify_no_placeholders(result)

      # CRITICAL: Verify analysis_traits contains full virality_scores structure
      verify_analysis_traits_complete(result)

      # CRITICAL: Verify platform_intelligence contains full decision_gates
      verify_platform_intelligence_complete(result)
    end

    test "persisted result_data contains full canonical JSON", %{
      workspace: workspace,
      api_key: api_key,
      test_content: test_content
    } do
      # Create analysis
      params = %{
        "analysis" => %{
          "input_content" => test_content,
          "input_type" => "text",
          "analysis_type" => "core",
          "platform" => "x"
        },
        "interpret" => "true"
      }

      conn = build_conn() |> put_req_header("authorization", "Bearer #{api_key.key}")
      resp = post(conn, "/api/v1/analyses", params)
      analysis_id = json_response(resp, 202)["data"]["id"]

      # Wait for completion
      completed_analysis = wait_for_analysis_completion(analysis_id, workspace.id)

      # Get persisted result_data directly from DB
      persisted_keys = extract_keys_from_map(completed_analysis.result_data)

      # Get GET response keys
      get_resp = get(conn, "/api/v1/analyses/#{analysis_id}")
      get_result = json_response(get_resp, 200)["data"]["result"]
      get_keys = extract_keys_from_map(get_result)

      # PROOF REQUIREMENT: persisted == GET keys
      assert persisted_keys == get_keys, """
      PARITY VIOLATION: persisted result_data keys != GET response keys

      Persisted keys: #{inspect(persisted_keys)}
      GET response keys: #{inspect(get_keys)}

      Missing from GET: #{inspect(persisted_keys -- get_keys)}
      Extra in GET: #{inspect(get_keys -- persisted_keys)}
      """

      # PROOF REQUIREMENT: Golden keys ⊆ GET keys
      golden_keys = flatten_golden_keys(@golden_required_keys)
      missing_golden = golden_keys -- get_keys

      assert missing_golden == [], """
      PARITY VIOLATION: Golden keys missing from GET response

      Missing keys: #{inspect(missing_golden)}
      Expected: #{inspect(golden_keys)}
      Actual: #{inspect(get_keys)}
      """
    end
  end

  # Helper functions

  defp wait_for_analysis_completion(analysis_id, workspace_id, attempts \\ 0) do
    if attempts > 30 do
      raise "Analysis did not complete within timeout"
    end

    case Analysis.get_analysis_for_workspace(analysis_id, workspace_id) do
      %{status: "completed"} = analysis ->
        analysis

      %{status: "failed"} = analysis ->
        raise "Analysis failed: #{analysis.error_message}"

      _ ->
        Process.sleep(1000)
        wait_for_analysis_completion(analysis_id, workspace_id, attempts + 1)
    end
  end

  defp verify_golden_keys_present(result, golden_keys) do
    # Check top-level keys
    missing_top_level = golden_keys.top_level -- Map.keys(result)
    assert missing_top_level == [], "Missing top-level keys: #{inspect(missing_top_level)}"

    # Check meta keys
    if meta = result["meta"] do
      missing_meta = golden_keys.meta -- Map.keys(meta)
      assert missing_meta == [], "Missing meta keys: #{inspect(missing_meta)}"
    end

    # Check interpretation keys
    if interpretation = result["interpretation"] do
      missing_interp = golden_keys.interpretation -- Map.keys(interpretation)
      assert missing_interp == [], "Missing interpretation keys: #{inspect(missing_interp)}"
    end

    # Check analysis_traits keys
    if analysis_traits = result["analysis_traits"] do
      missing_traits = golden_keys.analysis_traits -- Map.keys(analysis_traits)
      assert missing_traits == [], "Missing analysis_traits keys: #{inspect(missing_traits)}"

      # Check virality_scores keys
      if virality_scores = analysis_traits["virality_scores"] do
        missing_viral = golden_keys.virality_scores -- Map.keys(virality_scores)
        assert missing_viral == [], "Missing virality_scores keys: #{inspect(missing_viral)}"
      else
        flunk("Missing virality_scores in analysis_traits")
      end
    end

    # Check platform_intelligence keys
    if platform_intel = result["platform_intelligence"] do
      missing_platform = golden_keys.platform_intelligence -- Map.keys(platform_intel)

      assert missing_platform == [],
             "Missing platform_intelligence keys: #{inspect(missing_platform)}"
    end

    # Check explanations keys
    if explanations = result["explanations"] do
      missing_exp = golden_keys.explanations -- Map.keys(explanations)
      assert missing_exp == [], "Missing explanations keys: #{inspect(missing_exp)}"
    end

    # Check analysis keys
    if analysis = result["analysis"] do
      missing_analysis = golden_keys.analysis -- Map.keys(analysis)
      assert missing_analysis == [], "Missing analysis keys: #{inspect(missing_analysis)}"
    end
  end

  defp verify_no_placeholders(result) do
    placeholders = find_placeholders_recursive(result)

    assert placeholders == [], """
    PLACEHOLDER CONTAMINATION DETECTED:
    #{inspect(placeholders, pretty: true)}
    """
  end

  defp find_placeholders_recursive(data, path \\ []) do
    case data do
      %{} = map ->
        Enum.flat_map(map, fn {key, value} ->
          new_path = path ++ [key]
          key_placeholders = check_placeholder_value(key, new_path)
          value_placeholders = find_placeholders_recursive(value, new_path)
          key_placeholders ++ value_placeholders
        end)

      list when is_list(list) ->
        list
        |> Enum.with_index()
        |> Enum.flat_map(fn {item, index} ->
          find_placeholders_recursive(item, path ++ [index])
        end)

      value ->
        check_placeholder_value(value, path)
    end
  end

  defp check_placeholder_value(value, path) when is_binary(value) do
    placeholder_patterns = [
      ~r/nil/i,
      ~r/metadata/i,
      ~r/placeholder/i,
      ~r/TODO/i,
      ~r/FIXME/i,
      # bracketed placeholders
      ~r/\[.*\]/,
      # empty strings in critical fields
      ~r/^$/
    ]

    if Enum.any?(placeholder_patterns, &Regex.match?(&1, value)) do
      [{:placeholder, path, value}]
    else
      []
    end
  end

  defp check_placeholder_value(_, _), do: []

  defp verify_analysis_traits_complete(result) do
    traits = result["analysis_traits"]
    refute is_nil(traits), "analysis_traits missing"

    # Must have status, method, insights
    assert traits["status"] == "complete", "analysis_traits.status != 'complete'"
    assert is_binary(traits["method"]), "analysis_traits.method not a string"
    assert is_list(traits["insights"]), "analysis_traits.insights not a list"

    # Must have virality_scores with full structure
    viral_scores = traits["virality_scores"]
    refute is_nil(viral_scores), "virality_scores missing"

    assert is_map(viral_scores["semantics"]), "virality_scores.semantics not a map"
    assert is_list(viral_scores["limitations"]), "virality_scores.limitations not a list"
    assert is_map(viral_scores["modality_scores"]), "virality_scores.modality_scores not a map"

    assert is_number(viral_scores["viral_potential"]),
           "virality_scores.viral_potential not a number"

    assert is_number(viral_scores["confidence"]), "virality_scores.confidence not a number"
  end

  defp verify_platform_intelligence_complete(result) do
    platform_intel = result["platform_intelligence"]
    refute is_nil(platform_intel), "platform_intelligence missing"

    # Must have decision_gates with platform objects
    decision_gates = platform_intel["decision_gates"]
    refute is_nil(decision_gates), "decision_gates missing"

    # Check required platforms have full gate structure
    required_platforms = ["facebook", "instagram", "linkedin", "tiktok", "x"]

    for platform <- required_platforms do
      gate = decision_gates[platform]
      refute is_nil(gate), "decision_gates.#{platform} missing"

      required_gate_fields = [
        "gate_type",
        "threshold",
        "measured_value",
        "passes_gate",
        "gate_pass_probability"
      ]

      for field <- required_gate_fields do
        assert Map.has_key?(gate, field), "decision_gates.#{platform}.#{field} missing"
      end
    end
  end

  defp extract_keys_from_map(map, prefix \\ "") do
    case map do
      %{} ->
        Enum.flat_map(map, fn {key, value} ->
          current_path = if prefix == "", do: to_string(key), else: "#{prefix}.#{key}"
          [current_path] ++ extract_keys_from_map(value, current_path)
        end)

      _ ->
        []
    end
    |> Enum.sort()
  end

  defp flatten_golden_keys(golden_keys) do
    Enum.flat_map(golden_keys, fn {section, keys} ->
      case section do
        :top_level -> keys
        _ -> Enum.map(keys, &"#{section}.#{&1}")
      end
    end)
    |> Enum.sort()
  end
end
