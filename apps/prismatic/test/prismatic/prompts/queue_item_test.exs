defmodule Prismatic.Prompts.QueueItemTest do
  use Prismatic.DataCase, async: true

  doctest Prismatic.Prompts.QueueItem

  alias Prismatic.Prompts.QueueItem
  alias Prismatic.Repo

  @moduletag :queue_item

  describe "create_changeset/1" do
    test "creates valid changeset with all required fields" do
      attrs = %{
        uuid: Ecto.UUID.generate(),
        source: "prompt_ide",
        client: "claude",
        payload: %{"prompt" => "test", "model" => "claude-3-5-sonnet"}
      }

      changeset = QueueItem.create_changeset(attrs)

      assert changeset.valid?
      assert changeset.changes.uuid == attrs.uuid
      assert changeset.changes.source == "prompt_ide"
      assert changeset.changes.client == "claude"
      assert changeset.changes.payload == attrs.payload
    end

    test "applies default values for priority and status" do
      attrs = valid_queue_attrs()
      changeset = QueueItem.create_changeset(attrs)

      assert changeset.valid?
      # Priority defaults to 100 (in schema default)
      refute Map.has_key?(changeset.changes, :priority)
      # Status defaults to "queued" (in schema default)
      refute Map.has_key?(changeset.changes, :status)
    end

    test "accepts custom priority value" do
      attrs = valid_queue_attrs() |> Map.put(:priority, 200)
      changeset = QueueItem.create_changeset(attrs)

      assert changeset.valid?
      assert changeset.changes.priority == 200
    end

    test "accepts custom status value" do
      attrs = valid_queue_attrs() |> Map.put(:status, "queued")
      changeset = QueueItem.create_changeset(attrs)

      assert changeset.valid?
      assert changeset.changes.status == "queued"
    end

    test "requires uuid field" do
      attrs = valid_queue_attrs() |> Map.delete(:uuid)
      changeset = QueueItem.create_changeset(attrs)

      refute changeset.valid?
      assert %{uuid: ["can't be blank"]} = errors_on(changeset)
    end

    test "requires source field" do
      attrs = valid_queue_attrs() |> Map.delete(:source)
      changeset = QueueItem.create_changeset(attrs)

      refute changeset.valid?
      assert %{source: ["can't be blank"]} = errors_on(changeset)
    end

    test "requires client field" do
      attrs = valid_queue_attrs() |> Map.delete(:client)
      changeset = QueueItem.create_changeset(attrs)

      refute changeset.valid?
      assert %{client: ["can't be blank"]} = errors_on(changeset)
    end

    test "requires payload field" do
      attrs = valid_queue_attrs() |> Map.delete(:payload)
      changeset = QueueItem.create_changeset(attrs)

      refute changeset.valid?
      assert %{payload: ["can't be blank"]} = errors_on(changeset)
    end

    test "rejects invalid status value" do
      attrs = valid_queue_attrs() |> Map.put(:status, "invalid_status")
      changeset = QueueItem.create_changeset(attrs)

      refute changeset.valid?
      assert %{status: ["is invalid"]} = errors_on(changeset)
    end

    test "accepts all valid status values" do
      valid_statuses = ~w(queued running succeeded failed cancelled)

      for status <- valid_statuses do
        attrs = valid_queue_attrs() |> Map.put(:status, status)
        changeset = QueueItem.create_changeset(attrs)

        assert changeset.valid?,
               "Status '#{status}' should be valid but got errors: #{inspect(changeset.errors)}"
      end
    end

    test "rejects priority of 0" do
      attrs = valid_queue_attrs() |> Map.put(:priority, 0)
      changeset = QueueItem.create_changeset(attrs)

      refute changeset.valid?
      assert %{priority: ["must be greater than 0"]} = errors_on(changeset)
    end

    test "rejects negative priority" do
      attrs = valid_queue_attrs() |> Map.put(:priority, -10)
      changeset = QueueItem.create_changeset(attrs)

      refute changeset.valid?
      assert %{priority: ["must be greater than 0"]} = errors_on(changeset)
    end

    test "accepts priority of 1" do
      attrs = valid_queue_attrs() |> Map.put(:priority, 1)
      changeset = QueueItem.create_changeset(attrs)

      assert changeset.valid?
      assert changeset.changes.priority == 1
    end

    test "accepts large priority values" do
      attrs = valid_queue_attrs() |> Map.put(:priority, 999_999)
      changeset = QueueItem.create_changeset(attrs)

      assert changeset.valid?
      assert changeset.changes.priority == 999_999
    end

    test "enforces unique constraint on uuid" do
      uuid = Ecto.UUID.generate()
      attrs = valid_queue_attrs() |> Map.put(:uuid, uuid)

      # Insert first item successfully
      {:ok, _item1} = QueueItem.create_changeset(attrs) |> Repo.insert()

      # Attempt to insert duplicate UUID
      {:error, changeset} = QueueItem.create_changeset(attrs) |> Repo.insert()

      refute changeset.valid?
      assert %{uuid: ["has already been taken"]} = errors_on(changeset)
    end
  end

  describe "status_changeset/2" do
    setup do
      item = insert_queue_item(%{status: "queued", attempt: 0})
      %{item: item}
    end

    test "updates status successfully", %{item: item} do
      changeset = QueueItem.status_changeset(item, %{status: "running"})

      assert changeset.valid?
      assert changeset.changes.status == "running"
    end

    test "updates result field", %{item: item} do
      result = %{"response" => "Success!", "tokens" => 150}
      changeset = QueueItem.status_changeset(item, %{result: result})

      assert changeset.valid?
      assert changeset.changes.result == result
    end

    test "updates error field", %{item: item} do
      error = %{"type" => "timeout", "message" => "Request timed out"}
      changeset = QueueItem.status_changeset(item, %{error: error})

      assert changeset.valid?
      assert changeset.changes.error == error
    end

    test "updates attempt count", %{item: item} do
      changeset = QueueItem.status_changeset(item, %{attempt: 3})

      assert changeset.valid?
      assert changeset.changes.attempt == 3
    end

    test "updates lock information", %{item: item} do
      locked_at = DateTime.utc_now()
      attrs = %{locked_by: "worker-1", locked_at: locked_at}
      changeset = QueueItem.status_changeset(item, attrs)

      assert changeset.valid?
      assert changeset.changes.locked_by == "worker-1"
      assert changeset.changes.locked_at == locked_at
    end

    test "validates status is in allowed list", %{item: item} do
      changeset = QueueItem.status_changeset(item, %{status: "invalid"})

      refute changeset.valid?
      assert %{status: ["is invalid"]} = errors_on(changeset)
    end

    test "rejects negative attempt count", %{item: item} do
      changeset = QueueItem.status_changeset(item, %{attempt: -1})

      refute changeset.valid?
      assert %{attempt: ["must be greater than or equal to 0"]} = errors_on(changeset)
    end

    test "accepts attempt count of 0", %{item: item} do
      changeset = QueueItem.status_changeset(item, %{attempt: 0})

      assert changeset.valid?
      assert changeset.changes.attempt == 0
    end

    test "accepts multiple field updates simultaneously", %{item: item} do
      attrs = %{
        status: "succeeded",
        result: %{"data" => "test"},
        attempt: 1,
        locked_by: nil
      }

      changeset = QueueItem.status_changeset(item, attrs)

      assert changeset.valid?
      assert changeset.changes.status == "succeeded"
      assert changeset.changes.result == %{"data" => "test"}
      assert changeset.changes.attempt == 1
      assert changeset.changes.locked_by == nil
    end
  end

  describe "lock_changeset/2" do
    setup do
      item = insert_queue_item(%{status: "queued"})
      %{item: item}
    end

    test "sets status to running", %{item: item} do
      changeset = QueueItem.lock_changeset(item, "worker-1")

      assert changeset.changes.status == "running"
    end

    test "records worker ID as string", %{item: item} do
      changeset = QueueItem.lock_changeset(item, "worker-node-1")

      assert changeset.changes.locked_by == "worker-node-1"
    end

    test "converts PID to string", %{item: item} do
      changeset = QueueItem.lock_changeset(item, self())

      assert is_binary(changeset.changes.locked_by)
      assert changeset.changes.locked_by =~ "#PID<"
    end

    test "converts atom to string", %{item: item} do
      changeset = QueueItem.lock_changeset(item, :my_worker)

      assert changeset.changes.locked_by == "my_worker"
    end

    test "sets locked_at timestamp", %{item: item} do
      before = DateTime.utc_now()
      changeset = QueueItem.lock_changeset(item, "worker-1")
      after_time = DateTime.utc_now()

      assert changeset.changes.locked_at
      assert DateTime.compare(changeset.changes.locked_at, before) in [:gt, :eq]
      assert DateTime.compare(changeset.changes.locked_at, after_time) in [:lt, :eq]
    end

    test "can lock already running item (re-lock)", %{item: item} do
      # First lock
      {:ok, locked} = item |> QueueItem.lock_changeset("worker-1") |> Repo.update()

      # Re-lock with different worker
      changeset = QueueItem.lock_changeset(locked, "worker-2")

      assert changeset.changes.status == "running"
      assert changeset.changes.locked_by == "worker-2"
    end
  end

  describe "succeed_changeset/2" do
    setup do
      item = insert_queue_item(%{status: "running", locked_by: "worker-1"})
      %{item: item}
    end

    test "sets status to succeeded", %{item: item} do
      changeset = QueueItem.succeed_changeset(item, %{})

      assert changeset.changes.status == "succeeded"
    end

    test "stores result data", %{item: item} do
      result = %{
        "response" => "Hello, world!",
        "tokens" => 150,
        "model" => "claude-3-5-sonnet",
        "duration_ms" => 1234
      }

      changeset = QueueItem.succeed_changeset(item, result)

      assert changeset.changes.result == result
    end

    test "clears locked_by field", %{item: item} do
      changeset = QueueItem.succeed_changeset(item, %{})

      assert changeset.changes.locked_by == nil
    end

    test "clears locked_at timestamp", %{item: item} do
      changeset = QueueItem.succeed_changeset(item, %{})

      assert changeset.changes.locked_at == nil
    end

    test "accepts empty result map", %{item: item} do
      changeset = QueueItem.succeed_changeset(item, %{})

      assert changeset.changes.result == %{}
    end

    test "accepts complex nested result structure", %{item: item} do
      result = %{
        "response" => "Test",
        "metadata" => %{
          "tokens" => %{"input" => 10, "output" => 20},
          "timing" => %{"start" => 0, "end" => 1000}
        },
        "headers" => %{"x-request-id" => "abc-123"}
      }

      changeset = QueueItem.succeed_changeset(item, result)

      assert changeset.changes.result == result
    end
  end

  describe "fail_changeset/2" do
    setup do
      item = insert_queue_item(%{status: "running", locked_by: "worker-1", attempt: 0})
      %{item: item}
    end

    test "sets status to failed", %{item: item} do
      changeset = QueueItem.fail_changeset(item, %{})

      assert changeset.changes.status == "failed"
    end

    test "stores error data", %{item: item} do
      error = %{
        "type" => "api_error",
        "message" => "Rate limit exceeded",
        "code" => 429,
        "retry_after" => 60
      }

      changeset = QueueItem.fail_changeset(item, error)

      assert changeset.changes.error == error
    end

    test "increments attempt counter from 0 to 1", %{item: item} do
      changeset = QueueItem.fail_changeset(item, %{})

      assert changeset.changes.attempt == 1
    end

    test "increments attempt counter from existing value" do
      item = insert_queue_item(%{status: "running", attempt: 2})
      changeset = QueueItem.fail_changeset(item, %{})

      assert changeset.changes.attempt == 3
    end

    test "clears locked_by field", %{item: item} do
      changeset = QueueItem.fail_changeset(item, %{})

      assert changeset.changes.locked_by == nil
    end

    test "clears locked_at timestamp", %{item: item} do
      changeset = QueueItem.fail_changeset(item, %{})

      assert changeset.changes.locked_at == nil
    end

    test "accepts complex error structure", %{item: item} do
      error = %{
        "type" => "timeout",
        "message" => "Request timed out after 30s",
        "stack" => ["line 1", "line 2", "line 3"],
        "context" => %{"request_id" => "xyz", "worker" => "worker-1"}
      }

      changeset = QueueItem.fail_changeset(item, error)

      assert changeset.changes.error == error
    end
  end

  describe "requeue_changeset/2" do
    setup do
      item =
        insert_queue_item(%{status: "failed", priority: 100, locked_by: "worker-1", attempt: 2})

      %{item: item}
    end

    test "sets status to queued", %{item: item} do
      changeset = QueueItem.requeue_changeset(item)

      assert changeset.changes.status == "queued"
    end

    test "preserves existing priority by default", %{item: item} do
      changeset = QueueItem.requeue_changeset(item)

      assert changeset.changes.priority == 100
    end

    test "accepts custom priority value", %{item: item} do
      changeset = QueueItem.requeue_changeset(item, 50)

      assert changeset.changes.priority == 50
    end

    test "clears locked_by field", %{item: item} do
      changeset = QueueItem.requeue_changeset(item)

      assert changeset.changes.locked_by == nil
    end

    test "clears locked_at timestamp", %{item: item} do
      changeset = QueueItem.requeue_changeset(item)

      assert changeset.changes.locked_at == nil
    end

    test "preserves attempt count", %{item: item} do
      changeset = QueueItem.requeue_changeset(item)

      # Attempt count is NOT changed by requeue
      refute Map.has_key?(changeset.changes, :attempt)
      # Original attempt count remains in the struct
      assert item.attempt == 2
    end

    test "can requeue with lower priority for backoff", %{item: item} do
      changeset = QueueItem.requeue_changeset(item, 10)

      assert changeset.changes.status == "queued"
      assert changeset.changes.priority == 10
    end

    test "can requeue with higher priority for urgent retry", %{item: item} do
      changeset = QueueItem.requeue_changeset(item, 200)

      assert changeset.changes.status == "queued"
      assert changeset.changes.priority == 200
    end

    test "accepts nil priority to use default", %{item: item} do
      changeset = QueueItem.requeue_changeset(item, nil)

      assert changeset.changes.priority == item.priority
    end
  end

  describe "schema associations" do
    test "has_many runs association" do
      item = insert_queue_item()

      # Verify association exists in schema
      assert %Ecto.Association.Has{} = QueueItem.__schema__(:association, :runs)
      assert QueueItem.__schema__(:association, :runs).queryable == Prismatic.Prompts.QueueRun
    end
  end

  # Helper functions

  defp valid_queue_attrs do
    %{
      uuid: Ecto.UUID.generate(),
      source: "test_source",
      client: "test_client",
      payload: %{"test" => "data"}
    }
  end

  defp insert_queue_item(attrs \\ %{}) do
    base_attrs = valid_queue_attrs()
    merged_attrs = Map.merge(base_attrs, attrs)

    changeset = QueueItem.create_changeset(merged_attrs)
    {:ok, item} = Repo.insert(changeset)
    item
  end
end
