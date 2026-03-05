defmodule Mix.Tasks.Glossary.Export do
  @moduledoc """
  Export glossary terms to JSON for production seeding.

  Parses all glossary markdown files from `sites/promo/content/glossary/`
  and exports them as a single JSON file at `apps/prismatic/priv/glossary/terms.json`.

  This JSON file is included in the Elixir release and serves as a fallback
  data source when neither the glossary files nor Meilisearch are available
  (e.g., in production Docker images where `sites/` is excluded).

  ## Usage

      mix glossary.export                    # Export to default path
      mix glossary.export --output path.json # Custom output path
      mix glossary.export --glossary-dir dir # Custom source directory
      mix glossary.export --dry-run          # Show stats without writing
  """

  use Mix.Task

  alias Prismatic.Glossary.GlossaryIndexer

  @shortdoc "Export glossary terms to JSON for production seeding"

  @default_glossary_dir "sites/promo/content/glossary"

  @impl Mix.Task
  @spec run(list(String.t())) :: :ok
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        strict: [
          dry_run: :boolean,
          output: :string,
          glossary_dir: :string
        ],
        aliases: [d: :dry_run, o: :output]
      )

    glossary_dir =
      opts[:glossary_dir] || Path.join(File.cwd!(), @default_glossary_dir)

    output_path =
      opts[:output] || default_output_path()

    dry_run? = Keyword.get(opts, :dry_run, false)

    Mix.shell().info("Glossary Export")
    Mix.shell().info("===============")
    Mix.shell().info("Source: #{glossary_dir}")
    Mix.shell().info("Output: #{output_path}")
    Mix.shell().info("")

    case GlossaryIndexer.parse_glossary_directory(glossary_dir) do
      {:ok, terms} when terms != [] ->
        Mix.shell().info("Parsed #{length(terms)} glossary terms")

        # Strip full markdown content to keep JSON compact (~500KB vs ~17MB)
        # Listing page needs title/description/category/tags, not full content
        compact_terms =
          Enum.map(terms, fn term ->
            Map.drop(term, ["content"])
            |> Map.put("content_length", Map.get(term, "content_length", 0))
          end)

        if dry_run? do
          Mix.shell().info(
            "[DRY RUN] Would write #{length(compact_terms)} terms to #{output_path}"
          )
        else
          json = Jason.encode!(compact_terms)
          output_dir = Path.dirname(output_path)
          File.mkdir_p!(output_dir)
          File.write!(output_path, json)
          Mix.shell().info("Wrote #{length(compact_terms)} terms to #{output_path}")
          Mix.shell().info("File size: #{byte_size(json)} bytes")
        end

      {:ok, []} ->
        Mix.shell().info("No glossary terms found in #{glossary_dir}")

        unless dry_run? do
          output_dir = Path.dirname(output_path)
          File.mkdir_p!(output_dir)
          File.write!(output_path, "[]")
          Mix.shell().info("Wrote empty array to #{output_path}")
        end

      {:error, reason} ->
        Mix.shell().error("Failed to parse glossary directory: #{inspect(reason)}")
        exit({:shutdown, 1})
    end

    :ok
  end

  @spec default_output_path() :: String.t()
  defp default_output_path do
    case :code.priv_dir(:prismatic) do
      {:error, _} ->
        Path.join([File.cwd!(), "apps", "prismatic", "priv", "glossary", "terms.json"])

      priv_dir ->
        Path.join(to_string(priv_dir), "glossary/terms.json")
    end
  end
end
