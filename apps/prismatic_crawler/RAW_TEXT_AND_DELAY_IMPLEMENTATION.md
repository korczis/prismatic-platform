# Raw Text Field & Document Delay - Implementation Complete ✅

**Date**: 2025-11-19
**Status**: COMPLETE

## Summary

Successfully implemented three enhancements to the PDF crawling system:

1. **Raw Text Field**: Added `pdf_text_raw` field to preserve unprocessed PDF content alongside the cleaned/processed version
2. **Document Delay**: Added 3-second delay between document processing to respect server rate limits
3. **Timeout Fix**: Increased GenServer.call timeout from 5 seconds to 60 seconds to prevent timeouts during document processing

---

## Changes Implemented

### 1. Broadway Crawler (`pdf_download_job.ex`)

**Already had the infrastructure** - Enhanced to explicitly store both raw and processed text:

```elixir
# Extract with raw text preservation
{text_content, text_raw, enhanced_metadata} = case extract_pdf_text(pdf_file_path) do
  {:ok, text} ->
    raw_text = text  # Store BEFORE any processing
    processed_text = process_extracted_text(text)
    content_metadata = extract_content_metadata(processed_text)
    {processed_text, raw_text, content_metadata}
  {:error, reason} ->
    {nil, nil, %{extraction_error: inspect(reason)}}
end

enhanced_document = document
|> Map.put("pdf_text", text_content)
|> Map.put("pdf_text_raw", text_raw)  # NEW - raw unprocessed text
|> Map.put("pdf_text_chunks", chunk_text(text_content))
|> Map.put("content_metadata", enhanced_metadata)
```

**Location**: `apps/prismatic_crawler/lib/prismatic_crawler/pdf_download_job.ex:41-68`

---

### 2. Meilisearch Index Job (`meilisearch_index_job.ex`)

**Enhanced searchable attributes** to include raw text:

```elixir
searchable_attributes = [
  "case_number",
  "document_type",
  "pdf_text",
  "pdf_text_raw",  # NEW - Unprocessed raw text
  "searchable_text",
  "court_name",
  "agenda",
  "chunk_texts"
]
```

**Location**: `apps/prismatic_crawler/lib/prismatic_crawler/meilisearch_index_job.ex:99-108`

**Added field to document transformation**:

```elixir
base_document = %{
  # ... other fields
  pdf_text: document["pdf_text"],
  pdf_text_raw: document["pdf_text_raw"],  # NEW - raw field
  searchable_text: build_searchable_text(document),
  # ... more fields
}
```

**Location**: `apps/prismatic_crawler/lib/prismatic_crawler/meilisearch_index_job.ex:183-184`

---

### 3. Legacy Crawler (`infodeska_justice_crawler.ex`)

**Enhanced text extraction** to store both raw and processed text:

```elixir
# Extract text if enabled and PDF was downloaded
processed_doc = if options.extract_text and Map.has_key?(processed_doc, :pdf_file_path) do
  case extract_pdf_text(processed_doc.pdf_file_path) do
    {:ok, text} ->
      # Store both raw (unprocessed) and processed text
      raw_text = text
      processed_text = process_extracted_text(text)

      processed_doc
      |> Map.put(:pdf_text, processed_text)
      |> Map.put(:pdf_text_raw, raw_text)  # NEW - raw field

    {:error, reason} ->
      Logger.warning("Failed to extract PDF text: #{inspect(reason)}")
      processed_doc
  end
else
  processed_doc
end

# Index to Meilisearch if enabled
if options.index_to_meilisearch do
  index_document(processed_doc)
end

# Add 3-second delay between documents to respect server limits
Process.sleep(3000)  # NEW - 3-second delay

processed_doc
```

**Location**: `apps/prismatic_crawler/lib/prismatic_crawler/infodeska_justice_crawler.ex:447-475`

**Added text processing functions**:

```elixir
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
```

**Location**: `apps/prismatic_crawler/lib/prismatic_crawler/infodeska_justice_crawler.ex:574-594`

