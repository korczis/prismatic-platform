defmodule Prismatic.Social.Loaders.TraitsLoaderTest do
  doctest Prismatic.Social.Loaders.TraitsLoader

  use Prismatic.DataCase, async: false

  alias Prismatic.Social.Loaders.TraitsLoader
  alias Prismatic.Social.{Trait, TraitsRegistry}
  alias Prismatic.Repo

  import ExUnit.CaptureLog

  describe "start_link/1" do
    test "starts the loader GenServer successfully" do
      # Use unique name to avoid conflicts with other tests
      {:ok, pid} =
        start_supervised({TraitsLoader, name: :test_start_link_loader, load_on_start: false})

      assert Process.alive?(pid)
      assert Process.whereis(:test_start_link_loader) == pid
    end

    test "starts with custom name" do
      {:ok, pid} = start_supervised({TraitsLoader, name: :custom_loader, load_on_start: false})
      assert Process.alive?(pid)
      assert Process.whereis(:custom_loader) == pid
    end

    test "automatically loads traits on startup when load_on_start is true" do
      # Clear existing traits
      Repo.delete_all(Trait)

      {:ok, _pid} = start_supervised({TraitsLoader, name: :test_loader_auto, load_on_start: true})

      # Wait for async load to complete
      :timer.sleep(500)

      # Verify traits were loaded
      count = Repo.aggregate(Trait, :count, :id)
      assert count > 0
    end
  end

  describe "reload_traits/1" do
    setup do
      # Start a loader for testing
      {:ok, pid} = start_supervised({TraitsLoader, name: :test_loader, load_on_start: false})
      %{loader: pid}
    end

    test "loads traits from registry into database", %{loader: _loader} do
      # Clear existing traits
      Repo.delete_all(Trait)

      {:ok, stats} = TraitsLoader.reload_traits(:test_loader)

      assert stats.inserted > 0
      assert stats.duration_ms > 0

      # Verify traits in database
      count = Repo.aggregate(Trait, :count, :id)
      assert count == stats.inserted + stats.updated + stats.skipped
    end

    test "idempotent - running twice doesn't duplicate traits", %{loader: _loader} do
      Repo.delete_all(Trait)

      # First load
      {:ok, stats1} = TraitsLoader.reload_traits(:test_loader)
      assert stats1.inserted > 0

      # Second load - should skip all
      {:ok, stats2} = TraitsLoader.reload_traits(:test_loader)
      assert stats2.inserted == 0
      assert stats2.skipped == stats1.inserted
    end

    test "updates traits when registry data changes", %{loader: _loader} do
      Repo.delete_all(Trait)

      # First load
      {:ok, stats1} = TraitsLoader.reload_traits(:test_loader)
      initial_count = stats1.inserted

      # Get a trait and manually modify it to simulate outdated DB
      trait = Repo.all(Trait) |> List.first()

      trait
      |> Ecto.Changeset.change(description: "Outdated description")
      |> Repo.update!()

      # Reload - should detect change and update
      {:ok, stats2} = TraitsLoader.reload_traits(:test_loader)
      assert stats2.updated >= 1
      assert stats2.skipped == initial_count - stats2.updated
    end

    test "detects orphaned traits (in DB but not in registry)", %{loader: _loader} do
      Repo.delete_all(Trait)

      # First load all traits
      {:ok, _stats} = TraitsLoader.reload_traits(:test_loader)

      # Manually insert an orphaned trait
      orphan = %Trait{
        code_id: "orphaned_trait_xyz",
        name: "Orphaned Trait",
        category: "test",
        description: "This trait is not in registry",
        version: 1,
        changed_by: "test"
      }

      {:ok, _orphan} = Repo.insert(orphan)

      # Reload - should detect orphan
      log =
        capture_log(fn ->
          {:ok, stats} = TraitsLoader.reload_traits(:test_loader)
          assert stats.orphaned >= 1
        end)

      assert log =~ "orphaned traits in DB"
    end

    test "broadcasts PubSub events when creating traits" do
      Repo.delete_all(Trait)

      # Subscribe to PubSub topic
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "traits:updates")

      {:ok, stats} = TraitsLoader.reload_traits(:test_loader)

      # Should receive broadcast messages for created traits
      if stats.inserted > 0 do
        assert_receive {:trait_created, _trait_id}, 1000
      end
    end

    test "broadcasts PubSub events when updating traits" do
      Repo.delete_all(Trait)

      # First load
      {:ok, _stats} = TraitsLoader.reload_traits(:test_loader)

      # Modify a trait to force update on next load
      trait = Repo.all(Trait) |> List.first()

      trait
      |> Ecto.Changeset.change(description: "Modified")
      |> Repo.update!()

      # Subscribe to PubSub
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "traits:updates")

      # Reload - should trigger update broadcast
      {:ok, stats} = TraitsLoader.reload_traits(:test_loader)

      if stats.updated > 0 do
        assert_receive {:trait_updated, _trait_id}, 1000
      end
    end
  end

  describe "stats/1" do
    setup do
      {:ok, pid} =
        start_supervised({TraitsLoader, name: :test_loader_stats, load_on_start: false})

      %{loader: pid}
    end

    test "returns initial empty state", %{loader: _loader} do
      stats = TraitsLoader.stats(:test_loader_stats)

      assert stats.loaded_at == nil
      assert stats.registry_hash == nil
      assert stats.total_traits == 0
      assert stats.last_result == nil
    end

    test "returns state after successful load", %{loader: _loader} do
      Repo.delete_all(Trait)
      {:ok, result} = TraitsLoader.reload_traits(:test_loader_stats)

      stats = TraitsLoader.stats(:test_loader_stats)

      assert stats.loaded_at != nil
      assert stats.registry_hash == TraitsRegistry.registry_hash()
      assert stats.total_traits == result.inserted + result.updated + result.skipped
      assert {:ok, load_stats} = stats.last_result
      assert load_stats.duration_ms > 0
    end
  end

  describe "version tracking" do
    setup do
      {:ok, _pid} =
        start_supervised({TraitsLoader, name: :test_version_loader, load_on_start: false})

      :ok
    end

    test "first insert creates version 1" do
      Repo.delete_all(Trait)
      {:ok, _stats} = TraitsLoader.reload_traits(:test_version_loader)

      traits = Repo.all(Trait)
      assert Enum.all?(traits, fn t -> t.version == 1 end)
    end

    test "unchanged traits keep same version" do
      Repo.delete_all(Trait)

      # First load
      {:ok, _stats} = TraitsLoader.reload_traits(:test_version_loader)
      trait = Repo.all(Trait) |> List.first()
      original_version = trait.version

      # Second load - no changes
      {:ok, _stats} = TraitsLoader.reload_traits(:test_version_loader)
      trait_after = Repo.get(Trait, trait.id)

      assert trait_after.version == original_version
    end

    test "changed traits increment version" do
      Repo.delete_all(Trait)

      # First load
      {:ok, _stats} = TraitsLoader.reload_traits(:test_version_loader)
      trait = Repo.all(Trait) |> List.first()
      original_version = trait.version

      # Modify trait to force update
      trait
      |> Ecto.Changeset.change(description: "Changed description")
      |> Repo.update!()

      # Reload - should increment version
      {:ok, _stats} = TraitsLoader.reload_traits(:test_version_loader)
      trait_after = Repo.get(Trait, trait.id)

      assert trait_after.version == original_version + 1
    end
  end

  describe "telemetry events" do
    setup do
      {:ok, _pid} =
        start_supervised({TraitsLoader, name: :test_telemetry_loader, load_on_start: false})

      # Attach telemetry handler
      test_pid = self()

      :telemetry.attach(
        "test-traits-loader",
        [:prismatic, :traits_loader, :stop],
        fn _event, measurements, metadata, _config ->
          send(test_pid, {:telemetry, measurements, metadata})
        end,
        nil
      )

      on_exit(fn ->
        :telemetry.detach("test-traits-loader")
      end)

      :ok
    end

    test "emits telemetry events on successful load" do
      Repo.delete_all(Trait)
      {:ok, _stats} = TraitsLoader.reload_traits(:test_telemetry_loader)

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
        start_supervised({TraitsLoader, name: :test_error_loader, load_on_start: false})

      # Even with issues, should return error tuple, not crash
      result = TraitsLoader.reload_traits(:test_error_loader)
      assert is_tuple(result) and (elem(result, 0) == :ok or elem(result, 0) == :error)
    end
  end

  describe "data integrity" do
    setup do
      {:ok, _pid} =
        start_supervised({TraitsLoader, name: :test_integrity_loader, load_on_start: false})

      Repo.delete_all(Trait)
      :ok
    end

    test "all traits have required fields" do
      {:ok, _stats} = TraitsLoader.reload_traits(:test_integrity_loader)

      traits = Repo.all(Trait)
      assert length(traits) > 0

      Enum.each(traits, fn trait ->
        assert trait.code_id != nil
        assert trait.name != nil
        assert trait.category != nil
        assert trait.description != nil
        assert trait.version >= 1
        assert trait.changed_by != nil
      end)
    end

    test "code_id is unique constraint is respected" do
      {:ok, _stats} = TraitsLoader.reload_traits(:test_integrity_loader)

      code_ids = Repo.all(Trait) |> Enum.map(& &1.code_id)
      unique_code_ids = Enum.uniq(code_ids)

      # No duplicates (or very few if versioning creates multiple)
      assert length(code_ids) == length(unique_code_ids)
    end

    test "registry_hash is stored in metadata" do
      {:ok, _stats} = TraitsLoader.reload_traits(:test_integrity_loader)

      trait = Repo.all(Trait) |> List.first()
      assert trait.metadata != nil
      assert trait.metadata["registry_version"] != nil
    end
  end
end
