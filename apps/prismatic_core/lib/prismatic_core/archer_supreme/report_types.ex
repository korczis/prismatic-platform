defmodule PrismaticCore.ArcherSupreme.ReportTypes do
@moduledoc """
Defines Archer Supreme report schemas and validation logic.
"""

  @type strategic_report :: %{
          title: String.t(),
          summary: String.t(),
          actions: [String.t()]
        }

  @type operational_report :: %{
          title: String.t(),
          incidents: [String.t()],
          status: String.t()
        }

  @type health_compliance_report :: %{
          title: String.t(),
          compliance: String.t(),
          notes: [String.t()]
        }

  @spec build(:strategic, map()) :: {:ok, strategic_report} | {:error, term()}
  def build(:strategic, %{"title" => t, "summary" => s, "actions" => a}), do: build(:strategic, %{title: t, summary: s, actions: a})
  @spec build(term(), term(), term(), term()) :: term()
  def build(:strategic, %{title: t, summary: s, actions: a}) when is_binary(t) and is_binary(s) and is_list(a) do
    if Enum.all?(a, &is_binary/1) do
      {:ok, %{title: t, summary: s, actions: a}}
    else
      {:error, :invalid_strategic_report}
    end
  end
  def build(:strategic, _), do: {:error, :invalid_strategic_report}

  @spec build(:operational, map()) :: {:ok, operational_report} | {:error, term()}
  def build(:operational, %{"title" => t, "incidents" => i, "status" => s}), do: build(:operational, %{title: t, incidents: i, status: s})
  @spec build(term(), term(), term(), term()) :: term()
  def build(:operational, %{title: t, incidents: i, status: s}) when is_binary(t) and is_list(i) and is_binary(s) do
    if Enum.all?(i, &is_binary/1) do
      {:ok, %{title: t, incidents: i, status: s}}
    else
      {:error, :invalid_operational_report}
    end
  end
  def build(:operational, _), do: {:error, :invalid_operational_report}

  @spec build(:health_compliance, map()) :: {:ok, health_compliance_report} | {:error, term()}
  def build(:health_compliance, %{"title" => t, "compliance" => c, "notes" => n}), do: build(:health_compliance, %{title: t, compliance: c, notes: n})
  @spec build(term(), term(), term(), term()) :: term()
  def build(:health_compliance, %{title: t, compliance: c, notes: n}) when is_binary(t) and is_binary(c) and is_list(n) do
    if Enum.all?(n, &is_binary/1) do
      {:ok, %{title: t, compliance: c, notes: n}}
    else
      {:error, :invalid_health_compliance_report}
    end
  end
  def build(:health_compliance, _), do: {:error, :invalid_health_compliance_report}
end
