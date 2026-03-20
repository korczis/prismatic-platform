# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticDark.Ingest do
  @moduledoc """
  Simulated data ingestion for PrismaticDark educational simulations.

  Provides educational simulation of intelligence gathering techniques
  using only synthetic data with clear educational context.
  """

  @doc "Simulate OSINT investigation."
  @spec simulate_osint_investigation(keyword()) :: {:ok, map()}
  def simulate_osint_investigation(_opts) do # REAL:DEMO_OK - demo/simulation data generator
    {:ok, %{
      scenario: :osint_investigation,
      synthetic_data_used: true,
      educational_context: true,
      techniques_demonstrated: ["Web research", "Social media analysis", "Public records"],
      learning_objectives: ["Understanding OSINT methods", "Privacy implications"]
    }}
  end
end
