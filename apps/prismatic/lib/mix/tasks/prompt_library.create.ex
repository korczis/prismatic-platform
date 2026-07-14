defmodule Mix.Tasks.PromptLibrary.Create do
  @shortdoc "Creates a new draft Prompt Library definition + initial version"

  @moduledoc """
  Creates a NEW draft definition and its initial draft version in the canonical
  Prompt Library from a JSON spec file.

  ## Usage

      mix prompt_library.create osint-company-profile --spec ./spec.json
      mix prompt_library.create osint-company-profile --spec ./spec.json --dry-run
      mix prompt_library.create osint-company-profile --spec ./spec.json --json

  ## Arguments

    * `SLUG` (required) — the slug for the new definition (overrides any slug in
      the spec's `definition` block)

  ## Flags

    * `--spec PATH` (required) — a JSON file shaped as
      `{"definition": {...attrs}, "version": {...attrs}}`
    * `--dry-run`             — validate the spec shape and print what WOULD be
      created, without calling the facade
    * `--json`               — machine-readable output

  Calls `Prismatic.PromptLibrary.create_definition/2` then
  `Prismatic.PromptLibrary.create_version/3`.
  """

  use Mix.Task

  alias Prismatic.PromptLibrary.CLI.Support

  @requirements ["app.start"]

  @actor_context %{source: "cli", task: "prompt_library.create"}

  @switches [
    spec: :string,
    dry_run: :boolean,
    json: :boolean
  ]

  @impl Mix.Task
  @spec run([String.t()]) :: :ok | no_return()
  def run(argv) do
    {opts, args, _invalid} = OptionParser.parse(argv, switches: @switches)
    json? = Keyword.get(opts, :json, false)
    dry_run? = Keyword.get(opts, :dry_run, false)

    slug =
      case args do
        [slug | _] ->
          slug

        [] ->
          Support.fail_cli(
            json?,
            "invalid_arguments",
            "usage: mix prompt_library.create SLUG --spec PATH [--dry-run] [--json]"
          )
      end

    spec_path =
      case Keyword.get(opts, :spec) do
        nil -> Support.fail_cli(json?, "missing_spec", "--spec PATH is required")
        path -> path
      end

    {definition_attrs, version_attrs} = load_spec(spec_path, slug, json?)

    if dry_run? do
      emit_dry_run(json?, slug, definition_attrs, version_attrs)
    else
      create(json?, slug, definition_attrs, version_attrs)
    end
  end

  defp load_spec(path, slug, json?) do
    spec =
      case Support.read_json_object_file(path) do
        {:ok, map} -> map
        {:error, message} -> Support.fail_cli(json?, "invalid_spec_file", message)
      end

    definition_attrs = Map.get(spec, "definition")
    version_attrs = Map.get(spec, "version")

    unless is_map(definition_attrs) and is_map(version_attrs) do
      Support.fail_cli(
        json?,
        "invalid_spec_shape",
        ~s(spec must be an object with map "definition" and "version" keys)
      )
    end

    # The positional SLUG is authoritative.
    {Map.put(definition_attrs, "slug", slug), version_attrs}
  end

  defp emit_dry_run(json?, slug, definition_attrs, version_attrs) do
    payload = %{
      dry_run: true,
      slug: slug,
      would_create: %{definition: definition_attrs, version: version_attrs}
    }

    Support.emit_success(json?, payload, fn ->
      Mix.shell().info("[dry-run] would create definition #{inspect(slug)}")
      Mix.shell().info("  definition attrs: #{inspect(definition_attrs)}")
      Mix.shell().info("  version attrs:    #{inspect(version_attrs)}")
    end)
  end

  defp create(json?, slug, definition_attrs, version_attrs) do
    with {:ok, definition} <-
           Support.library().create_definition(definition_attrs, @actor_context),
         {:ok, version} <- Support.library().create_version(slug, version_attrs, @actor_context) do
      Support.emit_success(
        json?,
        %{
          definition: Support.definition_to_map(definition),
          version: Support.version_to_map(version)
        },
        fn ->
          Mix.shell().info("Created draft definition #{inspect(slug)}")
          Mix.shell().info("  id:      #{Map.get(definition, :id)}")

          Mix.shell().info(
            "  version: #{Map.get(version, :version)} (#{Map.get(version, :state)})"
          )
        end
      )
    else
      {:error, error} -> Support.fail_domain(json?, error)
    end
  end
end
