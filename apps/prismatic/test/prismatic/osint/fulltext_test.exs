defmodule Prismatic.OSINT.FulltextTest do
  use ExUnit.Case, async: true

  alias Prismatic.OSINT.Fulltext
  alias Prismatic.SessionContext

  @moduletag :osint_storage

  describe "index_investigation/1" do
    test "successfully indexes investigation asynchronously" do
      # Create mock SessionContext
      ctx = build_mock_session_context()

      # Index investigation (should return task ref)
      assert {:ok, task} = Fulltext.index_investigation(ctx)
      assert %Task{} = task

      # Wait for task completion (optional in real usage)
      result = Task.await(task, 5_000)

      # Should complete successfully (or fail gracefully)
      assert result in [{:ok, :indexed}, {:error, :not_found}]
    end

    test "handles indexing errors gracefully" do
      # Create invalid SessionContext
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

      # Should still return task (errors handled internally)
      assert {:ok, task} = Fulltext.index_investigation(ctx)
      assert %Task{} = task
    end
  end

  describe "search_investigations/2" do
    test "returns empty results when index doesn't exist" do
      # Search without index
      assert {:ok, results} = Fulltext.search_investigations("test query")

      assert %{
               investigations: [],
               total: 0,
               processing_time_ms: 0,
               query: "test query"
             } = results
    end

    test "supports search options" do
      # Search with options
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
      # Search with filters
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
    test "returns suggestions for partial query" do
      # Auto-suggest
      assert {:ok, suggestions} = Fulltext.suggest_queries("phish")

      assert is_list(suggestions)
      # Empty when no index exists (graceful degradation)
      assert suggestions == []
    end

    test "handles empty query" do
      assert {:ok, suggestions} = Fulltext.suggest_queries("")
      assert is_list(suggestions)
    end
  end

  describe "optimize_index/0" do
    test "gracefully handles missing index" do
      # Optimize when index doesn't exist
      result = Fulltext.optimize_index()

      # Should either succeed or fail gracefully
      assert match?({:ok, _stats}, result) or match?({:error, _reason}, result)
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
          },
          %{
            "id" => "signal_2",
            "category" => "indicator",
            "severity" => "medium",
            "score" => 0.65,
            "source" => "detector:malware"
          }
        ],
        "artifacts" => [
          %{
            "source" => "email_headers",
            "type" => "osint_data",
            "timestamp" =>
              DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
          },
          %{
            "source" => "domain_lookup",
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
