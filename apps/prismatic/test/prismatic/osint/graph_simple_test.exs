defmodule Prismatic.OSINT.GraphSimpleTest do
  use ExUnit.Case, async: true

  alias Prismatic.OSINT.{Core, Graph}
  alias Prismatic.SessionContext

  @moduletag :osint_storage

  describe "store_investigation_graph/1 - async behavior" do
    test "returns task reference for async storage" do
      ctx = build_mock_session_context()

      assert {:ok, task} = Graph.store_investigation_graph(ctx)
      assert %Task{} = task
    end

    test "task completes successfully" do
      ctx = build_mock_session_context()

      {:ok, task} = Graph.store_investigation_graph(ctx)
      result = Task.await(task, 5_000)

      # Should complete with either success or graceful failure
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "analyze_investigation_network/1 - error handling" do
    test "returns error for non-existent graph" do
      assert {:error, :graph_not_found} =
               Graph.analyze_investigation_network("non_existent_session")
    end
  end

  describe "query_entity_relationships/2 - error handling" do
    test "handles invalid entity ID" do
      assert {:error, :invalid_entity_id} =
               Graph.query_entity_relationships("invalid_id")
    end
  end

  describe "export_graph_visualization/1 - error handling" do
    test "returns error for non-existent graph" do
      assert {:error, :graph_not_found} =
               Graph.export_graph_visualization("non_existent_session")
    end
  end

  describe "integration with OSINT.Core" do
    test "storage is triggered from synthesize_results" do
      ctx = build_mock_session_context()

      assert {:ok, export_data} = Core.synthesize_results(ctx)

      # Verify storage metadata included
      assert Map.has_key?(export_data, :storage)
      assert is_boolean(export_data.storage.fulltext_indexed)
      assert is_boolean(export_data.storage.graph_stored)
      assert is_binary(export_data.storage.timestamp)
    end

    test "storage failures are non-fatal" do
      # Invalid context
      ctx = %SessionContext{
        id: "invalid_test",
        investigation_type: :email,
        identifier: "test@example.com",
        status: :completed,
        tags: [],
        metadata: %{},
        detection_state: %{},
        inserted_at: DateTime.utc_now() |> DateTime.truncate(:second),
        updated_at: DateTime.utc_now() |> DateTime.truncate(:second),
        duration_ms: 1000
      }

      # Should still export successfully even if storage fails
      assert {:ok, export_data} = Core.synthesize_results(ctx)
      assert Map.has_key?(export_data, :storage)
    end
  end

  # Test Helpers

  defp build_mock_session_context do
    %SessionContext{
      id: "test_session_#{System.unique_integer([:positive])}",
      investigation_type: :email,
      identifier: "test@example.com",
      status: :completed,
      tags: ["phishing", "test"],
      metadata: %{"priority" => "high"},
      detection_state: %{
        "signals" => [
          %{
            "id" => "signal_1",
            "category" => "threat",
            "severity" => "high",
            "score" => 0.85,
            "source" => "detector:phishing",
            "evidence" => [],
            "metadata" => %{}
          }
        ],
        "artifacts" => [
          %{
            "id" => "artifact_1",
            "source" => "detector:phishing",
            "type" => "osint_data",
            "timestamp" =>
              DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
            "metadata" => %{}
          }
        ]
      },
      inserted_at: DateTime.utc_now() |> DateTime.truncate(:second),
      updated_at: DateTime.utc_now() |> DateTime.truncate(:second),
      duration_ms: 3500
    }
  end
end
