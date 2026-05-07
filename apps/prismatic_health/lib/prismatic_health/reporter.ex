defmodule PrismaticHealth.Reporter do
  @moduledoc """
  Health report formatting and output generation.

  Provides multiple output formats for health check results:
  - Human-readable text reports
  - JSON for API consumption
  - Structured logs for monitoring
  - Prometheus metrics format
  - HTML dashboards

  ## Features
  - Environment-specific formatting
  - Configurable detail levels
  - Internationalization support
  - Custom templates and themes
  - Export capabilities
  """


  @type report_format :: :text | :json | :html | :prometheus | :csv
  @type detail_level :: :summary | :detailed | :debug
  @type health_data :: map()
  @type report_options :: keyword()

  ## Public API

  @doc """
  Generate a health report in the specified format.

  ## Examples

      iex> Reporter.generate({:ok, :healthy, data}, :text)
      "✅ System Health: HEALTHY\\n15 checks passed, 0 failed"

      iex> Reporter.generate({:ok, :degraded, data}, :json)
      %{"status" => "degraded", "checks" => [...], "summary" => {...}}
  """
  @spec generate(PrismaticHealth.check_result(), report_format(), report_options()) :: String.t() | map()
  def generate(health_result, format \\ :text, opts \\ [])

  def generate({:ok, status, data}, format, opts) do
    detail_level = Keyword.get(opts, :detail_level, :summary)
    timestamp = Keyword.get(opts, :timestamp, DateTime.utc_now())

    report_data = %{
      status: status,
      data: data,
      timestamp: timestamp,
      detail_level: detail_level,
      node: Node.self(),
      system_info: get_system_info(opts)
    }

    case format do
      :text -> generate_text_report(report_data, opts)
      :json -> generate_json_report(report_data, opts)
      :html -> generate_html_report(report_data, opts)
      :prometheus -> generate_prometheus_report(report_data, opts)
      :csv -> generate_csv_report(report_data, opts)
      _ -> generate_text_report(report_data, opts)
    end
  end

  def generate({:error, reason}, format, opts) do
    error_data = %{
      status: :error,
      error: reason,
      timestamp: Keyword.get(opts, :timestamp, DateTime.utc_now()),
      node: Node.self()
    }

    case format do
      :text -> generate_error_text(error_data, opts)
      :json -> generate_error_json(error_data, opts)
      :html -> generate_error_html(error_data, opts)
      _ -> generate_error_text(error_data, opts)
    end
  end

  @doc """
  Generate a system status dashboard.
  """
  @spec dashboard(health_data(), keyword()) :: String.t()
  def dashboard(health_data, opts \\ []) do
    format = Keyword.get(opts, :format, :html)
    theme = Keyword.get(opts, :theme, :dark)

    dashboard_data = %{
      health: health_data,
      system: get_extended_system_info(),
      telemetry: get_telemetry_summary(),
      timestamp: DateTime.utc_now(),
      theme: theme
    }

    case format do
      :html -> generate_html_dashboard(dashboard_data, opts)
      :text -> generate_text_dashboard(dashboard_data, opts)
      _ -> generate_html_dashboard(dashboard_data, opts)
    end
  end

  @doc """
  Export health data to file.
  """
  @spec export(PrismaticHealth.check_result(), String.t(), report_options()) :: :ok | {:error, term()}
  def export(health_result, file_path, opts \\ []) do
    format = infer_format_from_path(file_path, opts)
    content = generate(health_result, format, opts)

    try do
      File.write!(file_path, content)
      :ok
    rescue
      error ->
        {:error, Exception.message(error)}
    end
  end

  @doc """
  Create a health report summary for monitoring systems.
  """
  @spec monitoring_summary(health_data()) :: map()
  def monitoring_summary(health_data) do
    %{
      overall_status: Map.get(health_data, :status, :unknown),
      total_checks: get_in(health_data, [:data, :total]) || 0,
      healthy_checks: get_in(health_data, [:data, :healthy]) || 0,
      unhealthy_checks: get_in(health_data, [:data, :unhealthy]) || 0,
      degraded_checks: get_in(health_data, [:data, :degraded]) || 0,
      error_checks: get_in(health_data, [:data, :errors]) || 0,
      timestamp: Map.get(health_data, :timestamp, DateTime.utc_now()),
      node: Node.self(),
      uptime: get_uptime(),
      memory_usage: get_memory_usage(),
      load_average: get_load_average()
    }
  end

  ## Private Implementation - Text Reports

  defp generate_text_report(report_data, opts) do
    color = Keyword.get(opts, :color, true)
    compact = Keyword.get(opts, :compact, false)

    if compact do
      generate_compact_text(report_data, color)
    else
      generate_detailed_text(report_data, color)
    end
  end

  defp generate_compact_text(report_data, color) do
    status = report_data.status
    data = report_data.data

    status_icon = status_icon(status)
    status_text = format_status_text(status, color)

    total = get_in(data, [:total]) || 0
    healthy = get_in(data, [:healthy]) || 0
    _failed = total - healthy

    "#{status_icon} System Health: #{status_text} (#{healthy}/#{total} checks passed)"
  end

  defp generate_detailed_text(report_data, color) do
    status = report_data.status
    data = report_data.data
    timestamp = format_timestamp(report_data.timestamp)

    lines = [
      "#{divider("=", 60)}",
      "  🏥 PRISMATIC HEALTH REPORT",
      "#{divider("=", 60)}",
      "",
      "📊 Overall Status: #{format_status_text(status, color)}",
      "🕐 Timestamp: #{timestamp}",
      "🖥️  Node: #{report_data.node}",
      ""
    ]

    # Add summary section
    summary_lines = generate_summary_section(data, color)
    lines = lines ++ summary_lines

    # Add detailed checks if available
    lines = if report_data.detail_level in [:detailed, :debug] and Map.has_key?(data, :details) do
      details_lines = generate_details_section(data.details, color)
      lines ++ [""] ++ details_lines
    else
      lines
    end

    # Add system info if debug level
    lines = if report_data.detail_level == :debug do
      system_lines = generate_system_section(report_data.system_info, color)
      lines ++ [""] ++ system_lines
    else
      lines
    end

    lines = lines ++ ["", divider("=", 60)]

    Enum.join(lines, "\n")
  end

  defp generate_summary_section(data, color) do
    total = get_in(data, [:total]) || 0
    healthy = get_in(data, [:healthy]) || 0
    unhealthy = get_in(data, [:unhealthy]) || 0
    degraded = get_in(data, [:degraded]) || 0
    errors = get_in(data, [:errors]) || 0

    [
      "📈 Summary:",
      "   Total Checks: #{total}",
      "   #{color_text("✅ Healthy", :green, color)}: #{healthy}",
      "   #{color_text("⚠️  Degraded", :yellow, color)}: #{degraded}",
      "   #{color_text("❌ Unhealthy", :red, color)}: #{unhealthy}",
      "   #{color_text("💥 Errors", :red, color)}: #{errors}"
    ]
  end

  defp generate_details_section(details, color) do
    header = ["🔍 Detailed Results:", divider("-", 40)]

    detail_lines = Enum.map(details, fn
      {name, status, data} when status in [:healthy, :degraded, :unhealthy] ->
        icon = status_icon(status)
        status_text = format_status_text(status, color)
        duration = get_in(data, [:duration]) || "N/A"
        "   #{icon} #{name}: #{status_text} (#{duration}ms)"

      {name, :error, data} ->
        reason = get_in(data, [:reason]) || "Unknown error"
        "   💥 #{name}: #{color_text("ERROR", :red, color)} - #{reason}"
    end)

    header ++ detail_lines
  end

  defp generate_system_section(system_info, _color) do
    [
      "🖥️  System Information:",
      divider("-", 40),
      "   Memory Usage: #{format_memory(system_info.memory_usage)}%",
      "   Load Average: #{format_load(system_info.load_average)}",
      "   Uptime: #{format_uptime(system_info.uptime)}",
      "   Erlang/OTP: #{system_info.otp_version}",
      "   Elixir: #{system_info.elixir_version}"
    ]
  end

  ## Private Implementation - JSON Reports

  defp generate_json_report(report_data, opts) do
    pretty = Keyword.get(opts, :pretty, true)

    json_data = %{
      status: report_data.status,
      timestamp: DateTime.to_iso8601(report_data.timestamp),
      node: to_string(report_data.node),
      summary: extract_summary(report_data.data),
      details: extract_details(report_data.data),
      system_info: report_data.system_info,
      metadata: %{
        detail_level: report_data.detail_level,
        version: "1.0.0"
      }
    }

    if pretty do
      Jason.encode!(json_data, pretty: true)
    else
      Jason.encode!(json_data)
    end
  end

  defp extract_summary(data) do
    %{
      total_checks: get_in(data, [:total]) || 0,
      healthy: get_in(data, [:healthy]) || 0,
      unhealthy: get_in(data, [:unhealthy]) || 0,
      degraded: get_in(data, [:degraded]) || 0,
      errors: get_in(data, [:errors]) || 0
    }
  end

  defp extract_details(data) do
    case Map.get(data, :details) do
      nil -> []
      details when is_list(details) ->
        Enum.map(details, fn
          {name, status, check_data} ->
            %{
              name: to_string(name),
              status: status,
              data: check_data
            }
        end)
      _ -> []
    end
  end

  ## Private Implementation - HTML Reports

  defp generate_html_report(report_data, opts) do
    theme = Keyword.get(opts, :theme, :light)
    template = Keyword.get(opts, :template, :default)

    case template do
      :bootstrap -> generate_bootstrap_html(report_data, theme)
      :tailwind -> generate_tailwind_html(report_data, theme)
      _ -> generate_default_html(report_data, theme)
    end
  end

  defp generate_bootstrap_html(report_data, theme), do: generate_default_html(report_data, theme)
  defp generate_tailwind_html(report_data, theme), do: generate_default_html(report_data, theme)

  defp generate_default_html(report_data, theme) do
    status = report_data.status
    css_class = status_css_class(status, theme)

    """
    <!DOCTYPE html>
    <html>
    <head>
        <title>Prismatic Health Report</title>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <style>#{default_css(theme)}</style>
    </head>
    <body class="#{theme}">
        <div class="container">
            <header class="header">
                <h1>🏥 Prismatic Health Report</h1>
                <div class="timestamp">#{format_timestamp(report_data.timestamp)}</div>
            </header>

            <div class="status-card #{css_class}">
                <div class="status-icon">#{status_icon(status)}</div>
                <div class="status-text">#{String.upcase(to_string(status))}</div>
            </div>

            #{generate_html_summary(report_data.data)}

            #{if report_data.detail_level != :summary, do: generate_html_details(report_data.data), else: ""}

            <footer class="footer">
                Generated by PrismaticHealth on #{report_data.node}
            </footer>
        </div>
    </body>
    </html>
    """
  end

  defp generate_html_summary(data) do
    total = get_in(data, [:total]) || 0
    healthy = get_in(data, [:healthy]) || 0
    unhealthy = get_in(data, [:unhealthy]) || 0
    degraded = get_in(data, [:degraded]) || 0
    errors = get_in(data, [:errors]) || 0

    """
    <div class="summary-grid">
        <div class="metric-card">
            <div class="metric-value">#{total}</div>
            <div class="metric-label">Total Checks</div>
        </div>
        <div class="metric-card healthy">
            <div class="metric-value">#{healthy}</div>
            <div class="metric-label">Healthy</div>
        </div>
        <div class="metric-card degraded">
            <div class="metric-value">#{degraded}</div>
            <div class="metric-label">Degraded</div>
        </div>
        <div class="metric-card unhealthy">
            <div class="metric-value">#{unhealthy}</div>
            <div class="metric-label">Unhealthy</div>
        </div>
        <div class="metric-card error">
            <div class="metric-value">#{errors}</div>
            <div class="metric-label">Errors</div>
        </div>
    </div>
    """
  end

  defp generate_html_details(data) do
    case Map.get(data, :details) do
      nil -> ""
      details when is_list(details) ->
        detail_rows = Enum.map_join(details, "\n", &format_detail_row/1)
        """
        <div class="details-section">
            <h2>Detailed Results</h2>
            <table class="details-table">
                <thead>
                    <tr>
                        <th>Check</th>
                        <th>Status</th>
                        <th>Duration</th>
                        <th>Details</th>
                    </tr>
                </thead>
                <tbody>
                    #{detail_rows}
                </tbody>
            </table>
        </div>
        """
      _ -> ""
    end
  end

  defp format_detail_row({name, status, data}) do
    status_class = status_css_class(status, :light)
    duration = get_in(data, [:duration]) || "N/A"
    details = Jason.encode!(data)

    """
    <tr>
        <td>#{name}</td>
        <td class="status #{status_class}">
            #{status_icon(status)} #{String.upcase(to_string(status))}
        </td>
        <td>#{duration}ms</td>
        <td><details><summary>View</summary><pre>#{details}</pre></details></td>
    </tr>
    """
  end

  ## Private Implementation - Prometheus Format

  defp generate_prometheus_report(report_data, _opts) do
    data = report_data.data
    timestamp = DateTime.to_unix(report_data.timestamp, :millisecond)

    metrics = [
      "# HELP prismatic_health_status Overall system health status (0=unhealthy, 1=degraded, 2=healthy)",
      "# TYPE prismatic_health_status gauge",
      "prismatic_health_status{node=\"#{report_data.node}\"} #{status_to_numeric(report_data.status)} #{timestamp}",
      "",
      "# HELP prismatic_health_checks_total Total number of health checks",
      "# TYPE prismatic_health_checks_total counter",
      "prismatic_health_checks_total{node=\"#{report_data.node}\"} #{get_in(data, [:total]) || 0} #{timestamp}",
      "",
      "# HELP prismatic_health_checks_by_status Number of checks by status",
      "# TYPE prismatic_health_checks_by_status gauge",
      "prismatic_health_checks_by_status{node=\"#{report_data.node}\",status=\"healthy\"} #{get_in(data, [:healthy]) || 0} #{timestamp}",
      "prismatic_health_checks_by_status{node=\"#{report_data.node}\",status=\"unhealthy\"} #{get_in(data, [:unhealthy]) || 0} #{timestamp}",
      "prismatic_health_checks_by_status{node=\"#{report_data.node}\",status=\"degraded\"} #{get_in(data, [:degraded]) || 0} #{timestamp}",
      "prismatic_health_checks_by_status{node=\"#{report_data.node}\",status=\"error\"} #{get_in(data, [:errors]) || 0} #{timestamp}"
    ]

    Enum.join(metrics, "\n")
  end

  ## Private Implementation - Error Reporting

  defp generate_error_text(error_data, opts) do
    color = Keyword.get(opts, :color, true)
    timestamp = format_timestamp(error_data.timestamp)

    """
    #{divider("=", 60)}
      🚨 PRISMATIC HEALTH ERROR
    #{divider("=", 60)}

    ❌ Status: #{color_text("ERROR", :red, color)}
    🕐 Timestamp: #{timestamp}
    🖥️  Node: #{error_data.node}

    💥 Error Details:
       #{inspect(error_data.error)}

    #{divider("=", 60)}
    """
  end

  defp generate_error_json(error_data, opts) do
    pretty = Keyword.get(opts, :pretty, true)

    json_data = %{
      status: "error",
      timestamp: DateTime.to_iso8601(error_data.timestamp),
      node: to_string(error_data.node),
      error: %{
        reason: inspect(error_data.error),
        type: "health_check_error"
      },
      metadata: %{
        version: "1.0.0"
      }
    }

    if pretty do
      Jason.encode!(json_data, pretty: true)
    else
      Jason.encode!(json_data)
    end
  end

  defp generate_error_html(error_data, _opts) do
    """
    <!DOCTYPE html>
    <html>
    <head>
        <title>Prismatic Health - Error</title>
        <style>#{error_css()}</style>
    </head>
    <body>
        <div class="error-container">
            <h1>🚨 Health Check Error</h1>
            <p><strong>Timestamp:</strong> #{format_timestamp(error_data.timestamp)}</p>
            <p><strong>Node:</strong> #{error_data.node}</p>
            <div class="error-details">
                <h2>Error Details:</h2>
                <pre>#{inspect(error_data.error)}</pre>
            </div>
        </div>
    </body>
    </html>
    """
  end

  ## Utility Functions

  defp status_icon(status) do
    case status do
      :healthy -> "✅"
      :degraded -> "⚠️"
      :unhealthy -> "❌"
      :unknown -> "❓"
      :error -> "💥"
      _ -> "❓"
    end
  end

  defp format_status_text(status, color) do
    text = String.upcase(to_string(status))
    if color do
      case status do
        :healthy -> color_text(text, :green, true)
        :degraded -> color_text(text, :yellow, true)
        :unhealthy -> color_text(text, :red, true)
        _ -> text
      end
    else
      text
    end
  end

  defp color_text(text, color, enabled) do
    if enabled do
      case color do
        :green -> "\e[32m#{text}\e[0m"
        :yellow -> "\e[33m#{text}\e[0m"
        :red -> "\e[31m#{text}\e[0m"
        :blue -> "\e[34m#{text}\e[0m"
        _ -> text
      end
    else
      text
    end
  end

  defp status_css_class(status, _theme) do
    # Theme parameter retained for future dark-mode support; only :light is
    # currently dispatched, so the dark suffix is a no-op for now.
    case status do
      :healthy -> "healthy"
      :degraded -> "degraded"
      :unhealthy -> "unhealthy"
      :error -> "error"
      _ -> "unknown"
    end
  end

  defp status_to_numeric(status) do
    case status do
      :healthy -> 2
      :degraded -> 1
      :unhealthy -> 0
      _ -> -1
    end
  end

  defp divider(char, length) do
    String.duplicate(char, length)
  end

  defp format_timestamp(datetime) do
    DateTime.to_iso8601(datetime)
  end

  defp infer_format_from_path(file_path, opts) do
    case Path.extname(file_path) do
      ".json" -> :json
      ".html" -> :html
      ".htm" -> :html
      ".csv" -> :csv
      ".txt" -> :text
      _ -> Keyword.get(opts, :default_format, :text)
    end
  end

  defp get_system_info(_opts) do
    %{
      memory_usage: get_memory_usage(),
      load_average: get_load_average(),
      uptime: get_uptime(),
      otp_version: System.otp_release(),
      elixir_version: System.version(),
      erlang_processes: :erlang.system_info(:process_count)
    }
  end

  defp get_extended_system_info do
    basic_info = get_system_info([])
    Map.merge(basic_info, %{
      node_name: Node.self(),
      connected_nodes: Node.list(),
      applications: get_running_applications(),
      system_architecture: System.system_time()
    })
  end

  defp get_memory_usage do
    memory = :erlang.memory()
    total = Map.get(memory, :total, 0)
    used = Map.get(memory, :processes, 0)
    if total > 0, do: round(used / total * 100), else: 0
  end

  defp get_load_average do
    case :cpu_sup.avg1() do
      load when is_number(load) -> Float.round(load / 256, 2)
      _ -> "N/A"
    end
  rescue
    _ -> "N/A"
  end

  defp get_uptime do
    {uptime_ms, _} = :erlang.statistics(:wall_clock)
    uptime_ms
  end

  defp format_memory(usage) when is_number(usage), do: usage
  defp format_memory(_), do: "N/A"

  defp format_load(load) when is_number(load), do: load
  defp format_load(_), do: "N/A"

  defp format_uptime(uptime_ms) when is_number(uptime_ms) do
    hours = div(uptime_ms, 3_600_000)
    minutes = div(rem(uptime_ms, 3_600_000), 60_000)
    "#{hours}h #{minutes}m"
  end
  defp format_uptime(_), do: "N/A"

  defp get_running_applications do
    Application.loaded_applications()
    |> Enum.map(fn {name, _, _} -> name end)
    |> Enum.sort()
  end

  defp get_telemetry_summary do
    %{
      events_emitted: "N/A",  # Would need actual telemetry store
      handlers_active: length(:telemetry.list_handlers([]))
    }
  end

  # CSS and HTML generation helpers
  defp default_css(theme), do: build_default_css(theme)
  defp error_css(), do: build_error_css()
  defp generate_html_dashboard(data, opts), do: build_dashboard_html(data, opts)
  defp generate_text_dashboard(data, opts), do: build_dashboard_text(data, opts)
  defp generate_csv_report(data, opts), do: build_csv_report(data, opts)

  # Placeholder implementations for complex CSS/HTML generation
  defp build_default_css(_theme), do: "/* CSS would go here */"
  defp build_error_css(), do: "/* Error CSS would go here */"
  defp build_dashboard_html(_data, _opts), do: "<!-- Dashboard HTML -->"
  defp build_dashboard_text(_data, _opts), do: "Dashboard Text Report"
  defp build_csv_report(_data, _opts), do: "CSV,Report,Headers\n"
end
