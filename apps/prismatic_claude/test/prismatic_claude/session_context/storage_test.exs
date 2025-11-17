defmodule PrismaticClaude.SessionContext.StorageTest do
  @moduledoc """
  Tests for SessionContext.Storage module.

  Implements PLAT-103: Storage Infrastructure Setup (Phase 1)
  """
  use PrismaticIrPvm.DataCase, async: true

  alias PrismaticClaude.SessionContext.Storage
  alias PrismaticIrPvm.Schemas.SessionMetadata

  @session_attrs %{
    session_date: ~D[2025-11-17],
    original_file_path: ".claude/session-context/2025-11-17-test-session.md",
    compression_level: 1,
    tags: ["test", "osint"],
    quality_score: 95,
    metadata: %{"agent" => "test-agent"}
  }

  describe "create_session/1" do
    test "creates a session with valid attributes" do
      assert {:ok, session} = Storage.create_session(@session_attrs)

      assert session.session_date == ~D[2025-11-17]
      assert session.original_file_path == ".claude/session-context/2025-11-17-test-session.md"
      assert session.compression_level == 1
      assert session.tags == ["test", "osint"]
      assert session.quality_score == 95
      assert session.metadata == %{"agent" => "test-agent"}
    end

    test "returns error with invalid attributes" do
      attrs = Map.delete(@session_attrs, :session_date)

      assert {:error, changeset} = Storage.create_session(attrs)
      refute changeset.valid?
    end
  end

  describe "get_session/1" do
    test "retrieves a session by id" do
      {:ok, created_session} = Storage.create_session(@session_attrs)

      assert fetched_session = Storage.get_session(created_session.id)
      assert fetched_session.id == created_session.id
      assert fetched_session.session_date == created_session.session_date
    end

    test "returns nil for non-existent id" do
      assert Storage.get_session(Ecto.UUID.generate()) == nil
    end
  end

  describe "get_session_by_path/1" do
    test "retrieves a session by original file path" do
      {:ok, created_session} = Storage.create_session(@session_attrs)

      assert fetched_session =
               Storage.get_session_by_path(".claude/session-context/2025-11-17-test-session.md")

      assert fetched_session.id == created_session.id
    end

    test "returns nil for non-existent path" do
      assert Storage.get_session_by_path("non-existent-path.md") == nil
    end
  end

  describe "update_session/2" do
    test "updates session attributes" do
      {:ok, session} = Storage.create_session(@session_attrs)

      assert {:ok, updated_session} =
               Storage.update_session(session, %{quality_score: 85, tags: ["updated"]})

      assert updated_session.quality_score == 85
      assert updated_session.tags == ["updated"]
    end

    test "returns error with invalid attributes" do
      {:ok, session} = Storage.create_session(@session_attrs)

      assert {:error, changeset} = Storage.update_session(session, %{compression_level: 10})
      refute changeset.valid?
    end
  end

  describe "delete_session/1" do
    test "deletes a session" do
      {:ok, session} = Storage.create_session(@session_attrs)

      assert {:ok, deleted_session} = Storage.delete_session(session)
      assert deleted_session.id == session.id

      # Verify it's actually deleted
      assert Storage.get_session(session.id) == nil
    end
  end

  describe "list_sessions/1" do
    setup do
      # Create multiple sessions
      for i <- 1..5 do
        Storage.create_session(%{
          session_date: Date.add(~D[2025-11-17], -i),
          original_file_path: ".claude/session-context/2025-11-#{17 - i}-session-#{i}.md",
          compression_level: 1,
          tags: ["test-#{i}"],
          quality_score: 90 + i
        })
      end

      :ok
    end

    test "lists all sessions with default limit" do
      sessions = Storage.list_sessions()

      assert length(sessions) == 5
      # Should be ordered by session_date desc
      assert hd(sessions).session_date == ~D[2025-11-17]
    end

    test "respects limit option" do
      sessions = Storage.list_sessions(limit: 2)

      assert length(sessions) == 2
    end

    test "respects order_by option" do
      sessions = Storage.list_sessions(order_by: [asc: :quality_score])

      # Should be ordered by quality_score ascending (91, 92, 93, 94, 95)
      assert hd(sessions).quality_score == 91
    end
  end

  describe "list_sessions_by_date_range/2" do
    setup do
      # Create sessions across multiple dates
      for i <- 1..10 do
        Storage.create_session(%{
          session_date: Date.add(~D[2025-11-01], i - 1),
          original_file_path: ".claude/session-context/2025-11-0#{rem(i, 10)}-session-#{i}.md",
          compression_level: 1
        })
      end

      :ok
    end

    test "returns sessions within date range" do
      sessions = Storage.list_sessions_by_date_range(~D[2025-11-03], ~D[2025-11-07])

      assert length(sessions) == 5

      Enum.each(sessions, fn session ->
        assert Date.compare(session.session_date, ~D[2025-11-03]) in [:eq, :gt]
        assert Date.compare(session.session_date, ~D[2025-11-07]) in [:eq, :lt]
      end)
    end

    test "returns empty list for date range with no sessions" do
      sessions = Storage.list_sessions_by_date_range(~D[2025-12-01], ~D[2025-12-31])

      assert sessions == []
    end
  end

  describe "list_sessions_by_level/1" do
    setup do
      # Create sessions at different levels
      for level <- 1..4 do
        Storage.create_session(%{
          session_date: ~D[2025-11-17],
          original_file_path: ".claude/session-context/level-#{level}.md",
          compression_level: level
        })
      end

      :ok
    end

    test "returns sessions at specified level" do
      for level <- 1..4 do
        sessions = Storage.list_sessions_by_level(level)

        assert length(sessions) == 1
        assert hd(sessions).compression_level == level
      end
    end
  end

  describe "list_sessions_by_tags/1" do
    setup do
      Storage.create_session(%{
        session_date: ~D[2025-11-17],
        original_file_path: ".claude/session-context/osint-session.md",
        compression_level: 1,
        tags: ["osint", "investigation"]
      })

      Storage.create_session(%{
        session_date: ~D[2025-11-17],
        original_file_path: ".claude/session-context/agent-session.md",
        compression_level: 1,
        tags: ["agent", "testing"]
      })

      :ok
    end

    test "returns sessions with matching tags" do
      sessions = Storage.list_sessions_by_tags(["osint"])

      assert length(sessions) == 1
      assert "osint" in hd(sessions).tags
    end

    test "returns sessions with any of the specified tags" do
      sessions = Storage.list_sessions_by_tags(["osint", "agent"])

      assert length(sessions) == 2
    end
  end

  describe "list_sessions_by_quality/1" do
    setup do
      for score <- [70, 80, 90, 95] do
        Storage.create_session(%{
          session_date: ~D[2025-11-17],
          original_file_path: ".claude/session-context/score-#{score}.md",
          compression_level: 1,
          quality_score: score
        })
      end

      :ok
    end

    test "returns sessions with quality score >= min_score" do
      sessions = Storage.list_sessions_by_quality(85)

      assert length(sessions) == 2
      # Should be ordered by quality_score desc
      assert hd(sessions).quality_score == 95
    end
  end

  describe "promote_to_level_2/2" do
    test "promotes session to level 2" do
      {:ok, session} = Storage.create_session(@session_attrs)

      assert {:ok, promoted_session} =
               Storage.promote_to_level_2(session, %{
                 compressed_file_path:
                   ".claude/session-context/compressed/2025-11-17-test-session.json",
                 compression_ratio: 3.5
               })

      assert promoted_session.compression_level == 2
      assert promoted_session.compressed_file_path ==
               ".claude/session-context/compressed/2025-11-17-test-session.json"

      assert promoted_session.compression_ratio == 3.5
    end

    test "prevents demotion from level 2 to level 1" do
      {:ok, session} = Storage.create_session(@session_attrs)

      {:ok, promoted_session} =
        Storage.promote_to_level_2(session, %{
          compressed_file_path: ".claude/session-context/compressed/test.json"
        })

      # Try to promote back to level 1 (should fail)
      assert {:error, changeset} = Storage.promote_to_level_2(promoted_session, %{})
      refute changeset.valid?
    end
  end

  describe "promote_to_level_3/2" do
    test "promotes session to level 3" do
      {:ok, session} = Storage.create_session(@session_attrs)

      assert {:ok, promoted_session} =
               Storage.promote_to_level_3(session, %{
                 ir_file_path: ".claude/session-context/ir/2025-11-17-test-session.json",
                 compression_ratio: 5.2
               })

      assert promoted_session.compression_level == 3
      assert promoted_session.ir_file_path ==
               ".claude/session-context/ir/2025-11-17-test-session.json"

      assert promoted_session.compression_ratio == 5.2
    end
  end

  describe "promote_to_level_4/2" do
    test "promotes session to level 4" do
      {:ok, session} = Storage.create_session(@session_attrs)

      assert {:ok, promoted_session} =
               Storage.promote_to_level_4(session, %{
                 pvm_file_path: ".claude/session-context/pvm/2025-11-17-test-session.pvm",
                 compression_ratio: 8.7
               })

      assert promoted_session.compression_level == 4
      assert promoted_session.pvm_file_path ==
               ".claude/session-context/pvm/2025-11-17-test-session.pvm"

      assert promoted_session.compression_ratio == 8.7
    end
  end

  describe "get_path_for_level/2" do
    test "returns correct path for each level" do
      {:ok, session} =
        Storage.create_session(%{
          session_date: ~D[2025-11-17],
          original_file_path: ".claude/session-context/test.md",
          compressed_file_path: ".claude/session-context/compressed/test.json",
          ir_file_path: ".claude/session-context/ir/test.json",
          pvm_file_path: ".claude/session-context/pvm/test.pvm",
          compression_level: 4
        })

      assert Storage.get_path_for_level(session, 1) == ".claude/session-context/test.md"

      assert Storage.get_path_for_level(session, 2) ==
               ".claude/session-context/compressed/test.json"

      assert Storage.get_path_for_level(session, 3) == ".claude/session-context/ir/test.json"
      assert Storage.get_path_for_level(session, 4) == ".claude/session-context/pvm/test.pvm"
    end

    test "returns nil for unset paths" do
      {:ok, session} = Storage.create_session(@session_attrs)

      assert Storage.get_path_for_level(session, 1) ==
               ".claude/session-context/2025-11-17-test-session.md"

      assert Storage.get_path_for_level(session, 2) == nil
      assert Storage.get_path_for_level(session, 3) == nil
      assert Storage.get_path_for_level(session, 4) == nil
    end
  end

  describe "generate_path_for_level/3" do
    test "generates correct paths for all levels" do
      date = ~D[2025-11-17]
      name = "example-session"

      assert Storage.generate_path_for_level(date, name, 1) ==
               ".claude/session-context/2025-11-17-example-session.md"

      assert Storage.generate_path_for_level(date, name, 2) ==
               ".claude/session-context/compressed/2025-11-17-example-session.json"

      assert Storage.generate_path_for_level(date, name, 3) ==
               ".claude/session-context/ir/2025-11-17-example-session.json"

      assert Storage.generate_path_for_level(date, name, 4) ==
               ".claude/session-context/pvm/2025-11-17-example-session.pvm"
    end
  end

  describe "get_directory_for_level/1" do
    test "returns correct directory for each level" do
      assert Storage.get_directory_for_level(1) == ".claude/session-context"
      assert Storage.get_directory_for_level(2) == ".claude/session-context/compressed"
      assert Storage.get_directory_for_level(3) == ".claude/session-context/ir"
      assert Storage.get_directory_for_level(4) == ".claude/session-context/pvm"
    end
  end

  describe "ensure_directories_exist/0" do
    test "creates all session context directories" do
      # This should succeed even if directories already exist
      assert :ok = Storage.ensure_directories_exist()

      # Verify directories exist
      assert File.dir?(".claude/session-context")
      assert File.dir?(".claude/session-context/compressed")
      assert File.dir?(".claude/session-context/ir")
      assert File.dir?(".claude/session-context/pvm")
    end
  end

  describe "get_statistics/0" do
    setup do
      # Create sessions at different levels
      for level <- 1..4 do
        for _i <- 1..level do
          Storage.create_session(%{
            session_date: ~D[2025-11-17],
            original_file_path:
              ".claude/session-context/level-#{level}-#{:rand.uniform(10000)}.md",
            compression_level: level,
            compression_ratio: if(level > 1, do: level * 2.5, else: nil),
            quality_score: 80 + level * 5
          })
        end
      end

      :ok
    end

    test "returns correct statistics" do
      stats = Storage.get_statistics()

      assert stats.total == 10
      assert stats.by_level == %{1 => 1, 2 => 2, 3 => 3, 4 => 4}
      assert is_float(stats.avg_compression_ratio)
      assert stats.avg_compression_ratio > 0
      assert is_float(stats.avg_quality_score)
      assert stats.avg_quality_score >= 80
    end

    test "handles empty database" do
      # Delete all sessions
      Repo.delete_all(SessionMetadata)

      stats = Storage.get_statistics()

      assert stats.total == 0
      assert stats.by_level == %{}
      assert stats.avg_compression_ratio == 0.0
      assert stats.avg_quality_score == 0.0
    end
  end
end
