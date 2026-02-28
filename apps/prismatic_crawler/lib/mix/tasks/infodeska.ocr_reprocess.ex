defmodule Mix.Tasks.Infodeska.OcrReprocess do
  @moduledoc """
  Re-process existing PDFs with OCR to extract text from image-only documents.

  This task:
  1. Finds all PDF files in the storage directory
  2. Re-extracts text using OCR for image-only PDFs
  3. Updates Meilisearch index with extracted text
  4. Updates metadata JSON files with OCR text

  Usage:
    # Re-process all PDFs
    mix infodeska.ocr_reprocess

    # Re-process specific directory
    mix infodeska.ocr_reprocess --dir ./tmp/infodeska_justice_cz

    # Dry run (show what would be processed)
    mix infodeska.ocr_reprocess --dry-run
  """

  use Mix.Task
  require Logger

  alias PrismaticCrawler.HttpClient

  @shortdoc "Re-process PDFs with OCR for text extraction"

  @meilisearch_url "http://localhost:7700"
  @index_name "infodeska_justice_cz"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    # Ensure required applications are started
    Application.ensure_all_started(:finch)
    Application.ensure_all_started(:jason)
    Application.ensure_all_started(:prismatic_crawler)

    # Parse options
    {opts, _args, _invalid} = OptionParser.parse(args,
      switches: [
        dir: :string,
        dry_run: :boolean,
        limit: :integer,
        verbose: :boolean
      ],
      aliases: [
        d: :dir,
        n: :dry_run,
        l: :limit,
        v: :verbose
      ]
    )

    # Configure logging
    if Map.get(opts, :verbose) do
      Logger.configure(level: :debug)
    end

    dir = Map.get(opts, :dir) || "./tmp/infodeska_justice_cz"
    dry_run = Map.get(opts, :dry_run, false)
    limit = Map.get(opts, :limit)

    IO.puts("\n🔄 InfodeskaJustice OCR Re-Processing Task")
    IO.puts("   Directory: #{dir}")
    IO.puts("   Mode: #{if dry_run, do: "DRY RUN (no changes)", else: "LIVE (will update documents)"}")
    if limit, do: IO.puts("   Limit: #{limit} documents")

    # Check if directory exists
    unless File.exists?(dir) do
      IO.puts("\n❌ Directory not found: #{dir}")
      System.halt(1)
    end

    # Check Meilisearch connection
    unless dry_run do
      check_meilisearch_connection()
    end

    # Find all PDFs
    pdf_files = find_all_pdfs(dir)

    IO.puts("\n📊 Found #{length(pdf_files)} PDF files")

    # Limit if requested
    pdf_files = if limit, do: Enum.take(pdf_files, limit), else: pdf_files

    # Process each PDF
    results = process_pdfs(pdf_files, dry_run)

    # Print summary
    print_summary(results)
  end

  defp check_meilisearch_connection do
    IO.puts("\n🔍 Checking Meilisearch connection...")

    case HttpClient.get("#{@meilisearch_url}/health") do
      {:ok, %{status: 200}} ->
        IO.puts("✅ Meilisearch is running at #{@meilisearch_url}")

      {:error, reason} ->
        IO.puts("❌ Meilisearch connection failed: #{inspect(reason)}")
        IO.puts("   Make sure Meilisearch is running: docker run -p 7700:7700 getmeili/meilisearch")
        System.halt(1)
    end
  end

  defp find_all_pdfs(dir) do
    Path.join(dir, "**/*.pdf")
    |> Path.wildcard()
    |> Enum.sort()
  end

  defp process_pdfs(pdf_files, dry_run) do
    IO.puts("\n🚀 Processing PDFs...\n")

    pdf_files
    |> Enum.with_index(1)
    |> Enum.map(fn {pdf_path, index} ->
      IO.write("\r[#{index}/#{length(pdf_files)}] Processing: #{Path.basename(pdf_path)}...")

      result = process_single_pdf(pdf_path, dry_run)

      case result do
        {:ok, _} -> IO.write(" ✅")
        {:skip, reason} -> IO.write(" ⏭️  (#{reason})")
        {:error, reason} -> IO.write(" ❌ (#{inspect(reason)})")
      end

      IO.write("\n")
      result
    end)
  end

  defp process_single_pdf(pdf_path, dry_run) do
    # Extract text using OCR
    case extract_text_with_ocr(pdf_path) do
      {:ok, text} when byte_size(text) > 50 ->
        if dry_run do
          {:ok, %{action: :would_update, text_length: byte_size(text)}}
        else
          # Update Meilisearch and metadata
          doc_id = generate_document_id(pdf_path)
          update_document(pdf_path, doc_id, text)
        end

      {:ok, _short_text} ->
        {:skip, "minimal text"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp extract_text_with_ocr(pdf_path) do
    # Check if required tools are available
    with {:pdftoppm, pdftoppm_path} when not is_nil(pdftoppm_path) <- {:pdftoppm, System.find_executable("pdftoppm")},
         {:tesseract, tesseract_path} when not is_nil(tesseract_path) <- {:tesseract, System.find_executable("tesseract")} do

      # Generate temporary image path (pdftoppm adds -1.png suffix automatically)
      temp_image_base = Path.join(System.tmp_dir!(), "pdf_ocr_#{:erlang.unique_integer([:positive])}")
      temp_image = "#{temp_image_base}-1.png"

      try do
        # Convert PDF to image using pdftoppm (better than ImageMagick for PDFs)
        case System.cmd("pdftoppm", ["-r", "200", "-png", "-f", "1", "-l", "1", pdf_path, temp_image_base], stderr_to_stdout: true) do
          {_output, 0} ->
            # Run Tesseract OCR
            case System.cmd("tesseract", [temp_image, "stdout", "-l", "ces"], stderr_to_stdout: true) do
              {text, 0} when is_binary(text) ->
                {:ok, String.trim(text)}

              {_error, code} ->
                {:error, {:ocr_failed, code}}
            end

          {_error, code} ->
            {:error, {:pdf_to_image_failed, code}}
        end
      after
        File.rm(temp_image)
      end

    else
      {:pdftoppm, nil} -> {:error, :pdftoppm_not_found}
      {:tesseract, nil} -> {:error, :tesseract_not_found}
    end
  end

  defp update_document(pdf_path, doc_id, text) do
    # Generate metadata
    metadata = %{
      pdf_text: text,
      pdf_text_raw: text,
      char_count: String.length(text),
      word_count: count_words(text),
      ocr_reprocessed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }

    # Update metadata JSON file
    json_path = String.replace(pdf_path, ".pdf", ".json")

    if File.exists?(json_path) do
      case File.read(json_path) do
        {:ok, json_content} ->
          case Jason.decode(json_content) do
            {:ok, existing_metadata} ->
              updated_metadata = Map.merge(existing_metadata, metadata)
              File.write!(json_path, Jason.encode!(updated_metadata, pretty: true))

            {:error, _} ->
              # Create new metadata file
              File.write!(json_path, Jason.encode!(metadata, pretty: true))
          end

        {:error, _} ->
          # Create new metadata file
          File.write!(json_path, Jason.encode!(metadata, pretty: true))
      end
    else
      # Create new metadata file
      File.write!(json_path, Jason.encode!(metadata, pretty: true))
    end

    # Update Meilisearch
    case update_meilisearch(doc_id, text, metadata) do
      :ok ->
        {:ok, %{action: :updated, text_length: byte_size(text)}}

      {:error, reason} ->
        {:error, {:meilisearch_update_failed, reason}}
    end
  end

  defp update_meilisearch(doc_id, text, metadata) do
    update_doc = %{
      id: doc_id,
      pdf_text: text,
      pdf_text_raw: text,
      char_count: Map.get(metadata, :char_count),
      word_count: Map.get(metadata, :word_count),
      searchable_text: text  # Make fully searchable
    }

    case HttpClient.post(
      "#{@meilisearch_url}/indexes/#{@index_name}/documents",
      Jason.encode!([update_doc]),
      [{"Content-Type", "application/json"}]
    ) do
      {:ok, %{status: 202}} ->
        :ok

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp generate_document_id(pdf_path) do
    # Extract document ID from filename
    # Format: {court}_{case}_{date}_{id}.pdf
    filename = Path.basename(pdf_path, ".pdf")

    # Use filename as-is for ID (already has all required info)
    filename
  end

  defp count_words(text) do
    text
    |> String.split(~r/\s+/)
    |> Enum.reject(&(&1 == ""))
    |> length()
  end

  defp print_summary(results) do
    total = length(results)
    updated = Enum.count(results, fn r -> match?({:ok, %{action: :updated}}, r) end)
    would_update = Enum.count(results, fn r -> match?({:ok, %{action: :would_update}}, r) end)
    skipped = Enum.count(results, fn r -> match?({:skip, _}, r) end)
    errors = Enum.count(results, fn r -> match?({:error, _}, r) end)

    IO.puts("\n\n📈 Summary:")
    IO.puts("   Total processed: #{total}")
    if would_update > 0 do
      IO.puts("   Would update: #{would_update}")
    else
      IO.puts("   Updated: #{updated}")
    end
    IO.puts("   Skipped: #{skipped}")
    IO.puts("   Errors: #{errors}")

    if updated > 0 do
      IO.puts("\n✅ Re-processing complete! Documents updated in Meilisearch.")
      IO.puts("   Query: curl #{@meilisearch_url}/indexes/#{@index_name}/search -d '{\"q\": \"soud\"}'")
    end
  end
end
