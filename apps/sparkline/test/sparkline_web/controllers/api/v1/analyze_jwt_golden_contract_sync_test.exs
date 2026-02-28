defmodule SparklineWeb.Api.V1.AnalyzeJwtGoldenContractSyncTest do
  @moduledoc """
  STEP 5: JWT Golden Contract Sync Tests

  Tests Golden CORE shape compliance for POST /api/v1/analyze_jwt?wait=true
  Validates exactly 9 Golden fields with proper structure and types.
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
    workspace = workspace_fixture(user, %{name: "Golden Test WS", slug: "test-ws-#{timestamp}"})

    # Ensure workspace membership
    case Sparkline.Workspace.get_membership(user, workspace) do
      nil -> Sparkline.Workspace.create_membership(workspace, user, "owner")
      _membership -> :ok
    end

    # Create API key
    {:ok, api_key, _raw_key} =
      Auth.create_api_key(workspace.id, %{
        "name" => "Golden Test Key",
        "description" => "Test API key for Golden contract validation",
        "created_by_id" => user.id,
        "permissions" => ["sparkline.analyze"]
      })

    # Skip credit allocation - test Golden shape regardless of credit status

    %{user: user, workspace: workspace, api_key: api_key}
  end

  describe "POST /api/v1/analyze_jwt?wait=true - Golden CORE Shape" do
    test "returns exactly 9 Golden CORE fields with proper structure", %{
      conn: conn,
      user: user,
      workspace: workspace
    } do
      # Get JWT token for authentication
      {:ok, token, _claims} = Sparkline.Auth.Guardian.encode_and_sign(user)

      analysis_params = %{
        "content" => "Test content for Golden contract validation",
        "platform" => "x",
        "metadata" => %{"test" => "golden_contract"}
      }

      # Make sync request with wait=true
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post(~p"/api/v1/analyze_jwt?wait=true", analysis_params)

      response = json_response(conn, 200)

      # GOLDEN RULE 1: Exactly 10 top-level keys (9 Golden CORE + extensions)
      actual_keys = Map.keys(response)

      assert length(actual_keys) == 10,
             "Expected exactly 10 keys (9 Golden CORE + extensions), got #{length(actual_keys)}: #{inspect(actual_keys)}"

      # GOLDEN RULE 2: Must contain all 9 Golden CORE keys plus extensions
      golden_keys_present = Enum.filter(@golden_keys, &Map.has_key?(response, &1))

      assert length(golden_keys_present) == 9,
             "Missing Golden CORE keys: #{inspect(@golden_keys -- golden_keys_present)}"

      assert Map.has_key?(response, "extensions"),
             "extensions key must always be present"

      # GOLDEN RULE 3: All keys are strings (not atoms)
      for key <- actual_keys do
        assert is_binary(key), "Key #{inspect(key)} is not a string"
      end

      # GOLDEN RULE 3b: Extensions structure validation
      assert %{"extensions" => extensions} = response
      assert is_map(extensions), "extensions must be a map"

      # All extension keys must be strings (if any)
      for key <- Map.keys(extensions) do
        assert is_binary(key), "Extension key #{inspect(key)} is not a string"
      end

      # GOLDEN RULE 4: Required meta structure
      assert %{"meta" => meta} = response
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
      assert %{"analysis" => analysis} = response
      assert is_map(analysis), "analysis must be a map"

      # GOLDEN RULE 6: Required analysis_traits structure
      assert %{"analysis_traits" => analysis_traits} = response
      assert is_map(analysis_traits), "analysis_traits must be a map"

      # GOLDEN RULE 7: Required platform_intelligence structure
      assert %{"platform_intelligence" => platform_intelligence} = response
      assert is_map(platform_intelligence), "platform_intelligence must be a map"

      # GOLDEN RULE 8: Required interpretation structure
      assert %{"interpretation" => interpretation} = response
      assert is_map(interpretation), "interpretation must be a map"

      # GOLDEN RULE 9: Required explanations structure
      assert %{"explanations" => explanations} = response
      assert is_map(explanations), "explanations must be a map"

      # GOLDEN RULE 10: Required counterfactuals arrays
      assert %{"counterfactuals" => counterfactuals} = response
      assert is_list(counterfactuals), "counterfactuals must be an array"

      assert %{"counterfactuals_all" => counterfactuals_all} = response
      assert is_list(counterfactuals_all), "counterfactuals_all must be an array"

      # GOLDEN RULE 11: debug_available is boolean
      assert %{"debug_available" => debug_available} = response
      assert is_boolean(debug_available), "debug_available must be a boolean"
    end

    test "meta.input_type is Golden-safe value only", %{
      conn: conn,
      user: user,
      workspace: workspace
    } do
      # Get JWT token for authentication
      {:ok, token, _claims} = Sparkline.Auth.Guardian.encode_and_sign(user)

      analysis_params = %{
        "content" => "Test content for input_type Golden validation",
        "platform" => "x",
        "metadata" => %{"test" => "input_type_golden"}
      }

      # Make sync request
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post(~p"/api/v1/analyze_jwt?wait=true", analysis_params)

      response = json_response(conn, 200)

      # STEP 4 VALIDATION: meta.input_type must be Golden-safe
      assert %{"meta" => %{"input_type" => input_type}} = response

      # Only "text" is Golden-proven (STEP_01_GOLDEN_CORE_SPEC.md:47)
      assert input_type == "text",
             "meta.input_type must be Golden-safe. Expected: 'text', Got: #{inspect(input_type)}"
    end

    test "meta.engine_version is Golden-compliant", %{
      conn: conn,
      user: user,
      workspace: workspace
    } do
      # Get JWT token for authentication
      {:ok, token, _claims} = Sparkline.Auth.Guardian.encode_and_sign(user)

      analysis_params = %{
        "content" => "Test content for engine_version validation",
        "platform" => "x"
      }

      # Make sync request
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post(~p"/api/v1/analyze_jwt?wait=true", analysis_params)

      response = json_response(conn, 200)

      # Golden engine version validation
      assert %{"meta" => %{"engine_version" => engine_version}} = response

      assert engine_version == "1.3.0",
             "meta.engine_version must be Golden-compliant. Expected: '1.3.0', Got: #{inspect(engine_version)}"
    end
  end
end
