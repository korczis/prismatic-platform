defmodule PrismaticPerimeter.Benchmarks.Security.RunAll do
  @moduledoc """
  Master runner for all security benchmarks.

  Runs benchmarks for:
  - AuditSigner (cryptographic operations)
  - PDFGenerator (XSS prevention, sanitization)
  - SSRF Protection (webhook URL validation)
  - EvidenceCache (HMAC integrity)
  - EvidencePackager (Merkle tree validation)

  ## Usage

      mix run apps/prismatic_perimeter/benchmarks/security/run_all.exs
  """

  def run do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("PRISMATIC PERIMETER - SECURITY BENCHMARKS")
    IO.puts(String.duplicate("=", 80) <> "\n")

    benchmarks = [
      {"AuditSigner", "audit_signer_benchmark.exs"},
      {"PDFGenerator", "pdf_generator_benchmark.exs"},
      {"SSRF Protection", "ssrf_protection_benchmark.exs"},
      {"EvidenceCache HMAC", "evidence_cache_benchmark.exs"},
      {"EvidencePackager Merkle", "evidence_packager_benchmark.exs"}
    ]

    Enum.each(benchmarks, fn {name, file} ->
      IO.puts("\n" <> String.duplicate("-", 60))
      IO.puts("Running: #{name}")
      IO.puts(String.duplicate("-", 60) <> "\n")

      path = Path.join(__DIR__, file)
      Code.eval_file(path)
    end)

    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("ALL SECURITY BENCHMARKS COMPLETED")
    IO.puts(String.duplicate("=", 80) <> "\n")
  end
end

PrismaticPerimeter.Benchmarks.Security.RunAll.run()
