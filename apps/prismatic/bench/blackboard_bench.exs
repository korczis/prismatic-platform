#
# Blackboard core operations benchmark suite.
#
# Run with:
#
#     mix run --no-start apps/prismatic/bench/blackboard_bench.exs
#
# Uses the in-memory ETS store so the benchmark is hermetic — no Postgres
# dependency. `--no-start` is essential: it skips booting the full umbrella
# (which costs ~3-5 minutes) and lets us hit only the Blackboard core
# modules we need.
#
# Scenarios:
#   - append_entry: single-entry write throughput
#   - list_entries: paged read performance
#   - list_events: append-only log query
#   - snapshot: snapshot generation cost (function of event count)
#   - replay: full replay throughput
#   - Projector.project: pure event-fold reduction
#   - ConflictDetector.scan: pure heuristic scan
#   - detect_conflicts (full): facade scan + conflict-entry insertion
#

alias Prismatic.Blackboard
alias Prismatic.Blackboard.{ConflictDetector, Projector, Store}

# Boot the minimum infrastructure the Blackboard facade depends on.
{:ok, _} = Application.ensure_all_started(:telemetry)
{:ok, _} = Application.ensure_all_started(:phoenix_pubsub)

case Process.whereis(Prismatic.PubSub) do
  nil ->
    {:ok, _} = Phoenix.PubSub.Supervisor.start_link(name: Prismatic.PubSub)

  _pid ->
    :ok
end

# Force the ETS store for the whole run.
Application.put_env(:prismatic, :blackboard_store, Store.ETS)
Store.ETS.init_tables()
Store.ETS.reset!()

# ---------------------------------------------------------------------------
# Helper: build a board pre-populated with N entries of varied types.
# ---------------------------------------------------------------------------

defmodule Bench.Helpers do
  @moduledoc false

  def build_board(name, entry_count) do
    {:ok, board} = Blackboard.create_board(%{name: name, workspace: :decision})

    Enum.each(1..entry_count, fn i ->
      type = Enum.at([:claim, :evidence, :hypothesis, :task, :observation], rem(i, 5))
      body = body_for(type, i)

      {:ok, _entry} =
        Blackboard.append_entry(
          board.id,
          %{type: type, body: body, confidence: 0.5 + rem(i, 50) / 100.0},
          detect_conflicts: false
        )
    end)

    board
  end

  defp body_for(:claim, i), do: %{"statement" => "claim_#{i}"}
  defp body_for(:evidence, i), do: %{"summary" => "evidence_#{i}", "direction" => "supports"}
  defp body_for(:hypothesis, i), do: %{"statement" => "hypothesis_#{i}"}
  defp body_for(:task, i), do: %{"title" => "task_#{i}"}
  defp body_for(:observation, i), do: %{"summary" => "observation_#{i}"}
end

# ---------------------------------------------------------------------------
# Setup boards of three sizes.
# ---------------------------------------------------------------------------

IO.puts("\nSetting up benchmark boards...\n")

board_small = Bench.Helpers.build_board("bench-small", 10)
board_medium = Bench.Helpers.build_board("bench-medium", 100)
board_large = Bench.Helpers.build_board("bench-large", 1_000)

{:ok, events_small, _} = Blackboard.list_events(board_small.id, %{}, limit: 10_000)
{:ok, events_medium, _} = Blackboard.list_events(board_medium.id, %{}, limit: 10_000)
{:ok, events_large, _} = Blackboard.list_events(board_large.id, %{}, limit: 10_000)

{:ok, entries_small, _} = Blackboard.list_entries(board_small.id, %{}, limit: 10_000)
{:ok, entries_medium, _} = Blackboard.list_entries(board_medium.id, %{}, limit: 10_000)
{:ok, entries_large, _} = Blackboard.list_entries(board_large.id, %{}, limit: 10_000)

IO.puts("Boards prepared:")
IO.puts("  small:   #{length(events_small)} events, #{length(entries_small)} entries")
IO.puts("  medium:  #{length(events_medium)} events, #{length(entries_medium)} entries")
IO.puts("  large:   #{length(events_large)} events, #{length(entries_large)} entries\n")

# ---------------------------------------------------------------------------
# Benchmark 1: append_entry throughput
# ---------------------------------------------------------------------------

IO.puts("\n=== append_entry throughput ===\n")

Benchee.run(
  %{
    "append_entry (small board)" => fn ->
      Blackboard.append_entry(
        board_small.id,
        %{type: :observation, body: %{"summary" => "bench"}},
        detect_conflicts: false
      )
    end,
    "append_entry (medium board)" => fn ->
      Blackboard.append_entry(
        board_medium.id,
        %{type: :observation, body: %{"summary" => "bench"}},
        detect_conflicts: false
      )
    end,
    "append_entry (large board)" => fn ->
      Blackboard.append_entry(
        board_large.id,
        %{type: :observation, body: %{"summary" => "bench"}},
        detect_conflicts: false
      )
    end
  },
  warmup: 0.5,
  time: 1,
  memory_time: 0.5,
  formatters: [{Benchee.Formatters.Console, extended_statistics: false}]
)

