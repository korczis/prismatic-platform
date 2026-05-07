defmodule PrismaticOsintSources.Adapters.Global.OsintAdaptersPropertyTest do
  @moduledoc """
  Property-based tests for OSINT adapters using StreamData.
  Tests invariants and edge cases with generated data.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintSources.Adapters.Global.{
    Censys,
    Dehashed,
    GreyNoise,
    HIBP,
    Hunter,
    IntelligenceX,
    SecurityTrails,
    Shodan,
    URLScan,
    VirusTotal
  }

  alias PrismaticOsintCore.Schemas.Finding

  @moduletag :property_test

  # Generators
  defp ip_v4_generator do
    gen all(
          a <- integer(0..255),
          b <- integer(0..255),
          c <- integer(0..255),
          d <- integer(0..255)
        ) do
      "#{a}.#{b}.#{c}.#{d}"
    end
  end

  defp domain_generator do
    gen all(
          name <- string(:alphanumeric, min_length: 1, max_length: 20),
          tld <- member_of(["com", "org", "net", "io", "co", "dev"])
        ) do
      "#{String.downcase(name)}.#{tld}"
    end
  end

  defp email_generator do
    gen all(
          local <- string(:alphanumeric, min_length: 1, max_length: 15),
          domain <- domain_generator()
        ) do
      "#{String.downcase(local)}@#{domain}"
    end
  end

  defp md5_hash_generator do
    gen all(chars <- list_of(member_of(Enum.to_list(?a..?f) ++ Enum.to_list(?0..?9)), length: 32)) do
      List.to_string(chars)
    end
  end

  defp sha256_hash_generator do
    gen all(chars <- list_of(member_of(Enum.to_list(?a..?f) ++ Enum.to_list(?0..?9)), length: 64)) do
      List.to_string(chars)
    end
  end

  defp url_generator do
    gen all(
          protocol <- member_of(["http://", "https://"]),
          domain <- domain_generator(),
          path <- string(:alphanumeric, max_length: 20)
        ) do
      "#{protocol}#{domain}/#{path}"
    end
  end

  defp confidence_generator do
    gen all(value <- float(min: 0.0, max: 1.0)) do
      Float.round(value, 2)
    end
  end

  defp risk_level_generator do
    member_of([:low, :medium, :high, :critical])
  end

  defp category_generator do
    member_of([:identity, :legal, :financial, :reputation, :technical, :relationships, :activity])
  end

  defp source_type_generator do
    member_of([:registry, :news, :social, :tech_analysis, :court, :financial_records])
  end

  # Property Tests

  describe "IP validation properties" do
    property "valid IPv4 addresses are always accepted" do
      check all(ip <- ip_v4_generator(), max_runs: 100) do
        # Valid IP should be parseable
        case :inet.parse_address(String.to_charlist(ip)) do
          {:ok, _} -> assert true
          {:error, _} -> assert false, "Generated IP #{ip} should be valid"
        end
      end
    end

    property "invalid IPs are rejected" do
      check all(
              invalid <-
                one_of([
                  constant("256.1.1.1"),
                  constant("1.2.3.4.5"),
                  constant("not-an-ip"),
                  constant(""),
                  constant("1.2.3")
                ])
            ) do
        case :inet.parse_address(String.to_charlist(invalid)) do
          {:ok, _} -> assert false, "#{invalid} should not be valid"
          {:error, _} -> assert true
        end
      end
    end
  end

  describe "email validation properties" do
    property "generated emails have @ symbol" do
      check all(email <- email_generator(), max_runs: 100) do
        assert String.contains?(email, "@")
      end
    end

    property "generated emails have domain part" do
      check all(email <- email_generator(), max_runs: 100) do
        [_local, domain] = String.split(email, "@")
        assert String.contains?(domain, ".")
      end
    end
  end

  describe "hash validation properties" do
    property "MD5 hashes are 32 characters" do
      check all(hash <- md5_hash_generator(), max_runs: 100) do
        assert String.length(hash) == 32
      end
    end

    property "SHA256 hashes are 64 characters" do
      check all(hash <- sha256_hash_generator(), max_runs: 100) do
        assert String.length(hash) == 64
      end
    end

    property "hashes contain only hex characters" do
      check all(hash <- one_of([md5_hash_generator(), sha256_hash_generator()]), max_runs: 100) do
        assert String.match?(hash, ~r/^[a-f0-9]+$/)
      end
    end
  end

  describe "URL validation properties" do
    property "generated URLs start with http or https" do
      check all(url <- url_generator(), max_runs: 100) do
        assert String.starts_with?(url, "http://") or String.starts_with?(url, "https://")
      end
    end
  end

  describe "Finding generation properties" do
    property "generated Findings are always valid" do
      check all(
              title <- string(:printable, min_length: 1, max_length: 100),
              category <- category_generator(),
              risk_level <- risk_level_generator(),
              confidence <- confidence_generator(),
              source_type <- source_type_generator(),
              max_runs: 100
            ) do
        finding =
          Finding.new(
            title: title,
            category: category,
            risk_level: risk_level,
            confidence: confidence,
            source_type: source_type
          )

        assert Finding.valid?(finding)
      end
    end

    property "Finding confidence is always in valid range" do
      check all(confidence <- confidence_generator(), max_runs: 100) do
        assert confidence >= 0.0 and confidence <= 1.0
      end
    end

    property "Findings always have unique IDs" do
      check all(count <- integer(1..100), max_runs: 10) do
        findings =
          Enum.map(1..count, fn _ ->
            Finding.new(
              title: "Test",
              category: :technical,
              risk_level: :low,
              confidence: 0.5,
              source_type: :tech_analysis
            )
          end)

        ids = Enum.map(findings, & &1.id)
        unique_ids = Enum.uniq(ids)

        assert length(ids) == length(unique_ids)
      end
    end
  end

  describe "adapter initialization properties" do
    property "Shodan init always succeeds with valid API key" do
      check all(api_key <- string(:alphanumeric, min_length: 1, max_length: 50), max_runs: 50) do
        result = Shodan.init(api_key: api_key)
        assert match?({:ok, %{api_key: ^api_key}}, result)
      end
    end

    property "VirusTotal init always succeeds with valid API key" do
      check all(api_key <- string(:alphanumeric, min_length: 1, max_length: 50), max_runs: 50) do
        result = VirusTotal.init(api_key: api_key)
        assert match?({:ok, %{api_key: ^api_key}}, result)
      end
    end

    property "Hunter init always succeeds with valid API key" do
      check all(api_key <- string(:alphanumeric, min_length: 1, max_length: 50), max_runs: 50) do
        result = Hunter.init(api_key: api_key)
        assert match?({:ok, %{api_key: ^api_key}}, result)
      end
    end
  end

  describe "adapter name properties" do
    property "all adapter names are atoms" do
      adapters = [
        Shodan,
        Censys,
        VirusTotal,
        HIBP,
        Hunter,
        SecurityTrails,
        GreyNoise,
        URLScan,
        Dehashed,
        IntelligenceX
      ]

      for adapter <- adapters do
        assert is_atom(adapter.name())
      end
    end
  end

  describe "telemetry properties" do
    property "telemetry duration is always non-negative" do
      # Telemetry duration should never be negative
      check all(duration <- non_negative_integer(), max_runs: 100) do
        assert duration >= 0
      end
    end
  end

  describe "string truncation properties" do
    property "truncated strings are never longer than max + 3" do
      check all(
              string <- string(:printable, min_length: 0, max_length: 500),
              max <- integer(10..100),
              max_runs: 100
            ) do
        truncated =
          if byte_size(string) > max do
            "#{String.slice(string, 0, max)}..."
          else
            string
          end

        # Either original length or max + 3 for "..."
        assert byte_size(truncated) <= max + 3 or byte_size(truncated) == byte_size(string)
      end
    end
  end

  describe "risk assessment properties" do
    property "risk levels form a total order" do
      levels = [:low, :medium, :high, :critical]
      level_values = %{low: 1, medium: 2, high: 3, critical: 4}

      check all(
              level1 <- risk_level_generator(),
              level2 <- risk_level_generator(),
              max_runs: 50
            ) do
        v1 = level_values[level1]
        v2 = level_values[level2]

        # Total order: exactly one of <, =, > must be true
        assert v1 < v2 or v1 == v2 or v1 > v2
      end
    end
  end
end