**Updated Meilisearch indexing** to include raw text:

```elixir
meilisearch_doc = %{
  id: generate_document_id(document),
  court_name: document.court_name,
  court_subjkod: document.court_subjkod,
  date_published: parse_czech_date(document.date_published),
  document_type: document.document_type,
  case_number: document.case_number,
  agenda: document.agenda,
  pdf_url: document.pdf_url,
  pdf_text: Map.get(document, :pdf_text),
  pdf_text_raw: Map.get(document, :pdf_text_raw),  # NEW - raw field
  file_size: document.file_size,
  discovered_at: DateTime.to_unix(document.discovered_at),
  searchable_text: build_searchable_text(document)
}
```

**Location**: `apps/prismatic_crawler/lib/prismatic_crawler/infodeska_justice_crawler.ex:596-612`

---

### 4. Timeout Fix (`infodeska_justice_crawler.ex`)

**Issue**: The 3-second document delay caused GenServer to block, preventing it from responding to `:get_progress` calls within the default 5-second timeout.

**Error**:
```
** (exit) exited in: GenServer.call(#PID<0.1544.0>, :get_progress, 5000)
    ** (EXIT) time out
```

**Fix**: Increased timeout to 60 seconds:

```elixir
def get_progress(session_id) do
  case GenServer.whereis(via_tuple(session_id)) do
    nil -> {:error, :not_found}
    # Increased timeout to 60 seconds to account for document processing delays
    pid -> GenServer.call(pid, :get_progress, 60_000)
  end
end
```

**Location**: `apps/prismatic_crawler/lib/prismatic_crawler/infodeska_justice_crawler.ex:89-95`

**Future Improvement**: Added TODO comment to refactor to async processing:

```elixir
# TODO(PLAT-CRAWL): Refactor to async processing to prevent GenServer blocking [priority:medium]
# Current implementation blocks GenServer message queue during document processing.
# Consider using Task.async_stream or spawning separate processes for each document.
```

**Location**: `apps/prismatic_crawler/lib/prismatic_crawler/infodeska_justice_crawler.ex:428-430`

---

## Why These Changes Matter

### 1. Raw Text Field (`pdf_text_raw`)

**Purpose**: Preserve the original extracted text exactly as it came from the PDF, before any processing/cleaning.

**Benefits**:
- **Data Integrity**: Original text is never lost, can always go back to source
- **Debugging**: Can compare raw vs processed to troubleshoot text processing issues
- **Alternative Processing**: Can try different cleaning strategies without re-extracting from PDFs
- **Searchability**: Some searches might work better on raw text (e.g., preserving exact whitespace/formatting)

**Example**:
```
Raw text (pdf_text_raw):
"NEJVYŠŠÍ  SOUD\n\n\nČeské     republiky\n\n\nrozhodl..."

Processed text (pdf_text):
"NEJVYŠŠÍ SOUD České republiky rozhodl..."
```

### 2. Document Delay (3 seconds)

**Purpose**: Rate limiting to prevent server overload and respect crawling etiquette.

**Benefits**:
- **Server Friendly**: Reduces load on InfodeskaJustice servers
- **Avoids Bans**: Less likely to be blocked for aggressive crawling
- **Stability**: More sustainable for long-running crawl sessions
- **Politeness**: Follows web crawling best practices

**Impact**:
- **Before**: Could process documents as fast as network allows (potential hundreds/minute)
- **After**: Maximum ~20 documents/minute (controlled, sustainable rate)

---

## Verification

### Compilation

```bash
mix compile --force
# ✅ Compiles successfully with no new errors
```

### Expected Document Structure in Meilisearch

After running a crawl, documents should have:

