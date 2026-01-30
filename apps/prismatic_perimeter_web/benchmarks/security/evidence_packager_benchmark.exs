defmodule PrismaticPerimeter.Benchmarks.Security.EvidencePackagerBenchmark do
  @moduledoc """
  Performance benchmarks for EvidencePackager Merkle tree operations.

  Performance Targets:
  - create_package (small): < 50ms p95
  - create_package (large): < 500ms p95
  - verify_package: < 100ms p95
  - Merkle root calculation: < 10ms p95
  """

  alias PrismaticPerimeter.Reporting.EvidencePackager

  def run do
    inputs = setup_test_data()

    Benchee.run(
      %{
        "create_package_small" => fn ->
          EvidencePackager.create_package(
            domain: inputs.domain,
            evidence: inputs.small_evidence
          )
        end,
        "create_package_medium" => fn ->
          EvidencePackager.create_package(
            domain: inputs.domain,
            evidence: inputs.medium_evidence
          )
        end,
        "create_package_large" => fn ->
          EvidencePackager.create_package(
            domain: inputs.domain,
            evidence: inputs.large_evidence
          )
        end,
        "create_package_with_signing" => fn ->
          EvidencePackager.create_package(
            domain: inputs.domain,
            evidence: inputs.small_evidence,
            sign: true
          )
        end,
        "create_package_no_signing" => fn ->
          EvidencePackager.create_package(
            domain: inputs.domain,
            evidence: inputs.small_evidence,
            sign: false
          )
        end,
        "create_package_compressed" => fn ->
          EvidencePackager.create_package(
            domain: inputs.domain,
            evidence: inputs.medium_evidence,
            compress: true
          )
        end,
        "create_package_uncompressed" => fn ->
          EvidencePackager.create_package(
            domain: inputs.domain,
            evidence: inputs.medium_evidence,
            compress: false
          )
        end,
        "verify_package_small" => fn ->
          EvidencePackager.verify_package(inputs.small_package)
        end,
        "verify_package_medium" => fn ->
          EvidencePackager.verify_package(inputs.medium_package)
        end,
        "verify_package_large" => fn ->
          EvidencePackager.verify_package(inputs.large_package)
        end
      },
      time: 10,
      memory_time: 2,
      warmup: 2,
      formatters: [
        Benchee.Formatters.Console,
        {Benchee.Formatters.HTML, file: "benchmarks/output/evidence_packager_benchmark.html"}
      ]
    )
  end

  defp setup_test_data do
    domain = "benchmark.example.com"

    small_evidence = generate_evidence(5)
    medium_evidence = generate_evidence(50)
    large_evidence = generate_evidence(200)

    # Pre-create packages for verification benchmarks
    {:ok, small_package} = EvidencePackager.create_package(
      domain: domain,
      evidence: small_evidence
    )

    {:ok, medium_package} = EvidencePackager.create_package(
      domain: domain,
      evidence: medium_evidence
    )

    {:ok, large_package} = EvidencePackager.create_package(
      domain: domain,
      evidence: large_evidence
    )

    %{
      domain: domain,
      small_evidence: small_evidence,
      medium_evidence: medium_evidence,
      large_evidence: large_evidence,
      small_package: small_package,
      medium_package: medium_package,
      large_package: large_package
    }
  end

  defp generate_evidence(count) do
    for i <- 1..count do
      %{
        id: "EV-#{String.pad_leading(to_string(i), 4, "0")}",
        type: Enum.random([:finding, :screenshot, :log, :config, :scan_result]),
        timestamp: DateTime.utc_now(),
        data: %{
          description: "Evidence item #{i}",
          severity: Enum.random([:low, :medium, :high, :critical]),
          details: generate_random_details()
        }
      }
    end
  end

  defp generate_random_details do
    %{
      source: "automated_scan",
      confidence: :rand.uniform() * 100 |> Float.round(2),
      metadata: %{
        scan_id: UUID.uuid4(),
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
      }
    }
  end
end

# Run with: mix run apps/prismatic_perimeter/benchmarks/security/evidence_packager_benchmark.exs
PrismaticPerimeter.Benchmarks.Security.EvidencePackagerBenchmark.run()
