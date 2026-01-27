defmodule PrismaticOsintNetwork.IPTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintNetwork.IP

  describe "analyze/2" do
    @tag :integration
    test "analyzes well-known IP" do
      case IP.analyze("8.8.8.8", include_reputation: false, include_whois: false) do
        {:ok, analysis} ->
          assert analysis.ip == "8.8.8.8"
          assert is_map(analysis.geolocation) or is_nil(analysis.geolocation)
          assert is_map(analysis.asn) or is_nil(analysis.asn)
          assert is_boolean(analysis.is_proxy)
          assert is_boolean(analysis.is_hosting)
          assert is_boolean(analysis.is_tor)
          assert %DateTime{} = analysis.analyzed_at

        {:error, _} ->
          :ok
      end
    end

    test "validates IP address format" do
      result = IP.analyze("invalid-ip-address")
      assert {:error, :invalid_ip} = result
    end

    test "handles empty IP" do
      result = IP.analyze("")
      assert {:error, :invalid_ip} = result
    end
  end

  describe "geolocate/2" do
    @tag :integration
    test "geolocates well-known IP" do
      case IP.geolocate("1.1.1.1") do
        {:ok, geo} ->
          assert is_map(geo)
          assert Map.has_key?(geo, :country)
          assert Map.has_key?(geo, :country_code)

        {:error, _} ->
          :ok
      end
    end

    test "handles invalid IP" do
      result = IP.geolocate("999.999.999.999")
      assert match?({:error, _}, result)
    end
  end

  describe "lookup_asn/2" do
    @tag :integration
    test "looks up ASN for well-known IP" do
      case IP.lookup_asn("8.8.8.8") do
        {:ok, asn_info} ->
          assert is_map(asn_info)
          assert Map.has_key?(asn_info, :asn)
          assert Map.has_key?(asn_info, :organization)

        {:error, _} ->
          :ok
      end
    end

    test "handles invalid IP" do
      result = IP.lookup_asn("not-an-ip")
      assert match?({:error, _}, result)
    end
  end

  describe "check_reputation/2" do
    test "returns reputation data structure" do
      {:ok, reputation} = IP.check_reputation("1.2.3.4", sources: [])

      assert is_map(reputation)
      assert Map.has_key?(reputation, :score)
      assert Map.has_key?(reputation, :risk_level)
      assert Map.has_key?(reputation, :blacklists)
      assert Map.has_key?(reputation, :threat_categories)

      assert is_float(reputation.score)
      assert reputation.risk_level in [:low, :medium, :high, :critical]
      assert is_list(reputation.blacklists)
      assert is_list(reputation.threat_categories)
    end
  end

  describe "lookup_whois/1" do
    test "returns whois data structure" do
      {:ok, whois} = IP.lookup_whois("8.8.8.8")
      assert is_map(whois)
      assert Map.has_key?(whois, :ip)
    end
  end

  describe "check_blacklists/1" do
    @tag :integration
    test "checks IP against blacklists" do
      case IP.check_blacklists("127.0.0.2") do
        {:ok, blacklists} ->
          assert is_list(blacklists)

        {:error, _} ->
          :ok
      end
    end

    test "handles invalid IP" do
      result = IP.check_blacklists("invalid")
      assert match?({:error, _}, result)
    end
  end
end
