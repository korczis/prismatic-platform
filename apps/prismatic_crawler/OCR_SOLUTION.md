# OCR Solution for Image-Only PDFs

**Problem Identified**: 2025-11-19

## Root Cause

Czech court PDFs from infodeska.justice.cz are **scanned documents** (image-only PDFs) with NO text layer.

- `pdftotext` returns **0 lines** because there's no text to extract
- Documents are indexed to Meilisearch with **empty text fields**
- Search returns no results because `pdf_text` is empty

## Current Situation

✅ **PDFs ARE downloaded** to `./tmp/infodeska_justice_cz/`
✅ **Predictable filenames**: `{case_number}_{date}_{court}_{souborid}.pdf`
✅ **Documents ARE indexed** to Meilisearch (13 documents)
❌ **Text fields are EMPTY** (image-only PDFs, no OCR)

## Solution: Add OCR Support

### Option 1: Tesseract OCR (Recommended)

Install Tesseract with Czech language support:

```bash
# macOS
brew install tesseract tesseract-lang

# Ubuntu/Debian
apt-get install tesseract-ocr tesseract-ocr-ces

# Verify installation
tesseract --version
tesseract --list-langs | grep ces
```

### Option 2: Cloud OCR Services

- **Google Cloud Vision API**: Best accuracy, costs money
- **AWS Textract**: Good for documents, costs money
- **Azure Computer Vision**: Microsoft OCR, costs money

## Implementation Plan

### Phase 1: Detect Image-Only PDFs (Quick Fix)

1. Add detection logic to `PdfDownloadJob`
2. Mark documents as `needs_ocr: true` in metadata
3. Index with flag for later OCR processing

```elixir
defp detect_image_only_pdf(file_path) do
  case extract_pdf_text(file_path) do
    {:ok, text} when byte_size(text) < 50 ->
      # Very short or empty text likely means image-only PDF
      {:image_only, true}

    {:ok, text} ->
      {:has_text, text}

    {:error, _} ->
      {:unknown, nil}
  end
end
```

### Phase 2: Add OCR Processing (Tesseract)

1. Add `ocr_pdf_text/1` function to `PdfDownloadJob`
2. Fallback to OCR when text extraction fails
3. Cache OCR results in metadata

```elixir
defp extract_pdf_text_with_ocr(file_path) do
  # Try normal extraction first
  case extract_pdf_text(file_path) do
    {:ok, text} when byte_size(text) > 50 ->
      {:ok, text, :extracted}

    _ ->
      # Fallback to OCR
      ocr_pdf_text(file_path)
  end
end

defp ocr_pdf_text(file_path) do
  # Convert PDF to images
  temp_dir = System.tmp_dir!()
  image_pattern = Path.join(temp_dir, "pdf_page_%03d.png")

  # Use ImageMagick to convert PDF pages to images
  case System.cmd("convert", [
    "-density", "300",
    "-background", "white",
    "-alpha", "remove",
    file_path,
    image_pattern
  ]) do
    {_, 0} ->
      # Run Tesseract OCR on each page
      images = Path.wildcard(Path.join(temp_dir, "pdf_page_*.png"))

      text = Enum.map_join(images, "\n\n", fn image ->
        case System.cmd("tesseract", [image, "stdout", "-l", "ces"]) do
          {page_text, 0} -> page_text
          _ -> ""
        end
      end)

      # Cleanup temp files
      Enum.each(images, &File.rm/1)

      {:ok, text, :ocr}

    error ->
      Logger.error("PDF to image conversion failed: #{inspect(error)}")
      {:error, :conversion_failed}
  end
end
```

### Phase 3: Async OCR Processing (Oban Job)

Create separate OCR job queue for heavy processing:

