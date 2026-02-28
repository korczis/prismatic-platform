defmodule PrismaticCrawler.PdfDownloadJob do
  @moduledoc """
  Oban job for downloading PDF files from InfodeskaJustice.

  Handles:
  - PDF download with retry logic
  - File storage in hierarchical structure
  - Metadata JSON creation
  - PDF text extraction
  """

  use Oban.Worker, queue: :pdf_download, max_attempts: 3
  require Logger

  alias PrismaticCrawler.HttpClient

  # Text chunking constants
  @chunk_size 1000
  @chunk_overlap 200

  @impl Oban.Worker
  def perform(%Oban.Job{args: %{"document" => document, "options" => options, "storage_path" => storage_path}}) do
    Logger.info("Processing PDF download: #{Map.get(document, "case_number")} from #{Map.get(document, "court_name")}")

    # Skip if no PDF URL
    if is_nil(Map.get(document, "pdf_url")) do
      Logger.debug("Skipping document without PDF: #{Map.get(document, "case_number")}")
      :ok
    else

      try do
        # Create storage directory
        File.mkdir_p!(storage_path)

        # Download PDF
        case download_pdf(document, storage_path) do
          {:ok, pdf_file_path} ->
            Logger.info("Downloaded PDF: #{pdf_file_path}")

            # Extract text from PDF with enhanced processing
            {text_content, text_raw, enhanced_metadata} = case extract_pdf_text(pdf_file_path) do
              {:ok, text} ->
                # Store raw text BEFORE any processing
                raw_text = text

                # Process extracted text
                processed_text = process_extracted_text(text)

                # Extract metadata from content
                content_metadata = extract_content_metadata(processed_text)

                {processed_text, raw_text, content_metadata}

              {:error, reason} ->
                Logger.warning("Failed to extract PDF text: #{inspect(reason)}")
                {nil, nil, %{extraction_error: inspect(reason)}}
            end

            # Create metadata JSON with enhanced information
            metadata = build_metadata(document, pdf_file_path, text_content, text_raw, enhanced_metadata)
            metadata_file_path = create_metadata_file(document, storage_path, metadata)

            # Prepare document with full text and chunks
            enhanced_document = document
            |> Map.put("pdf_text", text_content)
            |> Map.put("pdf_text_raw", text_raw)
            |> Map.put("pdf_text_chunks", chunk_text(text_content))
            |> Map.put("content_metadata", enhanced_metadata)

            # Enqueue indexing job with extracted data
            %{
              "document" => enhanced_document,
              "pdf_file_path" => pdf_file_path,
              "metadata_file_path" => metadata_file_path,
              "options" => options
            }
            |> PrismaticCrawler.MeilisearchIndexJob.new(queue: :indexing)
            |> Oban.insert()

            :ok

          {:error, reason} ->
            Logger.error("Failed to download PDF #{Map.get(document, "case_number")}: #{inspect(reason)}")
            {:error, reason}
        end

      rescue
        error ->
          Logger.error("PDF download job failed: #{inspect(error)}")
          {:error, error}
      end
    end
  end

  defp download_pdf(document, storage_path) do
    filename = generate_pdf_filename(document)
    file_path = Path.join(storage_path, filename)

    # Check if already exists
    if File.exists?(file_path) do
      Logger.debug("PDF already exists: #{filename}")
      {:ok, file_path}
    else
      # Download PDF with timeout
      case HttpClient.get(Map.get(document, "pdf_url"), [], timeout: 60_000) do
        {:ok, %{status: 200, body: pdf_content}} ->
          File.write!(file_path, pdf_content)
          {:ok, file_path}

        {:ok, %{status: status}} ->
          {:error, {:http_error, status}}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  defp generate_pdf_filename(document) do
    # Format: {case_number}_{date}_{subjkod}.pdf
    safe_case_number = sanitize_filename(Map.get(document, "case_number"))
    safe_date = sanitize_filename(Map.get(document, "date_published"))
    subjkod = Map.get(document, "court_subjkod")

    # Extract souborid from URL for uniqueness
    souborid = case Regex.run(~r/souborid=(\d+)/, Map.get(document, "pdf_url") || "") do
      [_, id] -> id
      _ -> "unknown"
    end

    "#{safe_case_number}_#{safe_date}_#{subjkod}_#{souborid}.pdf"
  end

  defp sanitize_filename(text) do
    text
    |> String.replace(~r/[^\w\s-]/, "_")
    |> String.replace(~r/\s+/, "_")
    |> String.slice(0, 30)
  end

  defp extract_pdf_text(file_path) do
    # Try multiple extraction methods in order of preference
    cond do
      # Method 1: PdfText library (if available)
      Code.ensure_loaded?(PdfText) ->
        case apply(PdfText, :extract_text, [file_path]) do
          {:ok, text} when is_binary(text) and byte_size(text) > 0 ->
            {:ok, String.trim(text)}

          {:ok, _empty} ->
            # Empty text, try fallback method
            Logger.debug("PdfText returned empty content, trying fallback")
            extract_with_pdftotext(file_path)

          {:error, reason} ->
            Logger.warning("PdfText extraction failed: #{inspect(reason)}, trying fallback")
            extract_with_pdftotext(file_path)
        end

      # Method 2: pdftotext system command
      true ->
        extract_with_pdftotext(file_path)
    end
  rescue
    error ->
      Logger.error("PDF text extraction completely failed: #{inspect(error)}")
      {:error, {:extraction_failed, error}}
  end

  defp extract_with_pdftotext(file_path) do
    case System.find_executable("pdftotext") do
      nil ->
        Logger.warning("pdftotext command not found in PATH")
        # Try OCR as fallback
        extract_with_ocr(file_path)

      _pdftotext_path ->
        # Use pdftotext with layout preservation (-layout) and UTF-8 encoding
        case System.cmd("pdftotext", ["-layout", "-enc", "UTF-8", file_path, "-"], stderr_to_stdout: true) do
          {text, 0} when is_binary(text) and byte_size(text) > 50 ->
            # Got meaningful text (more than 50 bytes)
            {:ok, String.trim(text)}

          {_empty_or_short_text, 0} ->
            # Empty or very short text - likely image-only PDF
            Logger.info("PDF has no/minimal text layer, trying OCR extraction")
            extract_with_ocr(file_path)

          {error, code} ->
            Logger.warning("pdftotext failed with code #{code}: #{error}")
            # Try OCR as last resort
            extract_with_ocr(file_path)
        end
    end
  end

  defp extract_with_ocr(file_path) do
    # Check if required tools are available
    with {:pdftoppm, pdftoppm_path} when not is_nil(pdftoppm_path) <- {:pdftoppm, System.find_executable("pdftoppm")},
         {:tesseract, tesseract_path} when not is_nil(tesseract_path) <- {:tesseract, System.find_executable("tesseract")} do

      Logger.info("Extracting text from PDF using OCR: #{Path.basename(file_path)}")

      # Generate temporary image path (pdftoppm adds -1.png suffix automatically)
      temp_image_base = Path.join(System.tmp_dir!(), "pdf_ocr_#{:erlang.unique_integer([:positive])}")
      temp_image = "#{temp_image_base}-1.png"

      try do
        # Convert PDF first page to PNG using pdftoppm (better than ImageMagick for PDFs)
        # -r 200: 200 DPI resolution for better OCR accuracy
        # -png: output as PNG
        # -f 1 -l 1: only first page
        case System.cmd("pdftoppm", ["-r", "200", "-png", "-f", "1", "-l", "1", file_path, temp_image_base], stderr_to_stdout: true) do
          {_output, 0} ->
            # Run Tesseract OCR with Czech language
            case System.cmd("tesseract", [temp_image, "stdout", "-l", "ces"], stderr_to_stdout: true) do
              {text, 0} when is_binary(text) and byte_size(text) > 50 ->
                Logger.info("OCR extraction successful: #{byte_size(text)} bytes extracted")
                {:ok, String.trim(text)}

              {_empty_text, 0} ->
                Logger.warning("OCR returned empty/minimal content")
                {:error, :ocr_empty_content}

              {error, code} ->
                Logger.error("Tesseract OCR failed with code #{code}: #{inspect(error)}")
                {:error, {:ocr_failed, code}}
            end

          {error, code} ->
            Logger.error("PDF to image conversion failed with code #{code}: #{inspect(error)}")
            {:error, {:pdf_to_image_failed, code}}
        end
      after
        # Always cleanup temporary image (pdftoppm creates -1.png suffix)
        File.rm(temp_image)
      end

    else
      {:pdftoppm, nil} ->
        Logger.warning("pdftoppm not found - OCR extraction unavailable. Install with: brew install poppler")
        {:error, :pdftoppm_not_found}

      {:tesseract, nil} ->
        Logger.warning("Tesseract OCR not found - OCR extraction unavailable")
        {:error, :tesseract_not_found}
    end
  end

  defp build_metadata(document, pdf_file_path, text_content, text_raw, enhanced_metadata) do
    base_metadata = %{
      # Court information
      court_name: Map.get(document, "court_name"),
      court_subjkod: Map.get(document, "court_subjkod"),
      court_category: Map.get(document, "court_category"),

      # Document details
      date_published: Map.get(document, "date_published"),
      document_type: Map.get(document, "document_type"),
      case_number: Map.get(document, "case_number"),
      agenda: Map.get(document, "agenda"),

      # File information
      pdf_url: Map.get(document, "pdf_url"),
      pdf_file_path: pdf_file_path,
      file_size_kb: calculate_file_size_kb(pdf_file_path),
      pdf_text: text_content,
      pdf_text_raw: text_raw,

      # Timestamps
      discovered_at: Map.get(document, "discovered_at"),
      processed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),

      # Source tracking
      source: "infodeska.justice.cz",
      crawler_version: "2.0-broadway"
    }

    # Merge enhanced metadata
    Map.merge(base_metadata, enhanced_metadata)
  end

  defp process_extracted_text(text) when is_binary(text) do
    text
    |> String.trim()
    |> normalize_whitespace()
    |> remove_control_characters()
  end

  defp process_extracted_text(_), do: nil

  defp normalize_whitespace(text) do
    text
    |> String.replace(~r/\r\n/, "\n")  # Normalize line endings
    |> String.replace(~r/\t/, " ")      # Convert tabs to spaces
    |> String.replace(~r/\s{2,}/, " ")  # Multiple spaces to single
    |> String.replace(~r/\n{3,}/, "\n\n") # Max 2 consecutive newlines
  end

  defp remove_control_characters(text) do
    # Remove control characters except newline and tab
    String.replace(text, ~r/[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]/, "")
  end

  defp extract_content_metadata(text) when is_binary(text) do
    %{
      # Text statistics
      char_count: String.length(text),
      word_count: count_words(text),
      line_count: count_lines(text),
      paragraph_count: count_paragraphs(text),

      # Language detection (simple heuristic for Czech)
      language: detect_language(text),

      # Content features
      has_tables: detect_tables(text),
      has_lists: detect_lists(text),

      # Extraction timestamp
      extraction_timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }
  end

  defp extract_content_metadata(_), do: %{}

  defp count_words(text) do
    text
    |> String.split(~r/\s+/)
    |> Enum.reject(&(&1 == ""))
    |> length()
  end

  defp count_lines(text) do
    text
    |> String.split("\n")
    |> length()
  end

  defp count_paragraphs(text) do
    text
    |> String.split(~r/\n\s*\n/)
    |> Enum.reject(&(String.trim(&1) == ""))
    |> length()
  end

  defp detect_language(text) do
    # Simple heuristic: Czech diacritics frequency
    czech_chars = ~r/[ěščřžýáíéůúťďň]/i

    case Regex.scan(czech_chars, text) do
      matches when length(matches) > 50 -> "cs"
      _ -> "unknown"
    end
  end

  defp detect_tables(nil), do: false
  defp detect_tables(text) when is_binary(text) do
    # Simple heuristic: repeated tab/space patterns
    String.contains?(text, "\t") || Regex.match?(~r/\s{3,}\S+\s{3,}/, text)
  end
  defp detect_tables(_), do: false

  defp detect_lists(nil), do: false
  defp detect_lists(text) when is_binary(text) do
    # Simple heuristic: lines starting with numbers or bullets
    Regex.match?(~r/^\s*[\d•\-\*]\s+/m, text)
  end
  defp detect_lists(_), do: false

  defp chunk_text(nil), do: []
  defp chunk_text(text) when is_binary(text) do
    # Split text into chunks of ~1000 characters at paragraph boundaries
    text
    |> String.split(~r/\n\s*\n/)
    |> Enum.reduce([], fn paragraph, chunks ->
      paragraph = String.trim(paragraph)

      cond do
        paragraph == "" ->
          chunks

        byte_size(paragraph) <= @chunk_size ->
          # Paragraph fits in one chunk
          [paragraph | chunks]

        true ->
          # Split large paragraph into chunks with overlap
          split_into_chunks(paragraph, @chunk_size, @chunk_overlap) ++ chunks
      end
    end)
    |> Enum.reverse()
    |> Enum.with_index(1)
    |> Enum.map(fn {chunk, index} ->
      %{
        chunk_index: index,
        text: chunk,
        char_count: String.length(chunk)
      }
    end)
  end

  defp chunk_text(_), do: []

  defp split_into_chunks(text, chunk_size, overlap) do
    text
    |> String.graphemes()
    |> Enum.chunk_every(chunk_size, chunk_size - overlap, :discard)
    |> Enum.map(&Enum.join/1)
  end

  defp create_metadata_file(document, storage_path, metadata) do
    # Generate metadata filename
    filename_base = generate_pdf_filename(document)
    |> String.replace(".pdf", ".json")

    metadata_path = Path.join(storage_path, filename_base)

    # Write metadata JSON
    json_content = Jason.encode!(metadata, pretty: true)
    File.write!(metadata_path, json_content)

    metadata_path
  end

  defp calculate_file_size_kb(file_path) do
    case File.stat(file_path) do
      {:ok, %{size: size}} -> div(size, 1024)
      {:error, _} -> nil
    end
  end
end
