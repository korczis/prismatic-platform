defmodule Mix.Tasks.PromptLibrary.Show do
  @shortdoc "Shows one Prompt Library definition in full detail"

  @moduledoc """
  Shows a single canonical Prompt Library definition (and optionally a specific
  version) by slug or id.

  ## Usage

      mix prompt_library.show osint-company-profile
      mix prompt_library.show osint-company-profile --version 2.1.0
      mix prompt_library.show 4a1c... --json

  ## Arguments

    * `SLUG_OR_ID` (required) — the definition slug or binary id

  ## Flags

    * `--version VERSION` — show this specific version instead of the default
    * `--json`            — machine-readable output

  Without `--version` the definition's default (or latest) view is shown via
  `Prismatic.PromptLibrary.get/2`. With `--version` the specific version is
  additionally resolved via `Prismatic.PromptLibrary.get_version/3`.
  """

  use Mix.Task

  alias Prismatic.PromptLibrary.CLI.Support

  @requirements ["app.start"]

  @switches [
    version: :string,
    json: :boolean
  ]

  @impl Mix.Task
  @spec run([String.t()]) :: :ok | no_return()
  def run(argv) do
    {opts, args, _invalid} = OptionParser.parse(argv, switches: @switches)
    json? = Keyword.get(opts, :json, false)

    case args do
      [ref | _] ->
        show(ref, Keyword.get(opts, :version), json?)

      [] ->
        Support.fail_cli(
          json?,
          "invalid_arguments",
          "usage: mix prompt_library.show SLUG_OR_ID [--version V] [--json]"
        )
    end
  end

  defp show(ref, nil, json?) do
    case Support.library().get(ref, []) do
      {:ok, definition} ->
        Support.emit_success(json?, %{definition: Support.definition_to_map(definition)}, fn ->
          print_definition(definition)
        end)

      {:error, error} ->
        Support.fail_domain(json?, error)
    end
  end

  defp show(ref, version_ref, json?) do
    with {:ok, definition} <- Support.library().get(ref, []),
         {:ok, version} <- Support.library().get_version(ref, version_ref, []) do
      Support.emit_success(
        json?,
        %{
          definition: Support.definition_to_map(definition),
          version: Support.version_to_map(version)
        },
        fn ->
          print_definition(definition)
          print_version(version)
        end
      )
    else
      {:error, error} -> Support.fail_domain(json?, error)
    end
  end

  defp print_definition(definition) do
    Mix.shell().info("Definition")
    Mix.shell().info(String.duplicate("-", 60))
    line("slug", Map.get(definition, :slug))
    line("name", Map.get(definition, :name))
    line("id", Map.get(definition, :id))
    line("status", Map.get(definition, :status))
    line("category", Map.get(definition, :category))
    line("visibility", Map.get(definition, :visibility))
    line("tags", format_tags(Map.get(definition, :tags)))
    line("default_version_id", Map.get(definition, :default_version_id))
    line("description", Map.get(definition, :description))
  end

  defp print_version(version) do
    Mix.shell().info("")
    Mix.shell().info("Version")
    Mix.shell().info(String.duplicate("-", 60))
    line("version", Map.get(version, :version))
    line("state", Map.get(version, :state))
    line("schema_version", Map.get(version, :schema_version))
    line("content_hash", Map.get(version, :content_hash))
    line("changelog", Map.get(version, :changelog))
    line("variables", format_variable_names(Map.get(version, :variable_schema)))
  end

  defp line(_label, nil), do: :ok

  defp line(label, value) do
    Mix.shell().info("#{String.pad_trailing(label, 20)}: #{to_string(value)}")
  end

  defp format_tags(tags) when is_list(tags) and tags != [], do: Enum.join(tags, ", ")
  defp format_tags(_), do: nil

  defp format_variable_names(schema) when is_map(schema) and map_size(schema) > 0 do
    schema |> Map.keys() |> Enum.map(&to_string/1) |> Enum.sort() |> Enum.join(", ")
  end

  defp format_variable_names(_), do: nil
end
