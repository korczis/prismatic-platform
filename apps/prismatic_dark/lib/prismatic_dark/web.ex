defmodule PrismaticDark.Web do
  @moduledoc """
  Educational web interface for PrismaticDark simulations.

  Provides interactive educational dashboards for learning about surveillance
  techniques and their implications in a controlled, ethical environment.
  """

  @doc "Start educational dashboard"
  def start_educational_dashboard(scenario, learning_level) do
    {:ok, "http://localhost:4000/dark/dashboard?scenario=#{scenario}&level=#{learning_level}"}
  end
end
