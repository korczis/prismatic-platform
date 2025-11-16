defmodule PrismaticStorage.Telemetry.PrometheusExporterTest do
  use ExUnit.Case, async: false
  doctest PrismaticStorage.Telemetry.PrometheusExporter

  @moduletag :slow
  @moduletag :integration

  alias PrismaticStorage.Telemetry.PrometheusExporter

  describe "PrometheusExporter.export/1" do
    test "exports metrics in Prometheus text format" do
      metrics = PrometheusExporter.export()

      assert is_binary(metrics)
      assert String.contains?(metrics, "# HELP")
      assert String.contains?(metrics, "# TYPE")
      assert String.contains?(metrics, "prismatic_storage_")
    end

    test "exports metrics without help comments when requested" do
      metrics = PrometheusExporter.export(include_help: false)

      assert is_binary(metrics)
      refute String.contains?(metrics, "# HELP")
      refute String.contains?(metrics, "# TYPE")
      assert String.contains?(metrics, "prismatic_storage_")
    end

    test "includes custom timestamp when provided" do
      timestamp = 1_234_567_890
      metrics = PrometheusExporter.export(timestamp: timestamp)

      assert String.contains?(metrics, "1234567890")
    end
  end

  describe "PrometheusExporter.collect_all_metrics/0" do
    test "collects metrics from all sources" do
      metrics = PrometheusExporter.collect_all_metrics()

      assert is_map(metrics)
      assert Map.has_key?(metrics, :vm)
      assert Map.has_key?(metrics, :adapters)
      assert Map.has_key?(metrics, :operations)
      assert Map.has_key?(metrics, :latency)
      assert Map.has_key?(metrics, :health)
    end

    test "VM metrics include required fields" do
      metrics = PrometheusExporter.collect_all_metrics()
      vm_metrics = metrics.vm

      assert is_map(vm_metrics)
      assert Map.has_key?(vm_metrics, :memory_total)
      assert Map.has_key?(vm_metrics, :memory_processes)
      assert Map.has_key?(vm_metrics, :process_count)
      assert Map.has_key?(vm_metrics, :uptime)
    end

    test "adapter metrics are properly formatted" do
      metrics = PrometheusExporter.collect_all_metrics()
      adapter_metrics = metrics.adapters

      assert is_map(adapter_metrics)

      # Each adapter metric should be a tuple of {value, type, help}
      if map_size(adapter_metrics) > 0 do
        {{_metric_name, _label}, {value, type, help}} = Enum.at(adapter_metrics, 0)
        assert is_number(value)
        assert is_atom(type)
        assert is_binary(help)
      end
    end
  end

  describe "PrometheusExporter.content_type/0" do
    test "returns correct Prometheus content type" do
      content_type = PrometheusExporter.content_type()

      assert content_type == "text/plain; version=0.0.4; charset=utf-8"
    end
  end

  describe "PrometheusExporter.validate/1" do
    test "validates correct Prometheus format" do
      metrics = """
      # HELP test_metric Test metric help
      # TYPE test_metric gauge
      test_metric{label="value"} 123 1234567890
      """

      assert {:ok, ^metrics} = PrometheusExporter.validate(metrics)
    end

    test "rejects invalid format" do
      invalid_metrics = "invalid_metric_without_value"

      assert {:error, _reason} = PrometheusExporter.validate(invalid_metrics)
    end

    test "accepts metrics without help comments" do
      metrics = """
      test_metric 123 1234567890
      another_metric 456 1234567890
      """

      assert {:ok, ^metrics} = PrometheusExporter.validate(metrics)
    end
  end

  describe "PrometheusExporter metric formatting" do
    test "formats gauge metrics correctly" do
      metrics = PrometheusExporter.export()

      # Should contain gauge type declarations
      assert String.contains?(metrics, "# TYPE prismatic_storage_vm_memory_total gauge")
    end

    test "formats counter metrics correctly" do
      metrics = PrometheusExporter.export()

      # Should contain counter type declarations
      assert String.contains?(metrics, "# TYPE prismatic_storage_vm_uptime counter")
    end

    test "formats adapter metrics with labels" do
      metrics = PrometheusExporter.export()

      # Adapter metrics should include adapter labels
      lines = String.split(metrics, "\n", trim: true)

      adapter_lines =
        Enum.filter(lines, fn line ->
          String.contains?(line, "adapter=") and not String.starts_with?(line, "#")
        end)

      # Should have some adapter metrics with labels
      assert length(adapter_lines) > 0
    end

    test "all metric values are numeric" do
      metrics = PrometheusExporter.export(include_help: false)

      lines = String.split(metrics, "\n", trim: true)

      non_comment_lines = Enum.reject(lines, &String.starts_with?(&1, "#"))

      Enum.each(non_comment_lines, fn line ->
        if String.trim(line) != "" do
          parts = String.split(line, " ")
          # Should have at least metric_name, value, and timestamp
          assert length(parts) >= 2
          # Value should be numeric (second part, or second-to-last if labels present)
          value_part = Enum.at(parts, -2)
          assert String.match?(value_part, ~r/^-?\d+(\.\d+)?$/)
        end
      end)
    end
  end

  describe "PrometheusExporter integration" do
    test "exported metrics can be parsed by Prometheus format validator" do
      metrics = PrometheusExporter.export()

      # Validate basic structure
      lines = String.split(metrics, "\n", trim: true)

      # Should have multiple lines
      assert length(lines) > 10

      # Should have help comments
      help_lines = Enum.filter(lines, &String.starts_with?(&1, "# HELP"))
      assert length(help_lines) > 0

      # Should have type comments
      type_lines = Enum.filter(lines, &String.starts_with?(&1, "# TYPE"))
      assert length(type_lines) > 0

      # Should have metric lines
      metric_lines = Enum.reject(lines, &String.starts_with?(&1, "#"))
      assert length(metric_lines) > 0
    end

    test "metrics are consistent across multiple exports" do
      metrics1 = PrometheusExporter.export()
      metrics2 = PrometheusExporter.export()

      lines1 = String.split(metrics1, "\n", trim: true)
      lines2 = String.split(metrics2, "\n", trim: true)

      # Should have same number of lines (structure is consistent)
      assert length(lines1) == length(lines2)

      # Help and type lines should be identical
      help_type_lines1 = Enum.filter(lines1, &String.starts_with?(&1, "#"))
      help_type_lines2 = Enum.filter(lines2, &String.starts_with?(&1, "#"))

      assert help_type_lines1 == help_type_lines2
    end
  end

  describe "PrometheusExporter performance" do
    test "export completes in reasonable time" do
      start_time = System.monotonic_time(:millisecond)

      for _ <- 1..100 do
        PrometheusExporter.export()
      end

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Should complete 100 exports in less than 1 second
      assert duration < 1000
    end

    test "export does not consume excessive memory" do
      :erlang.garbage_collect()
      memory_before = :erlang.memory(:total)

      for _ <- 1..1000 do
        PrometheusExporter.export()
      end

      :erlang.garbage_collect()
      memory_after = :erlang.memory(:total)

      memory_increase = memory_after - memory_before

      # Should not use more than 10MB for 1000 exports
      assert memory_increase < 10_000_000
    end
  end
end
