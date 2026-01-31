defmodule PrismaticPerimeter.Benchmarks.Security.EvidenceCacheBenchmark do
  @moduledoc """
  Performance benchmarks for EvidenceCache HMAC integrity verification.

  Performance Targets:
  - compute_cache_hmac: < 0.5ms p95
  - verify_cache_integrity: < 1ms p95
  - generate_hmac_key: < 1ms p95
  """

  alias Sparkline.Perimeter.Risk.EvidenceCache

  def run do
    inputs = setup_test_data()

    Benchee.run(
      %{
        "compute_hmac_small" => fn ->
          EvidenceCache.compute_cache_hmac(inputs.domain, inputs.small_data)
        end,
        "compute_hmac_medium" => fn ->
          EvidenceCache.compute_cache_hmac(inputs.domain, inputs.medium_data)
        end,
        "compute_hmac_large" => fn ->
          EvidenceCache.compute_cache_hmac(inputs.domain, inputs.large_data)
        end,
        "verify_integrity_valid" => fn ->
          EvidenceCache.verify_cache_integrity(
            inputs.domain,
            inputs.small_data,
            inputs.valid_hmac
          )
        end,
        "verify_integrity_invalid" => fn ->
          EvidenceCache.verify_cache_integrity(
            inputs.domain,
            inputs.small_data,
            inputs.invalid_hmac
          )
        end,
        "verify_integrity_tampered" => fn ->
          EvidenceCache.verify_cache_integrity(
            inputs.domain,
            inputs.tampered_data,
            inputs.valid_hmac
          )
        end,
        "generate_hmac_key" => fn ->
          EvidenceCache.generate_hmac_key()
        end,
        "batch_compute_hmac" => fn ->
          Enum.map(inputs.batch_domains, fn {domain, data} ->
            EvidenceCache.compute_cache_hmac(domain, data)
          end)
        end,
        "batch_verify_integrity" => fn ->
          Enum.map(inputs.batch_verifications, fn {domain, data, hmac} ->
            EvidenceCache.verify_cache_integrity(domain, data, hmac)
          end)
        end
      },
      time: 10,
      memory_time: 2,
      warmup: 2,
      formatters: [
        Benchee.Formatters.Console,
        {Benchee.Formatters.HTML, file: "benchmarks/output/evidence_cache_benchmark.html"}
      ]
    )
  end

  defp setup_test_data do
    domain = "test.example.com"
    small_data = %{score: 85, risk_level: :medium}
    medium_data = generate_evidence_data(50)
    large_data = generate_evidence_data(500)
    tampered_data = Map.put(small_data, :tampered, true)

    valid_hmac = EvidenceCache.compute_cache_hmac(domain, small_data)
    invalid_hmac = :crypto.strong_rand_bytes(32)

    batch_domains = for i <- 1..10 do
      {"domain#{i}.example.com", %{score: i * 10}}
    end

    batch_verifications = for {d, data} <- batch_domains do
      hmac = EvidenceCache.compute_cache_hmac(d, data)
      {d, data, hmac}
    end

    %{
      domain: domain,
      small_data: small_data,
      medium_data: medium_data,
      large_data: large_data,
      tampered_data: tampered_data,
      valid_hmac: valid_hmac,
      invalid_hmac: invalid_hmac,
      batch_domains: batch_domains,
      batch_verifications: batch_verifications
    }
  end

  defp generate_evidence_data(field_count) do
    1..field_count
    |> Enum.map(fn i ->
      {String.to_atom("field_#{i}"), %{value: i, label: "Field #{i}"}}
    end)
    |> Map.new()
  end
end

# Run with: mix run apps/prismatic_perimeter/benchmarks/security/evidence_cache_benchmark.exs
PrismaticPerimeter.Benchmarks.Security.EvidenceCacheBenchmark.run()
