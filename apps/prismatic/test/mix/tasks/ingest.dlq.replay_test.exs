defmodule Mix.Tasks.Ingest.Dlq.ReplayTest do
  @moduledoc """
  End-to-end tests for the `mix ingest.dlq.replay` operator task. Wraps
  `PrismaticCore.Ingest.Dlq.replay/2`, so behavioural coverage of the
  replay semantics itself lives in `DlqIntegrationTest`. This file
  verifies the CLI surface: argument parsing, dry-run, output shape,
  error paths.
  """

  use Prismatic.DataCase, async: false

  import ExUnit.CaptureIO

  alias PrismaticCore.Ingest.Dlq.Record
  alias PrismaticCore.Ingest.Outbox.Row
  alias PrismaticCore.Ingest.{Dlq, Envelope, Outbox}

  setup do
    Mix.Task.clear()
    :ok
  end

  defp create_dlq_row(overrides \\ %{}) do
    envelope =
      Envelope.new!(
        Map.merge(
          %{
            kind: :event,
            domain: :dd_entity,
            source: %{
              system: :czech_ares,
              key: "IC" <> Integer.to_string(System.unique_integer([:positive]))
            },
            payload: %{"name" => "Acme"}
          },
          overrides
        )
      )

    {:ok, outbox_row} = Outbox.enqueue(envelope, repo: Repo)
    full_row = Repo.get(Row, outbox_row.id)
    {:ok, dlq} = Dlq.move_to_dlq(full_row, "test-generated DLQ row", repo: Repo)
    dlq
  end

  describe "happy path" do
    test "replays a pending DLQ row and reports the new outbox id" do
      dlq = create_dlq_row()

      output =
        capture_io(fn ->
          Mix.Tasks.Ingest.Dlq.Replay.run(["--id", Integer.to_string(dlq.id)])
        end)

      assert output =~ "[ingest.dlq.replay] replayed dlq ##{dlq.id}"
      assert output =~ "retry_count=0"

      # DLQ row is gone, outbox row exists.
      refute Repo.get(Record, dlq.id)
      assert Repo.get_by(Row, envelope_id: dlq.envelope_id)
    end

    test "dry-run describes the plan without touching the DB" do
      dlq = create_dlq_row()

      output =
        capture_io(fn ->
          Mix.Tasks.Ingest.Dlq.Replay.run([
            "--id",
            Integer.to_string(dlq.id),
            "--dry-run"
          ])
        end)

      assert output =~ "dry-run: would replay dlq ##{dlq.id}"
      assert output =~ "envelope_id = #{dlq.envelope_id}"
      assert output =~ "domain      = #{dlq.domain}"

      # DLQ row untouched.
      assert Repo.get(Record, dlq.id)
      refute Repo.get_by(Row, envelope_id: dlq.envelope_id)
    end
  end

  describe "error paths" do
    test "missing --id raises Mix.Error with usage help" do
      output =
        capture_io(:stderr, fn ->
          assert_raise Mix.Error, ~r/ingest\.dlq\.replay/, fn ->
            Mix.Tasks.Ingest.Dlq.Replay.run([])
          end
        end)

      assert output =~ "--id <N> is required"
      assert output =~ "Usage:"
    end

    test "unknown DLQ id raises Mix.Error" do
      output =
        capture_io(:stderr, fn ->
          assert_raise Mix.Error, fn ->
            Mix.Tasks.Ingest.Dlq.Replay.run(["--id", "99999999"])
          end
        end)

      assert output =~ "not found"
    end

    test "abandoned DLQ row is refused" do
      dlq = create_dlq_row()
      {:ok, _} = Dlq.abandon(dlq.id, "permanent", "ops", repo: Repo)

      output =
        capture_io(:stderr, fn ->
          assert_raise Mix.Error, fn ->
            Mix.Tasks.Ingest.Dlq.Replay.run(["--id", Integer.to_string(dlq.id)])
          end
        end)

      assert output =~ "ABANDONED"
    end

    test "dry-run against abandoned row explains why replay is refused" do
      dlq = create_dlq_row()
      {:ok, _} = Dlq.abandon(dlq.id, "permanent-xyz", "ops-actor", repo: Repo)

      output =
        capture_io(:stderr, fn ->
          assert_raise Mix.Error, fn ->
            Mix.Tasks.Ingest.Dlq.Replay.run([
              "--id",
              Integer.to_string(dlq.id),
              "--dry-run"
            ])
          end
        end)

      assert output =~ "ABANDONED"
      assert output =~ "ops-actor"
    end
  end
end