```elixir
defmodule PrismaticCrawler.OcrJob do
  use Oban.Worker, queue: :ocr, max_attempts: 2

  @impl Oban.Worker
  def perform(%Oban.Job{args: %{"pdf_file_path" => pdf_path, "document_id" => doc_id}}) do
    # Run OCR
    case ocr_pdf_text(pdf_path) do
      {:ok, text, :ocr} ->
        # Update document in Meilisearch with OCR text
        update_document_text(doc_id, text, ocr: true)

        # Update metadata JSON
        update_metadata_file(pdf_path, %{
          pdf_text: text,
          pdf_text_raw: text,
          extraction_method: "tesseract_ocr",
          ocr_completed_at: DateTime.utc_now()
        })

        :ok

      {:error, reason} ->
        Logger.error("OCR failed for #{pdf_path}: #{inspect(reason)}")
        {:error, reason}
    end
  end
end
```

## Migration Strategy

### Step 1: Re-process Existing PDFs

```elixir
# Create mix task: mix infodeska.ocr_reprocess
defmodule Mix.Tasks.Infodeska.OcrReprocess do
  use Mix.Task

  def run(_args) do
    # Find all PDFs
    pdfs = Path.wildcard("./tmp/infodeska_justice_cz/**/*.pdf")

    # Enqueue OCR jobs
    Enum.each(pdfs, fn pdf_path ->
      doc_id = extract_doc_id_from_filename(pdf_path)

      %{
        "pdf_file_path" => pdf_path,
        "document_id" => doc_id
      }
      |> PrismaticCrawler.OcrJob.new(queue: :ocr)
      |> Oban.insert()
    end)

    IO.puts("Enqueued #{length(pdfs)} PDFs for OCR processing")
  end
end
```

### Step 2: Update Pipeline

1. Modify `PdfDownloadJob` to detect image-only PDFs
2. Enqueue OCR job for image-only PDFs
3. Index with placeholder text initially
4. Re-index with OCR text when complete

## Performance Considerations

### OCR Performance

- **Tesseract**: ~5-15 seconds per page
- **1-page PDF**: ~10 seconds
- **10-page PDF**: ~100 seconds (1.5 minutes)

### Parallel Processing

Use Oban's concurrency control:

```elixir
config :prismatic_crawler, Oban,
  queues: [
    pdf_download: 10,  # Fast downloads
    ocr: 3,            # Heavy OCR processing (CPU-bound)
    indexing: 5        # Meilisearch indexing
  ]
```

### Cost Optimization

**Free (Tesseract)**:
- 0 cost
- Runs locally
- Slower (10-15 sec/page)
- 85-95% accuracy for Czech

**Cloud OCR**:
- $1-3 per 1000 pages
- Fast (1-2 sec/page)
- 95-99% accuracy
- Requires internet

## Immediate Action Plan

### Quick Win (30 minutes)

1. Add image-only detection to `PdfDownloadJob`
2. Mark documents with `needs_ocr: true`
3. Index with metadata about missing text

### Full Solution (2-4 hours)

1. Install Tesseract with Czech language
2. Implement OCR fallback in `extract_pdf_text_with_ocr/1`
3. Test on sample PDFs
4. Re-process existing 13 documents

### Production Deployment (1 day)

1. Create `OcrJob` for async processing
2. Add mix task for bulk re-processing
3. Update monitoring dashboards
4. Deploy to production

## Testing Commands

```bash
# Test Tesseract OCR
convert -density 300 -background white -alpha remove \
  ./tmp/infodeska_justice_cz/222000_0S_12_2020_7108190.pdf \
  /tmp/test_page.png

tesseract /tmp/test_page.png stdout -l ces

# Re-process all PDFs with OCR
mix infodeska.ocr_reprocess

# Check results
curl "http://localhost:7700/indexes/infodeska_justice_cz/search" \
  -d '{"q": "rozsudek", "limit": 5}'
```

## Expected Results After OCR

- ✅ All 13 existing PDFs processed
- ✅ Text extracted from scanned images
- ✅ Full-text search working
- ✅ Average 90%+ accuracy for Czech text
- ✅ Processing time: ~2 minutes total (13 PDFs * ~10 sec/page)

## Monitoring & Alerts

Add metrics to track:
- OCR success/failure rate
- OCR processing time per page
- Text extraction accuracy (manual sampling)
- Documents awaiting OCR processing

---

**Status**: Ready for implementation
**Estimated time**: 2-4 hours for full solution
**Dependencies**: Tesseract OCR, ImageMagick (convert)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
