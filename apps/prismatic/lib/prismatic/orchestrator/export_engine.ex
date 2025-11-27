defmodule Prismatic.Orchestrator.ExportEngine do
  @moduledoc """
  Multi-format export engine for artifacts.

  Supports exporting artifacts to various formats including JSON, Markdown,
  HTML, CSV, XML, and PDF.

  ## Supported Formats

  - **JSON** - Structured data export (default, always available)
  - **Markdown** - Human-readable documentation format
  - **HTML** - Web-ready formatted output
  - **CSV** - Tabular data export (for compatible data structures)
  - **XML** - Structured markup export
  - **PDF** - Printable report format (requires external renderer)

  ## Usage Examples

      # Export to JSON
      {:ok, json} = ExportEngine.export(artifact, :json)

      # Export to Markdown
      {:ok, markdown} = ExportEngine.export(artifact, :markdown)

      # Export with options
      {:ok, html} = ExportEngine.export(artifact, :html, %{
        template: "detailed",
        include_metadata: true
      })

      # Batch export
      {:ok, files} = ExportEngine.export_batch(artifacts, :json, "/tmp/exports")
  """

  require Logger

  alias Prismatic.Orchestrator.Artifact

  @type format :: :json | :markdown | :html | :csv | :xml | :pdf
  @type export_options :: %{
          optional(:template) => String.t(),
          optional(:include_metadata) => boolean(),
          optional(:pretty) => boolean(),
          optional(:filename) => String.t()
        }

  @doc """
  Export artifact to specified format.

  ## Parameters

  - `artifact` - Artifact to export
  - `format` - Export format
  - `options` - Export options (optional)

  ## Returns

  - `{:ok, content}` - Exported content as string
  - `{:error, reason}` - Export failed

  ## Examples

      iex> artifact = Artifact.new("job-1", 1, :ir_result, %{findings: ["test"]}, %{})
      iex> {:ok, json} = ExportEngine.export(artifact, :json)
      iex> is_binary(json)
      true
  """
  @spec export(Artifact.t(), format(), export_options()) :: {:ok, String.t()} | {:error, term()}
  def export(artifact, format, options \\ %{})

  def export(artifact, :json, options) do
    try do
      pretty = Map.get(options, :pretty, true)
      include_metadata = Map.get(options, :include_metadata, true)

      data =
        if include_metadata do
          artifact
          |> Map.from_struct()
          |> Map.take([
            :id,
            :job_id,
            :seq,
            :type,
            :data,
            :metadata,
            :version,
            :parent_id,
            :tags,
            :created_at
          ])
        else
          %{
            id: artifact.id,
            type: artifact.type,
            data: artifact.data
          }
        end

      json =
        if pretty do
          Jason.encode!(data, pretty: true)
        else
          Jason.encode!(data)
        end

      {:ok, json}
    rescue
      error ->
        Logger.error("JSON export failed", artifact_id: artifact.id, error: inspect(error))
        {:error, {:export_failed, :json, error}}
    end
  end

  def export(artifact, :markdown, options) do
    try do
      include_metadata = Map.get(options, :include_metadata, true)

      markdown = """
      # Artifact: #{artifact.id}

      **Type**: `#{artifact.type}`
      **Job ID**: `#{artifact.job_id}`
      **Sequence**: #{artifact.seq}
      **Version**: #{artifact.version}
      **Created**: #{format_datetime(artifact.created_at)}

      #{if artifact.parent_id, do: "**Parent**: `#{artifact.parent_id}`\n", else: ""}
      #{if length(artifact.tags) > 0, do: "**Tags**: #{Enum.join(artifact.tags, ", ")}\n", else: ""}

      ## Data

      ```json
      #{Jason.encode!(artifact.data, pretty: true)}
      ```

      #{if include_metadata, do: render_metadata_section(artifact.metadata), else: ""}
      #{if length(artifact.relationships) > 0, do: render_relationships_section(artifact.relationships), else: ""}
      """

      {:ok, markdown}
    rescue
      error ->
        Logger.error("Markdown export failed", artifact_id: artifact.id, error: inspect(error))
        {:error, {:export_failed, :markdown, error}}
    end
  end

  def export(artifact, :html, options) do
    try do
      _template = Map.get(options, :template, "default")
      include_metadata = Map.get(options, :include_metadata, true)

      html = """
      <!DOCTYPE html>
      <html lang="en">
      <head>
          <meta charset="UTF-8">
          <meta name="viewport" content="width=device-width, initial-scale=1.0">
          <title>Artifact #{artifact.id}</title>
          <style>
              body { font-family: Arial, sans-serif; margin: 20px; background: #f5f5f5; }
              .container { max-width: 900px; margin: auto; background: white; padding: 30px; border-radius: 8px; }
              .header { border-bottom: 2px solid #333; padding-bottom: 15px; margin-bottom: 20px; }
              h1 { margin: 0; color: #333; }
              .meta { color: #666; margin-top: 10px; }
              .meta span { display: inline-block; margin-right: 20px; }
              .section { margin: 20px 0; }
              .section h2 { color: #555; border-left: 4px solid #007bff; padding-left: 10px; }
              pre { background: #f8f9fa; padding: 15px; border-radius: 4px; overflow-x: auto; }
              code { font-family: 'Courier New', monospace; }
              .tag { background: #007bff; color: white; padding: 3px 8px; border-radius: 3px; margin-right: 5px; font-size: 0.85em; }
              .relationship { background: #f8f9fa; padding: 10px; margin: 5px 0; border-left: 3px solid #28a745; }
          </style>
      </head>
      <body>
          <div class="container">
              <div class="header">
                  <h1>Artifact #{artifact.id}</h1>
                  <div class="meta">
                      <span><strong>Type:</strong> #{artifact.type}</span>
                      <span><strong>Job:</strong> #{artifact.job_id}</span>
                      <span><strong>Sequence:</strong> #{artifact.seq}</span>
                      <span><strong>Version:</strong> #{artifact.version}</span>
                      <span><strong>Created:</strong> #{format_datetime(artifact.created_at)}</span>
                  </div>
                  #{if length(artifact.tags) > 0, do: "<div class=\"meta\"><strong>Tags:</strong> #{Enum.map(artifact.tags, &"<span class=\"tag\">#{&1}</span>") |> Enum.join("")}</div>", else: ""}
              </div>

              <div class="section">
                  <h2>Data</h2>
                  <pre><code>#{Jason.encode!(artifact.data, pretty: true)}</code></pre>
              </div>

              #{if include_metadata, do: render_html_metadata_section(artifact.metadata), else: ""}
              #{if length(artifact.relationships) > 0, do: render_html_relationships_section(artifact.relationships), else: ""}
          </div>
      </body>
      </html>
      """

      {:ok, html}
    rescue
      error ->
        Logger.error("HTML export failed", artifact_id: artifact.id, error: inspect(error))
        {:error, {:export_failed, :html, error}}
    end
  end

  def export(artifact, :csv, options) do
    try do
      # CSV export works best for tabular data
      # Flatten artifact data to CSV rows
      include_metadata = Map.get(options, :include_metadata, false)

      headers = ["id", "job_id", "seq", "type", "version", "created_at"]

      headers =
        if include_metadata do
          headers ++ ["metadata"]
        else
          headers
        end

      # Add data fields dynamically
      data_headers =
        if is_map(artifact.data) do
          Map.keys(artifact.data) |> Enum.map(&"data.#{&1}")
        else
          ["data"]
        end

      all_headers = headers ++ data_headers

      # Build row
      base_row = [
        artifact.id,
        artifact.job_id,
        "#{artifact.seq}",
        "#{artifact.type}",
        artifact.version,
        format_datetime(artifact.created_at)
      ]

      base_row =
        if include_metadata do
          base_row ++ [Jason.encode!(artifact.metadata)]
        else
          base_row
        end

      data_values =
        if is_map(artifact.data) do
          data_headers
          |> Enum.map(fn "data." <> key ->
            key_atom = String.to_existing_atom(key)
            Map.get(artifact.data, key_atom, "") |> to_csv_value()
          end)
        else
          [to_csv_value(artifact.data)]
        end

      row = base_row ++ data_values

      csv =
        [all_headers, row]
        |> Enum.map(&Enum.join(&1, ","))
        |> Enum.join("\n")

      {:ok, csv}
    rescue
      error ->
        Logger.error("CSV export failed", artifact_id: artifact.id, error: inspect(error))
        {:error, {:export_failed, :csv, error}}
    end
  end

  def export(artifact, :xml, _options) do
    try do
      xml = """
      <?xml version="1.0" encoding="UTF-8"?>
      <artifact>
          <id>#{artifact.id}</id>
          <job_id>#{artifact.job_id}</job_id>
          <seq>#{artifact.seq}</seq>
          <type>#{artifact.type}</type>
          <version>#{artifact.version}</version>
          <created_at>#{format_datetime(artifact.created_at)}</created_at>
          #{if artifact.parent_id, do: "<parent_id>#{artifact.parent_id}</parent_id>", else: ""}
          #{render_xml_tags(artifact.tags)}
          <data>
              #{render_xml_data(artifact.data)}
          </data>
          <metadata>
              #{render_xml_data(artifact.metadata)}
          </metadata>
          #{render_xml_relationships(artifact.relationships)}
      </artifact>
      """

      {:ok, xml}
    rescue
      error ->
        Logger.error("XML export failed", artifact_id: artifact.id, error: inspect(error))
        {:error, {:export_failed, :xml, error}}
    end
  end

  def export(_artifact, :pdf, _options) do
    # PDF export requires external rendering (future implementation)
    {:error, :pdf_export_not_implemented}
  end

  def export(_artifact, format, _options) do
    {:error, {:unsupported_format, format}}
  end

  @doc """
  Export multiple artifacts in batch.

  ## Parameters

  - `artifacts` - List of artifacts to export
  - `format` - Export format
  - `output_dir` - Directory to save files (optional)
  - `options` - Export options

  ## Returns

  - `{:ok, results}` - List of export results
  - `{:error, reason}` - Batch export failed

  ## Examples

      iex> artifacts = [artifact1, artifact2, artifact3]
      iex> {:ok, results} = ExportEngine.export_batch(artifacts, :json)
      iex> length(results) == 3
      true
  """
  @spec export_batch([Artifact.t()], format(), String.t() | nil, export_options()) ::
          {:ok, list()} | {:error, term()}
  def export_batch(artifacts, format, output_dir \\ nil, options \\ %{}) do
    results =
      Enum.map(artifacts, fn artifact ->
        case export(artifact, format, options) do
          {:ok, content} ->
            if output_dir do
              filename = "#{artifact.id}.#{format}"
              path = Path.join(output_dir, filename)
              File.write!(path, content)
              {:ok, %{artifact_id: artifact.id, path: path}}
            else
              {:ok, %{artifact_id: artifact.id, content: content}}
            end

          {:error, reason} ->
            {:error, %{artifact_id: artifact.id, reason: reason}}
        end
      end)

    {:ok, results}
  rescue
    error ->
      Logger.error("Batch export failed", error: inspect(error))
      {:error, {:batch_export_failed, error}}
  end

  # === Private Helpers ===

  @spec format_datetime(DateTime.t() | nil) :: String.t()
  defp format_datetime(nil), do: "N/A"

  defp format_datetime(datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M:%S UTC")
  end

  @spec render_metadata_section(map()) :: String.t()
  defp render_metadata_section(metadata) do
    """
    ## Metadata

    ```json
    #{Jason.encode!(metadata, pretty: true)}
    ```
    """
  end

  @spec render_relationships_section([map()]) :: String.t()
  defp render_relationships_section(relationships) do
    items =
      Enum.map(relationships, fn rel ->
        "- **#{rel.type}** → `#{rel.target_id}` #{if map_size(rel.metadata) > 0, do: "(metadata: #{inspect(rel.metadata)})", else: ""}"
      end)
      |> Enum.join("\n")

    """
    ## Relationships

    #{items}
    """
  end

  @spec render_html_metadata_section(map()) :: String.t()
  defp render_html_metadata_section(metadata) do
    """
    <div class="section">
        <h2>Metadata</h2>
        <pre><code>#{Jason.encode!(metadata, pretty: true)}</code></pre>
    </div>
    """
  end

  @spec render_html_relationships_section([map()]) :: String.t()
  defp render_html_relationships_section(relationships) do
    items =
      Enum.map(relationships, fn rel ->
        """
        <div class="relationship">
            <strong>#{rel.type}</strong> → <code>#{rel.target_id}</code>
            #{if map_size(rel.metadata) > 0, do: "<br><small>Metadata: #{inspect(rel.metadata)}</small>", else: ""}
        </div>
        """
      end)
      |> Enum.join("\n")

    """
    <div class="section">
        <h2>Relationships</h2>
        #{items}
    </div>
    """
  end

  @spec to_csv_value(term()) :: String.t()
  defp to_csv_value(value) when is_binary(value), do: "\"#{String.replace(value, "\"", "\"\"")}\""
  defp to_csv_value(value) when is_number(value), do: "#{value}"
  defp to_csv_value(value) when is_boolean(value), do: "#{value}"
  defp to_csv_value(nil), do: ""
  defp to_csv_value(value), do: "\"#{inspect(value)}\""

  @spec render_xml_tags([String.t()]) :: String.t()
  defp render_xml_tags([]), do: ""

  defp render_xml_tags(tags) do
    items = Enum.map(tags, fn tag -> "        <tag>#{tag}</tag>" end) |> Enum.join("\n")

    """
        <tags>
    #{items}
        </tags>
    """
  end

  @spec render_xml_data(term()) :: String.t()
  defp render_xml_data(data) when is_map(data) do
    Enum.map(data, fn {key, value} ->
      "        <#{key}>#{escape_xml(value)}</#{key}>"
    end)
    |> Enum.join("\n")
  end

  defp render_xml_data(data) do
    "        <value>#{escape_xml(data)}</value>"
  end

  @spec render_xml_relationships([map()]) :: String.t()
  defp render_xml_relationships([]), do: ""

  defp render_xml_relationships(relationships) do
    items =
      Enum.map(relationships, fn rel ->
        """
            <relationship>
                <type>#{rel.type}</type>
                <target_id>#{rel.target_id}</target_id>
            </relationship>
        """
      end)
      |> Enum.join("\n")

    """
        <relationships>
    #{items}
        </relationships>
    """
  end

  @spec escape_xml(term()) :: String.t()
  defp escape_xml(value) when is_binary(value) do
    value
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
    |> String.replace("\"", "&quot;")
    |> String.replace("'", "&apos;")
  end

  defp escape_xml(value), do: "#{inspect(value)}"
end
