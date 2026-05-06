defmodule Prismatic.RealtimeIntelligenceGeneratorRegressionTest do
  use ExUnit.Case, async: true

  @source_path "lib/prismatic/realtime_intelligence_generator.ex"

  describe "RIG crash-loop regression (Iter 14 fix)" do
    # Bug: When the blackboard_boards migration hasn't run, Blackboard.get_stats/0
    # raises Postgrex.Error. RIG.broadcast_blackboard_intelligence/0 was undefended,
    # so the GenServer crashed every 3 seconds in an endless restart loop. Fix:
    # added try/rescue with specific Postgrex.Error + DBConnection.ConnectionError
    # clauses + top-level wrap in broadcast_all_intelligence/1.

    setup do
      source = File.read!(@source_path)
      {:ok, source: source}
    end

    test "broadcast_blackboard_intelligence has Postgrex.Error rescue", %{source: source} do
      blackboard_section =
        source
        |> String.split("defp broadcast_blackboard_intelligence")
        |> Enum.at(1)
        |> String.split("# === MCP Intelligence ===")
        |> List.first()

      assert blackboard_section =~ "try do",
             "broadcast_blackboard_intelligence/0 must wrap body in try/rescue"

      assert blackboard_section =~ "rescue",
             "broadcast_blackboard_intelligence/0 must have rescue clause"

      assert blackboard_section =~ "Postgrex.Error",
             "must rescue Postgrex.Error specifically (catches missing-table 42P01)"

      assert blackboard_section =~ "DBConnection.ConnectionError",
             "must rescue DBConnection.ConnectionError (transient infra failures)"

      assert blackboard_section =~ "ZERO:RESCUE_OK",
             "rescue must be marked ZERO:RESCUE_OK per doctrine"
    end

    test "broadcast_all_intelligence has top-level defense-in-depth rescue", %{source: source} do
      all_section =
        source
        |> String.split("defp broadcast_all_intelligence")
        |> Enum.at(1)
        |> String.split("# === System Health Intelligence ===")
        |> List.first()

      assert all_section =~ "try do",
             "broadcast_all_intelligence/1 must wrap broadcasts in try/rescue (defense-in-depth)"

      assert all_section =~ "rescue",
             "broadcast_all_intelligence/1 must have rescue clause"

      assert all_section =~ "ZERO:RESCUE_OK",
             "rescue must be marked ZERO:RESCUE_OK per doctrine"
    end

    test "module loads without crashing" do
      assert Code.ensure_loaded?(Prismatic.RealtimeIntelligenceGenerator)
    end
  end
end
