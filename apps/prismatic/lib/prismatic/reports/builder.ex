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
  alias Prismatic.Investigations.{DataSourceResult, Investigation, Template}

  @doc """
  Generate report for investigation.

  ## Options

  A keyword list or a map:

    - `:format` - Output format (:pdf, :html, :json), default: :pdf
    - `:template` - Custom template path
    - `:output_dir` - Custom output directory

  ## Returns

    - `{:ok, path}` - Success with file path
    - `{:error, reason}` - Generation failed
  """
  @spec generate(term(), term()) :: term()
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
  @spec compile_report_data(term(), term()) :: term()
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
        generated_at: DateTime.utc_now() |> DateTime.truncate(:second),
        format_version: "1.0.0"
      }
    }

    {:ok, compiled}
  end

  @doc """
  Render report as HTML.
  """
  @spec render_html(term(), term(), term()) :: term()
  def render_html(%Investigation{template: template} = investigation, data, opts) do
    # Map.new/1: the documented and default options are keyword lists, and
    # Map.get/2 on a list raised BadMapError on every call, generate/1's included.
    template_path = Map.get(Map.new(opts), :template) || get_default_template(template)

    assigns = %{
      investigation: investigation,
      template: template,
      data: data,
      sections: data.sections
    }

    case render_template(template_path, assigns) do
      {:ok, html} ->
        {:ok, html}

      {:error, reason} ->
        {:error, {:render_failed, reason}}
    end
  end

  @doc """
  Save report to file system.
  """
  @spec save_report(term(), term(), term()) :: term()
  def save_report(%Investigation{} = investigation, html, opts) do
    opts = Map.new(opts)
    format = Map.get(opts, :format, :pdf)
    output_dir = Map.get(opts, :output_dir) || get_output_dir(investigation)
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
        json = Jason.encode!(Map.get(opts, :data, %{}), pretty: true)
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
    source_results =
      Map.new(source_names, fn source_name ->
        {source_name, DataSourceResult.by_connector(investigation.id, source_name)}
      end)

    source_data =
      Map.new(source_results, fn {name, results} -> {name, extract_processed_data(results)} end)

    # A source whose fetch failed has no processed data; without its error a section
    # cannot tell "checked, nothing found" from "could not check".
    source_failures =
      Map.new(source_results, fn {name, results} -> {name, extract_failures(results)} end)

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
      source_failures: source_failures,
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

  defp extract_failures(results) do
    for %{status: "failed"} = result <- results,
        do: result.error_message || "failed without an error message"
  end

  defp get_default_template(%Template{metadata: metadata}) do
    get_in(metadata, ["template"]) || "default/investigation_report.html.eex"
  end

  defp render_template(template_path, assigns) do
    # Resolve template file path
    template_file = resolve_template_path(template_path)

    # Check if template file exists
    if File.exists?(template_file) do
      try do
        # Render EEx template with assigns
        html =
          EEx.eval_file(template_file,
            assigns: Map.put(assigns, :render_section_content, &render_section_content/1)
          )

        {:ok, html}
      rescue
        error ->
          Logger.error("Template rendering failed: #{inspect(error)}")
          {:error, {:template_render_failed, error}}
      end
    else
      Logger.warning("Template file not found: #{template_file}, using fallback")
      {:ok, render_fallback_template(assigns)}
    end
  end

  defp resolve_template_path(template_path) do
    cond do
      # Absolute path
      String.starts_with?(template_path, "/") ->
        template_path

      # Relative to priv/reports/templates
      true ->
        priv_dir = Application.app_dir(:prismatic, "priv")
        Path.join([priv_dir, "reports", "templates", template_path])
    end
  end

  defp render_fallback_template(assigns) do
    # Fallback HTML when template file not found
    """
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

    case source_data do
      [] ->
        "<p>No legal data available.</p>"

      [_ | _] ->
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

  # "No media coverage found" is a finding only when the media search ran and read
  # its sources. A fetch that never ran, failed, or read only some sources says so,
  # and a sentiment nobody measured is "not measured", never a neutral 0.0.
  defp render_reputation(section) do
    fetches = section.source_data["czech_media"] || []
    failures = section |> Map.get(:source_failures, %{}) |> Map.get("czech_media", [])

    case {fetches, failures} do
      {[], []} ->
        "<p>Media coverage was not checked.</p>"

      {[], [_ | _]} ->
        """
        <p class='warning'><strong>Media coverage could not be checked.</strong>
        The media search failed; the absence of mentions is not evidence of a clean
        record.</p>
        <ul>
          #{Enum.map_join(failures, "\n", &"<li>#{escape_html(&1)}</li>")}
        </ul>
        """

      {[_ | _], _} ->
        mentions = fetches |> Enum.map(&mention_count/1) |> Enum.sum()

        """
        <h3>Media Analysis</h3>
        <p>Found #{mentions} media mentions</p>
        <p>Average sentiment: #{fetches |> average_sentiment() |> format_sentiment()}</p>
        #{render_media_coverage(fetches)}
        #{render_failed_fetches(failures)}
        <ul>
          #{Enum.map_join(fetches, "\n", &"<li>#{escape_html(inspect(&1))}</li>")}
        </ul>
        """
    end
  end

  # Weighted by the mentions each fetch actually scored. A fetch without
  # :scored_mentions predates that field: its 0.0 average was reported even when
  # nothing was scored, so it is not counted as a measurement.
  defp average_sentiment(fetches) do
    readings =
      for fetch <- fetches,
          metrics = field(fetch, :metrics),
          avg = field(metrics, :avg_sentiment),
          scored = field(metrics, :scored_mentions),
          is_number(avg) and is_integer(scored) and scored > 0,
          do: {avg, scored}

    case readings do
      [] ->
        nil

      _ ->
        total = readings |> Enum.map(&elem(&1, 1)) |> Enum.sum()
        Enum.reduce(readings, 0.0, fn {avg, scored}, acc -> acc + avg * scored end) / total
    end
  end

  defp format_sentiment(nil), do: "not measured"
  defp format_sentiment(avg), do: avg |> Float.round(2) |> Float.to_string()

  defp render_media_coverage(fetches) do
    gaps =
      Enum.flat_map(fetches, fn fetch ->
        Enum.map(field(fetch, :sources_failed) || [], &"#{source_gap(&1)}: not read") ++
          Enum.map(field(fetch, :sources_degraded) || [], &"#{source_gap(&1)}: partly read")
      end)

    case gaps do
      [] ->
        ""

      _ ->
        """
        <p class='warning'><strong>Partial coverage.</strong> Mentions in these sources
        are not reflected above:</p>
        <ul>
          #{Enum.map_join(gaps, "\n", &"<li>#{escape_html(&1)}</li>")}
        </ul>
        """
    end
  end

  # Fetches that failed next to ones that completed: a retry or a second target.
  # Their mentions are missing from the counts above.
  defp render_failed_fetches([]), do: ""

  defp render_failed_fetches(failures) do
    """
    <p class='warning'><strong>#{length(failures)} media search(es) failed.</strong>
    Their mentions are not reflected above:</p>
    <ul>
      #{Enum.map_join(failures, "\n", &"<li>#{escape_html(&1)}</li>")}
    </ul>
    """
  end

  defp source_gap(status) do
    detail = field(status, :detail) || field(status, :status)
    reason = if detail, do: "#{field(status, :reason)}, #{detail}", else: field(status, :reason)
    "#{field(status, :source)} (#{reason})"
  end

  # Processed data comes back from jsonb with string keys; built in memory it has atoms.
  defp field(map, key) when is_map(map) do
    case Map.fetch(map, key) do
      {:ok, value} -> value
      :error -> Map.get(map, Atom.to_string(key))
    end
  end

  defp field(_other, _key), do: nil

  # A stored count that is missing or not a non-negative integer (jsonb written by an
  # older or foreign producer) adds nothing rather than raising in Enum.sum/1 and
  # failing the whole report.
  defp mention_count(fetch) do
    case field(fetch, :total_mentions) do
      count when is_integer(count) and count >= 0 -> count
      _missing_or_malformed -> 0
    end
  end

  defp escape_html(text) when is_binary(text) do
    text
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
    |> String.replace("\"", "&quot;")
    |> String.replace("'", "&#39;")
  end

  defp escape_html(other), do: other |> inspect() |> escape_html()

  defp render_red_flags(section) do
    findings = section.findings || []

    case findings do
      [] ->
        "<p class='success'>No red flags identified.</p>"

      [_ | _] ->
        """
        <div class="red-flags">
          <p><strong>Warning: #{length(findings)} Red Flags Identified</strong></p>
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

      case owners do
        [] ->
          "<p>No beneficial owners recorded.</p>"

        [_ | _] ->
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

      case proceedings do
        [] ->
          "<p class='success'>No court proceedings found.</p>"

        [_ | _] ->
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
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()
    "#{slug}_#{String.slice(id, 0..7)}_#{timestamp}.#{format}"
  end

  defp convert_to_pdf(html, output_path) do
    # Save HTML to temporary file first
    temp_html =
      Path.join(System.tmp_dir!(), "prismatic_report_#{System.unique_integer([:positive])}.html")

    File.write!(temp_html, html)

    try do
      # Try Chrome headless first (best quality)
      case generate_pdf_with_chrome(temp_html, output_path) do
        {:ok, path} ->
          {:ok, path}

        {:error, :chrome_not_found} ->
          # Fallback to wkhtmltopdf
          case generate_pdf_with_wkhtmltopdf(temp_html, output_path) do
            {:ok, path} ->
              {:ok, path}

            {:error, :wkhtmltopdf_not_found} ->
              # Last fallback: save as HTML with warning
              Logger.warning(
                "No PDF generation tool found (chrome or wkhtmltopdf), saving as HTML"
              )

              File.cp!(temp_html, String.replace(output_path, ".pdf", ".html"))
              {:ok, String.replace(output_path, ".pdf", ".html")}

            {:error, reason} ->
              {:error, {:pdf_generation_failed, reason}}
          end

        {:error, reason} ->
          {:error, {:pdf_generation_failed, reason}}
      end
    after
      # Clean up temporary HTML file
      File.rm(temp_html)
    end
  end

  defp generate_pdf_with_chrome(html_path, output_path) do
    # Try to find Chrome/Chromium executable
    chrome_paths = [
      # macOS
      "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
      # Linux
      "/usr/bin/google-chrome",
      # Linux (Chromium)
      "/usr/bin/chromium-browser",
      # Windows
      "C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe"
    ]

    chrome_binary = Enum.find(chrome_paths, &File.exists?/1)

    if chrome_binary do
      args = [
        "--headless",
        "--disable-gpu",
        "--print-to-pdf=#{output_path}",
        "--no-margins",
        "file://#{html_path}"
      ]

      case System.cmd(chrome_binary, args, stderr_to_stdout: true) do
        {_output, 0} ->
          {:ok, output_path}

        {output, exit_code} ->
          Logger.error("Chrome PDF generation failed (exit #{exit_code}): #{output}")
          {:error, {:chrome_failed, exit_code}}
      end
    else
      {:error, :chrome_not_found}
    end
  rescue
    error ->
      Logger.error("Chrome PDF generation exception: #{inspect(error)}")
      {:error, {:chrome_exception, error}}
  end

  defp generate_pdf_with_wkhtmltopdf(html_path, output_path) do
    # Check if wkhtmltopdf is available
    case System.find_executable("wkhtmltopdf") do
      nil ->
        {:error, :wkhtmltopdf_not_found}

      wkhtmltopdf_binary ->
        args = [
          "--page-size",
          "A4",
          "--margin-top",
          "10mm",
          "--margin-bottom",
          "10mm",
          "--margin-left",
          "10mm",
          "--margin-right",
          "10mm",
          "--enable-local-file-access",
          html_path,
          output_path
        ]

        case System.cmd(wkhtmltopdf_binary, args, stderr_to_stdout: true) do
          {_output, 0} ->
            {:ok, output_path}

          {output, exit_code} ->
            Logger.error("wkhtmltopdf failed (exit #{exit_code}): #{output}")
            {:error, {:wkhtmltopdf_failed, exit_code}}
        end
    end
  rescue
    error ->
      Logger.error("wkhtmltopdf exception: #{inspect(error)}")
      {:error, {:wkhtmltopdf_exception, error}}
  end
end
