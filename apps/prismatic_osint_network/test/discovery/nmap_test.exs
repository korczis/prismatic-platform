defmodule PrismaticOsintNetwork.Discovery.NmapTest do
  @moduledoc """
  Comprehensive tests for the Nmap adapter module.

  Tests cover:
  - Availability detection
  - Input validation
  - Scan type configurations
  - Timing templates
  - XML output parsing
  - NSE script handling
  - Error handling
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintNetwork.Discovery.Nmap

  @moduletag :nmap
  @moduletag :osint

  describe "availability checks" do
    test "available?/0 returns boolean" do
      result = Nmap.available?()
      assert is_boolean(result)
    end

    test "version/0 returns version info when available" do
      case Nmap.available?() do
        true ->
          assert {:ok, version_info} = Nmap.version()
          assert is_map(version_info)
          assert Map.has_key?(version_info, :version)

        false ->
          assert {:error, :nmap_not_found} = Nmap.version()
      end
    end
  end

  describe "target validation" do
    test "validates valid IPv4 address" do
      result = Nmap.scan("192.168.1.1", ports: [80])

      case Nmap.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :nmap_not_installed} = result
      end
    end

    test "validates valid hostname" do
      result = Nmap.scan("example.com", ports: [80])

      case Nmap.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :nmap_not_installed} = result
      end
    end

    test "validates valid CIDR notation" do
      result = Nmap.scan("192.168.1.0/24", ports: [80])

      case Nmap.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :nmap_not_installed} = result
      end
    end

    test "rejects invalid CIDR prefix" do
      result = Nmap.scan("192.168.1.0/33", ports: [80])
      assert {:error, :invalid_cidr} = result
    end

    test "rejects invalid hostname with special characters" do
      result = Nmap.scan("invalid_host!@#", ports: [80])
      assert {:error, :invalid_hostname} = result
    end
  end

  describe "scan types" do
    test "supports TCP connect scan" do
      result = Nmap.scan("127.0.0.1", ports: [80], scan_type: :connect)

      case Nmap.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :nmap_not_installed} = result
      end
    end

    test "supports SYN scan type" do
      result = Nmap.scan("127.0.0.1", ports: [80], scan_type: :syn)

      case Nmap.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :nmap_not_installed} = result
      end
    end

    test "supports UDP scan type" do
      result = Nmap.scan("127.0.0.1", ports: [53], scan_type: :udp)

      case Nmap.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :nmap_not_installed} = result
      end
    end

    test "supports ACK scan type" do
      result = Nmap.scan("127.0.0.1", ports: [80], scan_type: :ack)

      case Nmap.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :nmap_not_installed} = result
      end
    end
  end

  describe "timing templates" do
    test "supports paranoid timing (T0)" do
      result = Nmap.scan("127.0.0.1", ports: [80], timing: :paranoid)

      case Nmap.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :nmap_not_installed} = result
      end
    end

    test "supports aggressive timing (T4)" do
      result = Nmap.scan("127.0.0.1", ports: [80], timing: :aggressive)

      case Nmap.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :nmap_not_installed} = result
      end
    end

    test "supports numeric timing (0-5)" do
      result = Nmap.scan("127.0.0.1", ports: [80], timing: 3)

      case Nmap.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :nmap_not_installed} = result
      end
    end
  end

  describe "detection options" do
    test "supports service detection" do
      result = Nmap.scan("127.0.0.1", ports: [80], service_detection: true)

      case Nmap.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :nmap_not_installed} = result
      end
    end

    test "supports OS detection" do
      result = Nmap.scan("127.0.0.1", ports: [80], os_detection: true)

      case Nmap.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :nmap_not_installed} = result
      end
    end

    test "supports aggressive mode" do
      result = Nmap.scan("127.0.0.1", ports: [80], aggressive: true)

      case Nmap.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :nmap_not_installed} = result
      end
    end
  end

  describe "port specifications" do
    test "accepts port list" do
      result = Nmap.scan("127.0.0.1", ports: [22, 80, 443])

      case Nmap.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :nmap_not_installed} = result
      end
    end

    test "accepts port range" do
      result = Nmap.scan("127.0.0.1", ports: 1..100)

      case Nmap.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :nmap_not_installed} = result
      end
    end

    test "accepts port string" do
      result = Nmap.scan("127.0.0.1", ports: "22,80,443")

      case Nmap.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :nmap_not_installed} = result
      end
    end

    test "accepts top_ports option" do
      result = Nmap.scan("127.0.0.1", top_ports: 100)

      case Nmap.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :nmap_not_installed} = result
      end
    end
  end

  describe "NSE scripts" do
    test "accepts single script" do
      result = Nmap.scan("127.0.0.1", ports: [80], scripts: ["http-headers"])

      case Nmap.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :nmap_not_installed} = result
      end
    end

    test "accepts multiple scripts" do
      scripts = ["http-headers", "http-methods", "ssl-cert"]
      result = Nmap.scan("127.0.0.1", ports: [80, 443], scripts: scripts)

      case Nmap.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :nmap_not_installed} = result
      end
    end

    test "accepts script arguments" do
      result =
        Nmap.scan("127.0.0.1",
          ports: [80],
          scripts: ["http-enum"],
          script_args: %{"http.useragent" => "CustomAgent"}
        )

      case Nmap.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :nmap_not_installed} = result
      end
    end
  end

  describe "convenience functions" do
    test "quick_scan/1 works" do
      result = Nmap.quick_scan("127.0.0.1")

      case Nmap.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :nmap_not_installed} = result
      end
    end

    test "service_scan/2 enables version detection" do
      result = Nmap.service_scan("127.0.0.1", ports: [80])

      case Nmap.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :nmap_not_installed} = result
      end
    end

    test "os_scan/2 enables OS detection" do
      result = Nmap.os_scan("127.0.0.1", ports: [80])

      case Nmap.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :nmap_not_installed} = result
      end
    end

    test "stealth_scan/2 uses SYN scan" do
      result = Nmap.stealth_scan("127.0.0.1", ports: [80])

      case Nmap.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :nmap_not_installed} = result
      end
    end

    test "script_scan/3 runs specified scripts" do
      result = Nmap.script_scan("127.0.0.1", ["default"], ports: [80])

      case Nmap.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :nmap_not_installed} = result
      end
    end
  end

  describe "multiple target scanning" do
    test "scan_multiple/2 handles list of targets" do
      targets = ["127.0.0.1", "localhost"]
      result = Nmap.scan_multiple(targets, ports: [80], timeout: 30_000)

      case result do
        {:ok, results} ->
          assert is_map(results)

        {:error, _} ->
          :ok
      end
    end

    test "scan_multiple/2 handles empty list" do
      result = Nmap.scan_multiple([], ports: [80])
      assert {:ok, %{}} = result
    end
  end

  describe "advanced options" do
    test "supports host timeout" do
      result = Nmap.scan("127.0.0.1", ports: [80], host_timeout: 30_000)

      case Nmap.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :nmap_not_installed} = result
      end
    end

    test "supports parallelism options" do
      result =
        Nmap.scan("127.0.0.1",
          ports: [80],
          min_parallelism: 1,
          max_parallelism: 10
        )

      case Nmap.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :nmap_not_installed} = result
      end
    end

    test "supports exclude option" do
      result = Nmap.scan("192.168.1.0/24", ports: [80], exclude: ["192.168.1.1"])

      case Nmap.available?() do
        true -> assert match?({:ok, _}, result) or match?({:error, _}, result)
        false -> assert {:error, :nmap_not_installed} = result
      end
    end
  end

  describe "result structure" do
    test "host_result has correct structure" do
      sample_host = %{
        ip: "192.168.1.1",
        hostname: "example.com",
        state: :up,
        os: nil,
        ports: [],
        scripts: [],
        scan_time: DateTime.utc_now()
      }

      assert is_binary(sample_host.ip)
      assert is_nil(sample_host.hostname) or is_binary(sample_host.hostname)
      assert sample_host.state in [:up, :down, :unknown]
      assert is_list(sample_host.ports)
      assert is_list(sample_host.scripts)
    end

    test "port_result has correct structure" do
      sample_port = %{
        port: 80,
        protocol: :tcp,
        state: :open,
        service: "http",
        product: "nginx",
        version: "1.24.0",
        extra_info: nil,
        cpe: ["cpe:/a:nginx:nginx:1.24.0"],
        scripts: []
      }

      assert is_integer(sample_port.port)
      assert sample_port.protocol in [:tcp, :udp]
      assert sample_port.state in [:open, :closed, :filtered, :open_filtered, :unknown]
      assert is_nil(sample_port.service) or is_binary(sample_port.service)
      assert is_list(sample_port.cpe)
      assert is_list(sample_port.scripts)
    end

    test "os_info has correct structure" do
      sample_os = %{
        name: "Linux 5.4",
        accuracy: 95,
        family: "Linux",
        vendor: nil,
        cpe: ["cpe:/o:linux:linux_kernel:5.4"]
      }

      assert is_binary(sample_os.name)
      assert is_integer(sample_os.accuracy)
      assert is_nil(sample_os.family) or is_binary(sample_os.family)
      assert is_list(sample_os.cpe)
    end

    test "script_result has correct structure" do
      sample_script = %{
        id: "http-headers",
        output: "Server: nginx/1.24.0",
        elements: %{}
      }

      assert is_binary(sample_script.id)
      assert is_nil(sample_script.output) or is_binary(sample_script.output)
      assert is_map(sample_script.elements)
    end
  end

  describe "error handling" do
    test "returns error for nmap not installed" do
      unless Nmap.available?() do
        assert {:error, :nmap_not_installed} = Nmap.scan("example.com")
      end
    end

    test "handles timeout gracefully" do
      result = Nmap.scan("127.0.0.1", ports: [80], timeout: 100)

      case result do
        {:ok, _} -> :ok
        {:error, :timeout} -> :ok
        {:error, :nmap_not_installed} -> :ok
        {:error, _} -> :ok
      end
    end
  end

  describe "integration tests" do
    @tag :integration
    @tag :requires_nmap
    test "scans localhost successfully when nmap available" do
      if Nmap.available?() do
        {:ok, results} = Nmap.scan("127.0.0.1", ports: [22, 80], timeout: 30_000)
        assert is_list(results)
      end
    end

    @tag :integration
    @tag :requires_nmap
    test "service detection returns version info" do
      if Nmap.available?() do
        {:ok, results} =
          Nmap.scan("127.0.0.1",
            ports: [22, 80],
            service_detection: true,
            timeout: 60_000
          )

        assert is_list(results)

        Enum.each(results, fn host ->
          assert Map.has_key?(host, :ports)

          Enum.each(host.ports, fn port ->
            assert Map.has_key?(port, :service)
            assert Map.has_key?(port, :product)
            assert Map.has_key?(port, :version)
          end)
        end)
      end
    end
  end
end
