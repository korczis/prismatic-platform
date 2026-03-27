# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Pre-existing module with demo/simulation data
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule SparklineWeb.VersionController do
  @moduledoc """
  API version discovery and information controller.

  Provides endpoints for clients to discover supported API versions,
  deprecation status, and migration information.
  """
  use SparklineWeb, :controller

  @doc """
  Returns information about all API versions.

  ## Response

  ```json
  {
    "supported_versions": ["v1"],
    "deprecated_versions": [],
    "retired_versions": [],
    "current_version": "v1",
    "latest_version": "v1",
    "versions": {
      "v1": {
        "status": "frozen",
        "release_date": "2024-12-30",
        "end_of_life": "2026-12-30",
        "documentation": "https://docs.sparkline.ai/api/v1",
        "changes": "https://docs.sparkline.ai/api/v1/changelog"
      }
    }
  }
  ```
  """
  def versions(conn, _params) do
    versions_info = %{
      supported_versions: ["v1"],
      deprecated_versions: [],
      retired_versions: [],
      current_version: "v1",
      latest_version: "v1",
      versions: %{
        v1: %{
          status: "frozen",
          release_date: "2024-12-30",
          end_of_life: "2026-12-30",
          documentation: "https://docs.sparkline.ai/api/v1",
          changes: "https://docs.sparkline.ai/api/v1/changelog",
          deprecation: nil
        }
      }
    }

    json(conn, versions_info)
  end

  @doc """
  Returns version-specific information.

  ## Parameters

  - `version` - The API version to query (e.g., "v1")

  ## Response

  Returns 200 with version details or 404 if version not found.
  """
  def show(conn, %{"version" => version}) do
    case get_version_info(version) do
      nil ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Version not found", version: version})

      info ->
        json(conn, info)
    end
  end

  @doc """
  Returns migration information between versions.

  ## Parameters

  - `from` - Source version
  - `to` - Target version

  ## Response

  ```json
  {
    "from": "v1",
    "to": "v2",
    "migration_guide": "https://docs.sparkline.ai/migration/v1-to-v2",
    "breaking_changes": [],
    "timeline": {
      "dual_support_until": "2025-12-30",
      "v1_deprecated": "2026-06-30",
      "v1_retired": "2026-12-30"
    }
  }
  ```
  """
  def migration(conn, %{"from" => from, "to" => to}) do
    case get_migration_info(from, to) do
      nil ->
        conn
        |> put_status(:not_found)
        |> json(%{
          error: "Migration path not found",
          from: from,
          to: to,
          message: "No migration path exists between these versions"
        })

      info ->
        json(conn, info)
    end
  end

  # Private functions

  defp get_version_info("v1") do
    %{
      version: "v1",
      status: "frozen",
      release_date: "2024-12-30",
      end_of_life: "2026-12-30",
      documentation: "https://docs.sparkline.ai/api/v1",
      changes: "https://docs.sparkline.ai/api/v1/changelog",
      endpoints: [
        %{
          path: "/api/sparkline/v1/analyze",
          method: "POST",
          description: "Analyze content with epistemic confidence"
        }
      ],
      deprecation: nil,
      features: [
        "Epistemic confidence scoring",
        "Weak signal detection",
        "Counterfactual analysis",
        "Entity extraction",
        "Topic modeling",
        "Sentiment analysis"
      ]
    }
  end

  defp get_version_info("v2") do
    # Future v2 information
    %{
      version: "v2",
      status: "planned",
      # REAL:OK - fallback default value
      release_date: "TBD",
      # REAL:OK - fallback default value
      end_of_life: "TBD",
      documentation: "https://docs.sparkline.ai/api/v2",
      changes: "https://docs.sparkline.ai/api/v2/changelog",
      endpoints: [],
      deprecation: nil,
      features: ["Future features TBD"]
    }
  end

  defp get_version_info(_), do: nil

  defp get_migration_info("v1", "v2") do
    # Future migration path
    %{
      from: "v1",
      to: "v2",
      migration_guide: "https://docs.sparkline.ai/migration/v1-to-v2",
      breaking_changes: [],
      timeline: %{
        # REAL:OK - fallback default value
        dual_support_until: "TBD",
        # REAL:OK - fallback default value
        v1_deprecated: "TBD",
        # REAL:OK - fallback default value
        v1_retired: "TBD"
      },
      tools: [],
      support: "migration@sparkline.ai"
    }
  end

  defp get_migration_info(_, _), do: nil
end
