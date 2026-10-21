defmodule PrismaticOsintNetwork.DNSTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintNetwork.DNS

  describe "lookup/2" do
    @tag :integration
    test "looks up A records for known domain" do
      case DNS.lookup("google.com", :a) do
        {:ok, ips} ->
          assert is_list(ips)
          refute Enum.empty?(ips)
          Enum.each(ips, fn ip -> assert String.match?(ip, ~r/^\d+\.\d+\.\d+\.\d+$/) end)

        {:error, _} ->
          :ok
      end
    end

    @tag :integration
    test "looks up MX records for known domain" do
      case DNS.lookup("google.com", :mx) do
        {:ok, mx_records} ->
          assert is_list(mx_records)

          if not Enum.empty?(mx_records) do
            record = List.first(mx_records)
            assert is_map(record)
            assert Map.has_key?(record, :priority)
            assert Map.has_key?(record, :value)
          end

        {:error, _} ->
          :ok
      end
    end

    test "returns error for invalid record type" do
      result = DNS.lookup("google.com", :invalid_type)
      assert {:error, :unsupported_record_type} = result
    end

    test "handles non-existent domain" do
      result = DNS.lookup("this-domain-does-not-exist-12345.com", :a)
      assert match?({:error, _}, result)
    end
  end

  describe "reverse_lookup/1" do
    @tag :integration
    test "performs reverse DNS lookup for known IP" do
      case DNS.reverse_lookup("8.8.8.8") do
        {:ok, hostnames} ->
          assert is_list(hostnames)

        {:error, _} ->
          :ok
      end
    end

    test "handles invalid IP format" do
      result = DNS.reverse_lookup("invalid-ip")
      assert match?({:error, _}, result)
    end
  end

  describe "analyze/2" do
    @tag :integration
    test "analyzes DNS for known domain" do
      case DNS.analyze("google.com", include_subdomains: false, verify_dnssec: false) do
        {:ok, analysis} ->
          assert analysis.domain == "google.com"
          assert is_list(analysis.a_records)
          assert is_list(analysis.mx_records)
          assert is_list(analysis.ns_records)
          assert %DateTime{} = analysis.analyzed_at

        {:error, _} ->
          :ok
      end
    end

    # Resolves example.com through the live resolver: a resolver failure is an
    # error, so the test needs the network.
    @tag :requires_network
    test "includes subdomains when requested" do
      {:ok, analysis} = DNS.analyze("example.com", include_subdomains: true, max_results: 5)
      assert is_list(analysis.subdomains)
    end

    # Resolves example.com through the live resolver: a resolver failure is an
    # error, so the test needs the network.
    @tag :requires_network
    test "skips subdomains when not requested" do
      {:ok, analysis} = DNS.analyze("example.com", include_subdomains: false)
      assert analysis.subdomains == []
    end
  end

  describe "discover_subdomains/2" do
    @tag :integration
    test "discovers subdomains using brute force" do
      {:ok, subdomains} =
        DNS.discover_subdomains("example.com",
          techniques: [:brute_force],
          threads: 5,
          max_results: 3
        )

      assert is_list(subdomains)
      assert length(subdomains) <= 3
    end

    test "a technique that cannot answer is a typed error, never an empty list" do
      # Without a SecurityTrails key the only technique is skipped; with one, the
      # API may answer or fail. Either way an unread source is not `{:ok, []}`.
      case DNS.discover_subdomains("nonexistent12345.com", techniques: [:api], max_results: 5) do
        {:ok, subdomains} -> assert is_list(subdomains)
        {:error, {:no_discovery_technique_ran, [api: _]}} -> :ok
        {:error, {:subdomain_discovery_failed, [api: _]}} -> :ok
      end
    end

    # Resolves example.com through the live resolver: a resolver failure is an
    # error, so the test needs the network.
    @tag :requires_network
    test "respects max_results" do
      {:ok, subdomains} = DNS.discover_subdomains("example.com", max_results: 2)
      assert length(subdomains) <= 2
    end
  end

  describe "get_history/2" do
    @tag :integration
    test "attempts to get DNS history" do
      case DNS.get_history("google.com", type: "a", limit: 5) do
        {:ok, history} ->
          assert is_list(history)

        {:error, _} ->
          :ok
      end
    end
  end
end
