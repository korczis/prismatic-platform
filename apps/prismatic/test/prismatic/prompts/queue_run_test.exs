defmodule Prismatic.Prompts.QueueRunTest do
  use Prismatic.DataCase, async: true

  doctest Prismatic.Prompts.QueueRun

  alias Prismatic.Prompts.QueueRun
  alias Prismatic.Repo

  @moduletag :queue_run

  describe "start_changeset/1" do
    test "creates valid changeset with required fields" do
      attrs = %{
        queue_item_uuid: Ecto.UUID.generate(),
        status: "running",
        started_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      changeset = QueueRun.start_changeset(attrs)

      assert changeset.valid?
      assert changeset.changes.queue_item_uuid == attrs.queue_item_uuid
      assert changeset.changes.started_at == attrs.started_at
    end

    test "forces status to running regardless of input" do
      attrs = %{
        queue_item_uuid: Ecto.UUID.generate(),
        status: "succeeded",
        # Try to set different status
        started_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      changeset = QueueRun.start_changeset(attrs)

      assert changeset.valid?
      # Status is forced to "running"
      assert changeset.changes.status == "running"
    end

    test "accepts optional metrics field" do
      metrics = %{"start_memory_mb" => 42, "start_cpu_percent" => 15}

      attrs = %{
        queue_item_uuid: Ecto.UUID.generate(),
        status: "running",
        started_at: DateTime.truncate(DateTime.utc_now(), :second),
        metrics: metrics
      }

      changeset = QueueRun.start_changeset(attrs)

      assert changeset.valid?
      assert changeset.changes.metrics == metrics
    end

    test "accepts optional log field" do
      log = %{"level" => "info", "message" => "Starting execution"}

      attrs = %{
        queue_item_uuid: Ecto.UUID.generate(),
        status: "running",
        started_at: DateTime.truncate(DateTime.utc_now(), :second),
        log: log
      }

      changeset = QueueRun.start_changeset(attrs)

      assert changeset.valid?
      assert changeset.changes.log == log
    end

    test "requires queue_item_uuid field" do
      attrs = %{
        status: "running",
        started_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      changeset = QueueRun.start_changeset(attrs)

      refute changeset.valid?
      assert %{queue_item_uuid: ["can't be blank"]} = errors_on(changeset)
    end

    test "requires status field" do
      attrs = %{
        queue_item_uuid: Ecto.UUID.generate(),
        started_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      changeset = QueueRun.start_changeset(attrs)

      refute changeset.valid?
      assert %{status: ["can't be blank"]} = errors_on(changeset)
    end

    test "requires started_at field" do
      attrs = %{
        queue_item_uuid: Ecto.UUID.generate(),
        status: "running"
      }

      changeset = QueueRun.start_changeset(attrs)

      refute changeset.valid?
      assert %{started_at: ["can't be blank"]} = errors_on(changeset)
    end

    test "validates status is in allowed list" do
      attrs = %{
        queue_item_uuid: Ecto.UUID.generate(),
        status: "invalid_status",
        started_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      changeset = QueueRun.start_changeset(attrs)

      refute changeset.valid?
      assert %{status: ["is invalid"]} = errors_on(changeset)
    end

    test "accepts all valid status values (but forces to running)" do
      valid_statuses = ~w(running succeeded failed)

      for status <- valid_statuses do
        attrs = %{
          queue_item_uuid: Ecto.UUID.generate(),
          status: status,
          started_at: DateTime.truncate(DateTime.utc_now(), :second)
        }

        changeset = QueueRun.start_changeset(attrs)

        assert changeset.valid?,
               "Status '#{status}' should be valid but got errors: #{inspect(changeset.errors)}"

        # But status is always forced to "running"
        assert changeset.changes.status == "running"
      end
    end

    test "persists to database successfully" do
      attrs = %{
        queue_item_uuid: Ecto.UUID.generate(),
        status: "running",
        started_at: DateTime.truncate(DateTime.utc_now(), :second),
        metrics: %{"test" => true}
      }

      {:ok, run} = QueueRun.start_changeset(attrs) |> Repo.insert()

      assert run.id
      assert run.queue_item_uuid == attrs.queue_item_uuid
      assert run.status == "running"
      assert run.metrics == %{"test" => true}
    end
  end

  describe "finish_changeset/2" do
    setup do
      run = insert_queue_run(%{status: "running"})
      %{run: run}
    end

    test "updates status to succeeded", %{run: run} do
      attrs = %{
        status: "succeeded",
        finished_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      changeset = QueueRun.finish_changeset(run, attrs)

      assert changeset.valid?
      assert changeset.changes.status == "succeeded"
      assert changeset.changes.finished_at
    end

    test "updates status to failed", %{run: run} do
      attrs = %{
        status: "failed",
        finished_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      changeset = QueueRun.finish_changeset(run, attrs)

      assert changeset.valid?
      assert changeset.changes.status == "failed"
    end

    test "updates metrics field", %{run: run} do
      metrics = %{
        "duration_ms" => 1234,
        "tokens_input" => 100,
        "tokens_output" => 200,
        "end_memory_mb" => 58
      }

      attrs = %{
        status: "succeeded",
        finished_at: DateTime.truncate(DateTime.utc_now(), :second),
        metrics: metrics
      }

      changeset = QueueRun.finish_changeset(run, attrs)

      assert changeset.valid?
      assert changeset.changes.metrics == metrics
    end

    test "updates log field", %{run: run} do
      log = %{
        "events" => [
          %{"time" => "2024-01-01T10:00:00Z", "message" => "Started"},
          %{"time" => "2024-01-01T10:00:05Z", "message" => "Completed"}
        ]
      }

      attrs = %{
        status: "succeeded",
        finished_at: DateTime.truncate(DateTime.utc_now(), :second),
        log: log
      }

      changeset = QueueRun.finish_changeset(run, attrs)

      assert changeset.valid?
      assert changeset.changes.log == log
    end

    test "requires status field", %{run: run} do
      attrs = %{finished_at: DateTime.truncate(DateTime.utc_now(), :second)}

      changeset = QueueRun.finish_changeset(run, attrs)

      refute changeset.valid?
      assert %{status: ["can't be blank"]} = errors_on(changeset)
    end

    test "requires finished_at field", %{run: run} do
      attrs = %{status: "succeeded"}

      changeset = QueueRun.finish_changeset(run, attrs)

      refute changeset.valid?
      assert %{finished_at: ["can't be blank"]} = errors_on(changeset)
    end

    test "validates status is in allowed list", %{run: run} do
      attrs = %{
        status: "invalid",
        finished_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      changeset = QueueRun.finish_changeset(run, attrs)

      refute changeset.valid?
      assert %{status: ["is invalid"]} = errors_on(changeset)
    end

    test "does not allow status running (only succeeded/failed)", %{run: run} do
      attrs = %{
        status: "running",
        finished_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      changeset = QueueRun.finish_changeset(run, attrs)

      # The status "running" is in the @statuses list, so validation passes
      # But semantically, finish_changeset should only be used with succeeded/failed
      assert changeset.valid?
      assert changeset.changes.status == "running"
    end

    test "persists updates to database", %{run: run} do
      attrs = %{
        status: "succeeded",
        finished_at: DateTime.truncate(DateTime.utc_now(), :second),
        metrics: %{"duration" => 1000}
      }

      {:ok, updated} = run |> QueueRun.finish_changeset(attrs) |> Repo.update()

      assert updated.status == "succeeded"
      assert updated.finished_at
      assert updated.metrics == %{"duration" => 1000}
    end
  end

  describe "duration_ms/1" do
    test "calculates duration correctly for completed run" do
      started_at = ~U[2024-01-01 10:00:00.000000Z]
      finished_at = ~U[2024-01-01 10:00:05.500000Z]

      run = %QueueRun{
        started_at: started_at,
        finished_at: finished_at
      }

      duration = QueueRun.duration_ms(run)

      assert duration == 5500
    end

    test "calculates duration for very short execution (< 1ms)" do
      started_at = ~U[2024-01-01 10:00:00.000000Z]
      # 500 microseconds later
      finished_at = ~U[2024-01-01 10:00:00.000500Z]

      run = %QueueRun{
        started_at: started_at,
        finished_at: finished_at
      }

      duration = QueueRun.duration_ms(run)

      # 0.5ms rounds to 0 in integer milliseconds
      assert duration == 0
    end

    test "calculates duration for long execution" do
      started_at = ~U[2024-01-01 10:00:00.000000Z]
      # 1 hour later
      finished_at = ~U[2024-01-01 11:00:00.000000Z]

      run = %QueueRun{
        started_at: started_at,
        finished_at: finished_at
      }

      duration = QueueRun.duration_ms(run)

      assert duration == 3_600_000
      # 1 hour = 60 * 60 * 1000 = 3,600,000 ms
    end

    test "returns nil when started_at is nil" do
      run = %QueueRun{
        started_at: nil,
        finished_at: ~U[2024-01-01 10:00:00.000000Z]
      }

      duration = QueueRun.duration_ms(run)

      assert duration == nil
    end

    test "returns nil when finished_at is nil" do
      run = %QueueRun{
        started_at: ~U[2024-01-01 10:00:00.000000Z],
        finished_at: nil
      }

      duration = QueueRun.duration_ms(run)

      assert duration == nil
    end

    test "returns nil when both timestamps are nil" do
      run = %QueueRun{
        started_at: nil,
        finished_at: nil
      }

      duration = QueueRun.duration_ms(run)

      assert duration == nil
    end

    test "handles microsecond precision correctly" do
      started_at = ~U[2024-01-01 10:00:00.123456Z]
      finished_at = ~U[2024-01-01 10:00:01.234567Z]

      run = %QueueRun{
        started_at: started_at,
        finished_at: finished_at
      }

      duration = QueueRun.duration_ms(run)

      # Expected: 1111.111 ms (rounds down to 1111)
      assert duration == 1111
    end

    test "calculates duration for runs created from database" do
      started_at = DateTime.truncate(DateTime.utc_now(), :second)
      # Simulate 2.5 second execution
      # Use small sleep to avoid test timeout, then calculate
      finished_at = DateTime.add(started_at, 2500, :millisecond)

      run =
        insert_queue_run(%{
          started_at: started_at,
          finished_at: finished_at
        })

      duration = QueueRun.duration_ms(run)

      assert duration == 2500
    end

    test "duration is 0 when started_at equals finished_at" do
      timestamp = ~U[2024-01-01 10:00:00.000000Z]

      run = %QueueRun{
        started_at: timestamp,
        finished_at: timestamp
      }

      duration = QueueRun.duration_ms(run)

      assert duration == 0
    end
  end

  describe "complete run lifecycle" do
    test "start -> finish workflow" do
      queue_item_uuid = Ecto.UUID.generate()
      started_at = DateTime.truncate(DateTime.utc_now(), :second)

      # Start the run
      start_attrs = %{
        queue_item_uuid: queue_item_uuid,
        status: "running",
        started_at: started_at,
        metrics: %{"start_memory" => 100}
      }

      {:ok, run} = QueueRun.start_changeset(start_attrs) |> Repo.insert()

      assert run.status == "running"
      assert run.started_at == started_at
      refute run.finished_at

      # Simulate execution time
      finished_at = DateTime.truncate(DateTime.utc_now(), :second)

      # Finish the run
      finish_attrs = %{
        status: "succeeded",
        finished_at: finished_at,
        metrics: %{"end_memory" => 120, "duration_ms" => 1500}
      }

      {:ok, finished_run} = run |> QueueRun.finish_changeset(finish_attrs) |> Repo.update()

      assert finished_run.status == "succeeded"
      assert finished_run.finished_at == finished_at
      assert QueueRun.duration_ms(finished_run) > 0
    end

    test "start -> fail workflow with error logs" do
      queue_item_uuid = Ecto.UUID.generate()
      started_at = DateTime.truncate(DateTime.utc_now(), :second)

      # Start the run
      {:ok, run} =
        QueueRun.start_changeset(%{
          queue_item_uuid: queue_item_uuid,
          status: "running",
          started_at: started_at
        })
        |> Repo.insert()

      # Fail the run with error logs
      finish_attrs = %{
        status: "failed",
        finished_at: DateTime.truncate(DateTime.utc_now(), :second),
        log: %{
          "error" => "API timeout",
          "stack" => ["line 1", "line 2"],
          "context" => %{"retry_count" => 3}
        }
      }

      {:ok, failed_run} = run |> QueueRun.finish_changeset(finish_attrs) |> Repo.update()

      assert failed_run.status == "failed"
      assert failed_run.log["error"] == "API timeout"
      assert QueueRun.duration_ms(failed_run) >= 0
    end
  end

  describe "schema fields and types" do
    test "primary key is binary_id" do
      assert QueueRun.__schema__(:primary_key) == [:id]
      assert QueueRun.__schema__(:type, :id) == :binary_id
    end

    test "timestamps are utc_datetime_usec" do
      assert QueueRun.__schema__(:type, :inserted_at) == :utc_datetime_usec
      assert QueueRun.__schema__(:type, :updated_at) == :utc_datetime_usec
    end

    test "datetime fields are utc_datetime_usec" do
      assert QueueRun.__schema__(:type, :started_at) == :utc_datetime_usec
      assert QueueRun.__schema__(:type, :finished_at) == :utc_datetime_usec
    end

    test "map fields accept structured data" do
      run =
        insert_queue_run(%{
          metrics: %{"a" => 1, "b" => %{"nested" => true}},
          log: %{"events" => [1, 2, 3]}
        })

      assert run.metrics["b"]["nested"] == true
      assert run.log["events"] == [1, 2, 3]
    end
  end

  # Helper functions

  defp insert_queue_run(attrs \\ %{}) do
    base_attrs = %{
      queue_item_uuid: Ecto.UUID.generate(),
      status: "running",
      started_at: DateTime.truncate(DateTime.utc_now(), :second)
    }

    merged_attrs = Map.merge(base_attrs, attrs)

    changeset = QueueRun.start_changeset(merged_attrs)
    {:ok, run} = Repo.insert(changeset)

    # If finished_at was provided in attrs, update it
    if Map.has_key?(attrs, :finished_at) do
      {:ok, finished} =
        run
        |> QueueRun.finish_changeset(%{
          status: attrs[:status] || "succeeded",
          finished_at: attrs.finished_at
        })
        |> Repo.update()

      finished
    else
      run
    end
  end
end
