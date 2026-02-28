defmodule PrismaticOsintNetwork.Tools.ScannerPropertyTest do
  @moduledoc """
  Property-based tests for the unified Scanner module.

  Uses StreamData for comprehensive input testing to ensure
  robustness against arbitrary inputs.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintNetwork.Tools.Scanner

  # Generator for valid domain-like strings
  defp domain_gen do
    gen all(
          label <- StreamData.string(:alphanumeric, min_length: 1, max_length: 10),
          tld <- StreamData.member_of(["com", "org", "net", "io", "dev"])
        ) do
      "#{label}.#{tld}"
    end
  end

  # Generator for valid IP-like strings
  defp ipv4_gen do
    gen all(
          a <- StreamData.integer(1..254),
          b <- StreamData.integer(0..255),
          c <- StreamData.integer(0..255),
          d <- StreamData.integer(1..254)
        ) do
      "#{a}.#{b}.#{c}.#{d}"
    end
  end

  # Generator for tool names
  defp tool_gen do
    StreamData.member_of([:nmap, :masscan, :dig, :whois, :traceroute, :http_probe])
  end

  @tag :property
  property "scan/2 never crashes on valid targets" do
    check all(
            target <- StreamData.one_of([domain_gen(), ipv4_gen()]),
            tools <- StreamData.list_of(tool_gen(), max_length: 3)
          ) do
      result = Scanner.scan(target, tools: tools, timeout: 100)

      # Should always return a tuple
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  @tag :property
  property "scan/2 result structure is consistent" do
    check all(target <- domain_gen()) do
      case Scanner.scan(target, tools: [:http_probe], timeout: 100) do
        {:ok, result} ->
          # Verify all required fields exist
          assert is_map(result)
          assert Map.has_key?(result, :target)
          assert Map.has_key?(result, :scan_type)
          assert Map.has_key?(result, :started_at)
          assert Map.has_key?(result, :completed_at)
          assert Map.has_key?(result, :duration_ms)
          assert Map.has_key?(result, :results)
          assert Map.has_key?(result, :errors)
          assert Map.has_key?(result, :metadata)

          # Verify types
          assert is_binary(result.target)
          assert is_atom(result.scan_type)
          assert %DateTime{} = result.started_at
          assert %DateTime{} = result.completed_at
          assert is_integer(result.duration_ms)
          assert is_map(result.results)
          assert is_list(result.errors)
          assert is_map(result.metadata)

        {:error, _} ->
          # Errors are acceptable for generated targets
          true
      end
    end
  end

  @tag :property
  property "validate_target/1 handles arbitrary strings" do
    check all(target <- StreamData.binary()) do
      result = Scanner.validate_target(target)

      # Should return :ok or {:error, reason}
      assert result == :ok or match?({:error, _}, result)
    end
  end

  @tag :property
  property "validate_target/1 handles arbitrary terms" do
    check all(target <- StreamData.term()) do
      result = Scanner.validate_target(target)

      # Should never crash
      assert result == :ok or match?({:error, _}, result)
    end
  end

  @tag :property
  property "tool_status/1 handles arbitrary atoms" do
    check all(tool <- StreamData.atom(:alphanumeric)) do
      result = Scanner.tool_status(tool)

      # Should return {:ok, status} or {:error, :unknown_tool}
      assert match?({:ok, _}, result) or result == {:error, :unknown_tool}
    end
  end

  @tag :property
  property "available_tools/0 always returns complete map" do
    check all(_ <- StreamData.constant(nil)) do
      tools = Scanner.available_tools()

      # Should always have all tools
      required_tools = [:nmap, :masscan, :dig, :whois, :traceroute, :http_probe]

      for tool <- required_tools do
        assert Map.has_key?(tools, tool)
        assert is_boolean(tools[tool])
      end
    end
  end

  @tag :property
  property "http_probe/1 handles arbitrary targets" do
    check all(target <- StreamData.binary(min_length: 1)) do
      result = Scanner.http_probe(target, timeout: 50, ports: [80])

      # Should return structured result or error
      case result do
        {:ok, r} ->
          assert is_map(r)
          assert r.tool == :http_probe

        {:error, _} ->
          true
      end
    end
  end

  @tag :property
  property "generate_report/1 handles arbitrary scan results" do
    check all(
            target <- domain_gen(),
            duration <- StreamData.positive_integer()
          ) do
      scan_result = %{
        target: target,
        scan_type: :unified,
        started_at: DateTime.utc_now(),
        completed_at: DateTime.utc_now(),
        duration_ms: duration,
        results: %{},
        errors: [],
        metadata: %{
          tools_requested: [],
          tools_run: [],
          tools_skipped: [],
          options: []
        }
      }

      report = Scanner.generate_report(scan_result)

      # Should always return a string
      assert is_binary(report)
      # Should contain the target
      assert String.contains?(report, target)
    end
  end

  @tag :property
  property "scan duration is non-negative" do
    check all(target <- domain_gen()) do
      case Scanner.scan(target, tools: [:http_probe], timeout: 100) do
        {:ok, result} ->
          assert result.duration_ms >= 0

        {:error, _} ->
          true
      end
    end
  end

  @tag :property
  property "scan completed_at >= started_at" do
    check all(target <- domain_gen()) do
      case Scanner.scan(target, tools: [:http_probe], timeout: 100) do
        {:ok, result} ->
          comparison = DateTime.compare(result.completed_at, result.started_at)
          assert comparison in [:eq, :gt]

        {:error, _} ->
          true
      end
    end
  end
end
