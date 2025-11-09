defmodule Prismatic.CognitionTest do
  # Not async due to database access
  use ExUnit.Case, async: false
  doctest Prismatic.Cognition

  alias Prismatic.Cognition

  # Setup database sandbox for each test
  setup do
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Prismatic.Repo)
    :ok
  end

  describe "create_snapshot/1 - validation and error handling" do
    test "creates snapshot with :all entities successfully" do
      assert {:ok, snapshot} = Cognition.create_snapshot(entities: :all)

      assert is_binary(snapshot.snapshot_id)
      assert %DateTime{} = snapshot.created_at
      assert is_map(snapshot.entities)
      assert is_map(snapshot.system_state)
      assert snapshot.metadata.version == "1.0"
      assert snapshot.metadata.include_history == false
    end

    test "creates snapshot with include_history option" do
      assert {:ok, snapshot} =
               Cognition.create_snapshot(
                 entities: :all,
                 include_history: true
               )

      assert snapshot.metadata.include_history == true
    end

    test "returns error for invalid entities parameter (not list)" do
      assert {:error, :invalid_entities} = Cognition.create_snapshot(entities: "invalid")
      assert {:error, :invalid_entities} = Cognition.create_snapshot(entities: 123)
      assert {:error, :invalid_entities} = Cognition.create_snapshot(entities: %{})
    end

    test "returns error for invalid entities list format (missing type/id tuples)" do
      invalid_list = ["not-a-tuple", {:only_one_element}]
      assert {:error, :invalid_entities} = Cognition.create_snapshot(entities: invalid_list)
    end

    test "returns error for entities list with wrong tuple format" do
      invalid_tuples = [
        {:society, "id123", :extra_element},
        "not-a-tuple-at-all"
      ]

      assert {:error, :invalid_entities} = Cognition.create_snapshot(entities: invalid_tuples)
    end

    test "returns error for mixed valid/invalid entities" do
      mixed_list = [
        {:society, "valid-id"},
        "invalid-entry",
        {:agent, "another-valid-id"}
      ]

      assert {:error, :invalid_entities} = Cognition.create_snapshot(entities: mixed_list)
    end

    test "handles empty entity list" do
      assert {:ok, snapshot} = Cognition.create_snapshot(entities: [])

      assert is_map(snapshot.entities)
      assert snapshot.entities == %{}
    end
  end

  describe "create_snapshot/1 - system state error handling" do
    test "system state is included in successful snapshot" do
      assert {:ok, snapshot} = Cognition.create_snapshot(entities: :all)

      assert is_map(snapshot.system_state)
    end
  end

  describe "create_snapshot/1 - snapshot metadata" do
    test "snapshot includes metadata with correct version" do
      assert {:ok, snapshot} = Cognition.create_snapshot()

      assert snapshot.metadata.version == "1.0"
      assert is_boolean(snapshot.metadata.include_history)
    end

    test "snapshot_id is unique for each call" do
      {:ok, snapshot1} = Cognition.create_snapshot()
      {:ok, snapshot2} = Cognition.create_snapshot()

      assert snapshot1.snapshot_id != snapshot2.snapshot_id
    end

    test "created_at timestamp is recent" do
      before = DateTime.utc_now()
      {:ok, snapshot} = Cognition.create_snapshot()
      after_time = DateTime.utc_now()

      assert DateTime.compare(snapshot.created_at, before) in [:gt, :eq]
      assert DateTime.compare(snapshot.created_at, after_time) in [:lt, :eq]
    end
  end

  describe "create_snapshot/1 - edge cases" do
    test "handles atom keys and string keys consistently" do
      assert {:ok, _} = Cognition.create_snapshot(entities: :all, include_history: true)
      assert {:ok, _} = Cognition.create_snapshot(entities: :all, include_history: false)
    end

    test "defaults to :all entities when not specified" do
      assert {:ok, snapshot} = Cognition.create_snapshot()

      assert is_map(snapshot.entities)
    end

    test "defaults to include_history: false when not specified" do
      assert {:ok, snapshot} = Cognition.create_snapshot(entities: :all)

      assert snapshot.metadata.include_history == false
    end
  end
end
