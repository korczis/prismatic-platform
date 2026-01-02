defmodule PrismaticCore.ArcherSupreme.Validator do
  @moduledoc """
  Automated report validation for Archer Supreme mode.
  Validates the structure and content of generated markdown reports.
  """

  alias PrismaticCore.ArcherSupreme.ReportLogger

  @doc """
  Validates the markdown report for the given type.
  Returns :ok if valid, {:error, reason} otherwise.
  """
  @spec validate(:strategic | :operational | :health_compliance) :: :ok | {:error, term()}
  @doc """
  Executes validate.

    iex> PrismaticCore.ArcherSupreme.Validator.validate(arg_1)
    result

    iex> PrismaticCore.ArcherSupreme.Validator.validate(arg_2)
    result

    iex> PrismaticCore.ArcherSupreme.Validator.validate(arg_3)
    result
  """
  def validate(type) do
    path = ReportLogger.report_path(type)

    with {:ok, content} <- File.read(path),
         :ok <- validate_content(type, content) do
      :ok
    else
      err -> err
    end
  end

  defp validate_content(:strategic, content) do
    if String.contains?(content, "# Strategic Report") and
         String.contains?(content, "## ") and
         String.contains?(content, "**Summary:**") and
         String.contains?(content, "## Actions") do
      :ok
    else
      {:error, :invalid_strategic_report_markdown}
    end
  end

  defp validate_content(:operational, content) do
    if String.contains?(content, "# Operational Report") and
         String.contains?(content, "## ") and
         String.contains?(content, "**Status:**") and
         String.contains?(content, "## Incidents") do
      :ok
    else
      {:error, :invalid_operational_report_markdown}
    end
  end

  defp validate_content(:health_compliance, content) do
    if String.contains?(content, "# Health Compliance Report") and
         String.contains?(content, "## ") and
         String.contains?(content, "**Compliance:**") and
         String.contains?(content, "## Notes") do
      :ok
    else
      {:error, :invalid_health_compliance_report_markdown}
    end
  end
end
