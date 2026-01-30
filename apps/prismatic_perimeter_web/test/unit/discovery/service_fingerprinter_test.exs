defmodule PrismaticPerimeterWeb.Discovery.ServiceFingerprinterTest do
  @moduledoc """
  Unit tests for the Service Fingerprinter.
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeterWeb.Discovery.ServiceFingerprinter

  describe "ServiceFingerprinter module structure" do
    test "module exists and exports expected functions" do
      assert function_exported?(ServiceFingerprinter, :fingerprint, 3)
      assert function_exported?(ServiceFingerprinter, :analyze_http, 3)
      assert function_exported?(ServiceFingerprinter, :analyze_tls, 3)
      assert function_exported?(ServiceFingerprinter, :security_profile, 3)
      assert function_exported?(ServiceFingerprinter, :grab_banner, 3)
    end
  end

  describe "ServiceFingerprinter type definitions" do
    test "service_info type structure is documented" do
      {:docs_v1, _, :elixir, _, %{"en" => doc}, _, _} = Code.fetch_docs(ServiceFingerprinter)
      assert doc =~ "Service Fingerprinting"
      assert doc =~ "HTTP/HTTPS service analysis"
      assert doc =~ "Security profile"
    end
  end

  describe "ServiceFingerprinter.fingerprint/3" do
    test "returns {:ok, []} for empty port list" do
      {:ok, services} = ServiceFingerprinter.fingerprint("localhost", [])
      assert services == []
    end

    test "handles non-existent host gracefully" do
      # Should return empty list, not crash - use very short timeout
      {:ok, services} = ServiceFingerprinter.fingerprint("127.0.0.2", [65_535], timeout: 100)
      assert is_list(services)
    end

    test "accepts timeout option" do
      {:ok, _services} = ServiceFingerprinter.fingerprint("localhost", [], timeout: 1000)
    end
  end

  describe "ServiceFingerprinter options" do
    test "fingerprint supports expected options" do
      {:docs_v1, _, :elixir, _, _, _, functions} = Code.fetch_docs(ServiceFingerprinter)

      fingerprint_doc =
        Enum.find(functions, fn
          {{:function, :fingerprint, 3}, _, _, _, _} -> true
          _ -> false
        end)

      assert fingerprint_doc != nil
      {_, _, _, %{"en" => doc}, _} = fingerprint_doc
      assert doc =~ ":timeout"
      assert doc =~ ":include_http_analysis"
      assert doc =~ ":include_tls_analysis"
      assert doc =~ ":include_security_check"
    end
  end

  describe "ServiceFingerprinter technology detection" do
    test "technology signatures are defined" do
      # The module should recognize common technologies
      {:docs_v1, _, :elixir, _, %{"en" => doc}, _, _} = Code.fetch_docs(ServiceFingerprinter)
      assert doc =~ "HTTP/HTTPS service analysis"
      assert doc =~ "Technology Stack"
    end
  end
end
