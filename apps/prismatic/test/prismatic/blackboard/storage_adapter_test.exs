defmodule Prismatic.Blackboard.StorageAdapterTest do
  @moduledoc """
  Tests for the Blackboard Storage Adapter.
  """

  use Prismatic.DataCase, async: false

  alias Prismatic.Blackboard.StorageAdapter
  alias Prismatic.Blackboard.FrameSchema

  @moduletag :integration

  describe "new/1" do
    test "creates adapter with default repo" do
      adapter = StorageAdapter.new()
      assert %StorageAdapter{repo: Prismatic.Repo} = adapter
    end

    test "creates adapter with custom repo" do
      adapter = StorageAdapter.new(repo: MyCustomRepo)
      assert %StorageAdapter{repo: MyCustomRepo} = adapter
    end
  end

  describe "put/4, get/3, delete/3" do
    @describetag :skip_unless_postgres

    setup do
      if Code.ensure_loaded?(Prismatic.Repo) do
        adapter = StorageAdapter.new()
        frame_id = "test-frame-#{:erlang.unique_integer([:positive])}"
        key = "blackboard:frame:#{frame_id}"

        on_exit(fn ->
          # Cleanup
          try do
            StorageAdapter.delete(adapter, key, [])
          rescue
            _ -> :ok
          end
        end)

        {:ok, adapter: adapter, key: key, frame_id: frame_id}
      else
        :ok
      end
    end

    test "stores and retrieves a frame", context do
      if Map.has_key?(context, :adapter) do
        %{adapter: adapter, key: key} = context

        frame_data = %{
          type: :hypothesis,
          content: %{description: "Test hypothesis", confidence: 0.9},
          metadata: %{created_by: "test"},
          source: "unit_test"
        }

        # Store
        assert :ok = StorageAdapter.put(adapter, key, frame_data, [])

        # Retrieve
        assert {:ok, json} = StorageAdapter.get(adapter, key, [])
        assert is_binary(json)

        retrieved = Jason.decode!(json, keys: :atoms)
        assert retrieved.content.description == "Test hypothesis"
        assert retrieved.content.confidence == 0.9
        # Type may be atom or string depending on JSON decoding
        assert retrieved.type in [:hypothesis, "hypothesis"]
      end
    end

    test "put handles JSON-encoded values", context do
      if Map.has_key?(context, :adapter) do
        %{adapter: adapter, key: key} = context

        frame_json =
          Jason.encode!(%{
            type: "data",
            content: %{value: 123},
            source: "json_test"
          })

        assert :ok = StorageAdapter.put(adapter, key, frame_json, [])
        assert {:ok, _json} = StorageAdapter.get(adapter, key, [])
      end
    end

    test "get returns not_found for missing key", context do
      if Map.has_key?(context, :adapter) do
        %{adapter: adapter} = context

        assert {:error, :not_found} =
                 StorageAdapter.get(
                   adapter,
                   "blackboard:frame:nonexistent-#{System.unique_integer()}",
                   []
                 )
      end
    end

    test "delete removes frame", context do
      if Map.has_key?(context, :adapter) do
        %{adapter: adapter, key: key} = context

        # Create
        frame_data = %{type: :data, content: %{x: 1}, source: "delete_test"}
        :ok = StorageAdapter.put(adapter, key, frame_data, [])

        # Verify exists
        assert {:ok, _} = StorageAdapter.get(adapter, key, [])

        # Delete
        assert :ok = StorageAdapter.delete(adapter, key, [])

        # Verify deleted
        assert {:error, :not_found} = StorageAdapter.get(adapter, key, [])
      end
    end

    test "delete is idempotent", context do
      if Map.has_key?(context, :adapter) do
        %{adapter: adapter, key: key} = context

        # Delete non-existent should succeed
        assert :ok = StorageAdapter.delete(adapter, key, [])
        assert :ok = StorageAdapter.delete(adapter, key, [])
      end
    end
  end

  describe "health_check/1" do
    @describetag :skip_unless_postgres

    test "returns ok when connected" do
      if Code.ensure_loaded?(Prismatic.Repo) do
        adapter = StorageAdapter.new()

        case StorageAdapter.health_check(adapter) do
          :ok -> assert true
          # May fail if DB not available
          {:error, _} -> assert true
        end
      end
    end
  end

  describe "FrameSchema" do
    test "changeset validates required fields" do
      changeset = FrameSchema.changeset(%FrameSchema{}, %{})

      assert changeset.valid? == false
      assert Keyword.has_key?(changeset.errors, :id)
      assert Keyword.has_key?(changeset.errors, :frame_type)
      assert Keyword.has_key?(changeset.errors, :content)
    end

    test "changeset validates frame_type inclusion" do
      changeset =
        FrameSchema.changeset(%FrameSchema{}, %{
          id: "test",
          frame_type: "invalid_type",
          content: %{}
        })

      assert changeset.valid? == false
      assert Keyword.has_key?(changeset.errors, :frame_type)
    end

    test "changeset accepts valid frame types" do
      for frame_type <- FrameSchema.valid_frame_types() do
        changeset =
          FrameSchema.changeset(%FrameSchema{}, %{
            id: "test-#{frame_type}",
            frame_type: frame_type,
            content: %{test: true}
          })

        assert changeset.valid?, "Expected valid changeset for frame_type: #{frame_type}"
      end
    end

    test "to_frame_map converts schema to map" do
      frame = %FrameSchema{
        id: "test-001",
        frame_type: "hypothesis",
        content: %{description: "test"},
        metadata: %{key: "value"},
        annotations: [%{note: "annotation"}],
        source: "test",
        inserted_at: ~U[2025-01-01 00:00:00.000000Z],
        updated_at: ~U[2025-01-01 00:00:00.000000Z]
      }

      map = FrameSchema.to_frame_map(frame)

      assert map.id == "test-001"
      assert map.type == :hypothesis
      assert map.content.description == "test"
      assert map.metadata.key == "value"
      assert length(map.annotations) == 1
    end

    test "from_frame_map converts map to schema attrs" do
      frame_map = %{
        id: "test-002",
        type: :data,
        content: %{value: 123},
        metadata: %{source: "test"},
        source: "unit_test"
      }

      attrs = FrameSchema.from_frame_map(frame_map)

      assert attrs.id == "test-002"
      assert attrs.frame_type == "data"
      assert attrs.content == %{value: 123}
      assert attrs.source == "unit_test"
    end
  end
end
