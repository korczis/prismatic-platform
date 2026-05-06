#
# Blackboard Postgres-backed benchmark suite.
#
# Run with:
#
#     mix run --no-start apps/prismatic/bench/blackboard_postgres_bench.exs
#
# Companion to apps/prismatic/bench/blackboard_bench.exs (which uses ETS).
# This file exercises `Prismatic.Blackboard.Store.Ecto` against a real
# Postgres database, measuring the production storage path.
#
# Bootstraps only :telemetry / :postgrex / :ecto / :ecto_sql / :phoenix_pubsub
# plus `Prismatic.Repo` and the named `Prismatic.PubSub` instance — avoids
# the 3-5 minute full-umbrella boot.
#
# Cleans up by deleting the boards it created (cascade removes their
# entries/events/snapshots). Uses MIX_ENV=dev `prismatic_dev` database;
# override via standard Ecto config or by exporting MIX_ENV=test.
#

alias Prismatic.Blackboard
alias Prismatic.Blackboard.{Schemas, Store}
alias Prismatic.Repo

# ---------------------------------------------------------------------------
# Bootstrap
# ---------------------------------------------------------------------------

IO.puts("\nBooting minimal dependencies...\n")

{:ok, _} = Application.ensure_all_started(:telemetry)
{:ok, _} = Application.ensure_all_started(:postgrex)
{:ok, _} = Application.ensure_all_started(:ecto)
{:ok, _} = Application.ensure_all_started(:ecto_sql)
{:ok, _} = Application.ensure_all_started(:phoenix_pubsub)

case Process.whereis(Prismatic.Repo) do
  nil ->
    {:ok, _} = Repo.start_link(pool_size: 5)

  _pid ->
    :ok
end

case Process.whereis(Prismatic.PubSub) do
  nil ->
    {:ok, _} = Phoenix.PubSub.Supervisor.start_link(name: Prismatic.PubSub)

  _pid ->
    :ok
end

# Force Ecto store (default impl, but make it explicit for clarity).
Application.put_env(:prismatic, :blackboard_store, Store.Ecto)

# ---------------------------------------------------------------------------
# Verify migrations exist
# ---------------------------------------------------------------------------

required_tables = ~w(blackboard_boards blackboard_entries blackboard_events
                     blackboard_snapshots blackboard_subscriptions)

missing =
  Enum.filter(required_tables, fn table ->
    case Repo.query(
           "SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = $1",
           [table]
         ) do
      {:ok, %{num_rows: 1}} -> false
      _ -> true
    end
  end)

if missing != [] do
  raise """
  Missing blackboard tables: #{inspect(missing)}.
  Run: mix ecto.migrate -r Prismatic.Repo
  """
end

IO.puts("Schema OK. Preparing benchmark boards...\n")

# ---------------------------------------------------------------------------
# Helper: construct a board with N typed entries
# ---------------------------------------------------------------------------

defmodule Bench.Helpers do
  @moduledoc false

  def build_board(name_prefix, entry_count) do
    name = "#{name_prefix}-#{System.unique_integer([:positive])}"

    {:ok, board} =
      Prismatic.Blackboard.create_board(%{name: name, workspace: :decision})

    Enum.each(1..entry_count, fn i ->
      type = Enum.at([:claim, :evidence, :hypothesis, :task, :observation], rem(i, 5))
      body = body_for(type, i)

      {:ok, _entry} =
        Prismatic.Blackboard.append_entry(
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

# Track every board we create so we can clean up at the end.
created_boards = :ets.new(:bench_postgres_created, [:set, :public])

build_board = fn prefix, count ->
  board = Bench.Helpers.build_board(prefix, count)
  :ets.insert(created_boards, {board.id, true})
  board
end

board_small = build_board.("bench-pg-small", 10)
board_medium = build_board.("bench-pg-medium", 100)
board_large = build_board.("bench-pg-large", 500)

IO.puts("Boards prepared. Running benchee scenarios.\n")

# ---------------------------------------------------------------------------
# Benchmark 1: append_entry throughput (Postgres path)
# ---------------------------------------------------------------------------

IO.puts("\n=== append_entry throughput (Ecto store) ===\n")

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
# Benchmark 2: list_entries / list_events
# ---------------------------------------------------------------------------

IO.puts("\n=== list_entries / list_events read (Ecto store) ===\n")

Benchee.run(
  %{
    "list_entries (50 of medium)" => fn ->
      Blackboard.list_entries(board_medium.id, %{}, limit: 50)
    end,
    "list_entries (50 of large)" => fn ->
      Blackboard.list_entries(board_large.id, %{}, limit: 50)
    end,
    "list_entries (filter by type, medium)" => fn ->
      Blackboard.list_entries(board_medium.id, %{type: :claim}, limit: 50)
    end,
    "list_events (100 of medium)" => fn ->
      Blackboard.list_events(board_medium.id, %{}, limit: 100)
    end,
    "list_events (500 of large)" => fn ->
      Blackboard.list_events(board_large.id, %{}, limit: 500)
    end
  },
  warmup: 0.5,
  time: 1,
  memory_time: 0.5,
  formatters: [{Benchee.Formatters.Console, extended_statistics: false}]
)

# ---------------------------------------------------------------------------
# Benchmark 3: snapshot generation (full Ecto event read + project)
# ---------------------------------------------------------------------------

IO.puts("\n=== snapshot generation (Ecto store) ===\n")

Benchee.run(
  %{
    "snapshot (small)" => fn -> Blackboard.snapshot(board_small.id) end,
    "snapshot (medium, ~100 events)" => fn -> Blackboard.snapshot(board_medium.id) end,
    "snapshot (large, ~500 events)" => fn -> Blackboard.snapshot(board_large.id) end
  },
  warmup: 0.5,
  time: 1,
  memory_time: 0.5,
  formatters: [{Benchee.Formatters.Console, extended_statistics: false}]
)

# ---------------------------------------------------------------------------
# Benchmark 4: replay (full event-fold from Postgres)
# ---------------------------------------------------------------------------

IO.puts("\n=== replay full board (Ecto store) ===\n")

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
# Cleanup: remove all boards we created (cascade handles entries/events)
# ---------------------------------------------------------------------------

IO.puts("\nCleaning up benchmark boards...\n")

board_ids =
  :ets.tab2list(created_boards)
  |> Enum.map(fn {id, _} -> id end)

import Ecto.Query, only: [from: 2]

{deleted, _} =
  Repo.delete_all(from(b in Schemas.Board, where: b.id in ^board_ids))

IO.puts("Deleted #{deleted} boards (associated entries/events/snapshots cascaded).\n")
IO.puts("Done.\n")
