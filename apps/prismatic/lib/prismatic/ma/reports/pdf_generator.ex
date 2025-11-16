defmodule Prismatic.MA.Reports.PDFGenerator do
  @moduledoc """
  Generates PDF reports from Markdown using Pandoc.

  ## Alpine MVP Strategy
  Uses Pandoc for fast, reliable MD → PDF conversion.
  Future: Migrate to Playwright for advanced styling.

  ## Requirements
  - Pandoc installed: `brew install pandoc`
  - Optional: wkhtmltopdf for better styling

  ## Styling
  - Uses Pandoc's default LaTeX engine for professional output
  - A4 format, proper margins
  - Header/footer with company info
  """

  require Logger

  @pandoc_bin "pandoc"
  @default_opts [
    # PDF engine (try xelatex first, fallback to pdflatex)
    "--pdf-engine=xelatex",
    # A4 paper
    "--variable=papersize:a4",
    # Margins (2.5cm top/bottom, 2cm left/right per spec)
    "--variable=geometry:margin=2.5cm,left=2cm,right=2cm",
    # Font
    "--variable=mainfont:Inter",
    "--variable=monofont:JetBrains Mono",
    # Table of contents
    "--toc",
    "--toc-depth=2"
  ]

  @doc """
  Convert Markdown to PDF.

  ## Example

      PDFGenerator.convert("report.md", "report.pdf")
  """
  @spec convert(term(), term(), term()) :: term()
  def convert(md_path, pdf_path, opts \\ []) do
    Logger.info("Converting #{md_path} → #{pdf_path}")

    pandoc_opts = Keyword.get(opts, :pandoc_opts, @default_opts)

    # Build command
    cmd_args =
      [
        md_path,
        "-o",
        pdf_path
      ] ++ pandoc_opts

    # Execute pandoc
    case System.cmd(@pandoc_bin, cmd_args, stderr_to_stdout: true) do
      {_output, 0} ->
        Logger.info("PDF generated successfully: #{pdf_path}")
        {:ok, pdf_path}

      {error_output, exit_code} ->
        Logger.error("Pandoc conversion failed (exit #{exit_code}): #{error_output}")

        # Try fallback with pdflatex if xelatex failed
        if String.contains?(Enum.join(pandoc_opts), "xelatex") do
          Logger.info("Retrying with pdflatex...")
          fallback_opts = Keyword.put(opts, :pandoc_opts, fallback_pandoc_opts())
          convert(md_path, pdf_path, fallback_opts)
        else
          {:error, :conversion_failed}
        end
    end
  end

  @doc """
  Generate PDF from report data (convenience wrapper).

  Generates MD first, then converts to PDF.
  """
  @spec generate(term(), term()) :: term()
  def generate(report_data, output_dir \\ "reports") do
    # Save MD first
    {:ok, %{markdown_path: md_path, report_dir: report_dir}} =
      Prismatic.MA.Reports.ReportGenerator.save(report_data, output_dir)

    # Convert to PDF
    pdf_path = Path.join(report_dir, "report.pdf")
    convert(md_path, pdf_path)
  end

  # Fallback options with pdflatex (more widely available)
  defp fallback_pandoc_opts do
    [
      "--pdf-engine=pdflatex",
      "--variable=papersize:a4",
      "--variable=geometry:margin=2.5cm,left=2cm,right=2cm",
      "--toc",
      "--toc-depth=2"
    ]
  end

  @doc """
  Check if Pandoc is installed.
  """
  @spec check_pandoc() :: term()
  def check_pandoc do
    case System.cmd("which", ["pandoc"], stderr_to_stdout: true) do
      {_, 0} ->
        Logger.info("Pandoc is installed")
        :ok

      _ ->
        Logger.error("""
        Pandoc is NOT installed!

        Install with:
          brew install pandoc   (macOS)
          apt install pandoc    (Ubuntu)
        """)

        {:error, :pandoc_not_installed}
    end
  end
end
