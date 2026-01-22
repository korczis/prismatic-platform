defmodule SparklineWeb.Api.V1.AnalyzeJwtGoldenContractAsyncTest do
  @moduledoc """
  STEP 5: JWT Golden Contract Async Tests

  Tests Golden CORE shape compliance for:
  1. POST /api/v1/analyze_jwt (without wait)
  2. GET /api/v1/analyses/:id

  Validates exactly 9 Golden fields with proper structure and types for async flow.
  """
  use SparklineWeb.ConnCase, async: false

  import Sparkline.AuthFixtures
  import Sparkline.WorkspaceFixtures

  alias Sparkline.{Auth, Billing}

  @golden_keys [
    "meta",
    "analysis",
    "analysis_traits",
    "platform_intelligence",
    "interpretation",
    "counterfactuals",
    "counterfactuals_all",
    "explanations",
    "debug_available"
  ]

  setup %{test: test_name} do
    # Setup user and workspace
    timestamp = :os.system_time(:millisecond)
    unique_id = "#{test_name}-#{timestamp}"
    user = user_fixture(%{email: "test-#{unique_id}@example.com"})
    workspace = workspace_fixture(user, %{name: "Golden Async WS", slug: "test-ws-#{timestamp}"})

    # Ensure workspace membership
    case Sparkline.Workspace.get_membership(user, workspace) do
      nil -> Sparkline.Workspace.create_membership(workspace, user, "owner")
      _membership -> :ok
    end

    # Create API key
    {:ok, api_key, _raw_key} =
      Auth.create_api_key(workspace.id, %{
        "name" => "Golden Async Test Key",
        "description" => "Test API key for Golden contract async validation",
        "created_by_id" => user.id,
        "permissions" => ["sparkline.analyze"]
      })

    # Skip credit allocation - test Golden shape regardless of credit status

    %{user: user, workspace: workspace, api_key: api_key}
  end

  describe "POST /api/v1/analyze_jwt + GET /api/v1/analyses/:id - Golden CORE Shape" do
    test "async analysis returns exactly 9 Golden CORE fields with proper structure", %{
      conn: conn,
      user: user,
      workspace: workspace
    } do
      # Get JWT token for authentication
      {:ok, token, _claims} = Sparkline.Auth.Guardian.encode_and_sign(user)

      analysis_params = %{
        "content" => "Test content for Golden contract async validation",
        "platform" => "x",
        "metadata" => %{"test" => "golden_contract_async"}
      }

      # Step 1: Initiate async analysis (no wait)
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post(~p"/api/v1/analyze_jwt", analysis_params)

      # Accept both 200 (immediate completion in test) and 202 (true async)
      status = conn.status
      assert status in [200, 202], "Expected 200 or 202, got #{status}"
      initial_response = json_response(conn, status)

      # Step 2: If status was 202 (async), poll until complete; otherwise use initial response
      final_response =
        if status == 202 do
          # Get analysis ID from initial response for polling
          analysis_id = get_analysis_id(initial_response)
          assert analysis_id, "Could not extract analysis_id from async response"
          poll_until_complete(conn, analysis_id, token, workspace.id)
        else
          # Already complete in test mode - verify Golden structure directly
          initial_response
        end

      # GOLDEN RULE 1: Exactly 10 top-level keys (9 Golden CORE + extensions)
      actual_keys = Map.keys(final_response)

      assert length(actual_keys) == 10,
             "Expected exactly 10 keys (9 Golden CORE + extensions), got #{length(actual_keys)}: #{inspect(actual_keys)}"

      # GOLDEN RULE 2: Must contain all 9 Golden CORE keys plus extensions
      golden_keys_present = Enum.filter(@golden_keys, &Map.has_key?(final_response, &1))

      assert length(golden_keys_present) == 9,
             "Missing Golden CORE keys: #{inspect(@golden_keys -- golden_keys_present)}"

      assert Map.has_key?(final_response, "extensions"),
             "extensions key must always be present"

      # GOLDEN RULE 3: All keys are strings (not atoms)
      for key <- actual_keys do
        assert is_binary(key), "Key #{inspect(key)} is not a string"
      end

      # GOLDEN RULE 3b: Extensions structure validation
      assert %{"extensions" => extensions} = final_response
      assert is_map(extensions), "extensions must be a map"

      # All extension keys must be strings (if any)
      for key <- Map.keys(extensions) do
        assert is_binary(key), "Extension key #{inspect(key)} is not a string"
      end

      # GOLDEN RULE 4: Required meta structure
      assert %{"meta" => meta} = final_response
      assert is_map(meta), "meta must be a map"

      # meta.processing_time_ms is integer or nil
      case meta["processing_time_ms"] do
        nil -> :ok
        val when is_integer(val) -> :ok
        val -> flunk("processing_time_ms must be integer or nil, got: #{inspect(val)}")
      end

      # meta.vision exists and has required structure
      assert %{"vision" => vision} = meta
      assert is_map(vision), "meta.vision must be a map"
      required_vision_keys = ["status", "confidence", "provider", "duration_ms"]

      for vision_key <- required_vision_keys do
        assert Map.has_key?(vision, vision_key),
               "meta.vision missing required key: #{vision_key}"
      end

      # meta.warnings is array
      assert %{"warnings" => warnings} = meta
      assert is_list(warnings), "meta.warnings must be an array"

      # GOLDEN RULE 5: Required analysis structure
      assert %{"analysis" => analysis} = final_response
      assert is_map(analysis), "analysis must be a map"

      # GOLDEN RULE 6: Required analysis_traits structure
      assert %{"analysis_traits" => analysis_traits} = final_response
      assert is_map(analysis_traits), "analysis_traits must be a map"

      # GOLDEN RULE 7: Required platform_intelligence structure
      assert %{"platform_intelligence" => platform_intelligence} = final_response
      assert is_map(platform_intelligence), "platform_intelligence must be a map"

      # GOLDEN RULE 8: Required interpretation structure
      assert %{"interpretation" => interpretation} = final_response
      assert is_map(interpretation), "interpretation must be a map"

      # GOLDEN RULE 9: Required explanations structure
      assert %{"explanations" => explanations} = final_response
      assert is_map(explanations), "explanations must be a map"

      # GOLDEN RULE 10: Required counterfactuals arrays
      assert %{"counterfactuals" => counterfactuals} = final_response
      assert is_list(counterfactuals), "counterfactuals must be an array"

      assert %{"counterfactuals_all" => counterfactuals_all} = final_response
      assert is_list(counterfactuals_all), "counterfactuals_all must be an array"

      # GOLDEN RULE 11: debug_available is boolean
      assert %{"debug_available" => debug_available} = final_response
      assert is_boolean(debug_available), "debug_available must be a boolean"
    end

    test "async analysis meta.input_type is Golden-safe value only", %{
      conn: conn,
      user: user,
      workspace: workspace
    } do
      # Get JWT token for authentication
      {:ok, token, _claims} = Sparkline.Auth.Guardian.encode_and_sign(user)

      analysis_params = %{
        "content" => "Test content for async input_type Golden validation",
        "platform" => "x",
        "metadata" => %{"test" => "async_input_type_golden"}
      }

      # Step 1: Initiate async analysis
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post(~p"/api/v1/analyze_jwt", analysis_params)

      status = conn.status
      assert status in [200, 202], "Expected 200 or 202, got #{status}"
      initial_response = json_response(conn, status)
      analysis_id = get_analysis_id(initial_response)

      # Step 2: Get completed analysis (if async) or use initial response
      final_response =
        if status == 202 do
          poll_until_complete(conn, analysis_id, token, workspace.id)
        else
          initial_response
        end

      # STEP 4 VALIDATION: meta.input_type must be Golden-safe
      assert %{"meta" => %{"input_type" => input_type}} = final_response

      # Only "text" is Golden-proven (STEP_01_GOLDEN_CORE_SPEC.md:47)
      assert input_type == "text",
             "meta.input_type must be Golden-safe. Expected: 'text', Got: #{inspect(input_type)}"
    end

    test "async analysis meta.engine_version is Golden-compliant", %{
      conn: conn,
      user: user,
      workspace: workspace
    } do
      # Get JWT token for authentication
      {:ok, token, _claims} = Sparkline.Auth.Guardian.encode_and_sign(user)

      analysis_params = %{
        "content" => "Test content for async engine_version validation",
        "platform" => "x"
      }

      # Step 1: Initiate async analysis
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post(~p"/api/v1/analyze_jwt", analysis_params)

      status = conn.status
      assert status in [200, 202], "Expected 200 or 202, got #{status}"
      initial_response = json_response(conn, status)
      analysis_id = get_analysis_id(initial_response)

      # Step 2: Get completed analysis (if async) or use initial response
      final_response =
        if status == 202 do
          poll_until_complete(conn, analysis_id, token, workspace.id)
        else
          initial_response
        end

      # Golden engine version validation
      assert %{"meta" => %{"engine_version" => engine_version}} = final_response

      assert engine_version == "1.3.0",
             "meta.engine_version must be Golden-compliant. Expected: '1.3.0', Got: #{inspect(engine_version)}"
    end
  end

  # Helper to extract analysis ID from canonical response (Golden structure)
  # Handles both immediate completion (200) and async skeleton (202) responses
  defp get_analysis_id(response) when is_map(response) do
    # Primary path: analysis.id in canonical structure
    case get_in(response, ["analysis", "id"]) do
      nil ->
        # Fallback: meta.analysis_id
        case get_in(response, ["meta", "analysis_id"]) do
          nil ->
            # Last resort: check for id at various paths
            response["id"] || get_in(response, ["data", "id"])

          id ->
            id
        end

      id ->
        id
    end
  end

  # Helper function to poll until analysis is complete
  defp poll_until_complete(conn, analysis_id, token, workspace_id, max_attempts \\ 30) do
    poll_until_complete_recursive(conn, analysis_id, token, workspace_id, max_attempts, 0)
  end

  defp poll_until_complete_recursive(
         _conn,
         _analysis_id,
         _token,
         _workspace_id,
         max_attempts,
         attempt
       )
       when attempt >= max_attempts do
    flunk("Analysis did not complete within #{max_attempts} attempts")
  end

  defp poll_until_complete_recursive(
         conn,
         analysis_id,
         token,
         workspace_id,
         max_attempts,
         attempt
       ) do
    # Wait a bit before polling
    if attempt > 0, do: Process.sleep(500)

    # Get analysis status
    conn =
      conn
      |> recycle()
      |> put_req_header("authorization", "Bearer #{token}")
      |> put_req_header("x-workspace-id", workspace_id)
      |> get(~p"/api/v1/analyses/#{analysis_id}")

    response = json_response(conn, 200)

    case response["meta"]["status"] do
      "completed" ->
        response

      "failed" ->
        flunk("Analysis failed: #{inspect(response)}")

      _other_status ->
        poll_until_complete_recursive(
          conn,
          analysis_id,
          token,
          workspace_id,
          max_attempts,
          attempt + 1
        )
    end
  end
end
