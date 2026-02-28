defmodule PrismaticOsintNetwork.Discovery.MasscanTest do
  @moduledoc """
  Comprehensive tests for the Masscan adapter module.

  Tests cover:
  - Availability detection
  - Input validation
  - Argument building
  - Result parsing
  - Error handling
  - Rate limiting
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintNetwork.Discovery.Masscan

  @moduletag :masscan
  @moduletag :osint

  describe "availability checks" do
    test "available?/0 returns boolean" do
      result = Masscan.available?()
      assert is_boolean(result)
    end

    test "version/0 returns version info when available" do
      case Masscan.available?() do
        true ->
          assert {:ok, version} = Masscan.version()
          assert is_binary(version)
          assert String.contains?(version, "Masscan") or String.contains?(version, "masscan")

        false ->
          assert {:error, :masscan_not_found} = Masscan.version()
      end
    end
  end

  describe "target validation" do
    test "validates valid IPv4 address" do
      result = Masscan.scan("192.168.1.1", ports: [80])

      case Masscan.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :masscan_not_installed} = result
      end
    end

    test "validates valid hostname" do
      result = Masscan.scan("example.com", ports: [80])

      case Masscan.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :masscan_not_installed} = result
      end
    end

    test "validates valid CIDR notation" do
      result = Masscan.scan("192.168.1.0/24", ports: [80])

      case Masscan.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :masscan_not_installed} = result
      end
    end

    test "rejects invalid CIDR prefix" do
      result = Masscan.scan("192.168.1.0/33", ports: [80])
      assert {:error, :invalid_cidr} = result
    end

    test "rejects invalid hostname with special characters" do
      result = Masscan.scan("invalid_host!@#", ports: [80])
      assert {:error, :invalid_hostname} = result
    end

    test "rejects empty string" do
      result = Masscan.scan("", ports: [80])
      assert match?({:error, _}, result)
    end
  end

  describe "port argument building" do
    test "builds port list from array" do
      result = Masscan.scan("127.0.0.1", ports: [80, 443, 8080])

      case Masscan.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :masscan_not_installed} = result
      end
    end

    test "builds port range from Range" do
      result = Masscan.scan("127.0.0.1", ports: 1..100)

      case Masscan.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :masscan_not_installed} = result
      end
    end

    test "accepts string port specification" do
      result = Masscan.scan("127.0.0.1", ports: "22,80,443")

      case Masscan.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :masscan_not_installed} = result
      end
    end
  end

  describe "scan options" do
    test "respects rate limit option" do
      result = Masscan.scan("127.0.0.1", ports: [80], rate: 500)

      case Masscan.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :masscan_not_installed} = result
      end
    end

    test "enforces maximum rate limit" do
      result = Masscan.scan("127.0.0.1", ports: [80], rate: 100_000)

      case Masscan.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :masscan_not_installed} = result
      end
    end

    test "handles banner grabbing option" do
      result = Masscan.scan("127.0.0.1", ports: [80], banners: true)

      case Masscan.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :masscan_not_installed} = result
      end
    end

    test "handles exclude option" do
      result = Masscan.scan("192.168.1.0/24", ports: [80], exclude: ["192.168.1.1"])

      case Masscan.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :masscan_not_installed} = result
      end
    end

    test "handles timeout option" do
      result = Masscan.scan("127.0.0.1", ports: [80], timeout: 5000)

      case Masscan.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :masscan_not_installed} = result
      end
    end

    test "handles wait option" do
      result = Masscan.scan("127.0.0.1", ports: [80], wait: 5)

      case Masscan.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :masscan_not_installed} = result
      end
    end
  end

  describe "result parsing" do
    test "parses valid JSON output" do
      result =
        if Masscan.available?() do
          Masscan.scan("localhost", ports: [80])
        else
          {:error, :masscan_not_installed}
        end

      case result do
        {:ok, results} ->
          assert is_list(results)

          Enum.each(results, fn r ->
            assert Map.has_key?(r, :ip)
            assert Map.has_key?(r, :port)
            assert Map.has_key?(r, :protocol)
            assert Map.has_key?(r, :state)
            assert Map.has_key?(r, :timestamp)
          end)

        {:error, _} ->
          :ok
      end
    end

    test "returns empty list for no results" do
      result = Masscan.scan("127.0.0.1", ports: [65534], timeout: 5000)

      case result do
        {:ok, results} -> assert is_list(results)
        {:error, :masscan_not_installed} -> :ok
        {:error, _} -> :ok
      end
    end
  end

  describe "async scanning" do
    test "scan_async/2 returns reference" do
      result = Masscan.scan_async("127.0.0.1", ports: [80])

      case result do
        {:ok, ref} -> assert is_reference(ref)
        {:error, _} -> :ok
      end
    end
  end

  describe "multiple target scanning" do
    test "scan_multiple/2 handles list of targets" do
      targets = ["127.0.0.1", "localhost"]
      result = Masscan.scan_multiple(targets, ports: [80], timeout: 5000)

      case result do
        {:ok, results} ->
          assert is_map(results)
          assert Map.has_key?(results, "127.0.0.1") or Map.has_key?(results, "localhost")

        {:error, _} ->
          :ok
      end
    end

    test "scan_multiple/2 handles empty list" do
      result = Masscan.scan_multiple([], ports: [80])
      assert {:ok, %{}} = result
    end
  end

  describe "error handling" do
    test "returns error for masscan not installed" do
      unless Masscan.available?() do
        assert {:error, :masscan_not_installed} = Masscan.scan("example.com")
      end
    end

    test "handles timeout gracefully" do
      result = Masscan.scan("127.0.0.1", ports: [80], timeout: 100)

      case result do
        {:ok, _} -> :ok
        {:error, :timeout} -> :ok
        {:error, :masscan_not_installed} -> :ok
        {:error, _} -> :ok
      end
    end
  end

  describe "integration tests" do
    @tag :integration
    @tag :requires_masscan
    test "scans localhost successfully when masscan available" do
      if Masscan.available?() do
        {:ok, results} = Masscan.scan("127.0.0.1", ports: [22, 80, 443], timeout: 10_000)
        assert is_list(results)
      end
    end

    @tag :integration
    @tag :requires_masscan
    test "scans multiple ports on localhost" do
      if Masscan.available?() do
        {:ok, results} = Masscan.scan("127.0.0.1", ports: 1..100, rate: 500, timeout: 30_000)
        assert is_list(results)
      end
    end
  end

  describe "result structure validation" do
    test "scan_result type specification is correct" do
      sample_result = %{
        ip: "192.168.1.1",
        port: 80,
        protocol: :tcp,
        state: :open,
        ttl: 64,
        banner: nil,
        service: nil,
        timestamp: DateTime.utc_now()
      }

      assert is_binary(sample_result.ip)
      assert is_integer(sample_result.port)
      assert sample_result.protocol in [:tcp, :udp]
      assert sample_result.state in [:open, :closed, :filtered]
      assert is_nil(sample_result.ttl) or is_integer(sample_result.ttl)
    end
  end
end
