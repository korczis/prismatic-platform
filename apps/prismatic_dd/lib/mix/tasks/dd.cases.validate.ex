defmodule Mix.Tasks.Dd.Cases.Validate do
  @shortdoc "Validate cases/<slug>/manifest.json against canonical schema"

  @moduledoc """
  Validate every DD case manifest against the canonical schema.

  Reads `cases/index.yaml`, calls `PrismaticDd.CanonicalCase.from_manifest_path/1`
  + `validate/1` on each entry. Prints a summary and exits with status 1 on
  any failure. Cases are local only and never committed, so when the default
  `cases/` has no `index.yaml` (a fresh clone, CI, a local tree without an
  index) there is nothing listed to validate and the task passes; a named
  `--cases-root` without `index.yaml`, or any other read error, fails.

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

    case read_index(cases_root) do
      {:ok, slugs} ->
        validate_all(slugs, cases_root, strict, quiet)

      {:error, reason} ->
        unreadable_index(reason, cases_root, Keyword.has_key?(opts, :cases_root), quiet)
    end
  end

  # Cases are local only and never committed, so the default cases/ may be absent (a fresh
  # clone, CI) or hold cases without an index.yaml: there is nothing listed to validate, which
  # passes. A named --cases-root without index.yaml, or any other read error, fails, so a typo
  # or a broken tree never validates as nothing.
  defp unreadable_index(:enoent, cases_root, false = _explicit_root, quiet) do
    if !quiet do
      Mix.shell().info("No index.yaml in the local DD case tree #{cases_root}; nothing to validate.")
    end

    :ok
  end

  defp unreadable_index(reason, cases_root, _explicit_root, _quiet) do
    path = Path.join(cases_root, "index.yaml")
    Mix.raise("Cannot read #{path}: #{:file.format_error(reason)}")
  end

  defp validate_all(slugs, cases_root, strict, quiet) do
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
    case File.read(Path.join(cases_root, "index.yaml")) do
      {:ok, text} ->
        {:ok,
         text
         |> String.split("\n")
         |> Enum.map(&String.trim/1)
         |> Enum.filter(&String.starts_with?(&1, "- "))
         |> Enum.map(&String.trim_leading(&1, "- "))}

      {:error, reason} ->
        {:error, reason}
    end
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