# ---------------------------------------------------------------------------
# Benchmark 2: list_entries / list_events read throughput
# ---------------------------------------------------------------------------

IO.puts("\n=== list_entries / list_events read ===\n")

Benchee.run(
  %{
    "list_entries (50 of small)" => fn -> Blackboard.list_entries(board_small.id, %{}, limit: 50) end,
    "list_entries (50 of medium)" => fn -> Blackboard.list_entries(board_medium.id, %{}, limit: 50) end,
    "list_entries (50 of large)" => fn -> Blackboard.list_entries(board_large.id, %{}, limit: 50) end,
    "list_entries (filter by type, medium)" => fn ->
      Blackboard.list_entries(board_medium.id, %{type: :claim}, limit: 100)
    end,
    "list_events (100 of medium)" => fn ->
      Blackboard.list_events(board_medium.id, %{}, limit: 100)
    end,
    "list_events (1000 of large)" => fn ->
      Blackboard.list_events(board_large.id, %{}, limit: 1_000)
    end
  },
  warmup: 0.5,
  time: 1,
  memory_time: 0.5,
  formatters: [{Benchee.Formatters.Console, extended_statistics: false}]
)

# ---------------------------------------------------------------------------
# Benchmark 3: snapshot generation
# ---------------------------------------------------------------------------

IO.puts("\n=== snapshot generation cost ===\n")

Benchee.run(
  %{
    "snapshot (small, ~11 events)" => fn -> Blackboard.snapshot(board_small.id) end,
    "snapshot (medium, ~101 events)" => fn -> Blackboard.snapshot(board_medium.id) end,
    "snapshot (large, ~1001 events)" => fn -> Blackboard.snapshot(board_large.id) end
  },
  warmup: 0.5,
  time: 1,
  memory_time: 0.5,
  formatters: [{Benchee.Formatters.Console, extended_statistics: false}]
)

# ---------------------------------------------------------------------------
# Benchmark 4: replay (full event-fold)
# ---------------------------------------------------------------------------

IO.puts("\n=== replay full board ===\n")

Benchee.run(
  %{
    "replay (small)" => fn -> Blackboard.replay(board_small.id) end,
    "replay (medium)" => fn -> Blackboard.replay(board_medium.id) end,
    "replay (large)" => fn -> Blackboard.replay(board_large.id) end
  },
  warmup: 0.5,
  time: 1,
  memory_time: 0.5,
  formatters: [{Benchee.Formatters.Console, extended_statistics: false}]
)

# ---------------------------------------------------------------------------
# Benchmark 5: pure Projector.project / ConflictDetector.scan
# ---------------------------------------------------------------------------

IO.puts("\n=== pure Projector + ConflictDetector ===\n")

Benchee.run(
  %{
    "Projector.project (11 events)" => fn -> Projector.project(events_small) end,
    "Projector.project (101 events)" => fn -> Projector.project(events_medium) end,
    "Projector.project (1001 events)" => fn -> Projector.project(events_large) end,
    "ConflictDetector.scan (10 entries)" => fn -> ConflictDetector.scan(entries_small) end,
    "ConflictDetector.scan (100 entries)" => fn -> ConflictDetector.scan(entries_medium) end,
    "ConflictDetector.scan (1000 entries)" => fn -> ConflictDetector.scan(entries_large) end
  },
  warmup: 0.5,
  time: 1,
  memory_time: 0.5,
  formatters: [{Benchee.Formatters.Console, extended_statistics: false}]
)

# ---------------------------------------------------------------------------
# Benchmark 6: full detect_conflicts (facade scan + insert)
# ---------------------------------------------------------------------------

IO.puts("\n=== detect_conflicts (facade) ===\n")

# Add a few duplicate-titled tasks to medium board to trigger detection.
Enum.each(1..5, fn _ ->
  Blackboard.append_entry(
    board_medium.id,
    %{type: :task, body: %{"title" => "duplicate-task"}},
    detect_conflicts: false
  )
end)

Benchee.run(
  %{
    "detect_conflicts (medium with duplicates)" => fn ->
      Blackboard.detect_conflicts(board_medium.id)
    end,
    "detect_conflicts (large)" => fn -> Blackboard.detect_conflicts(board_large.id) end
  },
  warmup: 0.5,
  time: 1,
  memory_time: 0.5,
  formatters: [{Benchee.Formatters.Console, extended_statistics: false}]
)

IO.puts("\nDone.\n")
