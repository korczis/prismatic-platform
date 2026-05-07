defmodule Mix.Tasks.Ingest.Dlq.AbandonTest do
  @moduledoc """
  End-to-end tests for the `mix ingest.dlq.abandon` operator task. Wraps
  `PrismaticCore.Ingest.Dlq.abandon/4`, so behavioural coverage of the
  abandon semantics itself lives in `DlqIntegrationTest`. This file
  verifies the CLI surface: required-args enforcement, persisted
  metadata, output shape, error paths.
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

  defp create_dlq_row do
    envelope =
      Envelope.new!(%{
        kind: :event,
        domain: :dd_entity,
        source: %{
          system: :czech_ares,
          key: "IC" <> Integer.to_string(System.unique_integer([:positive]))
        },
        payload: %{"name" => "Acme"}
      })

    {:ok, outbox_row} = Outbox.enqueue(envelope, repo: Repo)
    full_row = Repo.get(Row, outbox_row.id)
    {:ok, dlq} = Dlq.move_to_dlq(full_row, "test-generated", repo: Repo)
    dlq
  end

  describe "happy path" do
    test "marks the row abandoned with reason + actor + timestamp" do
      dlq = create_dlq_row()

      output =
        capture_io(fn ->
          Mix.Tasks.Ingest.Dlq.Abandon.run([
            "--id",
            Integer.to_string(dlq.id),
            "--reason",
            "envelope malformed",
            "--actor",
            "ops@example.com"
          ])
        end)

      assert output =~ "abandoned dlq ##{dlq.id}"
      assert output =~ "actor=ops@example.com"

      updated = Repo.get(Record, dlq.id)
      assert updated.abandon_reason == "envelope malformed"
      assert updated.abandon_actor == "ops@example.com"
      assert %DateTime{} = updated.abandoned_at
    end

    test "trims leading/trailing whitespace from reason and actor" do
      dlq = create_dlq_row()

      capture_io(fn ->
        Mix.Tasks.Ingest.Dlq.Abandon.run([
          "--id",
          Integer.to_string(dlq.id),
          "--reason",
          "  real reason  ",
          "--actor",
          "  ops-cli  "
        ])
      end)

      updated = Repo.get(Record, dlq.id)
      assert updated.abandon_reason == "real reason"
      assert updated.abandon_actor == "ops-cli"
    end
  end

  describe "required-args enforcement" do
    test "missing --id raises with usage help" do
      output =
        capture_io(:stderr, fn ->
          assert_raise Mix.Error, fn ->
            Mix.Tasks.Ingest.Dlq.Abandon.run([
              "--reason",
              "x",
              "--actor",
              "y"
            ])
          end
        end)

      assert output =~ "--id is required"
    end

    test "missing --reason raises" do
      dlq = create_dlq_row()

      output =
        capture_io(:stderr, fn ->
          assert_raise Mix.Error, fn ->
            Mix.Tasks.Ingest.Dlq.Abandon.run([
              "--id",
              Integer.to_string(dlq.id),
              "--actor",
              "y"
            ])
          end
        end)

      assert output =~ "--reason is required"
    end

    test "missing --actor raises" do
      dlq = create_dlq_row()

      output =
        capture_io(:stderr, fn ->
          assert_raise Mix.Error, fn ->
            Mix.Tasks.Ingest.Dlq.Abandon.run([
              "--id",
              Integer.to_string(dlq.id),
              "--reason",
              "x"
            ])
          end
        end)

      assert output =~ "--actor is required"
    end

    test "empty --reason (whitespace-only) is rejected" do
      dlq = create_dlq_row()

      output =
        capture_io(:stderr, fn ->
          assert_raise Mix.Error, fn ->
            Mix.Tasks.Ingest.Dlq.Abandon.run([
              "--id",
              Integer.to_string(dlq.id),
              "--reason",
              "   ",
              "--actor",
              "y"
            ])
          end
        end)

      assert output =~ "must be a non-empty string"
    end
  end

  describe "error paths" do
    test "unknown DLQ id raises Mix.Error" do
      output =
        capture_io(:stderr, fn ->
          assert_raise Mix.Error, fn ->
            Mix.Tasks.Ingest.Dlq.Abandon.run([
              "--id",
              "99999999",
              "--reason",
              "x",
              "--actor",
              "y"
            ])
          end
        end)

      assert output =~ "not found"
    end
  end
end
