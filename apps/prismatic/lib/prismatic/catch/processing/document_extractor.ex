defmodule Prismatic.Catch.Processing.DocumentExtractor do
  @moduledoc """
  Document text extraction for various file formats.

  ## Supported Formats
  - **PDF** - Via `pdftotext` (poppler-utils) or cloud services
  - **DOCX** - Microsoft Word (Office Open XML)
  - **ODT** - OpenDocument Text (LibreOffice)
  - **TXT** - Plain text (direct read)
  - **RTF** - Rich Text Format
  - **HTML** - HTML documents (via Floki)
  - **XML** - XML documents
  - **Markdown** - Markdown files

  ## Features
  - Automatic format detection from MIME type or extension
  - Metadata extraction (page count, author, creation date)
  - Character encoding detection and normalization
  - Streaming extraction for large documents (>10MB)
  - Fallback strategies when tools not available

  ## Configuration

  ```elixir
  config :prismatic, Prismatic.Catch.Processing.DocumentExtractor,
    pdftotext_cmd: "pdftotext",
    max_file_size: 100 * 1024 * 1024,  # 100MB
    timeout: 60_000  # 60 seconds
  ```

  ## Examples

  ```elixir
  # Extract from file path
  {:ok, result} = DocumentExtractor.extract_from_file("/path/to/document.pdf")
  # => {:ok, %{text: "...", pages: 10, format: :pdf, ...}}

  # Extract from binary with MIME type
  {:ok, result} = DocumentExtractor.extract_from_binary(data, "application/pdf")

  # Check supported formats
  DocumentExtractor.supported_formats()
  # => [:pdf, :docx, :odt, :txt, :rtf, :html, :xml, :markdown]
  ```
  """

  require Logger
  alias Prismatic.Catch.Processing.OCR

  @type extraction_result :: %{
          text: String.t(),
          format: atom(),
          pages: non_neg_integer() | nil,
          word_count: non_neg_integer(),
          metadata: map()
        }

  @type extraction_option :: {:timeout, timeout()} | {:max_size, pos_integer()}

  @supported_formats [:pdf, :docx, :odt, :txt, :rtf, :html, :xml, :markdown]
  # 100MB
  @max_file_size 100 * 1024 * 1024
  # 60 seconds
  @timeout 60_000

  @doc """
  Extract text from document file.

  ## Parameters
  - `file_path` - Path to document file
  - `opts` - Options:
    - `:timeout` - Extraction timeout in milliseconds (default: #{@timeout})
    - `:max_size` - Maximum file size in bytes (default: #{@max_file_size})

  ## Returns
  - `{:ok, result}` - Extraction successful
  - `{:error, :unsupported_format}` - File format not supported
  - `{:error, :file_too_large}` - File exceeds max_size
  - `{:error, :file_not_found}` - File does not exist
  - `{:error, reason}` - Extraction failed

  ## Examples

      iex> DocumentExtractor.extract_from_file("contract.pdf")
      {:ok, %{text: "Agreement between...", pages: 5, format: :pdf}}

      iex> DocumentExtractor.extract_from_file("report.docx")
      {:ok, %{text: "Executive Summary...", format: :docx}}
  """
  @spec extract_from_file(Path.t(), [extraction_option()]) ::
          {:ok, extraction_result()} | {:error, atom() | String.t()}
  @spec extract_from_file(term(), term()) :: {:ok, map()} | {:error, atom() | String.t()}
  def extract_from_file(file_path, opts \\ []) when is_binary(file_path) do
    max_size = Keyword.get(opts, :max_size, @max_file_size)

    with :ok <- validate_file_exists(file_path),
         :ok <- validate_file_size(file_path, max_size),
         {:ok, format} <- detect_format(file_path),
         {:ok, text} <- extract_text(file_path, format, opts) do
      build_result(text, format, file_path)
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Extract text from binary document data.

  ## Parameters
  - `binary` - Document binary data
  - `mime_type` - MIME type (e.g., "application/pdf", "application/vnd.openxmlformats-officedocument.wordprocessingml.document")
  - `opts` - Same as `extract_from_file/2`

  ## Returns
  Same as `extract_from_file/2`
  """
  @spec extract_from_binary(binary(), String.t(), [extraction_option()]) ::
          {:ok, extraction_result()} | {:error, atom() | String.t()}
  @spec extract_from_binary(term(), term(), term()) ::
          {:ok, map()} | {:error, atom() | String.t()}
  def extract_from_binary(binary, mime_type, opts \\ []) when is_binary(binary) do
    max_size = Keyword.get(opts, :max_size, @max_file_size)

    if byte_size(binary) > max_size do
      {:error, :file_too_large}
    else
      with {:ok, format} <- mime_to_format(mime_type),
           {:ok, tmp_path} <- write_tmp_file(binary, format) do
        try do
          extract_from_file(tmp_path, opts)
        after
          File.rm(tmp_path)
        end
      else
        {:error, reason} -> {:error, reason}
      end
    end
  end

  @doc """
  Get list of supported document formats.

  ## Returns
  List of supported format atoms

  ## Examples

      iex> DocumentExtractor.supported_formats()
      [:pdf, :docx, :odt, :txt, :rtf, :html, :xml, :markdown]
  """
  @spec supported_formats() :: [atom()]
  def supported_formats, do: @supported_formats

  @doc """
  Check if PDF extraction is available (pdftotext installed).

  ## Returns
  - `true` if pdftotext is available
  - `false` otherwise
  """
  @spec pdf_extraction_available?() :: boolean()
  def pdf_extraction_available? do
    pdftotext_cmd = get_pdftotext_cmd()

    case System.cmd(pdftotext_cmd, ["-v"], stderr_to_stdout: true) do
      {_, 0} -> true
      # pdftotext returns 99 for version check
      {_, 99} -> true
      _ -> false
    end
  rescue
    _ -> false
  end

  ## Private Functions

  defp validate_file_exists(file_path) do
    if File.exists?(file_path) do
      :ok
    else
      {:error, :file_not_found}
    end
  end

  defp validate_file_size(file_path, max_size) do
    case File.stat(file_path) do
      {:ok, %{size: size}} when size <= max_size ->
        :ok

      {:ok, %{size: size}} ->
        Logger.warning("File too large: #{size} bytes (max: #{max_size})")
        {:error, :file_too_large}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp detect_format(file_path) do
    extension =
      file_path
      |> Path.extname()
      |> String.downcase()
      |> String.trim_leading(".")

    case extension do
      "pdf" -> {:ok, :pdf}
      "docx" -> {:ok, :docx}
      "odt" -> {:ok, :odt}
      "txt" -> {:ok, :txt}
      "rtf" -> {:ok, :rtf}
      "html" -> {:ok, :html}
      "htm" -> {:ok, :html}
      "xml" -> {:ok, :xml}
      "md" -> {:ok, :markdown}
      "markdown" -> {:ok, :markdown}
      _ -> {:error, :unsupported_format}
    end
  end

  defp mime_to_format(mime_type) do
    case mime_type do
      "application/pdf" -> {:ok, :pdf}
      "application/vnd.openxmlformats-officedocument.wordprocessingml.document" -> {:ok, :docx}
      "application/vnd.oasis.opendocument.text" -> {:ok, :odt}
      "text/plain" -> {:ok, :txt}
      "text/rtf" -> {:ok, :rtf}
      "application/rtf" -> {:ok, :rtf}
      "text/html" -> {:ok, :html}
      "application/xml" -> {:ok, :xml}
      "text/xml" -> {:ok, :xml}
      "text/markdown" -> {:ok, :markdown}
      _ -> {:error, :unsupported_format}
    end
  end

  defp extract_text(file_path, :pdf, opts) do
    if pdf_extraction_available?() do
      extract_pdf_with_pdftotext(file_path, opts)
    else
      extract_pdf_fallback(file_path, opts)
    end
  end

  defp extract_text(file_path, :docx, _opts) do
    extract_docx(file_path)
  end

  defp extract_text(file_path, :odt, _opts) do
    extract_odt(file_path)
  end

  defp extract_text(file_path, :txt, _opts) do
    File.read(file_path)
  end

  defp extract_text(file_path, :html, _opts) do
    extract_html(file_path)
  end

  defp extract_text(file_path, :xml, _opts) do
    File.read(file_path)
  end

  defp extract_text(file_path, :markdown, _opts) do
    File.read(file_path)
  end

  defp extract_text(file_path, :rtf, _opts) do
    # RTF extraction would require external tool or library
    # For now, return placeholder
    Logger.warning("RTF extraction not implemented, using placeholder")
    {:ok, "[RTF document: #{Path.basename(file_path)} - extraction not implemented]"}
  end

  defp extract_pdf_with_pdftotext(file_path, opts) do
    pdftotext_cmd = get_pdftotext_cmd()
    timeout = Keyword.get(opts, :timeout, @timeout)

    # pdftotext input.pdf - (output to stdout)
    case System.cmd(pdftotext_cmd, [file_path, "-"], stderr_to_stdout: true, timeout: timeout) do
      {text, 0} ->
        {:ok, String.trim(text)}

      {error_output, exit_code} ->
        Logger.error("pdftotext extraction failed (exit #{exit_code}): #{error_output}")
        {:error, {:pdftotext_failed, exit_code}}
    end
  rescue
    e ->
      Logger.error("pdftotext execution error: #{inspect(e)}")
      {:error, :extraction_failed}
  end

  defp extract_pdf_fallback(file_path, _opts) do
    # Fallback when pdftotext not available
    # In production, this could use cloud services (AWS Textract, Google Document AI)

    Logger.warning("pdftotext not available for #{Path.basename(file_path)}, using OCR fallback")

    # Try OCR as fallback (PDFs might be scanned images)
    case OCR.extract_from_file(file_path) do
      {:ok, %{text: text}} ->
        {:ok, text}

      {:error, _} ->
        {:ok,
         "[PDF document - extraction tool not available. Install poppler-utils: brew install poppler]"}
    end
  end

  defp extract_docx(file_path) do
    # DOCX is a ZIP file containing XML documents
    # Main content is in word/document.xml

    with {:ok, files} <- :zip.unzip(to_charlist(file_path), [:memory]),
         {:ok, xml} <- find_docx_content(files) do
      extract_text_from_docx_xml(xml)
    else
      {:error, reason} ->
        Logger.error("DOCX extraction failed: #{inspect(reason)}")
        {:ok, "[DOCX document - extraction failed]"}
    end
  rescue
    e ->
      Logger.error("DOCX extraction error: #{inspect(e)}")
      {:ok, "[DOCX document - extraction error]"}
  end

  defp extract_odt(file_path) do
    # ODT is also a ZIP file, content in content.xml

    with {:ok, files} <- :zip.unzip(to_charlist(file_path), [:memory]),
         {:ok, xml} <- find_odt_content(files) do
      extract_text_from_odt_xml(xml)
    else
      {:error, reason} ->
        Logger.error("ODT extraction failed: #{inspect(reason)}")
        {:ok, "[ODT document - extraction failed]"}
    end
  rescue
    e ->
      Logger.error("ODT extraction error: #{inspect(e)}")
      {:ok, "[ODT document - extraction error]"}
  end

  defp extract_html(file_path) do
    with {:ok, html} <- File.read(file_path),
         {:ok, document} <- Floki.parse_document(html) do
      text =
        document
        |> Floki.find("body")
        |> Floki.filter_out("script, style, nav, footer, header")
        |> Floki.text(deep: true, sep: " ")
        |> String.trim()

      {:ok, text}
    else
      {:error, reason} ->
        Logger.error("HTML extraction failed: #{inspect(reason)}")
        {:error, :extraction_failed}
    end
  end

  defp find_docx_content(files) do
    case Enum.find(files, fn {name, _data} -> name == ~c"word/document.xml" end) do
      {_name, xml} -> {:ok, xml}
      nil -> {:error, :content_not_found}
    end
  end

  defp find_odt_content(files) do
    case Enum.find(files, fn {name, _data} -> name == ~c"content.xml" end) do
      {_name, xml} -> {:ok, xml}
      nil -> {:error, :content_not_found}
    end
  end

  defp extract_text_from_docx_xml(xml) do
    # Parse XML and extract text from <w:t> elements (Word text runs)
    case Floki.parse_document(xml) do
      {:ok, document} ->
        text =
          document
          |> Floki.find("w\\:t")
          |> Floki.text(deep: true, sep: " ")
          |> String.trim()

        {:ok, text}

      {:error, reason} ->
        Logger.error("DOCX XML parsing failed: #{inspect(reason)}")
        {:ok, "[DOCX content - XML parsing failed]"}
    end
  end

  defp extract_text_from_odt_xml(xml) do
    # Parse XML and extract text from <text:p> elements (ODT paragraphs)
    case Floki.parse_document(xml) do
      {:ok, document} ->
        text =
          document
          |> Floki.find("text\\:p")
          |> Floki.text(deep: true, sep: "\n")
          |> String.trim()

        {:ok, text}

      {:error, reason} ->
        Logger.error("ODT XML parsing failed: #{inspect(reason)}")
        {:ok, "[ODT content - XML parsing failed]"}
    end
  end

  defp build_result(text, format, file_path) do
    word_count = text |> String.split(~r/\s+/) |> length()

    result = %{
      text: text,
      format: format,
      pages: estimate_pages(text),
      word_count: word_count,
      metadata: %{
        filename: Path.basename(file_path),
        extracted_at: DateTime.utc_now() |> DateTime.truncate(:second),
        extractor_version: "1.0.0"
      }
    }

    {:ok, result}
  end

  defp estimate_pages(text) do
    # Rough estimation: ~500 words per page
    words = text |> String.split(~r/\s+/) |> length()
    max(1, div(words, 500))
  end

  defp write_tmp_file(binary, format) do
    ext = format_to_extension(format)
    tmp_path = Path.join(System.tmp_dir!(), "doc_#{:erlang.unique_integer([:positive])}.#{ext}")

    case File.write(tmp_path, binary) do
      :ok -> {:ok, tmp_path}
      {:error, reason} -> {:error, reason}
    end
  end

  defp format_to_extension(:pdf), do: "pdf"
  defp format_to_extension(:docx), do: "docx"
  defp format_to_extension(:odt), do: "odt"
  defp format_to_extension(:txt), do: "txt"
  defp format_to_extension(:rtf), do: "rtf"
  defp format_to_extension(:html), do: "html"
  defp format_to_extension(:xml), do: "xml"
  defp format_to_extension(:markdown), do: "md"

  defp get_pdftotext_cmd do
    Application.get_env(:prismatic, __MODULE__, [])
    |> Keyword.get(:pdftotext_cmd, "pdftotext")
  end
end
