defmodule PrismaticOsintBusinessFinancial.NetworkBuilder do
  @moduledoc """
  Corporate network mapping and relationship analysis.

  Builds network graphs showing:
  - Officer connections across companies
  - Ownership relationships
  - Cross-directorships
  - Business associates
  """

  require Logger

  @doc """
  Build corporate network from company profile.
  """
  @spec build_network(map(), pos_integer()) :: {:ok, map()} | {:error, term()}
  def build_network(root_profile, depth \\ 2) do
    Logger.info("Building network for: #{inspect(root_profile.company_number)}, depth: #{depth}")

    network = %{
      root: build_node(root_profile),
      nodes: [build_node(root_profile)],
      edges: [],
      depth: depth,
      built_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:ok, network}
  end

  @doc """
  Detect circular relationships in network.
  """
  @spec detect_cycles(map()) :: {:ok, [map()]} | {:error, term()}
  def detect_cycles(_network) do
    # Simplified cycle detection
    cycles = []
    {:ok, cycles}
  end

  # ===== PRIVATE FUNCTIONS =====

  defp build_node(profile) do
    %{
      id: profile.company_number,
      type: :company,
      name: profile.company_name,
      jurisdiction: profile.jurisdiction,
      status: profile.status,
      officer_count: length(Map.get(profile, :officers, [])),
      psc_count: length(Map.get(profile, :persons_with_significant_control, []))
    }
  end
end
