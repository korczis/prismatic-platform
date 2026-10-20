defmodule PrismaticWeb.MCPBlackboardControllerTest do
  @moduledoc """
  The MCP Blackboard controller actions, called directly (the router pipeline's
  MCP auth and rate-limit plugs are not under test here).

  REGRESSION (#2110): `health/2` relied on `:ets.info/2` raising for a missing
  table. It does not; it answers `:undefined`. So every absent table was
  reported `"active"` with size `:undefined`, `table_memory/1`'s `|| 0` kept
  `:undefined`, and summing it raised: the endpoint answered 500 "unhealthy"
  instead of naming the missing tables.

  No code in the umbrella creates the `:blackboard_*` ETS tables, so the
  "missing" branch is the one this suite exercises; the assertions are written
  per table so they also hold if one is created.
  """

  use PrismaticWeb.ConnCase, async: false

  alias Prismatic.MCP.Blackboard
  alias PrismaticWeb.MCPBlackboardController

  @tables %{
    "frames" => :blackboard_frames,
    "history" => :blackboard_history,
    "metadata" => :blackboard_metadata,
    "dependencies" => :blackboard_dependencies,
    "messages" => :blackboard_messages,
    "topics" => :blackboard_topics
  }

  describe "health/2" do
    test "reports each table's real status instead of failing", %{conn: conn} do
      body = conn |> MCPBlackboardController.health(%{}) |> json_response(200)

      for {key, table} <- @tables do
        reported = Map.fetch!(body["tables"], key)

        case :ets.whereis(table) do
          :undefined ->
            assert reported == %{"status" => "missing", "size" => nil}

          _tid ->
            assert %{"status" => "active", "size" => size} = reported
            assert is_integer(size)
        end
      end

      if Enum.any?(@tables, fn {_key, table} -> :ets.whereis(table) == :undefined end) do
        assert body["status"] == "degraded"
        assert body["memory_kb"] == nil
      end

      refute inspect(body) =~ "undefined"
    end

    test "with every table present: healthy, integer counts, memory_kb in KiB of bytes",
         %{conn: conn} do
      created = create_missing_tables(Map.values(@tables))

      body = conn |> MCPBlackboardController.health(%{}) |> json_response(200)

      assert body["status"] == "healthy"
      assert Enum.all?(body["tables"], fn {_key, t} -> t["status"] == "active" end)
      assert Enum.all?(body["stats"], fn {_key, count} -> is_integer(count) end)

      # :ets.info/2 reports memory in words; memory_kb is bytes / 1024 (the old
      # code divided the word count by 1024).
      words = @tables |> Map.values() |> Enum.map(&:ets.info(&1, :memory)) |> Enum.sum()
      assert body["memory_kb"] == div(words * :erlang.system_info(:wordsize), 1024)

      Enum.each(created, &:ets.delete/1)
    end

    test "with one table missing: degraded, that table named, memory_kb null",
         %{conn: conn} do
      present = Map.values(@tables) -- [:blackboard_topics]
      created = create_missing_tables(present)

      # Nothing in the umbrella creates :blackboard_topics (git grep), so it is
      # absent here; assert that instead of skipping the checks if it is not.
      assert :ets.whereis(:blackboard_topics) == :undefined

      body = conn |> MCPBlackboardController.health(%{}) |> json_response(200)

      assert body["status"] == "degraded"
      assert body["tables"]["topics"] == %{"status" => "missing", "size" => nil}
      assert body["tables"]["frames"]["status"] == "active"
      assert body["stats"]["topic_count"] == nil
      assert is_integer(body["stats"]["frame_count"])
      assert body["memory_kb"] == nil

      Enum.each(created, &:ets.delete/1)
    end
  end

  describe "blackboard_put/2, blackboard_get/2 and blackboard_query/2" do
    setup do
      case Process.whereis(Blackboard) do
        nil -> start_supervised!(Blackboard)
        _running -> :ok
      end

      {:ok, frame: "b17_test_#{System.unique_integer([:positive])}"}
    end

    test "a stored value can be read back and queried", %{conn: conn, frame: frame} do
      put_body =
        conn
        |> MCPBlackboardController.blackboard_put(%{
          "frame" => frame,
          "key" => "k1",
          "value" => %{"n" => 1}
        })
        |> json_response(200)

      assert put_body["success"] == true

      get_body =
        build_conn()
        |> MCPBlackboardController.blackboard_get(%{"frame" => frame, "key" => "k1"})
        |> json_response(200)

      assert get_body["success"] == true

      query_body =
        build_conn()
        |> MCPBlackboardController.blackboard_query(%{"frame" => frame})
        |> json_response(200)

      assert query_body["success"] == true
      assert query_body["count"] >= 1
    end

    test "an unknown key is a 404", %{conn: conn, frame: frame} do
      body =
        conn
        |> MCPBlackboardController.blackboard_get(%{"frame" => frame, "key" => "missing"})
        |> json_response(404)

      assert body["error"]["type"] == "not_found"
    end
  end

  # Creates the named tables that do not exist yet (public, owned by the test
  # process, so they also disappear with it) and returns the ones it created.
  defp create_missing_tables(tables) do
    for table <- tables, :ets.whereis(table) == :undefined do
      :ets.new(table, [:named_table, :set, :public])
    end
  end
end
