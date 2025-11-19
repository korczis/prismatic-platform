# Demo script for PrismaticCompression
doc = """
This is a comprehensive test document for the context compression system.
The document contains multiple paragraphs with redundant information.
Each paragraph demonstrates different compression capabilities.
We want to verify that the system works correctly across all levels.

The compression system implements four distinct compression levels.
Each level provides progressively higher compression ratios.
The light compression with 2:1 ratio provides minimal information loss.
The medium compression with 5:1 ratio offers a balanced approach.
The heavy compression with 10:1 ratio performs aggressive compression.
The extreme compression with 20:1 ratio achieves maximum compression.

Performance characteristics include optimized memory usage.
The system is designed to process 50KB documents in under 500 milliseconds.
All compression levels guarantee at least 80% information retention.
The implementation uses advanced text processing algorithms.
"""

IO.puts("\n=== PRISMATIC COMPRESSION DEMO ===\n")
IO.puts("Original Document Size: #{byte_size(doc)} bytes\n")

levels = [:light, :medium, :heavy, :extreme]

Enum.each(levels, fn level ->
  {:ok, result} = PrismaticCompression.compress(doc, level)

  IO.puts("=== #{String.upcase(to_string(level))} COMPRESSION ===")
  IO.puts("Compressed Size: #{result.compressed_size} bytes")
  IO.puts("Compression Ratio: #{result.compression_ratio}:1")
  IO.puts("Retention: #{result.retention_percentage}%")
  IO.puts("Duration: #{result.duration_ms}ms")
  IO.puts("Preview: #{String.slice(result.compressed, 0..100)}...")
  IO.puts("")
end)

# Self-referential compression demo
IO.puts("=== SELF-REFERENTIAL COMPRESSION ===")
{:ok, self_result} = PrismaticCompression.compress_self(:medium)
IO.puts("Original module size: #{self_result.original_size} bytes")
IO.puts("Compressed size: #{self_result.compressed_size} bytes")
IO.puts("Compression ratio: #{self_result.compression_ratio}:1")
IO.puts("Retention: #{self_result.retention_percentage}%")
IO.puts("")

# Batch compression demo
IO.puts("=== BATCH COMPRESSION ===")
documents = [
  "First document with content about compression.",
  "Second document discussing performance metrics.",
  "Third document explaining retention guarantees."
]

{:ok, batch_results} = PrismaticCompression.compress_batch(documents, :light)
IO.puts("Processed #{length(batch_results)} documents")

Enum.with_index(batch_results, 1)
|> Enum.each(fn {result, idx} ->
  IO.puts("  Document #{idx}: #{result.original_size}→#{result.compressed_size} bytes (#{result.compression_ratio}:1)")
end)

IO.puts("\n=== DEMO COMPLETE ===\n")
