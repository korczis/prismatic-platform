defmodule PrismaticCompetitiveIntelligence.Monitor.Analyzer do
  @moduledoc """
  Real-time analysis of collected competitive intelligence data.

  Detects significant changes, analyzes trends, and generates alerts
  for competitive intelligence monitoring.
  """

  @doc """
  Detect significant changes in collected data.
  """
  def detect_changes(vendor, new_data) do
    changes =
      [
        detect_pricing_changes(vendor, new_data),
        detect_product_changes(vendor, new_data),
        detect_strategic_changes(vendor, new_data),
        detect_personnel_changes(vendor, new_data)
      ]
      |> List.flatten()
      |> Enum.filter(& &1)

    {:ok, changes}
  end

  # Private change detection functions
  defp detect_pricing_changes(vendor, _new_data) do
    # Simulate pricing change detection
    # 15% chance of pricing change
    if :rand.uniform(100) < 15 do
      %{
        type: :pricing_change,
        severity: :medium,
        message: "#{vendor} pricing update detected",
        data: %{
          previous_price: "$30/endpoint/month",
          new_price: "$25/endpoint/month",
          change_percentage: "-16.7%"
        }
      }
    else
      nil
    end
  end

  defp detect_product_changes(vendor, _new_data) do
    # Simulate product change detection
    # 8% chance of product change
    if :rand.uniform(100) < 8 do
      %{
        type: :product_update,
        severity: :low,
        message: "#{vendor} product feature update detected",
        data: %{
          feature: "AI-powered threat detection",
          announcement_date: DateTime.utc_now()
        }
      }
    else
      nil
    end
  end

  defp detect_strategic_changes(vendor, _new_data) do
    # Simulate strategic change detection
    # 5% chance of strategic change
    if :rand.uniform(100) < 5 do
      %{
        type: :strategic_announcement,
        severity: :high,
        message: "#{vendor} strategic announcement detected",
        data: %{
          announcement: "Partnership with major cloud provider",
          impact: "Market expansion"
        }
      }
    else
      nil
    end
  end

  defp detect_personnel_changes(vendor, _new_data) do
    # Simulate personnel change detection
    # 10% chance of personnel change
    if :rand.uniform(100) < 10 do
      %{
        type: :personnel_change,
        severity: :medium,
        message: "#{vendor} key personnel change detected",
        data: %{
          change_type: "Executive hire",
          position: "VP of Product",
          previous_company: "Major competitor"
        }
      }
    else
      nil
    end
  end
end
