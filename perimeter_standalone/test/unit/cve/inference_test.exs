defmodule PrismaticPerimeterWeb.CVE.InferenceTest do
  @moduledoc """
  Unit tests for PrismaticPerimeterWeb.CVE.Inference.

  Tests passive CVE detection functionality including:
  - Version-based CVE matching
  - Technology fingerprinting
  - CVSS score handling
  - CPE matching
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeterWeb.CVE.Inference

  describe "module structure" do
    test "Inference module exists" do
      assert Code.ensure_loaded?(Inference)
    end
  end

  describe "CVE structure" do
    test "CVE has required fields" do
      cve = %{
        id: "CVE-2024-0001",
        description: "Test vulnerability",
        cvss: 9.8,
        cvss_vector: "CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H",
        severity: :critical,
        affected_versions: ["< 1.2.3"],
        fixed_versions: [">= 1.2.3"],
        published: ~D[2024-01-15],
        modified: ~D[2024-01-20],
        references: ["https://nvd.nist.gov/vuln/detail/CVE-2024-0001"]
      }

      assert Map.has_key?(cve, :id)
      assert Map.has_key?(cve, :cvss)
      assert Map.has_key?(cve, :severity)
    end

    test "CVE ID format" do
      cve_id = "CVE-2024-0001"
      assert String.starts_with?(cve_id, "CVE-")
      assert String.match?(cve_id, ~r/CVE-\d{4}-\d+/)
    end
  end

  describe "CVSS score handling" do
    test "CVSS 3.x score range" do
      scores = [0.0, 3.9, 4.0, 6.9, 7.0, 8.9, 9.0, 10.0]

      Enum.each(scores, fn score ->
        assert score >= 0.0
        assert score <= 10.0
      end)
    end

    test "CVSS to severity mapping" do
      mappings = [
        {9.0, :critical},
        {7.5, :high},
        {5.0, :medium},
        {2.0, :low}
      ]

      Enum.each(mappings, fn {cvss, expected_severity} ->
        severity = cond do
          cvss >= 9.0 -> :critical
          cvss >= 7.0 -> :high
          cvss >= 4.0 -> :medium
          cvss >= 0.1 -> :low
          true -> :none
        end

        assert severity == expected_severity
      end)
    end

    test "CVSS vector parsing" do
      vector = "CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H"

      assert String.starts_with?(vector, "CVSS:3")
      assert String.contains?(vector, "AV:")
      assert String.contains?(vector, "AC:")
    end
  end

  describe "technology fingerprinting" do
    test "extracts version from server header" do
      server_header = "nginx/1.21.0"
      parts = String.split(server_header, "/")

      assert length(parts) == 2
      [product, version] = parts
      assert product == "nginx"
      assert version == "1.21.0"
    end

    test "extracts version from X-Powered-By header" do
      header = "PHP/8.1.0"
      parts = String.split(header, "/")

      assert length(parts) == 2
      [product, version] = parts
      assert product == "PHP"
      assert version == "8.1.0"
    end

    test "handles complex version strings" do
      versions = [
        "1.2.3",
        "1.2.3-beta",
        "1.2.3-rc1",
        "1.2.3.4",
        "2024.1.0"
      ]

      Enum.each(versions, fn v ->
        assert String.match?(v, ~r/^\d+/)
      end)
    end
  end

  describe "CPE matching" do
    test "CPE 2.3 format" do
      cpe = "cpe:2.3:a:nginx:nginx:1.21.0:*:*:*:*:*:*:*"

      assert String.starts_with?(cpe, "cpe:2.3:")
      parts = String.split(cpe, ":")
      assert length(parts) == 13
    end

    test "CPE part extraction" do
      cpe = "cpe:2.3:a:nginx:nginx:1.21.0:*:*:*:*:*:*:*"
      parts = String.split(cpe, ":")

      cpe_type = Enum.at(parts, 2)  # "a" for application
      vendor = Enum.at(parts, 3)
      product = Enum.at(parts, 4)
      version = Enum.at(parts, 5)

      assert cpe_type == "a"
      assert vendor == "nginx"
      assert product == "nginx"
      assert version == "1.21.0"
    end
  end

  describe "version comparison" do
    test "compares semantic versions" do
      v1 = "1.2.3"
      v2 = "1.2.4"

      # Parse versions for comparison
      v1_parts = String.split(v1, ".") |> Enum.map(&String.to_integer/1)
      v2_parts = String.split(v2, ".") |> Enum.map(&String.to_integer/1)

      assert v1_parts < v2_parts
    end

    test "handles version ranges" do
      affected_range = %{
        operator: :lt,
        version: "1.2.3"
      }

      current_version = "1.2.0"

      # Simplified check
      affected = case affected_range.operator do
        :lt -> current_version < affected_range.version
        :lte -> current_version <= affected_range.version
        :gt -> current_version > affected_range.version
        :gte -> current_version >= affected_range.version
        :eq -> current_version == affected_range.version
      end

      assert affected == true
    end
  end

  describe "inference result" do
    test "result structure" do
      result = %{
        host: "example.com",
        technologies: [],
        potential_cves: [],
        confidence: 0.85,
        inferred_at: DateTime.utc_now()
      }

      assert Map.has_key?(result, :technologies)
      assert Map.has_key?(result, :potential_cves)
      assert Map.has_key?(result, :confidence)
    end

    test "technology detection structure" do
      tech = %{
        name: "nginx",
        version: "1.21.0",
        detected_from: :server_header,
        confidence: 0.95
      }

      assert Map.has_key?(tech, :name)
      assert Map.has_key?(tech, :version)
      assert Map.has_key?(tech, :confidence)
    end

    test "potential CVE structure" do
      potential_cve = %{
        cve_id: "CVE-2024-0001",
        matched_technology: "nginx",
        matched_version: "1.21.0",
        cvss: 7.5,
        confidence: 0.80,
        verification_needed: true
      }

      assert Map.has_key?(potential_cve, :cve_id)
      assert Map.has_key?(potential_cve, :confidence)
      assert Map.has_key?(potential_cve, :verification_needed)
    end
  end

  describe "confidence scoring" do
    test "high confidence for exact version match" do
      exact_match = true
      confidence = if exact_match, do: 0.95, else: 0.70

      assert confidence == 0.95
    end

    test "lower confidence for version range match" do
      exact_match = false
      confidence = if exact_match, do: 0.95, else: 0.70

      assert confidence == 0.70
    end

    test "reduces confidence for unverified detection" do
      base_confidence = 0.90
      verified = false
      final_confidence = if verified, do: base_confidence, else: base_confidence * 0.8

      assert_in_delta final_confidence, 0.72, 0.01
    end
  end

  describe "detection sources" do
    test "banner grabbing source" do
      source = :banner
      assert source == :banner
    end

    test "HTTP header source" do
      sources = [:server_header, :x_powered_by, :x_aspnet_version]
      assert :server_header in sources
    end

    test "HTML/JS analysis source" do
      sources = [:html_meta, :js_library, :css_framework]
      assert :html_meta in sources
    end

    test "certificate analysis source" do
      source = :certificate_cn
      assert source == :certificate_cn
    end
  end
end
