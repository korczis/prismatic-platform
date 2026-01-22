defmodule SparklineWeb.Api.V1.AnalyzeJwtSyncAsyncEquivalenceTest do
  @moduledoc """
  STEP 5: JWT Sync vs Async Equivalence Tests

  Tests that sync and async JWT endpoints produce equivalent Golden CORE structures.
  Compares ONLY Golden CORE subset, ignoring expected differences like timestamps.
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

  # Fields that are expected to differ between sync and async
  @expected_differences [
    # Different execution times
    ["meta", "timestamp"],
    # Different request IDs
    ["meta", "request_id"],
    # Different processing times
    ["meta", "processing_time_ms"]
  ]

  setup %{test: test_name} do
    # Setup user and workspace
    timestamp = :os.system_time(:millisecond)
    unique_id = "#{test_name}-#{timestamp}"
    user = user_fixture(%{email: "test-#{unique_id}@example.com"})
    workspace = workspace_fixture(user, %{name: "Sync Async WS", slug: "test-ws-#{timestamp}"})

    # Ensure workspace membership
    case Sparkline.Workspace.get_membership(user, workspace) do
      nil -> Sparkline.Workspace.create_membership(workspace, user, "owner")
      _membership -> :ok
    end

    # Create API key
    {:ok, api_key, _raw_key} =
      Auth.create_api_key(workspace.id, %{
        "name" => "Sync Async Test Key",
        "description" => "Test API key for sync/async equivalence validation",
        "created_by_id" => user.id,
        "permissions" => ["sparkline.analyze"]
      })

    # Skip credit allocation - test Golden shape regardless of credit status

    %{user: user, workspace: workspace, api_key: api_key}
  end

  describe "Sync vs Async Equivalence - Golden CORE" do
    test "sync and async produce equivalent Golden CORE structures", %{
      conn: conn,
      user: user,
      workspace: workspace
    } do
      # Get JWT token for authentication
      {:ok, token, _claims} = Sparkline.Auth.Guardian.encode_and_sign(user)

      # Use identical content for both requests
      analysis_params = %{
        "content" => "Identical test content for sync vs async equivalence validation",
        "platform" => "x",
        "metadata" => %{"test" => "sync_async_equivalence", "deterministic" => "true"}
      }

      # Step 1: Get sync response
      sync_conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post(~p"/api/v1/analyze_jwt?wait=true", analysis_params)

      sync_response = json_response(sync_conn, 200)

      # Step 2: Get async response
      async_conn =
        conn
        |> recycle()
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post(~p"/api/v1/analyze_jwt", analysis_params)

      async_status = async_conn.status
      assert async_status in [200, 202], "Expected 200 or 202, got #{async_status}"
      async_initial_response = json_response(async_conn, async_status)
      analysis_id = get_analysis_id(async_initial_response)

      # Poll until async analysis completes (if async) or use initial response
      async_response =
        if async_status == 202 do
          poll_until_complete(conn, analysis_id, token, workspace.id)
        else
          async_initial_response
        end

      # Step 3: Normalize responses for comparison
      normalized_sync = normalize_for_comparison(sync_response)
      normalized_async = normalize_for_comparison(async_response)

      # EQUIVALENCE RULE 1: Both responses have exactly 10 keys (9 Golden CORE + extensions)
      sync_keys = Map.keys(sync_response)
      async_keys = Map.keys(async_response)

      assert length(sync_keys) == 10,
             "Sync response must have 10 keys (9 Golden CORE + extensions), got: #{inspect(sync_keys)}"

      assert length(async_keys) == 10,
             "Async response must have 10 keys (9 Golden CORE + extensions), got: #{inspect(async_keys)}"

      assert MapSet.equal?(MapSet.new(sync_keys), MapSet.new(async_keys)),
             "Sync and async key sets must be identical"

      # Both must have extensions key as a map
      assert Map.has_key?(sync_response, "extensions") and is_map(sync_response["extensions"]),
             "Sync response must have extensions as a map"

      assert Map.has_key?(async_response, "extensions") and is_map(async_response["extensions"]),
             "Async response must have extensions as a map"

      # EQUIVALENCE RULE 2: Golden CORE structures are equivalent (ignoring expected differences)
      assert_golden_core_equivalence(normalized_sync, normalized_async, [])

      # EQUIVALENCE RULE 3: meta.input_type must be identical
      assert sync_response["meta"]["input_type"] == async_response["meta"]["input_type"],
             "meta.input_type must be identical between sync and async"

      # EQUIVALENCE RULE 4: meta.engine_version must be identical
      assert sync_response["meta"]["engine_version"] == async_response["meta"]["engine_version"],
             "meta.engine_version must be identical between sync and async"

      # EQUIVALENCE RULE 5: Core analysis fields must be equivalent
      assert normalized_sync["analysis"] == normalized_async["analysis"],
             "analysis field must be equivalent between sync and async"

      assert normalized_sync["analysis_traits"] == normalized_async["analysis_traits"],
             "analysis_traits field must be equivalent between sync and async"

      assert normalized_sync["platform_intelligence"] == normalized_async["platform_intelligence"],
             "platform_intelligence field must be equivalent between sync and async"
    end

    test "deterministic fields are identical between sync and async", %{
      conn: conn,
      user: user,
      workspace: workspace
    } do
      # Get JWT token for authentication
      {:ok, token, _claims} = Sparkline.Auth.Guardian.encode_and_sign(user)

      # Use deterministic content
      analysis_params = %{
        "content" => "Deterministic test content",
        "platform" => "x",
        "metadata" => %{"deterministic" => "true"}
      }

      # Get sync response
      sync_conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post(~p"/api/v1/analyze_jwt?wait=true", analysis_params)

      sync_response = json_response(sync_conn, 200)

      # Get async response
      async_conn =
        conn
        |> recycle()
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post(~p"/api/v1/analyze_jwt", analysis_params)

      async_status = async_conn.status
      assert async_status in [200, 202], "Expected 200 or 202, got #{async_status}"
      async_initial_response = json_response(async_conn, async_status)
      analysis_id = get_analysis_id(async_initial_response)

      async_response =
        if async_status == 202 do
          poll_until_complete(conn, analysis_id, token, workspace.id)
        else
          async_initial_response
        end

      # DETERMINISTIC RULE 1: meta.deterministic should be true
      assert sync_response["meta"]["deterministic"] == true
      assert async_response["meta"]["deterministic"] == true

      # DETERMINISTIC RULE 2: explanations structure should be identical
      assert sync_response["explanations"] == async_response["explanations"],
             "explanations must be identical for deterministic content"

      # DETERMINISTIC RULE 3: counterfactuals should be identical
      assert sync_response["counterfactuals"] == async_response["counterfactuals"],
             "counterfactuals must be identical for deterministic content"

      assert sync_response["counterfactuals_all"] == async_response["counterfactuals_all"],
             "counterfactuals_all must be identical for deterministic content"
    end
  end

  # Helper function to normalize responses for comparison
  defp normalize_for_comparison(response) do
    # Remove expected differences for comparison
    response
    |> remove_expected_differences(@expected_differences)
  end

  # Remove expected differences from response
  defp remove_expected_differences(data, []), do: data

  defp remove_expected_differences(data, [path | rest]) do
    data
    |> remove_path(path)
    |> remove_expected_differences(rest)
  end

  # Remove a nested path from a map
  defp remove_path(data, [key]), do: Map.delete(data, key)

  defp remove_path(data, [key | rest]) when is_map(data) do
    case Map.get(data, key) do
      nil -> data
      nested -> Map.put(data, key, remove_path(nested, rest))
    end
  end

  defp remove_path(data, _path), do: data

  # Assert equivalence of Golden CORE structures
  defp assert_golden_core_equivalence(sync_data, async_data, path) do
    case {sync_data, async_data} do
      {data, data} ->
        # Identical data - perfect
        :ok

      {sync_map, async_map} when is_map(sync_map) and is_map(async_map) ->
        # Compare map keys
        sync_keys = Map.keys(sync_map) |> MapSet.new()
        async_keys = Map.keys(async_map) |> MapSet.new()

        assert MapSet.equal?(sync_keys, async_keys),
               "Key mismatch at path #{inspect(path)}: sync=#{inspect(sync_keys)}, async=#{inspect(async_keys)}"

        # Recursively compare values
        for key <- MapSet.to_list(sync_keys) do
          assert_golden_core_equivalence(
            Map.get(sync_map, key),
            Map.get(async_map, key),
            path ++ [key]
          )
        end

      {sync_list, async_list} when is_list(sync_list) and is_list(async_list) ->
        # Compare list lengths
        assert length(sync_list) == length(async_list),
               "List length mismatch at path #{inspect(path)}: sync=#{length(sync_list)}, async=#{length(async_list)}"

        # Compare list elements
        Enum.zip(sync_list, async_list)
        |> Enum.with_index()
        |> Enum.each(fn {{sync_item, async_item}, index} ->
          assert_golden_core_equivalence(sync_item, async_item, path ++ [index])
        end)

      {sync_val, async_val} ->
        # Direct value comparison
        assert sync_val == async_val,
               "Value mismatch at path #{inspect(path)}: sync=#{inspect(sync_val)}, async=#{inspect(async_val)}"
    end
  end

  # Helper to extract analysis ID from canonical response (Golden structure)
  defp get_analysis_id(response) when is_map(response) do
    case get_in(response, ["analysis", "id"]) do
      nil ->
        case get_in(response, ["meta", "analysis_id"]) do
          nil -> response["id"] || get_in(response, ["data", "id"])
          id -> id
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
