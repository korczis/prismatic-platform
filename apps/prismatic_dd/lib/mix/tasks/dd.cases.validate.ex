defmodule Mix.Tasks.Dd.Cases.Validate do
  @shortdoc "Validate cases/<slug>/manifest.json against canonical schema"

  @moduledoc """
  Validate every DD case manifest against the canonical schema.

  Reads `cases/index.yaml`, calls `PrismaticDd.CanonicalCase.from_manifest_path/1`
  + `validate/1` on each entry. Prints a summary and exits with status 1 on
  any failure.

  ## Usage

      # Validate all cases in cases/ (default)
      mix dd.cases.validate

      # Validate cases under a different root directory
      mix dd.cases.validate --cases-root sites/promo/static/cases

      # Quiet mode: suppress info output, exit code only
      mix dd.cases.validate --quiet

      # Strict mode: exit non-zero on warnings (currently no warnings exist;
      # reserved for schema v1.1+ when migration_metadata.unsupported_legacy_fields
      # becomes a warning category)
      mix dd.cases.validate --strict

  ## CI usage

  Fails the build if any manifest fails canonicalize+validate. Pair with the
  `canonical_case_test.exs` integration test for double coverage (mix test +
  this CLI gate).

      $ mix dd.cases.validate
      🔍 Validating 6 DD cases against canonical schema...

      📊 Summary:
        Total: 6
        ✅ Valid: 6
        ❌ Invalid: 0
        📂 :static_manifest: 3
        📋 :stub_manifest: 3
  """

  use Mix.Task

  alias PrismaticDd.CanonicalCase

  @switches [
    strict: :boolean,
    quiet: :boolean,
    cases_root: :string
  ]

  @impl Mix.Task
  @spec run([String.t()]) :: :ok | no_return()
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: @switches)

    cases_root = Keyword.get(opts, :cases_root, default_cases_root())
    strict = Keyword.get(opts, :strict, false)
    quiet = Keyword.get(opts, :quiet, false)

    slugs = read_index(cases_root)

    if !quiet do
      Mix.shell().info("\n🔍 Validating #{length(slugs)} DD cases against canonical schema...\n")
    end

    results = Enum.map(slugs, &validate_case(&1, cases_root))

    print_summary(results, quiet)

    exit_with_status(results, strict)
  end

  defp validate_case(slug, cases_root) do
    path = Path.join([cases_root, slug, "manifest.json"])

    case CanonicalCase.from_manifest_path(path) do
      {:ok, canonical} ->
        case CanonicalCase.validate(canonical) do
          :ok ->
            %{slug: slug, valid: true, errors: [], source_format: canonical.source_format}

          {:error, errors} ->
            %{slug: slug, valid: false, errors: errors, source_format: canonical.source_format}
        end

      {:error, reason} ->
        %{slug: slug, valid: false, errors: [reason_to_string(reason)], source_format: nil}
    end
  end

  defp reason_to_string(reason) when is_binary(reason), do: reason
  defp reason_to_string(reason), do: inspect(reason)

  defp print_summary(results, quiet) do
    total = length(results)
    valid = Enum.count(results, & &1.valid)
    invalid = total - valid
    static_count = Enum.count(results, &(&1.source_format == :static_manifest))
    stub_count = Enum.count(results, &(&1.source_format == :stub_manifest))

    if !quiet do
      Mix.shell().info("📊 Summary:")
      Mix.shell().info("  Total: #{total}")
      Mix.shell().info("  ✅ Valid: #{valid}")
      Mix.shell().info("  ❌ Invalid: #{invalid}")
      Mix.shell().info("  📂 :static_manifest: #{static_count}")
      Mix.shell().info("  📋 :stub_manifest: #{stub_count}")

      if invalid > 0 do
        Mix.shell().info("\n❌ Failures:")

        results
        |> Enum.reject(& &1.valid)
        |> Enum.each(fn r ->
          Mix.shell().error("  #{r.slug}")

          Enum.each(r.errors, fn err ->
            Mix.shell().error("    • #{err}")
          end)
        end)
      end
    end
  end

  defp exit_with_status(results, _strict) do
    if Enum.all?(results, & &1.valid) do
      :ok
    else
      System.halt(1)
    end
  end

  defp read_index(cases_root) do
    path = Path.join(cases_root, "index.yaml")

    path
    |> File.read!()
    |> String.split("\n")
    |> Enum.map(&String.trim/1)
    |> Enum.filter(&String.starts_with?(&1, "- "))
    |> Enum.map(&String.trim_leading(&1, "- "))
  end

  defp default_cases_root do
    case File.cwd() do
      {:ok, cwd} ->
        Path.join(cwd, "cases")

      _ ->
        "cases"
    end
  end
end
