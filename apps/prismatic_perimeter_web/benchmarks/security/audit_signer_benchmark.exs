defmodule PrismaticPerimeter.Benchmarks.Security.AuditSignerBenchmark do
  @moduledoc """
  Performance benchmarks for AuditSigner cryptographic operations.

  Performance Targets:
  - sign_data: < 10ms p95 for small data, < 50ms p95 for large
  - verify_signature: < 5ms p95
  - generate_key_pair: < 100ms p95
  """

  alias PrismaticPerimeter.Reporting.AuditSigner

  def run do
    inputs = setup_test_data()

    Benchee.run(
      %{
        "sign_data_small" => fn ->
          AuditSigner.sign_data(inputs.small_data)
        end,
        "sign_data_medium" => fn ->
          AuditSigner.sign_data(inputs.medium_data)
        end,
        "sign_data_large" => fn ->
          AuditSigner.sign_data(inputs.large_data)
        end,
        "sign_document_small" => fn ->
          AuditSigner.sign_document(inputs.small_data)
        end,
        "sign_document_medium" => fn ->
          AuditSigner.sign_document(inputs.medium_data)
        end,
        "verify_signature" => fn ->
          AuditSigner.verify_signature(inputs.signed_data.data, inputs.signed_data.signature)
        end,
        "verify_document_signature" => fn ->
          AuditSigner.verify_signature(inputs.signed_document.data, inputs.signed_document.signature_data)
        end,
        "generate_key_rsa_2048" => fn ->
          AuditSigner.generate_key_pair(:rsa, 2048)
        end,
        "generate_key_rsa_4096" => fn ->
          AuditSigner.generate_key_pair(:rsa, 4096)
        end,
        "generate_key_ecdsa" => fn ->
          AuditSigner.generate_key_pair(:ecdsa, 256)
        end,
        "generate_key_ed25519" => fn ->
          AuditSigner.generate_key_pair(:ed25519)
        end,
        "sign_with_algorithm_rsa" => fn ->
          AuditSigner.sign_data(inputs.small_data, algorithm: :rsa)
        end,
        "sign_with_algorithm_ecdsa" => fn ->
          AuditSigner.sign_data(inputs.small_data, algorithm: :ecdsa)
        end,
        "sign_with_algorithm_ed25519" => fn ->
          AuditSigner.sign_data(inputs.small_data, algorithm: :ed25519)
        end
      },
      time: 10,
      memory_time: 2,
      warmup: 2,
      formatters: [
        Benchee.Formatters.Console,
        {Benchee.Formatters.HTML, file: "benchmarks/output/audit_signer_benchmark.html"}
      ]
    )
  end

  defp setup_test_data do
    small_data = :crypto.strong_rand_bytes(100)
    medium_data = :crypto.strong_rand_bytes(10_000)
    large_data = :crypto.strong_rand_bytes(100_000)

    # Pre-sign some data for verification benchmarks
    {:ok, small_sig} = AuditSigner.sign_data(small_data)
    {:ok, doc_sig} = AuditSigner.sign_document(small_data)

    %{
      small_data: small_data,
      medium_data: medium_data,
      large_data: large_data,
      signed_data: %{data: small_data, signature: small_sig},
      signed_document: %{data: small_data, signature_data: doc_sig}
    }
  end
end

# Run with: mix run apps/prismatic_perimeter/benchmarks/security/audit_signer_benchmark.exs
PrismaticPerimeter.Benchmarks.Security.AuditSignerBenchmark.run()
