defmodule PrismaticClaude.SessionContext.QueryEngineTest do
  use PrismaticClaude.DataCase, async: true

  alias PrismaticClaude.SessionContext.{Metadata, QueryEngine}
  alias PrismaticClaude.SessionContext.QueryEngine.Query

  setup do
    # Create test sessions
    sessions = [
      create_session(%{
        agent: "ARCHER SUPREME",
        mission: "PLAT-104",
        status: "complete",
        tags: ["security", "ci/cd"],
        files_modified: [".gitlab-ci.yml", "mix.exs"],
        files_created: ["new_file.ex"]
      }),
      create_session(%{
        agent: "ARCHER SUPREME",
        mission: "PLAT-105",
        status: "complete",
        tags: ["storage", "compression"],
        files_modified: ["lib/storage.ex"]
      }),
      create_session(%{
        agent: "CODE SPECIALIST",
        mission: "Bug Fix",
        status: "in_progress",
        tags: ["bugfix"],
        files_modified: ["lib/bug.ex"]
      })
    ]

    %{sessions: sessions}
  end

  describe "find_by_agent/1" do
    test "finds sessions by agent", %{sessions: _sessions} do
      results = QueryEngine.find_by_agent("ARCHER SUPREME")

      assert length(results) == 2
      assert Enum.all?(results, &(&1.agent == "ARCHER SUPREME"))
    end

    test "returns empty list for unknown agent" do
      results = QueryEngine.find_by_agent("UNKNOWN AGENT")

      assert results == []
    end
  end

  describe "find_by_date_range/2" do
    test "finds sessions within date range" do
      today = Date.utc_today()
      yesterday = Date.add(today, -1)
      tomorrow = Date.add(today, 1)

      results = QueryEngine.find_by_date_range(yesterday, tomorrow)

      assert length(results) >= 3
    end

    test "returns empty for future date range" do
      future_start = Date.add(Date.utc_today(), 10)
      future_end = Date.add(Date.utc_today(), 20)

      results = QueryEngine.find_by_date_range(future_start, future_end)

      assert results == []
    end
  end

  describe "find_by_tag/1" do
    test "finds sessions by tag" do
      results = QueryEngine.find_by_tag("security")

      assert length(results) == 1
      assert hd(results).tags == ["security", "ci/cd"]
    end

    test "returns empty for non-existent tag" do
      results = QueryEngine.find_by_tag("nonexistent")

      assert results == []
    end
  end

  describe "find_by_file_changed/1" do
    test "finds sessions that modified file" do
      results = QueryEngine.find_by_file_changed(".gitlab-ci.yml")

      assert length(results) == 1
      assert ".gitlab-ci.yml" in hd(results).files_modified
    end

    test "finds sessions that created file" do
      results = QueryEngine.find_by_file_changed("new_file.ex")

      assert length(results) == 1
      assert "new_file.ex" in hd(results).files_created
    end

    test "returns empty for unchanged file" do
      results = QueryEngine.find_by_file_changed("never_changed.ex")

      assert results == []
    end
  end

  describe "aggregate_stats/0" do
    test "aggregates session statistics", %{sessions: _sessions} do
      stats = QueryEngine.aggregate_stats()

      assert stats.total_sessions == 3
      assert stats.by_agent["ARCHER SUPREME"] == 2
      assert stats.by_agent["CODE SPECIALIST"] == 1
      assert stats.by_status["complete"] == 2
      assert stats.by_status["in_progress"] == 1
      assert is_list(stats.most_changed_files)
    end
  end

  describe "Query builder" do
    test "where_tag/2 filters by tag" do
      results =
        Query.new()
        |> Query.where_tag("security")
        |> Query.execute()

      assert length(results) == 1
      assert "security" in hd(results).tags
    end

    test "where_agent/2 filters by agent" do
      results =
        Query.new()
        |> Query.where_agent("ARCHER SUPREME")
        |> Query.execute()

      assert length(results) == 2
      assert Enum.all?(results, &(&1.agent == "ARCHER SUPREME"))
    end

    test "where_status/2 filters by status" do
      results =
        Query.new()
        |> Query.where_status("complete")
        |> Query.execute()

      assert length(results) == 2
      assert Enum.all?(results, &(&1.status == "complete"))
    end

    test "where_file_changed/2 filters by file" do
      results =
        Query.new()
        |> Query.where_file_changed(".gitlab-ci.yml")
        |> Query.execute()

      assert length(results) == 1
    end

    test "where_date_range/3 filters by date range" do
      today = Date.utc_today()
      yesterday = Date.add(today, -1)
      tomorrow = Date.add(today, 1)

      results =
        Query.new()
        |> Query.where_date_range(yesterday, tomorrow)
        |> Query.execute()

      assert length(results) >= 3
    end

    test "order_by/3 sets ordering" do
      results =
        Query.new()
        |> Query.order_by(:created_at, :desc)
        |> Query.execute()

      # Verify descending order
      dates = Enum.map(results, & &1.created_at)

      assert dates == Enum.sort(dates, {:desc, DateTime})
    end

    test "limit/2 limits results" do
      results =
        Query.new()
        |> Query.limit(2)
        |> Query.execute()

      assert length(results) == 2
    end

    test "offset/2 skips results" do
      all_results =
        Query.new()
        |> Query.order_by(:created_at, :desc)
        |> Query.execute()

      offset_results =
        Query.new()
        |> Query.order_by(:created_at, :desc)
        |> Query.offset(1)
        |> Query.execute()

      assert length(offset_results) == length(all_results) - 1
      assert hd(offset_results).id == Enum.at(all_results, 1).id
    end

    test "chains multiple filters" do
      results =
        Query.new()
        |> Query.where_agent("ARCHER SUPREME")
        |> Query.where_status("complete")
        |> Query.where_tag("security")
        |> Query.execute()

      assert length(results) == 1
      assert hd(results).agent == "ARCHER SUPREME"
      assert hd(results).status == "complete"
      assert "security" in hd(results).tags
    end

    test "count/1 counts results" do
      count =
        Query.new()
        |> Query.where_agent("ARCHER SUPREME")
        |> Query.count()

      assert count == 2
    end

    test "exists?/1 checks if results exist" do
      exists =
        Query.new()
        |> Query.where_agent("ARCHER SUPREME")
        |> Query.exists?()

      assert exists == true

      not_exists =
        Query.new()
        |> Query.where_agent("NONEXISTENT")
        |> Query.exists?()

      assert not_exists == false
    end
  end

  describe "SQL-like query/2" do
    test "simple SELECT * FROM sessions" do
      results = QueryEngine.query("SELECT * FROM sessions")

      assert length(results) == 3
    end

    test "SELECT with WHERE clause" do
      results = QueryEngine.query("SELECT * FROM sessions WHERE agent = 'ARCHER SUPREME'")

      assert length(results) == 2
      assert Enum.all?(results, &(&1.agent == "ARCHER SUPREME"))
    end

    test "SELECT with ORDER BY" do
      results = QueryEngine.query("SELECT * FROM sessions ORDER BY created_at DESC")

      dates = Enum.map(results, & &1.created_at)
      assert dates == Enum.sort(dates, {:desc, DateTime})
    end

    test "SELECT with LIMIT" do
      results = QueryEngine.query("SELECT * FROM sessions LIMIT 2")

      assert length(results) == 2
    end

    test "SELECT with WHERE, ORDER BY, and LIMIT combined" do
      results =
        QueryEngine.query(
          "SELECT * FROM sessions WHERE status = 'complete' ORDER BY created_at DESC LIMIT 1"
        )

      assert length(results) == 1
      assert hd(results).status == "complete"
    end

    test "returns error for invalid syntax" do
      result = QueryEngine.query("INVALID QUERY")

      assert {:error, _reason} = result
    end

    test "returns error for unsupported table" do
      result = QueryEngine.query("SELECT * FROM unknown_table")

      assert {:error, {:unsupported_table, "unknown_table"}} = result
    end
  end

  describe "find_quality_failures/1" do
    test "finds sessions with quality failures" do
      # Create session with quality metrics
      create_session(%{
        agent: "TEST",
        mission: "Quality Test",
        status: "complete",
        quality_metrics: %{
          "credo_violations" => 5,
          "warnings" => 2
        }
      })

      results = QueryEngine.find_quality_failures(days: 30)

      assert length(results) > 0

      failed_session = Enum.find(results, &(&1.agent == "TEST"))
      assert failed_session.quality_metrics["credo_violations"] == 5
    end

    test "excludes sessions without quality failures" do
      # Create session with clean quality metrics
      create_session(%{
        agent: "CLEAN",
        mission: "Clean Test",
        status: "complete",
        quality_metrics: %{
          "credo_violations" => 0,
          "warnings" => 0
        }
      })

      results = QueryEngine.find_quality_failures(days: 30)

      clean_session = Enum.find(results, &(&1.agent == "CLEAN"))
      assert is_nil(clean_session)
    end

    test "respects days parameter" do
      # Create old session with failures
      create_session(%{
        agent: "OLD",
        mission: "Old Test",
        status: "complete",
        quality_metrics: %{"credo_violations" => 3},
        created_at: DateTime.add(DateTime.utc_now(), -60 * 24 * 3600, :second)
      })

      results = QueryEngine.find_quality_failures(days: 30)

      old_session = Enum.find(results, &(&1.agent == "OLD"))
      assert is_nil(old_session)
    end
  end

  # === Test Helpers ===

  defp create_session(attrs) do
    default_attrs = %{
      agent: "TEST AGENT",
      mission: "Test Mission",
      status: "complete",
      tags: [],
      files_created: [],
      files_modified: [],
      files_deleted: [],
      tickets_created: [],
      tickets_completed: [],
      quality_metrics: nil,
      git_commits: [],
      created_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now()
    }

    attrs = Map.merge(default_attrs, Map.new(attrs))

    %Metadata{}
    |> Metadata.changeset(attrs)
    |> PrismaticClaude.Repo.insert!()
  end
end
