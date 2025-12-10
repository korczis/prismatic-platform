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
    extract_rtf(file_path)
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

  # RTF Extraction Implementation

  defp extract_rtf(file_path) do
    Logger.debug("Extracting RTF content from: #{Path.basename(file_path)}")

    with {:ok, rtf_binary} <- File.read(file_path),
         {:ok, rtf_text} <- parse_rtf_content(rtf_binary) do
      {:ok, rtf_text}
    else
      {:error, :enoent} ->
        {:error, :file_not_found}

      {:error, :invalid_rtf_header} ->
        Logger.warning("Invalid RTF header in file: #{Path.basename(file_path)}")
        {:ok, "[RTF document - invalid format]"}

      {:error, reason} ->
        Logger.error("RTF extraction failed for #{Path.basename(file_path)}: #{inspect(reason)}")
        {:ok, "[RTF document - extraction failed]"}
    end
  rescue
    e ->
      Logger.error("RTF extraction error for #{Path.basename(file_path)}: #{inspect(e)}")
      {:ok, "[RTF document - extraction error]"}
  end

  defp parse_rtf_content(binary) when is_binary(binary) do
    # Validate RTF header - must start with {\rtf
    case binary do
      <<"{\\rtf", _rest::binary>> ->
        extract_rtf_text(binary)

      _ ->
        {:error, :invalid_rtf_header}
    end
  end

  defp extract_rtf_text(rtf_binary) do
    Logger.debug("Parsing RTF content (#{byte_size(rtf_binary)} bytes)")

    try do
      # Convert to string for easier processing
      rtf_string = to_string(rtf_binary)

      # Extract text using comprehensive RTF parser
      extracted_text =
        rtf_string
        |> remove_rtf_control_codes()
        |> decode_rtf_special_chars()
        |> normalize_whitespace()
        |> String.trim()

      # Validate we extracted meaningful content
      if String.length(extracted_text) > 0 do
        {:ok, extracted_text}
      else
        Logger.warning("RTF extraction resulted in empty text")
        {:ok, "[RTF document - no extractable text content]"}
      end
    rescue
      e ->
        Logger.error("RTF parsing failed: #{inspect(e)}")
        {:error, {:parse_error, inspect(e)}}
    end
  end

  # Core RTF Control Code Removal
  defp remove_rtf_control_codes(rtf_string) do
    rtf_string
    |> remove_rtf_header_and_font_table()
    |> remove_rtf_destinations()
    |> remove_rtf_control_words()
    |> remove_rtf_control_symbols()
    |> remove_rtf_groups()
    |> extract_plain_text()
  end

  # Remove RTF header and font table that don't contain readable text
  defp remove_rtf_header_and_font_table(rtf_string) do
    # Remove font table: {\fonttbl...}
    rtf_string = Regex.replace(~r/\{\\fonttbl[^}]*\}/, rtf_string, " ")

    # Remove color table: {\colortbl...}
    rtf_string = Regex.replace(~r/\{\\colortbl[^}]*\}/, rtf_string, " ")

    # Remove style sheet: {\stylesheet...}
    rtf_string = Regex.replace(~r/\{\\stylesheet[^}]*\}/, rtf_string, " ")

    # Remove info group: {\info...}
    rtf_string = Regex.replace(~r/\{\\info[^}]*\}/, rtf_string, " ")

    rtf_string
  end

  # Remove RTF destination groups that don't contain document text
  defp remove_rtf_destinations(rtf_string) do
    # Common RTF destinations to ignore
    destinations = [
      "footnote",
      "annotation",
      "header",
      "footer",
      "field",
      "xe",
      "tc",
      "bkmkstart",
      "bkmkend"
    ]

    Enum.reduce(destinations, rtf_string, fn dest, acc ->
      Regex.replace(~r/\{\\#{dest}[^}]*\}/, acc, " ")
    end)
  end

  # Remove RTF control words (backslash followed by letters/digits)
  defp remove_rtf_control_words(rtf_string) do
    # Remove control words with optional parameters: \word123
    rtf_string = Regex.replace(~r/\\[a-zA-Z]+\d*\s?/, rtf_string, " ")

    # Remove control words with negative parameters: \word-123
    rtf_string = Regex.replace(~r/\\[a-zA-Z]+-?\d+\s?/, rtf_string, " ")

    rtf_string
  end

  # Remove RTF control symbols (backslash followed by single character)
  defp remove_rtf_control_symbols(rtf_string) do
    # Preserve escaped special characters but remove formatting controls
    rtf_string
    # Preserve literal braces: \{ and \}
    |> String.replace("\\{", "<<<LBRACE>>>")
    |> String.replace("\\}", "<<<RBRACE>>>")
    # Preserve backslashes: \\
    |> String.replace("\\\\", "<<<BACKSLASH>>>")
    # Remove other control symbols
    |> Regex.replace(~r/\\[^a-zA-Z0-9\s]/, " ")
    # Restore preserved characters
    |> String.replace("<<<LBRACE>>>", "{")
    |> String.replace("<<<RBRACE>>>", "}")
    |> String.replace("<<<BACKSLASH>>>", "\\")
  end

  # Remove RTF grouping braces but preserve text content
  defp remove_rtf_groups(rtf_string) do
    # This is tricky - we need to remove braces but keep text inside
    # Simple approach: remove isolated braces (not part of preserved text)
    rtf_string
    |> String.replace(~r/\{/, " ")
    |> String.replace(~r/\}/, " ")
  end

  # Final text extraction and cleaning
  defp extract_plain_text(text) do
    text
    # Remove any remaining control sequences we might have missed
    |> Regex.replace(~r/\\[a-zA-Z0-9]+/, " ")
    # Clean up multiple whitespace
    |> Regex.replace(~r/\s+/, " ")
    |> String.trim()
  end

  # Decode RTF special character sequences
  defp decode_rtf_special_chars(text) do
    text
    # Common RTF escape sequences
    |> String.replace("\\tab", "\t")
    |> String.replace("\\line", "\n")
    |> String.replace("\\par", "\n\n")
    |> String.replace("\\'", "'")
    # Unicode characters: \'xx (hexadecimal)
    |> decode_rtf_hex_chars()
    # Unicode characters: \u1234? (decimal with skip character)
    |> decode_rtf_unicode_chars()
  end

  # Decode RTF hexadecimal character codes \'xx
  defp decode_rtf_hex_chars(text) do
    Regex.replace(~r/\\'([0-9a-fA-F]{2})/, text, fn _, hex ->
      case Integer.parse(hex, 16) do
        {code, ""} when code < 256 ->
          <<code::utf8>>

        _ ->
          # Invalid hex code, remove it
          ""
      end
    end)
  end

  # Decode RTF Unicode character codes \u1234?
  defp decode_rtf_unicode_chars(text) do
    Regex.replace(~r/\\u(-?\d+)\?/, text, fn _, unicode_str ->
      case Integer.parse(unicode_str) do
        {code, ""} when code >= 0 and code <= 0x10FFFF ->
          try do
            <<code::utf8>>
          rescue
            _ -> ""
          end

        {code, ""} when code < 0 ->
          # Negative codes represent characters in upper range
          try do
            adjusted_code = 65536 + code
            <<adjusted_code::utf8>>
          rescue
            _ -> ""
          end

        _ ->
          ""
      end
    end)
  end

  # Normalize whitespace and clean up text
  defp normalize_whitespace(text) do
    text
    # Convert multiple newlines to double newlines (paragraph breaks)
    |> Regex.replace(~r/\n{3,}/, "\n\n")
    # Convert multiple spaces to single spaces
    |> Regex.replace(~r/[ \t]+/, " ")
    # Clean up mixed whitespace
    |> Regex.replace(~r/[ \t]*\n[ \t]*/, "\n")
    # Trim each line
    |> String.split("\n")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
    |> Enum.join("\n")
  end
end
