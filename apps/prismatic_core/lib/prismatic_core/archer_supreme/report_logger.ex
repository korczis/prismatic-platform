defmodule PrismaticCore.ArcherSupreme.ReportLogger do
  @moduledoc """
Core action logger and markdown report generator for Archer Supreme mode.
Responsible for logging actions, generating, and updating markdown reports.
"""

  alias PrismaticCore.ArcherSupreme.ReportTypes

  @report_dir Path.expand("../../../../../reports/archer_supreme", __DIR__)
  @strategic_report Path.join(@report_dir, "strategic_report.md")
  @operational_report Path.join(@report_dir, "operational_report.md")
  @health_compliance_report Path.join(@report_dir, "health_compliance_report.md")

  @doc """
  Logs an action and updates the appropriate markdown report.
  """
  @spec log_action(:strategic | :operational | :health_compliance, map()) :: :ok | {:error, term()}
  @doc """
  Executes log action.

    iex> PrismaticCore.ArcherSupreme.ReportLogger.log_action(arg_1, %{})
    result

    iex> PrismaticCore.ArcherSupreme.ReportLogger.log_action(arg_2, %{})
    result

    iex> PrismaticCore.ArcherSupreme.ReportLogger.log_action(arg_3, %{})
    result
  """
  def log_action(type, params) do
    with {:ok, report} <- ReportTypes.build(type, params),
         {:ok, markdown} <- to_markdown(type, report),
         :ok <- ensure_report_dir(),
         :ok <- write_report(type, markdown) do
      :ok
    else
      err -> err
    end
  end

  @doc """
  Generates markdown for a given report type and data.
  """
  @spec to_markdown(:strategic | :operational | :health_compliance, map()) :: {:ok, String.t()} | {:error, term()}
  def to_markdown(:strategic, %{title: title, summary: summary, actions: actions}) do
    {:ok,
     """
     # Strategic Report

     ## #{title}

     **Summary:** #{summary}

     ## Actions

     #{Enum.map_join(actions, "\n", &"- #{&1}")}
     """}
  end

  def to_markdown(:operational, %{title: title, incidents: incidents, status: status}) do
    {:ok,
     """
     # Operational Report

     ## #{title}

     **Status:** #{status}

     ## Incidents

     #{Enum.map_join(incidents, "\n", &"- #{&1}")}
     """}
  end

  def to_markdown(:health_compliance, %{title: title, compliance: compliance, notes: notes}) do
    {:ok,
     """
     # Health Compliance Report

     ## #{title}

     **Compliance:** #{compliance}

     ## Notes

     #{Enum.map_join(notes, "\n", &"- #{&1}")}
     """}
  end

  def to_markdown(_, _), do: {:error, :invalid_report_data}

  defp ensure_report_dir do
    File.mkdir_p(@report_dir)
  end

  defp write_report(:strategic, markdown), do: File.write(@strategic_report, markdown)
  defp write_report(:operational, markdown), do: File.write(@operational_report, markdown)
  defp write_report(:health_compliance, markdown), do: File.write(@health_compliance_report, markdown)
  defp write_report(_, _), do: {:error, :invalid_report_type}

  @doc """
  Returns the path to the generated report for a given type.
  """
  @spec report_path(:strategic | :operational | :health_compliance) :: String.t()
  @doc """
  Executes report path.

    iex> PrismaticCore.ArcherSupreme.ReportLogger.report_path(:value)
    result

    iex> PrismaticCore.ArcherSupreme.ReportLogger.report_path(:value)
    result

    iex> PrismaticCore.ArcherSupreme.ReportLogger.report_path(:value)
    result
  """
  def report_path(:strategic), do: @strategic_report
  def report_path(:operational), do: @operational_report
  def report_path(:health_compliance), do: @health_compliance_report
end
