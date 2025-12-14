defmodule PrismaticDarkWeb.Plugs.EducationalContext do
  @moduledoc """
  Plug for adding educational context to all requests.

  Adds educational warnings, synthetic data markers, and
  privacy implications to the connection assigns.
  """

  import Plug.Conn

  def init(opts), do: opts

  def call(conn, _opts) do
    conn
    |> assign(:educational_mode, true)
    |> assign(:synthetic_marker, "[SYNTHETIC-EDUCATIONAL-DATA]")
    |> assign(:educational_warning, "EDUCATIONAL SIMULATION ONLY - NOT FOR REAL SURVEILLANCE")
    |> assign(:ethics_status, get_ethics_status())
    |> assign(:privacy_notice, get_privacy_notice())
  end

  defp get_ethics_status do
    case PrismaticDark.Ethics.validate_all_constraints() do
      :ok -> :compliant
      {:error, :ethical_violation, _} -> :violation
    end
  end

  defp get_privacy_notice do
    """
    This is an educational simulation designed to teach about surveillance
    techniques and privacy protection. All data is synthetic and watermarked.
    No real personal information is used or collected.
    """
  end
end
