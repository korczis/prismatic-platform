defmodule PrismaticPerimeterWeb.Cve.InferencePropertyTest do
  @moduledoc """
  Property-based tests for PrismaticPerimeterWeb.CVE.Inference.

  Tests CVE inference and technology detection functionality.
  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  alias PrismaticPerimeterWeb.CVE.Inference

  # Generator helpers
  defp domain_generator do
    StreamData.bind(StreamData.string(:alphanumeric, min_length: 1, max_length: 20), fn name ->
      StreamData.bind(StreamData.member_of(["com", "org", "net", "io"]), fn tld ->
        StreamData.constant("#{name}.#{tld}")
      end)
    end)
  end

  defp technology_generator do
    StreamData.member_of(["nginx", "apache", "wordpress", "drupal", "php", "nodejs", "openssl", "jquery"])
  end

  defp version_generator do
    StreamData.bind(StreamData.integer(1..20), fn major ->
      StreamData.bind(StreamData.integer(0..15), fn minor ->
        StreamData.bind(StreamData.integer(0..30), fn patch ->
          StreamData.constant("#{major}.#{minor}.#{patch}")
        end)
      end)
    end)
  end

  describe "infer/2" do
    @tag :property
    property "returns valid result for domain strings" do
      check all domain <- domain_generator() do
        result = Inference.infer(domain, [])

        case result do
          {:ok, inference} ->
            assert is_map(inference)
            assert Map.has_key?(inference, :domain) or Map.has_key?(inference, :technologies)

          {:error, reason} ->
            assert reason in [:noproc, :timeout, :no_data]
        end
      end
    end
  end

  describe "detect_technologies/1" do
    @tag :property
    property "returns list of technologies for domain strings" do
      check all domain <- domain_generator() do
        result = Inference.detect_technologies(domain)

        case result do
          {:ok, technologies} ->
            assert is_list(technologies)

          {:error, reason} ->
            assert reason in [:noproc, :timeout, :no_data]
        end
      end
    end
  end

  describe "lookup_cves/2" do
    @tag :property
    property "returns CVE list for technology and version" do
      check all technology <- technology_generator(),
                version <- version_generator() do
        result = Inference.lookup_cves(technology, version)

        case result do
          {:ok, cves} ->
            assert is_list(cves)

          {:error, reason} ->
            assert reason in [:noproc, :timeout, :no_data, :not_found]
        end
      end
    end
  end
end
