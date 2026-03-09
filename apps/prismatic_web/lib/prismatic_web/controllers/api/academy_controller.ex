defmodule PrismaticWeb.API.AcademyController do
  @moduledoc """
  Academy API Controller for topic interconnections and learning data.

  Provides API endpoints for:
  - Topic interconnection data for mini-graph visualization
  - Learning progress and analytics
  - Topic relationships and recommendations
  """

  use PrismaticWeb, :controller

  action_fallback PrismaticWeb.FallbackController

  @doc """
  Get topic interconnections for mini-graph visualization.

  Returns up to 7 connected topics with their relationships.
  Used by the Academy interconnection mini-graph component.

  ## Parameters
  - topic_slug: The slug of the topic to get connections for

  ## Response
  ```json
  {
    "connections": [
      {
        "slug": "osint-signal-synthesis",
        "title": "OSINT Signal Synthesis",
        "strength": 0.9,
        "type": "related"
      }
    ],
    "total_connections": 12,
    "center_topic": {
      "slug": "social-media-osint",
      "title": "Social Media OSINT"
    }
  }
  ```
  """
  def topic_connections(conn, %{"slug" => topic_slug}) do
    require Logger

    case get_topic_connections(topic_slug) do
      {:ok, connections} ->
        json(conn, %{
          connections: format_connections(connections),
          total_connections: length(connections),
          center_topic: %{slug: topic_slug, title: format_topic_title(topic_slug)}
        })

      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Topic not found", slug: topic_slug})

      {:error, :module_not_loaded} ->
        Logger.info("InterconnectionEngine not loaded, returning demo data for #{topic_slug}")
        mock_connections = get_mock_connections(topic_slug)

        json(conn, %{
          connections: mock_connections,
          total_connections: length(mock_connections),
          center_topic: %{slug: topic_slug, title: format_topic_title(topic_slug)},
          _demo: true
        })

      {:error, reason} ->
        Logger.warning("Academy API error for topic #{topic_slug}: #{inspect(reason)}")

        conn
        |> put_status(:internal_server_error)
        |> json(%{error: "Failed to load connections", reason: to_string(reason)})
    end
  end

  # Private helper functions

  defp get_topic_connections(topic_slug) do
    # Try to use real Academy InterconnectionEngine if available
    if Code.ensure_loaded?(PrismaticAcademy.InterconnectionEngine) do
      try do
        case PrismaticAcademy.InterconnectionEngine.get_connections(:topic, topic_slug) do
          {:ok, connections} when is_list(connections) ->
            # Take up to 7 connections for mini-graph visualization
            {:ok, Enum.take(connections, 7)}

          connections when is_list(connections) ->
            {:ok, Enum.take(connections, 7)}

          _ ->
            {:error, :not_found}
        end
      rescue
        _error -> {:error, :module_not_loaded}
      catch
        :exit, _reason -> {:error, :module_not_loaded}
      end
    else
      {:error, :module_not_loaded}
    end
  end

  defp format_connections(connections) do
    Enum.map(connections, fn connection ->
      %{
        slug: Map.get(connection, :target_slug, Map.get(connection, :slug, "unknown")),
        title: Map.get(connection, :title, format_topic_title(Map.get(connection, :target_slug, "Unknown"))),
        strength: Map.get(connection, :strength, 0.5),
        type: Map.get(connection, :type, :related) |> to_string()
      }
    end)
  end

  defp format_topic_title(topic_slug) when is_binary(topic_slug) do
    topic_slug
    |> String.replace("-", " ")
    |> String.split(" ")
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp format_topic_title(_), do: "Unknown Topic"

  @doc """
  Get overall interconnections data for dashboard visualization.

  Returns aggregated statistics and sample interconnections across all topics.
  Used by the Academy dashboard interconnection overview.

  ## Parameters
  - topic_slug (optional): Focus on specific topic connections

  ## Response
  ```json
  {
    "total_count": 42,
    "recommendations": [
      {
        "slug": "osint-signal-synthesis",
        "title": "OSINT Signal Synthesis",
        "type": "topic",
        "strength": 0.9
      }
    ],
    "_demo": true
  }
  ```
  """
  def get_interconnections(conn, params) do
    require Logger
    topic_slug = Map.get(params, "topic_slug")

    case get_all_interconnections(topic_slug) do
      {:ok, interconnections} ->
        json(conn, %{
          total_count: length(interconnections),
          recommendations: format_interconnections(interconnections),
          _demo: false
        })

      {:error, :module_not_loaded} ->
        Logger.info("Academy modules not loaded, returning demo interconnections")
        mock_interconnections = get_mock_interconnections()

        json(conn, %{
          total_count: length(mock_interconnections),
          recommendations: mock_interconnections,
          _demo: true
        })

      {:error, reason} ->
        Logger.warning("Academy interconnections error: #{inspect(reason)}")
        mock_interconnections = get_mock_interconnections()

        json(conn, %{
          total_count: length(mock_interconnections),
          recommendations: mock_interconnections,
          _demo: true
        })
    end
  end

  @doc """
  Get learning path recommendations for a user.

  Returns personalized learning recommendations based on progress and interests.
  Used by the Academy dashboard recommendation system.

  ## Parameters
  - user_id (optional): User identifier, defaults to "current"

  ## Response
  ```json
  {
    "recommendations": [
      {
        "title": "OSINT Signal Synthesis",
        "slug": "osint-signal-synthesis",
        "type": "topic"
      }
    ],
    "user_id": "current"
  }
  ```
  """
  def get_recommendations(conn, params) do
    require Logger
    user_id = Map.get(params, "user_id", "current")

    case get_user_recommendations(user_id) do
      {:ok, recommendations} ->
        json(conn, %{
          recommendations: format_recommendations(recommendations),
          user_id: user_id
        })

      {:error, :module_not_loaded} ->
        Logger.info("Academy modules not loaded, returning sample recommendations for #{user_id}")

        json(conn, %{
          recommendations: get_mock_recommendations(),
          user_id: user_id
        })

      {:error, reason} ->
        Logger.warning("Academy recommendations error for #{user_id}: #{inspect(reason)}")

        json(conn, %{
          recommendations: get_mock_recommendations(),
          user_id: user_id
        })
    end
  end

  # Private helper functions

  defp get_all_interconnections(topic_slug) do
    # Try to use real Academy InterconnectionEngine if available
    if Code.ensure_loaded?(PrismaticAcademy.InterconnectionEngine) do
      try do
        if topic_slug do
          # Get connections for specific topic
          case PrismaticAcademy.InterconnectionEngine.get_connections(:topic, topic_slug) do
            {:ok, connections} when is_list(connections) -> {:ok, connections}
            connections when is_list(connections) -> {:ok, connections}
            _ -> {:error, :not_found}
          end
        else
          # Get aggregated interconnections from TopicRegistry
          if Code.ensure_loaded?(PrismaticAcademy.TopicRegistry) do
            case PrismaticAcademy.TopicRegistry.get_statistics() do
              {:ok, stats} ->
                # Extract sample interconnections from statistics
                interconnections = Map.get(stats, :interconnections, [])
                {:ok, Enum.take(interconnections, 10)}

              _ ->
                {:error, :no_statistics}
            end
          else
            {:error, :module_not_loaded}
          end
        end
      rescue
        _error -> {:error, :module_not_loaded}
      catch
        :exit, _reason -> {:error, :module_not_loaded}
      end
    else
      {:error, :module_not_loaded}
    end
  end

  defp get_user_recommendations(user_id) do
    try do
      cond do
        Code.ensure_loaded?(PrismaticAcademy) ->
          case PrismaticAcademy.get_recommendations(user_id) do
            {:ok, recommendations} -> {:ok, recommendations}
            recommendations when is_list(recommendations) -> {:ok, recommendations}
            _ -> {:error, :no_recommendations}
          end

        Code.ensure_loaded?(PrismaticAcademy.InterconnectionEngine) ->
          case PrismaticAcademy.InterconnectionEngine.get_recommendations(user_id, %{}) do
            {:ok, recommendations} when is_list(recommendations) -> {:ok, recommendations}
            recommendations when is_list(recommendations) -> {:ok, recommendations}
            _ -> {:error, :no_recommendations}
          end

      true ->
        {:error, :module_not_loaded}
    end
  rescue
    _error -> {:error, :module_not_loaded}
  catch
    :exit, _reason -> {:error, :module_not_loaded}
  end
  end

  defp format_interconnections(interconnections) do
    Enum.map(interconnections, fn interconnection ->
      %{
        slug: Map.get(interconnection, :slug, Map.get(interconnection, :target_slug, "unknown")),
        title: Map.get(interconnection, :title, format_topic_title(Map.get(interconnection, :slug, "Unknown"))),
        type: Map.get(interconnection, :type, "topic") |> to_string(),
        strength: Map.get(interconnection, :strength, 0.5)
      }
    end)
  end

  defp format_recommendations(recommendations) do
    Enum.map(recommendations, fn rec ->
      %{
        title: Map.get(rec, :title, format_topic_title(Map.get(rec, :slug, "Unknown"))),
        slug: Map.get(rec, :slug, "unknown"),
        type: Map.get(rec, :type, "topic") |> to_string()
      }
    end)
  end

  defp get_mock_interconnections do
    # Mock interconnections data for demonstration
    [
      %{slug: "osint-signal-synthesis", title: "OSINT Signal Synthesis", type: "topic", strength: 0.9},
      %{slug: "social-media-osint", title: "Social Media OSINT", type: "topic", strength: 0.8},
      %{slug: "advanced-threat-hunting", title: "Advanced Threat Hunting", type: "topic", strength: 0.7},
      %{slug: "api-security-analysis", title: "API Security Analysis", type: "topic", strength: 0.6},
      %{slug: "data-preprocessing", title: "Data Preprocessing", type: "topic", strength: 0.8},
      %{slug: "ml-security-defense", title: "ML Security Defense", type: "topic", strength: 0.7},
      %{slug: "business-logic-testing", title: "Business Logic Testing", type: "lab", strength: 0.6},
      %{slug: "glossary-cross-references", title: "Glossary Cross References", type: "glossary", strength: 0.5}
    ]
  end

  defp get_mock_recommendations do
    # Sample learning path recommendations
    [
      %{title: "OSINT Signal Synthesis", slug: "osint-signal-synthesis", type: "topic"},
      %{title: "Social Media Intelligence", slug: "social-media-osint", type: "topic"},
      %{title: "Advanced Threat Hunting", slug: "advanced-threat-hunting", type: "topic"},
      %{title: "API Security Analysis", slug: "api-security-analysis", type: "topic"},
      %{title: "Business Logic Testing", slug: "business-logic-testing", type: "lab"}
    ]
  end

  defp get_mock_connections(topic_slug) do
    # Mock data for demonstration - varies based on topic
    base_connections = [
      %{slug: "osint-signal-synthesis", title: "OSINT Signal Synthesis", strength: 0.9, type: "related"},
      %{slug: "social-media-osint", title: "Social Media OSINT", strength: 0.8, type: "prerequisite"},
      %{slug: "advanced-threat-hunting", title: "Advanced Threat Hunting", strength: 0.7, type: "followup"},
      %{slug: "api-security-analysis", title: "API Security Analysis", strength: 0.6, type: "related"},
      %{slug: "data-preprocessing", title: "Data Preprocessing", strength: 0.8, type: "theoretical"},
      %{slug: "ml-security-defense", title: "ML Security Defense", strength: 0.7, type: "practical"}
    ]

    # Filter out the current topic and take up to 6 connections
    base_connections
    |> Enum.reject(&(&1.slug == topic_slug))
    |> Enum.take(6)
    |> Enum.map(fn conn ->
      # Add some randomization for demo variety
      %{conn | strength: conn.strength + (:rand.uniform() - 0.5) * 0.2}
    end)
  end
end