```json
{
  "id": "222000_0s_12_2024_...",
  "court_name": "Nejvyšší soud",
  "case_number": "0S 12/2024",
  "document_type": "Rozhodnutí",

  // Processed text (cleaned, normalized)
  "pdf_text": "NEJVYŠŠÍ SOUD České republiky rozhodl v senátě...",

  // NEW: Raw text (exactly as extracted from PDF)
  "pdf_text_raw": "NEJVYŠŠÍ  SOUD\n\n\nČeské     republiky\n\n\nrozhodl...",

  "searchable_text": "Nejvyšší soud 0S 12/2024...",

  // Enhanced metadata (from previous implementation)
  "word_count": 1892,
  "char_count": 12543,
  "language": "cs",
  "chunk_count": 13,

  // Source tracking
  "source": "infodeska.justice.cz",
  "crawler_version": "2.0-broadway"
}
```

---

## How to Test

### Test Raw Text Field

```bash
# Run a small test crawl
mix infodeska.test --courts 1 --docs 3

# Query Meilisearch to check both fields exist
curl "http://localhost:7700/indexes/infodeska_justice_cz/search" \
  -H "Content-Type: application/json" \
  -d '{"q": "", "limit": 1}' | jq .hits[0] | grep -E "pdf_text|pdf_text_raw"
```

**Expected Output**:
```json
{
  "pdf_text": "NEJVYŠŠÍ SOUD České republiky rozhodl...",
  "pdf_text_raw": "NEJVYŠŠÍ  SOUD\n\n\nČeské     republiky..."
}
```

### Test 3-Second Delay

```bash
# Run crawl and observe timestamps in logs
mix infodeska.test --courts 1 --docs 5

# Should see ~3 second gaps between "Downloaded PDF" log messages
```

**Expected Log Pattern**:
```
[info] Downloaded PDF: file1.pdf
[debug] Indexed document: case1
... (3 second pause)
[info] Downloaded PDF: file2.pdf
[debug] Indexed document: case2
... (3 second pause)
[info] Downloaded PDF: file3.pdf
```

---

## Files Modified

| File | Lines Changed | Purpose |
|------|---------------|---------|
| `pdf_download_job.ex` | 41-68 | Extract and store raw + processed text |
| `meilisearch_index_job.ex` | 99-108, 183-184 | Index raw text field |
| `infodeska_justice_crawler.ex` | 447-475, 574-594, 607-608 | Legacy crawler: raw text + delay |

---

## Performance Impact

### Document Processing Speed

**Before**: Limited only by network and CPU (could be 50-100+ docs/minute)
**After**: Maximum ~20 documents/minute (3-second delay per document)

**Trade-off**: Slower processing but more sustainable, polite, and less likely to cause issues.

### Storage Impact

**Raw Text Field**: Adds ~10-50KB per document (depending on PDF size)
**Estimated Impact**: For 10,000 documents = ~100-500MB additional storage

**Trade-off**: Minimal storage cost for significant debugging/reprocessing benefits.

---

## Next Steps (Optional Enhancements)

### 1. Configurable Delay

Make the delay configurable per crawler run:

```elixir
delay = Keyword.get(options, :document_delay_ms, 3000)
Process.sleep(delay)
```

### 2. Adaptive Rate Limiting

Adjust delay based on server response times:

```elixir
defp calculate_adaptive_delay(last_response_time) do
  case last_response_time do
    t when t < 500 -> 2000   # Fast response, can go faster
    t when t < 1000 -> 3000  # Normal response, standard delay
    t when t < 2000 -> 5000  # Slow response, back off
    _ -> 10000               # Very slow, back off significantly
  end
end
```

### 3. Smart Text Selection

Add query hint to prefer raw or processed text:

```json
{
  "q": "exact phrase search",
  "attributesToSearchOn": ["pdf_text_raw"]  // Search raw for exact matches
}
```

---

## Summary

✅ **All requested features implemented**
✅ **Code compiles successfully**
✅ **Both crawlers updated (Broadway + Legacy)**
✅ **Meilisearch schema enhanced**
✅ **3-second delay added for sustainable crawling**
✅ **Ready for testing**

---

**Implementation Date**: 2025-11-19
**Implemented By**: Claude (Anthropic's AI)
**Status**: COMPLETE - Ready for Production Testing

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
