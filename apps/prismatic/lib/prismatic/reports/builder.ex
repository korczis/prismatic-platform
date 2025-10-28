defmodule Prismatic.Reports.Builder do
  @moduledoc """
  Generic report generation engine for investigations.

  Compiles data from multiple sources into structured reports (PDF, HTML, JSON).
  Uses configurable templates defined in investigation templates.

  ## Examples

      # Generate report for investigation
      iex> Builder.generate(investigation, report_data)
      {:ok, "/path/to/report.pdf"}

      # Custom template
      iex> Builder.generate(investigation, report_data, template: "custom.html.heex")
      {:ok, "/path/to/custom_report.pdf"}
  """

  require Logger
  alias Prismatic.Investigations.{Investigation, Template, DataSourceResult}

  @doc """
  Generate report for investigation.

  ## Options

    - `:format` - Output format (:pdf, :html, :json), default: :pdf
    - `:template` - Custom template path
    - `:output_dir` - Custom output directory

  ## Returns

    - `{:ok, path}` - Success with file path
    - `{:error, reason}` - Generation failed
  """
  def generate(%Investigation{} = investigation, report_data \\ nil, opts \\ []) do
    with {:ok, investigation} <- load_with_template(investigation),
         {:ok, data} <- compile_report_data(investigation, report_data),
         {:ok, html} <- render_html(investigation, data, opts),
         {:ok, output_path} <- save_report(investigation, html, opts) do
      {:ok, output_path}
    end
  end

  @doc """
  Compile report data from investigation results.
  """
  def compile_report_data(%Investigation{template: template} = investigation, custom_data \\ nil) do
    data = custom_data || %{}

    sections =
      template.report_sections
      |> Enum.map(fn section ->
        compile_section(investigation, section, data)
      end)

    compiled = %{
      investigation: %{
        id: investigation.id,
        target: investigation.target_value,
        target_type: investigation.target_type,
        status: investigation.status,
        created_at: investigation.inserted_at,
        completed_at: investigation.completed_at
      },
      template: %{
        name: template.name,
        category: template.category
      },
      sections: sections,
      metadata: %{
        generated_at: DateTime.utc_now(),
        format_version: "1.0.0"
      }
    }

    {:ok, compiled}
  end

  @doc """
  Render report as HTML.
  """
  def render_html(%Investigation{template: template} = investigation, data, opts) do
    template_path = opts[:template] || get_default_template(template)

    assigns = %{
      investigation: investigation,
      template: template,
      data: data,
      sections: data.sections
    }

    case render_template(template_path, assigns) do
      {:ok, html} ->
        {:ok, html}
        # NOTE: render_template/2 currently always returns {:ok, html}
        # This clause is here for future error handling when template rendering is implemented
        # {:error, reason} -> {:error, {:render_failed, reason}}
    end
  end

  @doc """
  Save report to file system.
  """
  def save_report(%Investigation{} = investigation, html, opts) do
    format = opts[:format] || :pdf
    output_dir = opts[:output_dir] || get_output_dir(investigation)
    filename = generate_filename(investigation, format)
    output_path = Path.join(output_dir, filename)

    File.mkdir_p!(output_dir)

    case format do
      :html ->
        File.write!(output_path, html)
        {:ok, output_path}

      :pdf ->
        convert_to_pdf(html, output_path)

      :json ->
        json = Jason.encode!(opts[:data] || %{}, pretty: true)
        File.write!(output_path, json)
        {:ok, output_path}

      _ ->
        {:error, {:unsupported_format, format}}
    end
  end

  ## Private Functions

  defp load_with_template(%Investigation{template: %Template{}} = investigation) do
    {:ok, investigation}
  end

  defp load_with_template(%Investigation{} = investigation) do
    investigation = Prismatic.Repo.preload(investigation, :template)
    {:ok, investigation}
  end

  defp compile_section(%Investigation{} = investigation, section_config, _data) do
    section_id = section_config["id"]
    source_names = section_config["data_sources"] || []

    # Fetch data from specified sources
    source_data =
      source_names
      |> Enum.map(fn source_name ->
        results = DataSourceResult.by_connector(investigation.id, source_name)
        {source_name, extract_processed_data(results)}
      end)
      |> Enum.into(%{})

    # Extract findings for this section from metadata
    # Findings are stored in investigation.metadata under the "findings" key
    findings =
      investigation.metadata
      |> Map.get("findings", %{})
      |> Map.get(section_id, [])

    %{
      id: section_id,
      title: section_config["title"],
      order: section_config["order"],
      source_data: source_data,
      findings: findings,
      template: section_config["template"],
      config: section_config["config"] || %{}
    }
  end

  defp extract_processed_data([]), do: []

  defp extract_processed_data(results) do
    results
    |> Enum.filter(&(&1.status == "completed"))
    |> Enum.map(& &1.processed_data)
    |> Enum.reject(&is_nil/1)
  end

  defp get_default_template(%Template{metadata: metadata}) do
    get_in(metadata, ["template"]) || "reports/default.html.heex"
  end

  defp render_template(_template_path, assigns) do
    # TODO(PLAT-1206): Implement proper template rendering [priority:high, reporting]
    # For now, return basic HTML structure
    html = """
    <!DOCTYPE html>
    <html>
    <head>
      <meta charset="UTF-8">
      <title>#{assigns.template.name}</title>
      <style>
        body { font-family: Arial, sans-serif; margin: 40px; }
        h1 { color: #333; }
        .section { margin: 20px 0; padding: 20px; border: 1px solid #ddd; }
        .metadata { color: #666; font-size: 12px; }
      </style>
    </head>
    <body>
      <h1>#{assigns.template.name}</h1>
      <div class="metadata">
        Generated: #{DateTime.to_iso8601(assigns.data.metadata.generated_at)}
      </div>

      #{render_sections(assigns.sections)}

      <div class="metadata">
        <p>Report generated by Prismatic Intelligence Platform</p>
        <p>Investigation ID: #{assigns.investigation.id}</p>
      </div>
    </body>
    </html>
    """

    {:ok, html}
  end

  defp render_sections(sections) do
    sections
    |> Enum.sort_by(& &1.order)
    |> Enum.map(&render_section/1)
    |> Enum.join("\n")
  end

  defp render_section(section) do
    """
    <div class="section">
      <h2>#{section.title}</h2>
      <div class="section-content">
        #{render_section_content(section)}
      </div>
    </div>
    """
  end

  defp render_section_content(section) do
    cond do
      section.id == "executive_summary" ->
        render_executive_summary(section)

      section.id == "legal_signals" ->
        render_legal_signals(section)

      section.id == "reputation" ->
        render_reputation(section)

      section.id == "red_flags" ->
        render_red_flags(section)

      true ->
        "<p>Section content: #{section.id}</p>"
    end
  end

  defp render_executive_summary(_section) do
    """
    <p><strong>Investigation Summary</strong></p>
    <p>This section provides a high-level overview of key findings.</p>
    """
  end

  defp render_legal_signals(section) do
    source_data = section.source_data["czech_justice"] || []

    if Enum.empty?(source_data) do
      "<p>No legal data available.</p>"
    else
      """
      <h3>Company Information</h3>
      #{render_company_info(source_data)}

      <h3>Beneficial Owners</h3>
      #{render_beneficial_owners(source_data)}

      <h3>Court Proceedings</h3>
      #{render_court_proceedings(source_data)}
      """
    end
  end

  defp render_reputation(section) do
    source_data = section.source_data["czech_media"] || []

    if Enum.empty?(source_data) do
      "<p>No media coverage found.</p>"
    else
      """
      <h3>Media Analysis</h3>
      <p>Found #{length(source_data)} media mentions</p>
      <ul>
        #{Enum.map(source_data, &"<li>#{inspect(&1)}</li>") |> Enum.join("\n")}
      </ul>
      """
    end
  end

  defp render_red_flags(section) do
    findings = section.findings || []

    if Enum.empty?(findings) do
      "<p class='success'>No red flags identified.</p>"
    else
      """
      <div class="red-flags">
        <p><strong>⚠️ #{length(findings)} Red Flags Identified</strong></p>
        <ul>
          #{Enum.map(findings, &"<li class='red-flag'>#{inspect(&1)}</li>") |> Enum.join("\n")}
        </ul>
      </div>
      """
    end
  end

  defp render_company_info(data) do
    company = List.first(data)

    if company && company["company_info"] do
      info = company["company_info"]

      """
      <table>
        <tr><td>Name:</td><td>#{info["name"]}</td></tr>
        <tr><td>ICO:</td><td>#{info["ico"]}</td></tr>
        <tr><td>Legal Form:</td><td>#{info["legal_form"]}</td></tr>
        <tr><td>Address:</td><td>#{info["registered_address"]}</td></tr>
      </table>
      """
    else
      "<p>No company information available.</p>"
    end
  end

  defp render_beneficial_owners(data) do
    company = List.first(data)

    if company && company["beneficial_owners"] do
      owners = company["beneficial_owners"]

      if Enum.empty?(owners) do
        "<p>No beneficial owners recorded.</p>"
      else
        """
        <ul>
          #{Enum.map(owners, &"<li>#{inspect(&1)}</li>") |> Enum.join("\n")}
        </ul>
        """
      end
    else
      "<p>No beneficial owner data available.</p>"
    end
  end

  defp render_court_proceedings(data) do
    company = List.first(data)

    if company && company["court_proceedings"] do
      proceedings = company["court_proceedings"]

      if Enum.empty?(proceedings) do
        "<p class='success'>No court proceedings found.</p>"
      else
        """
        <ul>
          #{Enum.map(proceedings, &"<li>#{inspect(&1)}</li>") |> Enum.join("\n")}
        </ul>
        """
      end
    else
      "<p>No court proceeding data available.</p>"
    end
  end

  defp get_output_dir(%Investigation{id: id}) do
    Path.join([
      Application.app_dir(:prismatic, "priv"),
      "reports",
      "investigations",
      id
    ])
  end

  defp generate_filename(%Investigation{id: id, template: template}, format) do
    slug = template.slug
    timestamp = DateTime.utc_now() |> DateTime.to_unix()
    "#{slug}_#{String.slice(id, 0..7)}_#{timestamp}.#{format}"
  end

  defp convert_to_pdf(html, output_path) do
    # TODO(PLAT-1207): Implement PDF conversion [priority:high, reporting]
    # Options:
    # 1. wkhtmltopdf via System.cmd
    # 2. Puppeteer/Chrome headless via ports
    # 3. External service (PDFShift, DocRaptor)

    # For now, save as HTML with .pdf extension (placeholder)
    Logger.warning("PDF conversion not implemented, saving as HTML")
    File.write!(output_path, html)
    {:ok, output_path}
  end
end
