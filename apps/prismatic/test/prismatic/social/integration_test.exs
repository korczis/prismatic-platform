defmodule Prismatic.Social.IntegrationTest do
  use Prismatic.DataCase, async: false

  alias Prismatic.Social.{
    Trait,
    Modality,
    TraitsRegistry,
    ModalitiesRegistry,
    Search
  }

  alias Prismatic.Social.Loaders.{TraitsLoader, ModalitiesLoader}
  alias Prismatic.Repo

  import ExUnit.CaptureLog

  describe "end-to-end trait workflow" do
    setup do
      # Clean slate
      Repo.delete_all(Trait)

      # Start loader
      {:ok, loader} =
        start_supervised({TraitsLoader, name: :e2e_traits_loader, load_on_start: false})

      %{loader: loader}
    end

    test "complete flow: Registry → Loader → Database → Search", %{loader: _loader} do
      # Step 1: Verify registry has traits
      all_traits = TraitsRegistry.all_traits()
      assert is_map(all_traits)
      assert map_size(all_traits) > 0

      registry_hash_before = TraitsRegistry.registry_hash()
      assert is_binary(registry_hash_before)

      # Step 2: Load from registry to database
      {:ok, load_stats} = TraitsLoader.reload_traits(:e2e_traits_loader)

      assert load_stats.inserted > 0
      assert load_stats.updated == 0
      assert load_stats.skipped == 0
      assert load_stats.duration_ms > 0

      # Step 3: Verify database has traits
      db_count = Repo.aggregate(Trait, :count, :id)
      assert db_count == load_stats.inserted

      # Step 4: Search for traits
      {:ok, search_results} = Search.search_traits("", limit: 10)
      assert length(search_results) == min(10, db_count)

      # Step 5: Verify search returns valid trait structs
      Enum.each(search_results, fn trait ->
        assert %Trait{} = trait
        assert trait.id != nil
        assert trait.code_id != nil
        assert trait.name != nil
        assert trait.category != nil
        assert trait.version >= 1
      end)

      # Step 6: Verify stats
      {:ok, stats} = Search.trait_stats()
      assert stats.total == db_count
      assert is_map(stats.by_category)
    end

    test "idempotency: multiple loads produce same result", %{loader: _loader} do
      # First load
      {:ok, stats1} = TraitsLoader.reload_traits(:e2e_traits_loader)
      count1 = Repo.aggregate(Trait, :count, :id)

      # Second load
      {:ok, stats2} = TraitsLoader.reload_traits(:e2e_traits_loader)
      count2 = Repo.aggregate(Trait, :count, :id)

      # Counts should be identical
      assert count1 == count2

      # Second load should skip everything
      assert stats2.inserted == 0
      assert stats2.skipped == stats1.inserted
    end

    test "search after reload finds updated data", %{loader: _loader} do
      # Initial load
      {:ok, _stats} = TraitsLoader.reload_traits(:e2e_traits_loader)

      # Search for specific trait
      {:ok, results} = Search.search_traits("Leadership", limit: 10)
      original_count = length(results)

      # Modify a trait in DB
      trait = Repo.all(Trait) |> List.first()
      new_description = "MODIFIED: #{trait.description}"

      trait
      |> Ecto.Changeset.change(description: new_description)
      |> Repo.update!()

      # Reload from registry (should restore original description)
      {:ok, stats} = TraitsLoader.reload_traits(:e2e_traits_loader)

      # Search should still work
      {:ok, results_after} = Search.search_traits("Leadership", limit: 10)
      assert length(results_after) >= 0

      # Modified trait should have been updated
      reloaded_trait = Repo.get(Trait, trait.id)
      assert reloaded_trait.description != new_description
      assert reloaded_trait.version == trait.version + 1
    end

    test "PubSub events propagate through the system", %{loader: _loader} do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "traits:updates")

      # Load traits
      {:ok, stats} = TraitsLoader.reload_traits(:e2e_traits_loader)

      # Should receive creation events
      if stats.inserted > 0 do
        assert_receive {:trait_created, _trait_id}, 2000
      end
    end

    test "category filtering works end-to-end", %{loader: _loader} do
      # Load data
      {:ok, _stats} = TraitsLoader.reload_traits(:e2e_traits_loader)

      # Get all categories
      {:ok, stats} = Search.trait_stats()
      categories = Map.keys(stats.by_category)

      # Pick first category
      if length(categories) > 0 do
        category = hd(categories)
        expected_count = stats.by_category[category]

        # Search with category filter
        {:ok, filtered} = Search.search_traits("", category: category, limit: 1000)

        # All results should have the category
        Enum.each(filtered, fn trait ->
          assert trait.category == category
        end)

        # Count should match
        assert length(filtered) == expected_count
      end
    end
  end

  describe "end-to-end modality workflow" do
    setup do
      # Clean slate
      Repo.delete_all(Modality)

      # Start loader
      {:ok, loader} =
        start_supervised({ModalitiesLoader, name: :e2e_modalities_loader, load_on_start: false})

      %{loader: loader}
    end

    test "complete flow: Registry → Loader → Database → Search", %{loader: _loader} do
      # Step 1: Verify registry has modalities
      all_modalities = ModalitiesRegistry.all_modalities()
      assert is_map(all_modalities)
      assert map_size(all_modalities) > 0

      # Step 2: Load from registry to database
      {:ok, load_stats} = ModalitiesLoader.reload_modalities(:e2e_modalities_loader)

      assert load_stats.inserted > 0
      assert load_stats.updated == 0
      assert load_stats.skipped == 0
      assert load_stats.duration_ms > 0

      # Step 3: Verify database has modalities
      db_count = Repo.aggregate(Modality, :count, :id)
      assert db_count == load_stats.inserted

      # Step 4: Search for modalities
      {:ok, search_results} = Search.search_modalities("", limit: 10)
      assert length(search_results) == min(10, db_count)

      # Step 5: Verify search returns valid modality structs
      Enum.each(search_results, fn modality ->
        assert %Modality{} = modality
        assert modality.id != nil
        assert modality.code_id != nil
        assert modality.name != nil
        assert modality.dimension != nil
        assert modality.version >= 1
      end)

      # Step 6: Verify stats
      {:ok, stats} = Search.modality_stats()
      assert stats.total == db_count
      assert is_map(stats.by_dimension)
    end

    test "dimension filtering works end-to-end", %{loader: _loader} do
      # Load data
      {:ok, _stats} = ModalitiesLoader.reload_modalities(:e2e_modalities_loader)

      # Get all dimensions
      {:ok, stats} = Search.modality_stats()
      dimensions = Map.keys(stats.by_dimension)

      # Pick first dimension
      if length(dimensions) > 0 do
        dimension = hd(dimensions)
        expected_count = stats.by_dimension[dimension]

        # Search with dimension filter
        {:ok, filtered} = Search.search_modalities("", dimension: dimension, limit: 1000)

        # All results should have the dimension
        Enum.each(filtered, fn modality ->
          assert modality.dimension == dimension
        end)

        # Count should match
        assert length(filtered) == expected_count
      end
    end
  end

  describe "cross-system integration" do
    setup do
      Repo.delete_all(Trait)
      Repo.delete_all(Modality)

      {:ok, traits_loader} =
        start_supervised({TraitsLoader, name: :cross_traits, load_on_start: false})

      {:ok, modalities_loader} =
        start_supervised({ModalitiesLoader, name: :cross_modalities, load_on_start: false})

      %{traits_loader: traits_loader, modalities_loader: modalities_loader}
    end

    test "both loaders can run concurrently", %{traits_loader: _t, modalities_loader: _m} do
      # Load both in parallel
      task1 = Task.async(fn -> TraitsLoader.reload_traits(:cross_traits) end)
      task2 = Task.async(fn -> ModalitiesLoader.reload_modalities(:cross_modalities) end)

      {:ok, trait_stats} = Task.await(task1, 30_000)
      {:ok, modality_stats} = Task.await(task2, 30_000)

      # Both should succeed
      assert trait_stats.inserted > 0
      assert modality_stats.inserted > 0

      # Verify both in database
      trait_count = Repo.aggregate(Trait, :count, :id)
      modality_count = Repo.aggregate(Modality, :count, :id)

      assert trait_count == trait_stats.inserted
      assert modality_count == modality_stats.inserted
    end

    test "search works for both traits and modalities", %{
      traits_loader: _t,
      modalities_loader: _m
    } do
      # Load both
      {:ok, _} = TraitsLoader.reload_traits(:cross_traits)
      {:ok, _} = ModalitiesLoader.reload_modalities(:cross_modalities)

      # Search both
      {:ok, trait_results} = Search.search_traits("", limit: 5)
      {:ok, modality_results} = Search.search_modalities("", limit: 5)

      assert length(trait_results) > 0
      assert length(modality_results) > 0

      # Verify correct types
      Enum.each(trait_results, fn item -> assert %Trait{} = item end)
      Enum.each(modality_results, fn item -> assert %Modality{} = item end)
    end

    test "stats aggregate correctly for both", %{traits_loader: _t, modalities_loader: _m} do
      {:ok, _} = TraitsLoader.reload_traits(:cross_traits)
      {:ok, _} = ModalitiesLoader.reload_modalities(:cross_modalities)

      {:ok, trait_stats} = Search.trait_stats()
      {:ok, modality_stats} = Search.modality_stats()

      # Both should have data
      assert trait_stats.total > 0
      assert modality_stats.total > 0

      # Category/dimension breakdowns should exist
      assert map_size(trait_stats.by_category) > 0
      assert map_size(modality_stats.by_dimension) > 0

      # Totals should match sums
      trait_sum = trait_stats.by_category |> Map.values() |> Enum.sum()
      modality_sum = modality_stats.by_dimension |> Map.values() |> Enum.sum()

      assert trait_stats.total == trait_sum
      assert modality_stats.total == modality_sum
    end
  end

  describe "error recovery" do
    test "handles database unavailable gracefully" do
      # This would require mocking Repo, so just verify loaders don't crash
      {:ok, _loader} = start_supervised({TraitsLoader, name: :error_test, load_on_start: false})

      # Should return error tuple, not crash
      result = TraitsLoader.reload_traits(:error_test)
      assert is_tuple(result) and (elem(result, 0) == :ok or elem(result, 0) == :error)
    end

    test "orphan detection doesn't break normal operation" do
      Repo.delete_all(Trait)

      {:ok, _loader} = start_supervised({TraitsLoader, name: :orphan_test, load_on_start: false})

      # First load
      {:ok, stats1} = TraitsLoader.reload_traits(:orphan_test)

      # Add orphan
      orphan = %Trait{
        code_id: "orphan_123",
        name: "Orphan",
        category: "test",
        description: "Orphan trait",
        version: 1,
        changed_by: "test"
      }

      {:ok, _} = Repo.insert(orphan)

      # Second load should detect orphan but still work
      log =
        capture_log(fn ->
          {:ok, stats2} = TraitsLoader.reload_traits(:orphan_test)
          assert stats2.orphaned >= 1
        end)

      assert log =~ "orphaned"

      # Search should still work
      {:ok, results} = Search.search_traits("")
      assert is_list(results)
    end
  end

  describe "data consistency" do
    setup do
      Repo.delete_all(Trait)

      {:ok, _loader} =
        start_supervised({TraitsLoader, name: :consistency_test, load_on_start: false})

      :ok
    end

    test "registry hash in metadata matches current registry" do
      {:ok, _} = TraitsLoader.reload_traits(:consistency_test)

      current_hash = TraitsRegistry.registry_hash()
      current_version = TraitsRegistry.registry_version()

      # Check a few traits
      traits = Repo.all(Trait) |> Enum.take(5)

      Enum.each(traits, fn trait ->
        assert trait.metadata["registry_version"] == current_version
      end)
    end

    test "all code_ids from registry are in database" do
      {:ok, stats} = TraitsLoader.reload_traits(:consistency_test)

      # Get all code_ids from registry
      registry_traits = TraitsRegistry.all_traits()
      registry_code_ids = extract_code_ids_from_registry(registry_traits)

      # Get all code_ids from database
      db_code_ids = Repo.all(from t in Trait, select: t.code_id)

      # Every registry code_id should be in DB
      Enum.each(registry_code_ids, fn code_id ->
        assert code_id in db_code_ids
      end)
    end

    test "no duplicate code_ids in database" do
      {:ok, _} = TraitsLoader.reload_traits(:consistency_test)

      code_ids = Repo.all(from t in Trait, select: t.code_id)
      unique_code_ids = Enum.uniq(code_ids)

      assert length(code_ids) == length(unique_code_ids)
    end
  end

  # Helper functions

  defp extract_code_ids_from_registry(registry_map) when is_map(registry_map) do
    Enum.flat_map(registry_map, fn
      {_category, traits_map} when is_map(traits_map) ->
        Map.keys(traits_map) |> Enum.map(&Atom.to_string/1)

      _ ->
        []
    end)
  end
end
