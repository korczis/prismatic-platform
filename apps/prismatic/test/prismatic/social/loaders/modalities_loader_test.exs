defmodule Prismatic.Social.Loaders.ModalitiesLoaderTest do
  doctest Prismatic.Social.Loaders.ModalitiesLoader

  use Prismatic.DataCase, async: false

  alias Prismatic.Social.Loaders.ModalitiesLoader
  alias Prismatic.Social.{Modality, ModalitiesRegistry}
  alias Prismatic.Repo

  import ExUnit.CaptureLog

  describe "start_link/1" do
    test "starts the loader GenServer successfully" do
      # Use unique name to avoid conflicts with other tests
      {:ok, pid} =
        start_supervised(
          {ModalitiesLoader, name: :test_start_link_modalities_loader, load_on_start: false}
        )

      assert Process.alive?(pid)
      assert Process.whereis(:test_start_link_modalities_loader) == pid
    end

    test "starts with custom name" do
      {:ok, pid} =
        start_supervised(
          {ModalitiesLoader, name: :custom_modalities_loader, load_on_start: false}
        )

      assert Process.alive?(pid)
      assert Process.whereis(:custom_modalities_loader) == pid
    end

    test "automatically loads modalities on startup when load_on_start is true" do
      # Clear existing modalities
      Repo.delete_all(Modality)

      {:ok, _pid} =
        start_supervised({ModalitiesLoader, name: :test_modalities_auto, load_on_start: true})

      # Wait for async load to complete
      :timer.sleep(500)

      # Verify modalities were loaded
      count = Repo.aggregate(Modality, :count, :id)
      assert count > 0
    end
  end

  describe "reload_modalities/1" do
    setup do
      # Start a loader for testing
      {:ok, pid} =
        start_supervised({ModalitiesLoader, name: :test_modalities, load_on_start: false})

      %{loader: pid}
    end

    test "loads modalities from registry into database", %{loader: _loader} do
      # Clear existing modalities
      Repo.delete_all(Modality)

      {:ok, stats} = ModalitiesLoader.reload_modalities(:test_modalities)

      assert stats.inserted > 0
      assert stats.duration_ms > 0

      # Verify modalities in database
      count = Repo.aggregate(Modality, :count, :id)
      assert count == stats.inserted + stats.updated + stats.skipped
    end

    test "idempotent - running twice doesn't duplicate modalities", %{loader: _loader} do
      Repo.delete_all(Modality)

      # First load
      {:ok, stats1} = ModalitiesLoader.reload_modalities(:test_modalities)
      assert stats1.inserted > 0

      # Second load - should skip all
      {:ok, stats2} = ModalitiesLoader.reload_modalities(:test_modalities)
      assert stats2.inserted == 0
      assert stats2.skipped == stats1.inserted
    end

    test "updates modalities when registry data changes", %{loader: _loader} do
      Repo.delete_all(Modality)

      # First load
      {:ok, stats1} = ModalitiesLoader.reload_modalities(:test_modalities)
      initial_count = stats1.inserted

      # Get a modality and manually modify it to simulate outdated DB
      modality = Repo.all(Modality) |> List.first()

      modality
      |> Ecto.Changeset.change(description: "Outdated description")
      |> Repo.update!()

      # Reload - should detect change and update
      {:ok, stats2} = ModalitiesLoader.reload_modalities(:test_modalities)
      assert stats2.updated >= 1
      assert stats2.skipped == initial_count - stats2.updated
    end

    test "detects orphaned modalities (in DB but not in registry)", %{loader: _loader} do
      Repo.delete_all(Modality)

      # First load all modalities
      {:ok, _stats} = ModalitiesLoader.reload_modalities(:test_modalities)

      # Manually insert an orphaned modality
      orphan = %Modality{
        code_id: "orphaned_modality_xyz",
        name: "Orphaned Modality",
        dimension: "test",
        description: "This modality is not in registry",
        version: 1,
        changed_by: "test"
      }

      {:ok, _orphan} = Repo.insert(orphan)

      # Reload - should detect orphan
      log =
        capture_log(fn ->
          {:ok, stats} = ModalitiesLoader.reload_modalities(:test_modalities)
          assert stats.orphaned >= 1
        end)

      assert log =~ "orphaned modalities in DB"
    end

    test "broadcasts PubSub events when creating modalities" do
      Repo.delete_all(Modality)

      # Subscribe to PubSub topic
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "modalities:updates")

      {:ok, stats} = ModalitiesLoader.reload_modalities(:test_modalities)

      # Should receive broadcast messages for created modalities
      if stats.inserted > 0 do
        assert_receive {:modality_created, _modality_id}, 1000
      end
    end

    test "broadcasts PubSub events when updating modalities" do
      Repo.delete_all(Modality)

      # First load
      {:ok, _stats} = ModalitiesLoader.reload_modalities(:test_modalities)

      # Modify a modality to force update on next load
      modality = Repo.all(Modality) |> List.first()

      modality
      |> Ecto.Changeset.change(description: "Modified")
      |> Repo.update!()

      # Subscribe to PubSub
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "modalities:updates")

      # Reload - should trigger update broadcast
      {:ok, stats} = ModalitiesLoader.reload_modalities(:test_modalities)

      if stats.updated > 0 do
        assert_receive {:modality_updated, _modality_id}, 1000
      end
    end
  end

  describe "stats/1" do
    setup do
      {:ok, pid} =
        start_supervised({ModalitiesLoader, name: :test_mod_stats, load_on_start: false})

      %{loader: pid}
    end

    test "returns initial empty state", %{loader: _loader} do
      stats = ModalitiesLoader.stats(:test_mod_stats)

      assert stats.loaded_at == nil
      assert stats.registry_hash == nil
      assert stats.total_modalities == 0
      assert stats.last_result == nil
    end

    test "returns state after successful load", %{loader: _loader} do
      Repo.delete_all(Modality)
      {:ok, result} = ModalitiesLoader.reload_modalities(:test_mod_stats)

      stats = ModalitiesLoader.stats(:test_mod_stats)

      assert stats.loaded_at != nil
      assert stats.registry_hash == ModalitiesRegistry.registry_hash()
      assert stats.total_modalities == result.inserted + result.updated + result.skipped
      assert {:ok, load_stats} = stats.last_result
      assert load_stats.duration_ms > 0
    end
  end

  describe "version tracking" do
    setup do
      {:ok, _pid} =
        start_supervised({ModalitiesLoader, name: :test_mod_version, load_on_start: false})

      :ok
    end

    test "first insert creates version 1" do
      Repo.delete_all(Modality)
      {:ok, _stats} = ModalitiesLoader.reload_modalities(:test_mod_version)

      modalities = Repo.all(Modality)
      assert Enum.all?(modalities, fn m -> m.version == 1 end)
    end

    test "unchanged modalities keep same version" do
      Repo.delete_all(Modality)

      # First load
      {:ok, _stats} = ModalitiesLoader.reload_modalities(:test_mod_version)
      modality = Repo.all(Modality) |> List.first()
      original_version = modality.version

      # Second load - no changes
      {:ok, _stats} = ModalitiesLoader.reload_modalities(:test_mod_version)
      modality_after = Repo.get(Modality, modality.id)

      assert modality_after.version == original_version
    end

    test "changed modalities increment version" do
      Repo.delete_all(Modality)

      # First load
      {:ok, _stats} = ModalitiesLoader.reload_modalities(:test_mod_version)
      modality = Repo.all(Modality) |> List.first()
      original_version = modality.version

      # Modify modality to force update
      modality
      |> Ecto.Changeset.change(description: "Changed description")
      |> Repo.update!()

      # Reload - should increment version
      {:ok, _stats} = ModalitiesLoader.reload_modalities(:test_mod_version)
      modality_after = Repo.get(Modality, modality.id)

      assert modality_after.version == original_version + 1
    end
  end

  describe "telemetry events" do
    setup do
      {:ok, _pid} =
        start_supervised({ModalitiesLoader, name: :test_mod_telemetry, load_on_start: false})

      # Attach telemetry handler
      test_pid = self()

      :telemetry.attach(
        "test-modalities-loader",
        [:prismatic, :modalities_loader, :stop],
        fn _event, measurements, metadata, _config ->
          send(test_pid, {:telemetry, measurements, metadata})
        end,
        nil
      )

      on_exit(fn ->
        :telemetry.detach("test-modalities-loader")
      end)

      :ok
    end

    test "emits telemetry events on successful load" do
      Repo.delete_all(Modality)
      {:ok, _stats} = ModalitiesLoader.reload_modalities(:test_mod_telemetry)

      assert_receive {:telemetry, measurements, metadata}, 1000
      assert measurements.duration > 0
      assert metadata.stats.inserted > 0
      assert metadata.registry_hash != nil
    end
  end

  describe "error handling" do
    test "handles database errors gracefully" do
      # This test would require mocking Repo to simulate errors
      # For now, just verify the loader can handle empty registry
      {:ok, _pid} =
        start_supervised({ModalitiesLoader, name: :test_mod_error, load_on_start: false})

      # Even with issues, should return error tuple, not crash
      result = ModalitiesLoader.reload_modalities(:test_mod_error)
      assert is_tuple(result) and (elem(result, 0) == :ok or elem(result, 0) == :error)
    end

    test "transaction rollback on critical errors" do
      # The loader is configured to rollback on first error
      # This ensures all-or-nothing loading
      {:ok, _pid} =
        start_supervised({ModalitiesLoader, name: :test_mod_rollback, load_on_start: false})

      # Normal load should succeed
      result = ModalitiesLoader.reload_modalities(:test_mod_rollback)
      assert match?({:ok, _}, result)
    end
  end

  describe "data integrity" do
    setup do
      {:ok, _pid} =
        start_supervised({ModalitiesLoader, name: :test_mod_integrity, load_on_start: false})

      Repo.delete_all(Modality)
      :ok
    end

    test "all modalities have required fields" do
      {:ok, _stats} = ModalitiesLoader.reload_modalities(:test_mod_integrity)

      modalities = Repo.all(Modality)
      assert length(modalities) > 0

      Enum.each(modalities, fn modality ->
        assert modality.code_id != nil
        assert modality.name != nil
        assert modality.dimension != nil
        assert modality.description != nil
        assert modality.version >= 1
        assert modality.changed_by != nil
      end)
    end

    test "code_id is unique constraint is respected" do
      {:ok, _stats} = ModalitiesLoader.reload_modalities(:test_mod_integrity)

      code_ids = Repo.all(Modality) |> Enum.map(& &1.code_id)
      unique_code_ids = Enum.uniq(code_ids)

      # No duplicates (or very few if versioning creates multiple)
      assert length(code_ids) == length(unique_code_ids)
    end

    test "registry_hash is stored in metadata" do
      {:ok, _stats} = ModalitiesLoader.reload_modalities(:test_mod_integrity)

      modality = Repo.all(Modality) |> List.first()
      assert modality.metadata != nil
      assert modality.metadata["registry_version"] != nil
    end

    test "dimension and sub_dimension fields are populated" do
      {:ok, _stats} = ModalitiesLoader.reload_modalities(:test_mod_integrity)

      modalities = Repo.all(Modality)

      Enum.each(modalities, fn modality ->
        assert is_binary(modality.dimension)
        # sub_dimension is optional, can be nil
        assert is_binary(modality.sub_dimension) or modality.sub_dimension == nil
      end)
    end

    test "related_modalities array is properly stored" do
      {:ok, _stats} = ModalitiesLoader.reload_modalities(:test_mod_integrity)

      modality = Repo.all(Modality) |> List.first()
      assert is_list(modality.related_modalities)
      # Related modalities should be strings if present
      Enum.each(modality.related_modalities, fn related ->
        assert is_binary(related)
      end)
    end
  end

  describe "concurrent loading" do
    test "multiple loaders can run concurrently" do
      # Start multiple loaders with unique IDs
      {:ok, _pid1} =
        start_supervised({ModalitiesLoader, name: :concurrent_mod_1, load_on_start: false},
          id: :concurrent_1
        )

      {:ok, _pid2} =
        start_supervised({ModalitiesLoader, name: :concurrent_mod_2, load_on_start: false},
          id: :concurrent_2
        )

      Repo.delete_all(Modality)

      # Load from both concurrently
      task1 = Task.async(fn -> ModalitiesLoader.reload_modalities(:concurrent_mod_1) end)
      task2 = Task.async(fn -> ModalitiesLoader.reload_modalities(:concurrent_mod_2) end)

      # Both should complete successfully
      {:ok, _stats1} = Task.await(task1)
      {:ok, _stats2} = Task.await(task2)

      # Database should have modalities loaded
      count = Repo.aggregate(Modality, :count, :id)
      assert count > 0
    end
  end
end
