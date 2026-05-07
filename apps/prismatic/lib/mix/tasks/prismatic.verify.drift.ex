defmodule Mix.Tasks.Prismatic.Verify.Drift do
  @moduledoc """
  Verify there's no drift between registry files and database.

  ## Usage

      mix prismatic.verify.drift
      mix prismatic.verify.drift --type traits
      mix prismatic.verify.drift --type modalities
      mix prismatic.verify.drift --verbose

  ## Examples

      # Check both traits and modalities
      $ mix prismatic.verify.drift
      ✅ No drift detected (270 traits, 155 modalities)

      # Check only traits
      $ mix prismatic.verify.drift --type traits
      ✅ Traits: No drift detected (270 items)

      # Verbose mode with detailed comparison
      $ mix prismatic.verify.drift --verbose
      🔍 Checking traits drift...
        Registry: 270 items
        Database: 268 items
        ❌ Missing in DB: 2 items
        ❌ Orphaned in DB: 0 items
        ⚠️  Data mismatch: 3 items

  ## Exit Codes

      0 - No drift detected
      1 - Drift detected (missing items, orphaned items, or data mismatches)
      2 - Error during verification

  """
  @shortdoc "Verify no drift between registry and database"

  use Mix.Task
  require Logger

  alias Prismatic.Repo
  alias Prismatic.Social.{ModalitiesRegistry, TraitsRegistry}
  alias Prismatic.Social.{Modality, Trait}

  import Ecto.Query

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        strict: [type: :string, verbose: :boolean],
        aliases: [t: :type, v: :verbose]
      )

    # Start necessary apps
    {:ok, _} = Application.ensure_all_started(:postgrex)
    {:ok, _} = Application.ensure_all_started(:ecto_sql)
    _ = Application.ensure_all_started(:prismatic)

    # Ensure Repo is started
    case Process.whereis(Prismatic.Repo) do
      nil -> {:ok, _} = Prismatic.Repo.start_link()
      _pid -> :ok
    end

    verbose = Keyword.get(opts, :verbose, false)
    type = Keyword.get(opts, :type, "all")

    IO.puts("\n🔍 Verifying registry-database drift...\n")

    results =
      case type do
        "traits" ->
          [verify_traits(verbose)]

        "modalities" ->
          [verify_modalities(verbose)]

        "all" ->
          [verify_traits(verbose), verify_modalities(verbose)]

        _ ->
          IO.puts("❌ Invalid type: #{type}. Use 'traits', 'modalities', or 'all'")
          System.halt(2)
      end

    # Aggregate results
    total_drift = Enum.sum(Enum.map(results, fn {_, drift} -> drift end))

    if total_drift > 0 do
      IO.puts("\n❌ Drift detected! Run sync tasks to fix:")
      IO.puts("   mix prismatic.sync.traits")
      IO.puts("   mix prismatic.sync.modalities")
      System.halt(1)
    else
      IO.puts("\n✅ No drift detected - registry and database are in sync")
      System.halt(0)
    end
  end

  defp verify_traits(verbose) do
    if verbose, do: IO.puts("🔍 Checking traits drift...")

    # Get registry data directly
    traits_from_registry = TraitsRegistry.all_traits()
    registry_data = flatten_traits(traits_from_registry)

    # Get database data
    db_traits =
      Repo.all(from t in Trait, select: {t.code_id, t}, limit: 10_000)
      |> Map.new()

    registry_traits =
      registry_data
      |> Enum.map(fn trait -> {trait.code_id, trait} end)
      |> Map.new()

    # Compare
    registry_keys = MapSet.new(Map.keys(registry_traits))
    db_keys = MapSet.new(Map.keys(db_traits))

    missing = MapSet.difference(registry_keys, db_keys) |> MapSet.to_list()
    orphaned = MapSet.difference(db_keys, registry_keys) |> MapSet.to_list()

    # Check for data mismatches (items in both but with different data)
    common_keys = MapSet.intersection(registry_keys, db_keys) |> MapSet.to_list()

    mismatched =
      Enum.filter(common_keys, fn code_id ->
        registry_item = registry_traits[code_id]
        db_item = db_traits[code_id]

        # Compare relevant fields
        registry_item.name != db_item.name ||
          registry_item.category != db_item.category ||
          registry_item.description != db_item.description
      end)

    drift_count = Enum.count(missing) + Enum.count(orphaned) + Enum.count(mismatched)

    if verbose do
      IO.puts("  Registry: #{map_size(registry_traits)} items")
      IO.puts("  Database: #{map_size(db_traits)} items")

      if missing != [] do
        IO.puts("  ❌ Missing in DB: #{Enum.count(missing)} items")

        Enum.each(Enum.take(missing, 5), fn code_id ->
          IO.puts("     - #{code_id}")
        end)

        if Enum.count(missing) > 5, do: IO.puts("     ... and #{Enum.count(missing) - 5} more")
      else
        IO.puts("  ✅ Missing in DB: 0 items")
      end

      if orphaned != [] do
        IO.puts("  ❌ Orphaned in DB: #{Enum.count(orphaned)} items")

        Enum.each(Enum.take(orphaned, 5), fn code_id ->
          IO.puts("     - #{code_id}")
        end)

        if Enum.count(orphaned) > 5, do: IO.puts("     ... and #{Enum.count(orphaned) - 5} more")
      else
        IO.puts("  ✅ Orphaned in DB: 0 items")
      end

      if mismatched != [] do
        IO.puts("  ⚠️  Data mismatch: #{Enum.count(mismatched)} items")

        Enum.each(Enum.take(mismatched, 5), fn code_id ->
          IO.puts("     - #{code_id}")
        end)

        if Enum.count(mismatched) > 5,
          do: IO.puts("     ... and #{Enum.count(mismatched) - 5} more")
      else
        IO.puts("  ✅ Data mismatch: 0 items")
      end

      IO.puts("")
    else
      if drift_count > 0 do
        IO.puts(
          "❌ Traits: Drift detected (#{drift_count} issues: #{Enum.count(missing)} missing, #{Enum.count(orphaned)} orphaned, #{Enum.count(mismatched)} mismatched)"
        )
      else
        IO.puts("✅ Traits: No drift detected (#{map_size(registry_traits)} items)")
      end
    end

    {:traits, drift_count}
  end

  defp verify_modalities(verbose) do
    if verbose, do: IO.puts("🔍 Checking modalities drift...")

    # Get registry data directly
    modalities_from_registry = ModalitiesRegistry.all_modalities()
    registry_data = flatten_modalities(modalities_from_registry)

    # Get database data
    db_modalities =
      Repo.all(from m in Modality, select: {m.code_id, m}, limit: 10_000)
      |> Map.new()

    registry_modalities =
      registry_data
      |> Enum.map(fn modality -> {modality.code_id, modality} end)
      |> Map.new()

    # Compare
    registry_keys = MapSet.new(Map.keys(registry_modalities))
    db_keys = MapSet.new(Map.keys(db_modalities))

    missing = MapSet.difference(registry_keys, db_keys) |> MapSet.to_list()
    orphaned = MapSet.difference(db_keys, registry_keys) |> MapSet.to_list()

    # Check for data mismatches
    common_keys = MapSet.intersection(registry_keys, db_keys) |> MapSet.to_list()

    mismatched =
      Enum.filter(common_keys, fn code_id ->
        registry_item = registry_modalities[code_id]
        db_item = db_modalities[code_id]

        # Compare relevant fields (dimension is already a string after flatten_modalities)
        registry_item.name != db_item.name ||
          registry_item.dimension != db_item.dimension ||
          registry_item.description != db_item.description
      end)

    drift_count = Enum.count(missing) + Enum.count(orphaned) + Enum.count(mismatched)

    if verbose do
      IO.puts("  Registry: #{map_size(registry_modalities)} items")
      IO.puts("  Database: #{map_size(db_modalities)} items")

      if missing != [] do
        IO.puts("  ❌ Missing in DB: #{Enum.count(missing)} items")

        Enum.each(Enum.take(missing, 5), fn code_id ->
          IO.puts("     - #{code_id}")
        end)

        if Enum.count(missing) > 5, do: IO.puts("     ... and #{Enum.count(missing) - 5} more")
      else
        IO.puts("  ✅ Missing in DB: 0 items")
      end

      if orphaned != [] do
        IO.puts("  ❌ Orphaned in DB: #{Enum.count(orphaned)} items")

        Enum.each(Enum.take(orphaned, 5), fn code_id ->
          IO.puts("     - #{code_id}")
        end)

        if Enum.count(orphaned) > 5, do: IO.puts("     ... and #{Enum.count(orphaned) - 5} more")
      else
        IO.puts("  ✅ Orphaned in DB: 0 items")
      end

      if mismatched != [] do
        IO.puts("  ⚠️  Data mismatch: #{Enum.count(mismatched)} items")

        Enum.each(Enum.take(mismatched, 5), fn code_id ->
          IO.puts("     - #{code_id}")
        end)

        if Enum.count(mismatched) > 5,
          do: IO.puts("     ... and #{Enum.count(mismatched) - 5} more")
      else
        IO.puts("  ✅ Data mismatch: 0 items")
      end

      IO.puts("")
    else
      if drift_count > 0 do
        IO.puts(
          "❌ Modalities: Drift detected (#{drift_count} issues: #{Enum.count(missing)} missing, #{Enum.count(orphaned)} orphaned, #{Enum.count(mismatched)} mismatched)"
        )
      else
        IO.puts("✅ Modalities: No drift detected (#{map_size(registry_modalities)} items)")
      end
    end

    {:modalities, drift_count}
  end

  # Helper functions to flatten registry data

  defp flatten_traits(traits_map) when is_map(traits_map) do
    Enum.flat_map(traits_map, fn
      {_category, category_traits} when is_map(category_traits) ->
        Enum.map(category_traits, fn {trait_key, trait_data} ->
          trait_data
          |> Map.put(:code_id, Atom.to_string(trait_key))
          |> Map.update(:category, nil, &category_to_string/1)
        end)

      _ ->
        []
    end)
  end

  defp flatten_modalities(modalities_map) when is_map(modalities_map) do
    Enum.flat_map(modalities_map, fn
      {_dimension_group, dimension_modalities} when is_map(dimension_modalities) ->
        Enum.map(dimension_modalities, fn {modality_key, modality_data} ->
          modality_data
          |> Map.put(:code_id, Atom.to_string(modality_key))
          |> Map.update(:dimension, nil, &dimension_to_string/1)
        end)

      _ ->
        []
    end)
  end

  defp category_to_string(cat) when is_atom(cat), do: Atom.to_string(cat)
  defp category_to_string(cat), do: cat

  defp dimension_to_string(dim) when is_atom(dim), do: Atom.to_string(dim)
  defp dimension_to_string(dim), do: dim
end
