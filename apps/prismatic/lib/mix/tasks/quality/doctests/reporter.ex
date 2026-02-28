defmodule Mix.Tasks.Quality.Doctests.Reporter do
  @moduledoc """
  Report generator for doctest generation results.

  Provides:
  - Detailed analysis reports
  - Summary statistics
  - Coverage metrics
  - File-by-file breakdown
  """

  @spec generate_report([tuple()], map()) :: :ok
  def generate_report(results, config) do
    {successful, failed} =
      Enum.split_with(results, fn
        {:ok, _, _} -> true
        _ -> false
      end)

    total_files = length(results)
    successful_count = length(successful)
    failed_count = length(failed)

    # Aggregate statistics
    stats = aggregate_stats(successful)

    Mix.shell().info("""

    ╔═══════════════════════════════════════════════════════════════════════════════╗
    ║  📊 QUALITY.DOCTESTS ANALYSIS REPORT                                          ║
    ╠═══════════════════════════════════════════════════════════════════════════════╣
    ║  Files Analyzed:     #{String.pad_leading(Integer.to_string(total_files), 6)}                                          ║
    ║  Successful:         #{String.pad_leading(Integer.to_string(successful_count), 6)}                                          ║
    ║  Failed:             #{String.pad_leading(Integer.to_string(failed_count), 6)}                                          ║
    ╠═══════════════════════════════════════════════════════════════════════════════╣
    ║  FUNCTION ANALYSIS                                                            ║
    ╠═══════════════════════════════════════════════════════════════════════════════╣
    ║  Total Public Functions:     #{String.pad_leading(Integer.to_string(stats.total_functions), 6)}                                  ║
    ║  Functions with Docs:        #{String.pad_leading(Integer.to_string(stats.with_docs), 6)} (#{format_percent(stats.with_docs, stats.total_functions)}%)               ║
    ║  Functions with Specs:       #{String.pad_leading(Integer.to_string(stats.with_specs), 6)} (#{format_percent(stats.with_specs, stats.total_functions)}%)               ║
    ║  Functions Needing Work:     #{String.pad_leading(Integer.to_string(stats.needs_work), 6)}                                  ║
    ╠═══════════════════════════════════════════════════════════════════════════════╣
    ║  GENERATION ESTIMATES                                                         ║
    ╠═══════════════════════════════════════════════════════════════════════════════╣
    ║  Doctests to Generate:       #{String.pad_leading(Integer.to_string(stats.doctests_needed), 6)} (#{config.doctests_count} per function)      ║
    ║  Specs to Generate:          #{String.pad_leading(Integer.to_string(stats.specs_needed), 6)}                                  ║
    ║  Property Tests to Generate: #{String.pad_leading(Integer.to_string(stats.property_tests_needed), 6)}                                  ║
    ╚═══════════════════════════════════════════════════════════════════════════════╝
    """)

    if failed_count > 0 do
      Mix.shell().info("\n⚠️  Failed Files:")

      failed
      |> Enum.take(10)
      |> Enum.each(fn {:error, file, reason} ->
        Mix.shell().info("   ❌ #{file}: #{inspect(reason)}")
      end)

      if failed_count > 10 do
        Mix.shell().info("   ... and #{failed_count - 10} more")
      end
    end

    # Top modules needing work
    if match?([_ | _], successful) do
      Mix.shell().info("\n📋 Top Modules Needing Work:")

      successful
      |> Enum.map(fn {:ok, file, analysis} ->
        needs_work =
          analysis.public_functions
          |> Enum.count(fn f -> not f.has_doc or not f.has_spec end)

        {file, needs_work, length(analysis.public_functions)}
      end)
      |> Enum.filter(fn {_, needs, _} -> needs > 0 end)
      |> Enum.sort_by(fn {_, needs, _} -> -needs end)
      |> Enum.take(20)
      |> Enum.each(fn {file, needs, total} ->
        short_file = String.replace(file, ~r{^apps/[^/]+/lib/}, "")

        Mix.shell().info(
          "   #{String.pad_trailing(short_file, 60)} #{needs}/#{total} functions need work"
        )
      end)
    end

    :ok
  end

  @spec print_summary([tuple()], integer(), map()) :: :ok
  def print_summary(results, elapsed_ms, config) do
    {successful, failed} =
      Enum.split_with(results, fn
        {:ok, _, _} -> true
        _ -> false
      end)

    stats =
      successful
      |> Enum.reduce(%{doctests: 0, specs: 0, property_tests: 0, functions: 0}, fn
        {:ok, _file, info}, acc ->
          %{
            doctests: acc.doctests + Map.get(info, :doctests, 0),
            specs: acc.specs + Map.get(info, :specs, 0),
            property_tests: acc.property_tests + Map.get(info, :property_tests, 0),
            functions: acc.functions + Map.get(info, :functions, 0)
          }
      end)

    elapsed_sec = elapsed_ms / 1000

    files_per_sec =
      if elapsed_sec > 0, do: Float.round(length(results) / elapsed_sec, 1), else: 0.0

    status = if Enum.empty?(failed), do: "✅ SUCCESS", else: "⚠️  PARTIAL"

    Mix.shell().info("""

    ╔═══════════════════════════════════════════════════════════════════════════════╗
    ║  #{status} - QUALITY.DOCTESTS GENERATION COMPLETE                         ║
    ╠═══════════════════════════════════════════════════════════════════════════════╣
    ║  FILES                                                                        ║
    ║  ├── Processed:    #{String.pad_leading(Integer.to_string(length(results)), 6)}                                              ║
    ║  ├── Successful:   #{String.pad_leading(Integer.to_string(length(successful)), 6)}                                              ║
    ║  └── Failed:       #{String.pad_leading(Integer.to_string(length(failed)), 6)}                                              ║
    ╠═══════════════════════════════════════════════════════════════════════════════╣
    ║  GENERATION RESULTS                                                           ║
    ║  ├── Functions Analyzed:     #{String.pad_leading(Integer.to_string(stats.functions), 6)}                                  ║
    ║  ├── Doctests Generated:     #{String.pad_leading(Integer.to_string(stats.doctests), 6)}                                  ║
    ║  ├── Specs Generated:        #{String.pad_leading(Integer.to_string(stats.specs), 6)}                                  ║
    ║  └── Property Tests:         #{String.pad_leading(Integer.to_string(stats.property_tests), 6)}                                  ║
    ╠═══════════════════════════════════════════════════════════════════════════════╣
    ║  PERFORMANCE                                                                  ║
    ║  ├── Total Time:       #{String.pad_leading(format_duration(elapsed_ms), 10)}                                      ║
    ║  └── Files/Second:     #{String.pad_leading(Float.to_string(files_per_sec), 10)}                                      ║
    ╚═══════════════════════════════════════════════════════════════════════════════╝
    """)

    if config.dry_run do
      Mix.shell().info("""

      ℹ️  DRY RUN MODE - No files were modified.
          Run without --dry-run to apply changes.
      """)
    end

    failed_count = length(failed)

    if failed_count > 0 and failed_count <= 20 do
      Mix.shell().info("\n❌ Failed Files:")

      Enum.each(failed, fn
        {:error, file, reason} ->
          short_file = String.replace(file, ~r{^apps/[^/]+/lib/}, "")
          Mix.shell().info("   #{short_file}: #{inspect(reason)}")

        _ ->
          :ok
      end)
    end

    :ok
  end

  defp aggregate_stats(successful) do
    Enum.reduce(
      successful,
      %{
        total_functions: 0,
        with_docs: 0,
        with_specs: 0,
        needs_work: 0,
        doctests_needed: 0,
        specs_needed: 0,
        property_tests_needed: 0
      },
      fn {:ok, _file, analysis}, acc ->
        funcs = analysis.public_functions
        with_docs = Enum.count(funcs, & &1.has_doc)
        with_specs = Enum.count(funcs, & &1.has_spec)
        total = length(funcs)

        %{
          total_functions: acc.total_functions + total,
          with_docs: acc.with_docs + with_docs,
          with_specs: acc.with_specs + with_specs,
          needs_work: acc.needs_work + (total - min(with_docs, with_specs)),
          doctests_needed: acc.doctests_needed + (total - with_docs),
          specs_needed: acc.specs_needed + (total - with_specs),
          property_tests_needed: acc.property_tests_needed + total
        }
      end
    )
  end

  defp format_percent(0, 0), do: "100.0"

  defp format_percent(part, total) do
    Float.to_string(Float.round(part / total * 100, 1))
  end

  defp format_duration(ms) when ms < 1000, do: "#{ms}ms"

  defp format_duration(ms) when ms < 60_000 do
    "#{Float.round(ms / 1000, 1)}s"
  end

  defp format_duration(ms) do
    minutes = div(ms, 60_000)
    seconds = rem(ms, 60_000) |> div(1000)
    "#{minutes}m #{seconds}s"
  end
end
