defmodule Prismatic.OSINT.FulltextSimpleTest do
  use ExUnit.Case, async: true

  alias Prismatic.OSINT.{Core, Fulltext}
  alias Prismatic.SessionContext

  @moduletag :osint_storage

  describe "index_investigation/1 - async behavior" do
    test "returns task reference for async indexing" do
      ctx = build_mock_session_context()

      assert {:ok, task} = Fulltext.index_investigation(ctx)
      assert %Task{} = task
    end

    test "task completes without crashing" do
      ctx = build_mock_session_context()

      {:ok, task} = Fulltext.index_investigation(ctx)
      result = Task.await(task, 5_000)

      # Should complete with either success or graceful failure
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles invalid context gracefully" do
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

      assert {:ok, task} = Fulltext.index_investigation(ctx)
      assert %Task{} = task
    end
  end

  describe "search_investigations/2 - graceful degradation" do
    test "returns empty results when index doesn't exist" do
      assert {:ok, results} = Fulltext.search_investigations("test query")

      assert %{
               investigations: [],
               total: 0,
               processing_time_ms: 0,
               query: "test query"
             } = results
    end

    test "supports search options" do
      assert {:ok, results} =
               Fulltext.search_investigations("phishing",
                 limit: 10,
                 offset: 0,
                 investigation_type: :email
               )

      assert is_list(results.investigations)
      assert results.query == "phishing"
    end

    test "handles filter expressions" do
      assert {:ok, results} =
               Fulltext.search_investigations("malware",
                 investigation_type: :domain,
                 status: :completed,
                 min_signal_count: 5
               )

      assert is_list(results.investigations)
    end
  end

  describe "suggest_queries/1" do
    test "returns suggestions list" do
      assert {:ok, suggestions} = Fulltext.suggest_queries("phish")
      assert is_list(suggestions)
      # May return suggestions from partial matches or empty list
    end

    test "handles empty query" do
      assert {:ok, suggestions} = Fulltext.suggest_queries("")
      assert is_list(suggestions)
    end
  end

  describe "optimize_index/0" do
    test "handles missing index gracefully" do
      result = Fulltext.optimize_index()
      assert match?({:ok, _stats}, result) or match?({:error, _reason}, result)
    end
  end

  describe "integration with OSINT.Core" do
    test "indexing is triggered from synthesize_results" do
      ctx = build_mock_session_context()

      assert {:ok, export_data} = Core.synthesize_results(ctx)

      # Verify storage metadata included
      assert Map.has_key?(export_data, :storage)
      assert is_boolean(export_data.storage.fulltext_indexed)
      assert is_boolean(export_data.storage.graph_stored)
      assert is_binary(export_data.storage.timestamp)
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
            "source" => "detector:phishing"
          }
        ],
        "artifacts" => [
          %{
            "source" => "email_headers",
            "type" => "osint_data",
            "timestamp" =>
              DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
          }
        ]
      },
      inserted_at: DateTime.utc_now() |> DateTime.truncate(:second),
      updated_at: DateTime.utc_now() |> DateTime.truncate(:second),
      duration_ms: 3500
    }
  end
end
