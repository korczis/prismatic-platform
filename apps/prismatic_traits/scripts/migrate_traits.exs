#!/usr/bin/env elixir

# Migration script to convert trait modules from Prismatic.Traits.* to PrismaticTraits.*
# Usage: elixir scripts/migrate_traits.exs

defmodule TraitMigrator do
  @source_dir "../../garden/prismatic-legacy/lib/prismatic/traits"
  @target_dir "lib/prismatic_traits"

  @excluded_files ["TRAITS.md", "TRAITS.yaml", "TODO.md", "audit.ex", "trait_behaviour.ex"]

  def run do
    IO.puts("🔄 Starting trait migration...")
    IO.puts("Source: #{@source_dir}")
    IO.puts("Target: #{@target_dir}")

    # Get all category directories
    categories = list_categories()
    IO.puts("\n📁 Found #{length(categories)} categories")

    # Process each category
    stats =
      Enum.reduce(categories, %{migrated: 0, errors: []}, fn category, acc ->
        migrate_category(category, acc)
      end)

    IO.puts("\n✅ Migration complete!")
    IO.puts("   Migrated: #{stats.migrated} modules")
    IO.puts("   Errors: #{length(stats.errors)}")

    if length(stats.errors) > 0 do
      IO.puts("\n❌ Errors:")
      Enum.each(stats.errors, &IO.puts("   - #{&1}"))
    end
  end

  defp list_categories do
    @source_dir
    |> File.ls!()
    |> Enum.filter(fn name ->
      path = Path.join(@source_dir, name)
      File.dir?(path) and name not in @excluded_files
    end)
    |> Enum.sort()
  end

  defp migrate_category(category, acc) do
    source_path = Path.join(@source_dir, category)
    target_path = Path.join(@target_dir, category)

    # Create target directory
    File.mkdir_p!(target_path)

    # Get all .ex files
    files =
      source_path
      |> File.ls!()
      |> Enum.filter(&String.ends_with?(&1, ".ex"))

    IO.puts("\n📂 #{category}: #{length(files)} traits")

    Enum.reduce(files, acc, fn file, inner_acc ->
      migrate_file(category, file, source_path, target_path, inner_acc)
    end)
  end

  defp migrate_file(category, file, source_path, target_path, acc) do
    source_file = Path.join(source_path, file)
    target_file = Path.join(target_path, file)

    case File.read(source_file) do
      {:ok, content} ->
        migrated_content = transform_content(content)
        File.write!(target_file, migrated_content)
        %{acc | migrated: acc.migrated + 1}

      {:error, reason} ->
        error = "#{category}/#{file}: #{reason}"
        %{acc | errors: [error | acc.errors]}
    end
  end

  defp transform_content(content) do
    content
    # Update module namespace
    |> String.replace("defmodule Prismatic.Traits.", "defmodule PrismaticTraits.")
    # Update behaviour reference
    |> String.replace("use Prismatic.Traits.TraitBehaviour", "use PrismaticTraits.TraitBehaviour")
    # Update trait references in compatible/opposing traits
    |> String.replace("Prismatic.Traits.Emotional.", "PrismaticTraits.Emotional.")
    |> String.replace("Prismatic.Traits.Cognitive.", "PrismaticTraits.Cognitive.")
    |> String.replace("Prismatic.Traits.Behavioral.", "PrismaticTraits.Behavioral.")
    |> String.replace("Prismatic.Traits.Motivational.", "PrismaticTraits.Motivational.")
    |> String.replace("Prismatic.Traits.Personality.", "PrismaticTraits.Personality.")
    |> String.replace("Prismatic.Traits.Adaptive.", "PrismaticTraits.Adaptive.")
    |> String.replace("Prismatic.Traits.Interpersonal.", "PrismaticTraits.Interpersonal.")
    |> String.replace("Prismatic.Traits.Social.", "PrismaticTraits.Social.")
    |> String.replace("Prismatic.Traits.Ethical.", "PrismaticTraits.Ethical.")
    |> String.replace("Prismatic.Traits.Spiritual.", "PrismaticTraits.Spiritual.")
    |> String.replace("Prismatic.Traits.Creative.", "PrismaticTraits.Creative.")
    |> String.replace("Prismatic.Traits.Resilience.", "PrismaticTraits.Resilience.")
    |> String.replace("Prismatic.Traits.Leadership.", "PrismaticTraits.Leadership.")
    # Generic fallback for any remaining references
    |> String.replace("Prismatic.Traits.", "PrismaticTraits.")
  end
end

TraitMigrator.run()
