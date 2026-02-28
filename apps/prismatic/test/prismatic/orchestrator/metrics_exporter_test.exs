defmodule Prismatic.Orchestrator.MetricsExporterTest do
  use ExUnit.Case, async: true

  alias Prismatic.Orchestrator.MetricsExporter

  describe "export_prometheus/0" do
    test "returns Prometheus-formatted text" do
      metrics_text = MetricsExporter.export_prometheus()

      assert is_binary(metrics_text)
      assert String.contains?(metrics_text, "# HELP")
      assert String.contains?(metrics_text, "# TYPE")
    end

    test "includes ExecutionPlanBuilder metrics" do
      metrics_text = MetricsExporter.export_prometheus()

      assert String.contains?(metrics_text, "prismatic_orchestrator_plan_builds_total")
      assert String.contains?(metrics_text, "prismatic_orchestrator_plan_build_duration_ms")
      assert String.contains?(metrics_text, "prismatic_orchestrator_plan_build_errors_total")
      assert String.contains?(metrics_text, "prismatic_orchestrator_plan_jobs_created_total")
    end

    test "includes DAGScheduler metrics" do
      metrics_text = MetricsExporter.export_prometheus()

      assert String.contains?(metrics_text, "prismatic_orchestrator_dag_executions_total")
      assert String.contains?(metrics_text, "prismatic_orchestrator_dag_execution_duration_ms")

      assert String.contains?(
               metrics_text,
               "prismatic_orchestrator_dag_jobs_executed_total"
             )

      assert String.contains?(
               metrics_text,
               "prismatic_orchestrator_dag_execution_errors_total"
             )

      assert String.contains?(metrics_text, "prismatic_orchestrator_dag_parallel_speedup")
    end

    test "includes health status metrics" do
      metrics_text = MetricsExporter.export_prometheus()

      assert String.contains?(metrics_text, "prismatic_orchestrator_health_status")
      assert String.contains?(metrics_text, "prismatic_orchestrator_component_health")
    end

    test "includes metric help text" do
      metrics_text = MetricsExporter.export_prometheus()

      assert String.contains?(metrics_text, "# HELP prismatic_orchestrator_plan_builds_total")
      assert String.contains?(metrics_text, "# HELP prismatic_orchestrator_dag_executions_total")
      assert String.contains?(metrics_text, "# HELP prismatic_orchestrator_health_status")
    end

    test "includes metric type declarations" do
      metrics_text = MetricsExporter.export_prometheus()

      assert String.contains?(
               metrics_text,
               "# TYPE prismatic_orchestrator_plan_builds_total counter"
             )

      assert String.contains?(metrics_text, "# TYPE prismatic_orchestrator_health_status gauge")

      assert String.contains?(
               metrics_text,
               "# TYPE prismatic_orchestrator_dag_parallel_speedup gauge"
             )
    end

    test "formats metric values correctly" do
      metrics_text = MetricsExporter.export_prometheus()

      # Check for numeric values (even if 0)
      assert metrics_text =~ ~r/prismatic_orchestrator_plan_builds_total \d+/
      assert metrics_text =~ ~r/prismatic_orchestrator_health_status \d+/
    end

    test "ends with newline" do
      metrics_text = MetricsExporter.export_prometheus()

      assert String.ends_with?(metrics_text, "\n")
    end
  end

  describe "export_json/0" do
    test "returns valid JSON string" do
      json_text = MetricsExporter.export_json()

      assert is_binary(json_text)
      assert {:ok, _data} = Jason.decode(json_text)
    end

    test "includes plan_builder metrics" do
      json_text = MetricsExporter.export_json()
      {:ok, data} = Jason.decode(json_text)

      assert Map.has_key?(data, "plan_builder")
      assert is_map(data["plan_builder"])
      assert Map.has_key?(data["plan_builder"], "builds_total")
      assert Map.has_key?(data["plan_builder"], "avg_duration_ms")
      assert Map.has_key?(data["plan_builder"], "errors_total")
      assert Map.has_key?(data["plan_builder"], "jobs_created_total")
    end

    test "includes dag_scheduler metrics" do
      json_text = MetricsExporter.export_json()
      {:ok, data} = Jason.decode(json_text)

      assert Map.has_key?(data, "dag_scheduler")
      assert is_map(data["dag_scheduler"])
      assert Map.has_key?(data["dag_scheduler"], "executions_total")
      assert Map.has_key?(data["dag_scheduler"], "avg_duration_ms")
      assert Map.has_key?(data["dag_scheduler"], "jobs_executed_total")
      assert Map.has_key?(data["dag_scheduler"], "errors_total")
      assert Map.has_key?(data["dag_scheduler"], "parallel_speedup")
    end

    test "includes health metrics" do
      json_text = MetricsExporter.export_json()
      {:ok, data} = Jason.decode(json_text)

      assert Map.has_key?(data, "health")
      assert is_map(data["health"])
      assert Map.has_key?(data["health"], "overall_status")
      assert Map.has_key?(data["health"], "components")
      assert Map.has_key?(data["health"], "summary")
    end

    test "includes timestamp" do
      json_text = MetricsExporter.export_json()
      {:ok, data} = Jason.decode(json_text)

      assert Map.has_key?(data, "timestamp")
      assert is_binary(data["timestamp"])

      # Should be valid ISO8601 timestamp
      assert {:ok, _dt, _offset} = DateTime.from_iso8601(data["timestamp"])
    end

    test "pretty prints JSON" do
      json_text = MetricsExporter.export_json()

      # Pretty-printed JSON has newlines and indentation
      assert String.contains?(json_text, "\n")
      assert String.contains?(json_text, "  ")
    end
  end

  describe "get_plan_builder_metrics/0" do
    test "returns map with expected keys" do
      metrics = MetricsExporter.get_plan_builder_metrics()

      assert is_map(metrics)
      assert Map.has_key?(metrics, :builds_total)
      assert Map.has_key?(metrics, :builds_by_type)
      assert Map.has_key?(metrics, :avg_duration_ms)
      assert Map.has_key?(metrics, :errors_total)
      assert Map.has_key?(metrics, :jobs_created_total)
    end

    test "returns numeric values" do
      metrics = MetricsExporter.get_plan_builder_metrics()

      assert is_integer(metrics.builds_total)
      assert is_map(metrics.builds_by_type)
      assert is_number(metrics.avg_duration_ms)
      assert is_integer(metrics.errors_total)
      assert is_integer(metrics.jobs_created_total)
    end

    test "builds_by_type is a map" do
      metrics = MetricsExporter.get_plan_builder_metrics()

      assert is_map(metrics.builds_by_type)

      # Values should be integers
      Enum.each(metrics.builds_by_type, fn {_key, value} ->
        assert is_integer(value)
      end)
    end
  end

  describe "get_dag_scheduler_metrics/0" do
    test "returns map with expected keys" do
      metrics = MetricsExporter.get_dag_scheduler_metrics()

      assert is_map(metrics)
      assert Map.has_key?(metrics, :executions_total)
      assert Map.has_key?(metrics, :avg_duration_ms)
      assert Map.has_key?(metrics, :jobs_executed_total)
      assert Map.has_key?(metrics, :errors_total)
      assert Map.has_key?(metrics, :parallel_speedup)
    end

    test "returns numeric values" do
      metrics = MetricsExporter.get_dag_scheduler_metrics()

      assert is_integer(metrics.executions_total)
      assert is_number(metrics.avg_duration_ms)
      assert is_integer(metrics.jobs_executed_total)
      assert is_integer(metrics.errors_total)
      assert is_number(metrics.parallel_speedup)
    end

    test "parallel_speedup is a positive float" do
      metrics = MetricsExporter.get_dag_scheduler_metrics()

      assert is_float(metrics.parallel_speedup)
      assert metrics.parallel_speedup > 0
    end
  end

  describe "get_health_metrics/0" do
    test "returns map with expected keys" do
      metrics = MetricsExporter.get_health_metrics()

      assert is_map(metrics)
      assert Map.has_key?(metrics, :overall_status)
      assert Map.has_key?(metrics, :components)
      assert Map.has_key?(metrics, :summary)
    end

    test "overall_status is numeric (0, 1, or 2)" do
      metrics = MetricsExporter.get_health_metrics()

      assert is_integer(metrics.overall_status)
      assert metrics.overall_status in [0, 1, 2]
    end

    test "components is a map of component health statuses" do
      metrics = MetricsExporter.get_health_metrics()

      assert is_map(metrics.components)

      Enum.each(metrics.components, fn {name, status} ->
        assert is_binary(name)
        assert is_integer(status)
        assert status in [0, 1, 2]
      end)
    end

    test "summary has component counts" do
      metrics = MetricsExporter.get_health_metrics()

      assert is_map(metrics.summary)

      if map_size(metrics.summary) > 0 do
        assert Map.has_key?(metrics.summary, :healthy)
        assert Map.has_key?(metrics.summary, :degraded)
        assert Map.has_key?(metrics.summary, :unhealthy)
        assert Map.has_key?(metrics.summary, :unavailable)
      end
    end
  end

  describe "Prometheus format compliance" do
    test "metric names use underscores not hyphens" do
      metrics_text = MetricsExporter.export_prometheus()

      # Metric names should not contain hyphens
      refute metrics_text =~ ~r/prismatic_orchestrator_[a-z]+-[a-z]+/
    end

    test "metric names start with namespace" do
      metrics_text = MetricsExporter.export_prometheus()

      # All metrics should start with prismatic_orchestrator_
      lines = String.split(metrics_text, "\n")

      metric_lines =
        Enum.filter(lines, fn line ->
          String.match?(line, ~r/^[a-z]/)
        end)

      Enum.each(metric_lines, fn line ->
        assert String.starts_with?(line, "prismatic_orchestrator_")
      end)
    end

    test "counter metrics have _total suffix" do
      metrics_text = MetricsExporter.export_prometheus()

      # Counter metrics should end with _total
      assert String.contains?(metrics_text, "plan_builds_total")
      assert String.contains?(metrics_text, "plan_build_errors_total")
      assert String.contains?(metrics_text, "dag_executions_total")
      assert String.contains?(metrics_text, "jobs_executed_total")
    end

    test "histogram metrics have appropriate suffix" do
      metrics_text = MetricsExporter.export_prometheus()

      # Duration metrics should have _ms suffix
      assert String.contains?(metrics_text, "plan_build_duration_ms")
      assert String.contains?(metrics_text, "dag_execution_duration_ms")
    end

    test "labels use valid format" do
      metrics_text = MetricsExporter.export_prometheus()

      # Labels should be in format: metric_name{label="value"}
      assert metrics_text =~ ~r/\{[a-z_]+="[^"]+"\}/
    end
  end

  describe "JSON format compliance" do
    test "JSON is valid and parseable" do
      json_text = MetricsExporter.export_json()

      assert {:ok, data} = Jason.decode(json_text)
      assert is_map(data)
    end

    test "JSON uses snake_case keys" do
      json_text = MetricsExporter.export_json()
      {:ok, data} = Jason.decode(json_text)

      keys = Map.keys(data)
      assert "plan_builder" in keys
      assert "dag_scheduler" in keys
      assert "health" in keys
      assert "timestamp" in keys
    end

    test "nested metrics use consistent naming" do
      json_text = MetricsExporter.export_json()
      {:ok, data} = Jason.decode(json_text)

      plan_keys = Map.keys(data["plan_builder"])
      assert "builds_total" in plan_keys
      assert "avg_duration_ms" in plan_keys
      assert "errors_total" in plan_keys
    end
  end
end
