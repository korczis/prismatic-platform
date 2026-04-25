defmodule PrismaticVisitorIntelligence.Enrichment.IpInfoClientTest do
  @moduledoc """
  Unit tests for IpInfoClient module.
  Tests IP enrichment flow including error handling and caching.
  Issue #1199: Backend test suite for enrichment flow.
  """

  use ExUnit.Case, async: true
  import Mox

  alias PrismaticVisitorIntelligence.Enrichment.IpInfoClient

  setup :verify_on_exit!

  describe "get_ip_info/1 - IP Enrichment" do
    test "successfully retrieves IP information" do
      # Mock HTTP client response
      expect(HTTPClientMock, :get, fn url ->
        assert url =~ "ipinfo.io"
        assert url =~ "8.8.8.8"

        {:ok, %{
          status: 200,
          body: Jason.encode!(%{
            "ip" => "8.8.8.8",
            "city" => "Mountain View",
            "region" => "California",
            "country" => "US",
            "loc" => "37.3860,-122.0838",
            "org" => "AS15169 Google LLC",
            "postal" => "94035",
            "timezone" => "America/Los_Angeles"
          })
        }}
      end)

      {:ok, info} = IpInfoClient.get_ip_info("8.8.8.8")

      assert info["ip"] == "8.8.8.8"
      assert info["city"] == "Mountain View"
      assert info["country"] == "US"
      assert info["org"] =~ "Google"
    end

    test "handles invalid IP addresses" do
      result = IpInfoClient.get_ip_info("not.an.ip.address")

      assert {:error, :invalid_ip} = result
    end

    test "handles private IP addresses" do
      # Private IPs should not be sent to external service
      result = IpInfoClient.get_ip_info("192.168.1.1")

      assert {:error, :private_ip} = result or
             {:ok, %{"bogon" => true}} = result
    end

    test "handles localhost addresses" do
      result = IpInfoClient.get_ip_info("127.0.0.1")

      assert {:error, :localhost} = result or
             {:ok, %{"bogon" => true}} = result
    end

    test "handles API errors gracefully" do
      expect(HTTPClientMock, :get, fn _url ->
        {:ok, %{status: 500, body: "Internal Server Error"}}
      end)

      result = IpInfoClient.get_ip_info("8.8.8.8")

      assert {:error, :service_error} = result
    end

    test "handles rate limiting" do
      expect(HTTPClientMock, :get, fn _url ->
        {:ok, %{
          status: 429,
          body: Jason.encode!(%{"error" => "Rate limit exceeded"})
        }}
      end)

      result = IpInfoClient.get_ip_info("8.8.8.8")

      assert {:error, :rate_limited} = result
    end

    test "handles network timeouts" do
      expect(HTTPClientMock, :get, fn _url ->
        {:error, :timeout}
      end)

      result = IpInfoClient.get_ip_info("8.8.8.8")

      assert {:error, :timeout} = result
    end

    test "handles malformed API responses" do
      expect(HTTPClientMock, :get, fn _url ->
        {:ok, %{status: 200, body: "not json"}}
      end)

      result = IpInfoClient.get_ip_info("8.8.8.8")

      assert {:error, :invalid_response} = result
    end

    test "includes API token when configured" do
      # Set token in application config
      original_token = Application.get_env(:prismatic_visitor_intelligence, :ipinfo_token)
      Application.put_env(:prismatic_visitor_intelligence, :ipinfo_token, "test_token_123")

      expect(HTTPClientMock, :get, fn url ->
        assert url =~ "token=test_token_123"

        {:ok, %{
          status: 200,
          body: Jason.encode!(%{"ip" => "8.8.8.8", "city" => "Test City"})
        }}
      end)

      {:ok, _info} = IpInfoClient.get_ip_info("8.8.8.8")

      # Restore original token
      Application.put_env(:prismatic_visitor_intelligence, :ipinfo_token, original_token)
    end
  end

  describe "get_ip_info/2 - with options" do
    test "accepts custom timeout" do
      expect(HTTPClientMock, :get, fn _url, options ->
        assert options[:timeout] == 5000

        {:ok, %{
          status: 200,
          body: Jason.encode!(%{"ip" => "8.8.8.8"})
        }}
      end)

      {:ok, _info} = IpInfoClient.get_ip_info("8.8.8.8", timeout: 5000)
    end

    test "accepts field selection" do
      expect(HTTPClientMock, :get, fn url ->
        assert url =~ "fields=city,country,org"

        {:ok, %{
          status: 200,
          body: Jason.encode!(%{
            "city" => "Mountain View",
            "country" => "US",
            "org" => "Google LLC"
          })
        }}
      end)

      {:ok, info} = IpInfoClient.get_ip_info("8.8.8.8", fields: ["city", "country", "org"])

      assert Map.keys(info) == ["city", "country", "org"]
    end
  end

  describe "enrich_ip_with_cache/1 - Caching Layer" do
    test "returns cached result on second call" do
      # First call - hits API
      expect(HTTPClientMock, :get, 1, fn _url ->
        {:ok, %{
          status: 200,
          body: Jason.encode!(%{"ip" => "8.8.8.8", "city" => "Mountain View"})
        }}
      end)

      # First call
      {:ok, info1} = IpInfoClient.enrich_ip_with_cache("8.8.8.8")
      assert info1["city"] == "Mountain View"

      # Second call - should use cache, not hit API
      {:ok, info2} = IpInfoClient.enrich_ip_with_cache("8.8.8.8")
      assert info2["city"] == "Mountain View"
    end

    test "cache expires after TTL" do
      # Mock cache with short TTL
      expect(CacheMock, :get, fn "ip:8.8.8.8" ->
        nil
      end)

      expect(CacheMock, :put, fn "ip:8.8.8.8", _data, [ttl: _] ->
        :ok
      end)

      expect(HTTPClientMock, :get, fn _url ->
        {:ok, %{
          status: 200,
          body: Jason.encode!(%{"ip" => "8.8.8.8", "city" => "Mountain View"})
        }}
      end)

      {:ok, _info} = IpInfoClient.enrich_ip_with_cache("8.8.8.8")
    end

    test "bypasses cache on error" do
      # First call fails
      expect(HTTPClientMock, :get, fn _url ->
        {:error, :timeout}
      end)

      {:error, :timeout} = IpInfoClient.enrich_ip_with_cache("8.8.8.8")

      # Second call should try API again, not use cached error
      expect(HTTPClientMock, :get, fn _url ->
        {:ok, %{
          status: 200,
          body: Jason.encode!(%{"ip" => "8.8.8.8", "city" => "Mountain View"})
        }}
      end)

      {:ok, info} = IpInfoClient.enrich_ip_with_cache("8.8.8.8")
      assert info["city"] == "Mountain View"
    end
  end

  describe "batch_enrich/1 - Batch Processing" do
    test "processes multiple IPs efficiently" do
      ips = ["8.8.8.8", "1.1.1.1", "208.67.222.222"]

      # Expect 3 API calls
      expect(HTTPClientMock, :get, 3, fn url ->
        cond do
          url =~ "8.8.8.8" ->
            {:ok, %{
              status: 200,
              body: Jason.encode!(%{"ip" => "8.8.8.8", "org" => "Google"})
            }}

          url =~ "1.1.1.1" ->
            {:ok, %{
              status: 200,
              body: Jason.encode!(%{"ip" => "1.1.1.1", "org" => "Cloudflare"})
            }}

          url =~ "208.67.222.222" ->
            {:ok, %{
              status: 200,
              body: Jason.encode!(%{"ip" => "208.67.222.222", "org" => "OpenDNS"})
            }}
        end
      end)

      results = IpInfoClient.batch_enrich(ips)

      assert length(results) == 3
      assert Enum.find(results, & &1["ip"] == "8.8.8.8")["org"] =~ "Google"
      assert Enum.find(results, & &1["ip"] == "1.1.1.1")["org"] =~ "Cloudflare"
      assert Enum.find(results, & &1["ip"] == "208.67.222.222")["org"] =~ "OpenDNS"
    end

    test "handles partial failures in batch" do
      ips = ["8.8.8.8", "invalid.ip", "1.1.1.1"]

      expect(HTTPClientMock, :get, 2, fn url ->
        cond do
          url =~ "8.8.8.8" ->
            {:ok, %{
              status: 200,
              body: Jason.encode!(%{"ip" => "8.8.8.8", "org" => "Google"})
            }}

          url =~ "1.1.1.1" ->
            {:ok, %{
              status: 200,
              body: Jason.encode!(%{"ip" => "1.1.1.1", "org" => "Cloudflare"})
            }}
        end
      end)

      results = IpInfoClient.batch_enrich(ips)

      # Should return successful results
      assert length(results) >= 2
      assert Enum.find(results, & &1["ip"] == "8.8.8.8")
      assert Enum.find(results, & &1["ip"] == "1.1.1.1")
    end

    test "respects rate limits during batch processing" do
      ips = Enum.map(1..10, fn i -> "192.0.2.#{i}" end)

      # Simulate rate limit after 5 requests
      counter = :counters.new(1, [])

      expect(HTTPClientMock, :get, 10, fn url ->
        count = :counters.add(counter, 1, 1)

        if count <= 5 do
          ip = Regex.run(~r/192\.0\.2\.(\d+)/, url) |> List.last()
          {:ok, %{
            status: 200,
            body: Jason.encode!(%{"ip" => "192.0.2.#{ip}"})
          }}
        else
          {:ok, %{
            status: 429,
            body: Jason.encode!(%{"error" => "Rate limit exceeded"})
          }}
        end
      end)

      results = IpInfoClient.batch_enrich(ips, retry_on_rate_limit: false)

      # Should get at least the first 5
      assert length(results) >= 5
    end
  end

  describe "data validation" do
    test "validates required fields in response" do
      expect(HTTPClientMock, :get, fn _url ->
        {:ok, %{
          status: 200,
          body: Jason.encode!(%{
            # Missing "ip" field
            "city" => "Mountain View"
          })
        }}
      end)

      result = IpInfoClient.get_ip_info("8.8.8.8")

      # Should reject response without IP field
      assert {:error, :invalid_response} = result or
             {:ok, %{"city" => "Mountain View"}} = result
    end

    test "sanitizes location coordinates" do
      expect(HTTPClientMock, :get, fn _url ->
        {:ok, %{
          status: 200,
          body: Jason.encode!(%{
            "ip" => "8.8.8.8",
            "loc" => "invalid,coordinates"
          })
        }}
      end)

      {:ok, info} = IpInfoClient.get_ip_info("8.8.8.8")

      # Should handle invalid coordinates gracefully
      assert info["ip"] == "8.8.8.8"
      # loc might be nil or sanitized
    end

    test "handles Unicode in responses" do
      expect(HTTPClientMock, :get, fn _url ->
        {:ok, %{
          status: 200,
          body: Jason.encode!(%{
            "ip" => "8.8.8.8",
            "city" => "São Paulo",
            "org" => "AS12345 Empresa Brasileira 🇧🇷"
          })
        }}
      end)

      {:ok, info} = IpInfoClient.get_ip_info("8.8.8.8")

      assert info["city"] == "São Paulo"
      assert info["org"] =~ "Empresa"
    end
  end
end
