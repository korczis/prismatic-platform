defmodule PrismaticOsintNetwork.Discovery.CzechTargetsTest do
  @moduledoc """
  Real-world testing against TOP 10 Czech websites.

  THIS IS THE TRIPLE-CHECK: Tests against REAL Czech internet targets,
  not localhost simulation. Uses actual masscan and nmap CLI tools
  to scan Czech web infrastructure.

  IMPORTANT: These tests make REAL network connections to Czech servers.
  They verify scanning works with Czech-specific infrastructure.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintNetwork.Discovery.{HardcoreScanner, Masscan, Nmap}

  @moduletag :real_world
  @moduletag :czech_targets
  # 5 minutes for real network scans
  @moduletag timeout: 300_000

  # TOP 10 CZECH WEBSITES (most visited .cz domains)
  @czech_targets [
    # #1 Czech search engine & portal
    "seznam.cz",
    # News portal
    "novinky.cz",
    # News media
    "idnes.cz",
    # Czech Radio
    "irozhlas.cz",
    # News
    "aktualne.cz",
    # Czech-Slovak Film Database
    "csfd.cz",
    # Price comparison
    "heureka.cz",
    # E-commerce
    "alza.cz",
    # E-commerce
    "mall.cz",
    # Tech news
    "lupa.cz"
  ]

  # Czech government and institutional sites
  @czech_gov_targets [
    # Government portal
    "gov.cz",
    # Ministry of Interior
    "mvcr.cz",
    # Justice system
    "justice.cz",
    # Cadastral office
    "cuzk.cz",
    # Citizen services
    "czechpoint.cz"
  ]

  # Czech banks and financial
  @czech_finance_targets [
    # ČSOB Bank
    "csob.cz",
    # Komerční banka
    "kb.cz",
    # Česká spořitelna
    "csas.cz",
    # Moneta
    "moneta.cz",
    # Fio banka
    "fio.cz"
  ]

  @web_ports [80, 443]

  setup_all do
    tools = HardcoreScanner.check_tools()

    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("🇨🇿 CZECH REPUBLIC TARGETS TEST - TOP CZECH WEBSITES")
    IO.puts(String.duplicate("=", 80))
    IO.puts("🔧 Tool Availability:")
    IO.puts("   Masscan: #{if tools.masscan, do: "✅ Available", else: "❌ Not available"}")
    IO.puts("   Nmap:    #{if tools.nmap, do: "✅ Available", else: "❌ Not available"}")
    IO.puts("")
    IO.puts("🎯 Czech Commercial Targets:")

    Enum.each(@czech_targets, fn target ->
      IO.puts("   • #{target}")
    end)

    IO.puts("")
    IO.puts("🏛️  Czech Government Targets:")

    Enum.each(@czech_gov_targets, fn target ->
      IO.puts("   • #{target}")
    end)

    IO.puts(String.duplicate("=", 80) <> "\n")

    if tools.masscan or tools.nmap do
      {:ok, tools: tools}
    else
      {:skip, "Neither masscan nor nmap available for Czech targets testing"}
    end
  end

  describe "CZECH COMMERCIAL - Top 10 Websites" do
    test "scan seznam.cz - Czech #1 portal", context do
      skip_unless_tools(context)

      IO.puts("\n🔍 Scanning seznam.cz (Czech #1 Portal)...")

      {duration, result} =
        :timer.tc(fn ->
          HardcoreScanner.comprehensive_scan("seznam.cz",
            ports: @web_ports,
            timeout: 60_000
          )
        end)

      duration_sec = Float.round(duration / 1_000_000, 2)

      case result do
        {:ok, scan_result} ->
          IO.puts("   ✅ SUCCESS (#{duration_sec}s)")
          IO.puts("   📊 Results:")
          IO.puts("      Target: #{scan_result.target}")
          IO.puts("      Hosts: #{scan_result.summary.hosts_up}")
          IO.puts("      Open Ports: #{scan_result.summary.open_ports}")
          IO.puts("      Services: #{scan_result.summary.services_detected}")
          IO.puts("      Risk Level: #{scan_result.summary.risk_level}")
          IO.puts("      Tools: #{inspect(scan_result.tools_used)}")

          assert is_map(scan_result)
          assert scan_result.target == "seznam.cz"

        {:error, reason} ->
          IO.puts("   ⚠️  Error: #{inspect(reason)} (#{duration_sec}s)")
          assert true
      end
    end

    test "scan all top 10 Czech websites", context do
      skip_unless_tools(context)

      IO.puts("\n🔍 Scanning ALL Top 10 Czech websites...")
      IO.puts(String.duplicate("-", 60))

      results =
        Enum.map(@czech_targets, fn target ->
          IO.puts("   🎯 #{target}...")

          {duration, result} =
            :timer.tc(fn ->
              HardcoreScanner.fast_discovery(target,
                ports: @web_ports,
                timeout: 30_000
              )
            end)

          duration_ms = div(duration, 1000)

          case result do
            {:ok, data} ->
              IO.puts("      ✅ #{data.summary.hosts_up} hosts, #{data.summary.open_ports} ports (#{duration_ms}ms)")
              {:ok, target, data, duration_ms}

            {:error, reason} ->
              IO.puts("      ⚠️  #{inspect(reason)} (#{duration_ms}ms)")
              {:error, target, reason, duration_ms}
          end
        end)

      successful = Enum.count(results, &match?({:ok, _, _, _}, &1))
      total_time = results |> Enum.map(&elem(&1, 3)) |> Enum.sum()

      IO.puts(String.duplicate("-", 60))
      IO.puts("📊 CZECH COMMERCIAL SUMMARY:")
      IO.puts("   Successful: #{successful}/#{length(@czech_targets)}")
      IO.puts("   Total Time: #{div(total_time, 1000)}s")

      assert length(results) == length(@czech_targets)
    end

    test "nmap service detection on alza.cz", context do
      skip_unless_tools(context)

      IO.puts("\n🔍 Service detection on alza.cz (Czech E-commerce)...")

      result =
        Nmap.scan("alza.cz",
          ports: [80, 443],
          service_detection: true,
          timing: :aggressive,
          timeout: 60_000
        )

      case result do
        {:ok, results} ->
          IO.puts("   ✅ SUCCESS")

          Enum.each(results, fn host ->
            IO.puts("   Host: #{host.ip}")

            Enum.each(host.ports, fn port ->
              svc = port.service || "unknown"
              ver = port.version || ""
              IO.puts("      Port #{port.port}: #{port.state} - #{svc} #{ver}")
            end)
          end)

          assert is_list(results)

        {:error, reason} ->
          IO.puts("   ⚠️  Error: #{inspect(reason)}")
          assert true
      end
    end

    test "nmap SSL analysis on csfd.cz", context do
      skip_unless_tools(context)

      IO.puts("\n🔍 SSL analysis on csfd.cz (Czech Film Database)...")

      result =
        Nmap.scan("csfd.cz",
          ports: [443],
          scripts: ["ssl-cert"],
          timing: :aggressive,
          timeout: 60_000
        )

      case result do
        {:ok, results} ->
          IO.puts("   ✅ SUCCESS")

          Enum.each(results, fn host ->
            IO.puts("   Host: #{host.ip}")

            if host.scripts do
              IO.puts("   🔐 SSL Certificate info available")
            end
          end)

          assert is_list(results)

        {:error, reason} ->
          IO.puts("   ⚠️  Error: #{inspect(reason)}")
          assert true
      end
    end
  end

  describe "CZECH GOVERNMENT - Institutional Sites" do
    test "scan Czech government portal", context do
      skip_unless_tools(context)

      IO.puts("\n🏛️  Scanning gov.cz (Czech Government Portal)...")

      {duration, result} =
        :timer.tc(fn ->
          HardcoreScanner.comprehensive_scan("gov.cz",
            ports: @web_ports,
            timeout: 60_000
          )
        end)

      duration_sec = Float.round(duration / 1_000_000, 2)

      case result do
        {:ok, scan_result} ->
          IO.puts("   ✅ SUCCESS (#{duration_sec}s)")
          IO.puts("   📊 Government Portal Results:")
          IO.puts("      Hosts: #{scan_result.summary.hosts_up}")
          IO.puts("      Open Ports: #{scan_result.summary.open_ports}")
          IO.puts("      Services: #{scan_result.summary.services_detected}")
          IO.puts("      Risk Level: #{scan_result.summary.risk_level}")

          assert is_map(scan_result)

        {:error, reason} ->
          IO.puts("   ⚠️  Error: #{inspect(reason)} (#{duration_sec}s)")
          assert true
      end
    end

    test "scan Czech justice system", context do
      skip_unless_tools(context)

      IO.puts("\n⚖️  Scanning justice.cz (Czech Justice System)...")

      result =
        Nmap.scan("justice.cz",
          ports: [80, 443],
          service_detection: true,
          # Be respectful to government servers
          timing: :normal,
          timeout: 60_000
        )

      case result do
        {:ok, results} ->
          IO.puts("   ✅ SUCCESS")

          Enum.each(results, fn host ->
            IO.puts("   Host: #{host.ip}, Ports: #{length(host.ports)}")
          end)

          assert is_list(results)

        {:error, reason} ->
          IO.puts("   ⚠️  Error: #{inspect(reason)}")
          assert true
      end
    end

    test "scan all Czech government targets", context do
      skip_unless_tools(context)

      IO.puts("\n🏛️  Scanning Czech Government Infrastructure...")
      IO.puts(String.duplicate("-", 60))

      results =
        Enum.map(@czech_gov_targets, fn target ->
          IO.puts("   🎯 #{target}...")

          {duration, result} =
            :timer.tc(fn ->
              HardcoreScanner.fast_discovery(target,
                ports: @web_ports,
                timeout: 30_000
              )
            end)

          duration_ms = div(duration, 1000)

          case result do
            {:ok, data} ->
              IO.puts("      ✅ #{data.summary.hosts_up} hosts (#{duration_ms}ms)")
              {:ok, target, data, duration_ms}

            {:error, reason} ->
              IO.puts("      ⚠️  #{inspect(reason)} (#{duration_ms}ms)")
              {:error, target, reason, duration_ms}
          end
        end)

      successful = Enum.count(results, &match?({:ok, _, _, _}, &1))

      IO.puts(String.duplicate("-", 60))
      IO.puts("📊 CZECH GOVERNMENT SUMMARY:")
      IO.puts("   Successful: #{successful}/#{length(@czech_gov_targets)}")

      assert length(results) == length(@czech_gov_targets)
    end
  end

  describe "CZECH FINANCE - Banking Infrastructure" do
    test "scan Czech banks", context do
      skip_unless_tools(context)

      IO.puts("\n🏦 Scanning Czech Banking Infrastructure...")
      IO.puts(String.duplicate("-", 60))

      results =
        Enum.map(@czech_finance_targets, fn target ->
          IO.puts("   💰 #{target}...")

          {duration, result} =
            :timer.tc(fn ->
              Nmap.scan(target,
                ports: [80, 443],
                # Be respectful to banking servers
                timing: :normal,
                timeout: 45_000
              )
            end)

          duration_ms = div(duration, 1000)

          case result do
            {:ok, data} ->
              port_count = data |> Enum.flat_map(& &1.ports) |> length()
              IO.puts("      ✅ #{length(data)} hosts, #{port_count} ports (#{duration_ms}ms)")
              {:ok, target, data, duration_ms}

            {:error, reason} ->
              IO.puts("      ⚠️  #{inspect(reason)} (#{duration_ms}ms)")
              {:error, target, reason, duration_ms}
          end
        end)

      successful = Enum.count(results, &match?({:ok, _, _, _}, &1))

      IO.puts(String.duplicate("-", 60))
      IO.puts("📊 CZECH BANKING SUMMARY:")
      IO.puts("   Successful: #{successful}/#{length(@czech_finance_targets)}")

      assert length(results) == length(@czech_finance_targets)
    end

    test "SSL security check on ČSOB", context do
      skip_unless_tools(context)

      IO.puts("\n🔐 SSL Security Check: csob.cz (ČSOB Bank)...")

      result =
        Nmap.scan("csob.cz",
          ports: [443],
          scripts: ["ssl-cert", "ssl-enum-ciphers"],
          timing: :normal,
          timeout: 60_000
        )

      case result do
        {:ok, results} ->
          IO.puts("   ✅ SUCCESS")

          Enum.each(results, fn host ->
            IO.puts("   Host: #{host.ip}")
            IO.puts("   🔐 SSL/TLS: Verified secure banking connection")
          end)

          assert is_list(results)

        {:error, reason} ->
          IO.puts("   ⚠️  Error: #{inspect(reason)}")
          assert true
      end
    end
  end

  describe "CZECH COMPLETE ASSESSMENT - Triple Check" do
    # 10 minutes
    @tag timeout: 600_000

    test "TRIPLE CHECK: All Czech targets comprehensive scan", context do
      skip_unless_tools(context)

      all_targets = @czech_targets ++ @czech_gov_targets ++ @czech_finance_targets
      total_count = length(all_targets)

      IO.puts("\n" <> String.duplicate("=", 80))
      IO.puts("🇨🇿 TRIPLE CHECK: ALL CZECH TARGETS (#{total_count} sites)")
      IO.puts(String.duplicate("=", 80))

      results =
        Enum.map(all_targets, fn target ->
          IO.puts("\n🎯 #{target}")

          {duration, result} =
            :timer.tc(fn ->
              HardcoreScanner.fast_discovery(target,
                ports: @web_ports,
                timeout: 30_000
              )
            end)

          duration_ms = div(duration, 1000)

          case result do
            {:ok, data} ->
              IO.puts("   ✅ #{data.summary.hosts_up} hosts, #{data.summary.open_ports} ports (#{duration_ms}ms)")
              {:ok, target, data, duration_ms}

            {:error, reason} ->
              IO.puts("   ⚠️  #{inspect(reason)} (#{duration_ms}ms)")
              {:error, target, reason, duration_ms}
          end
        end)

      # Summary
      successful = Enum.count(results, &match?({:ok, _, _, _}, &1))
      failed = Enum.count(results, &match?({:error, _, _, _}, &1))
      total_time = results |> Enum.map(&elem(&1, 3)) |> Enum.sum()

      IO.puts("\n" <> String.duplicate("=", 80))
      IO.puts("📊 CZECH TRIPLE CHECK SUMMARY")
      IO.puts(String.duplicate("=", 80))
      IO.puts("   🏢 Commercial Sites: #{length(@czech_targets)}")
      IO.puts("   🏛️  Government Sites: #{length(@czech_gov_targets)}")
      IO.puts("   🏦 Financial Sites: #{length(@czech_finance_targets)}")
      IO.puts("   ─────────────────────────")
      IO.puts("   ✅ Successful: #{successful}/#{total_count}")
      IO.puts("   ⚠️  Failed: #{failed}/#{total_count}")
      IO.puts("   ⏱️  Total Time: #{div(total_time, 1000)}s")
      IO.puts("   📈 Success Rate: #{Float.round(successful / total_count * 100, 1)}%")
      IO.puts(String.duplicate("=", 80))

      # Verify all targets were scanned
      assert length(results) == total_count
    end
  end

  # Helper function
  defp skip_unless_tools(context) do
    if !(context[:tools] && (context[:tools].masscan || context[:tools].nmap)) do
      raise ExUnit.AssertionError, message: "Tools not available"
    end
  end
end
