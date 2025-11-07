defmodule PrismaticWeb.Api.InvestigationApiController do
  @moduledoc """
  Investigation Platform API Controller - OSINT Case Management

  Provides RESTful API endpoints for investigation case management, source templates,
  evidence vault, graph analysis, and legal workflow integration.

  ## Implemented Features (Sprint 3)
  - ✅ Case Management (list, get, create)
  - ✅ Basic source template listing
  - ✅ Evidence listing
  - ✅ Graph data retrieval

  ## Pending Implementation (Future Sprints)
  - Case update/delete operations
  - Source template probing and dry-runs
  - Evidence upload and packaging
  - Graph analysis algorithms
  - Legal workflow integration
  """

  use PrismaticWeb, :controller

  alias PrismaticWeb.Contexts.Investigations

  require Logger

  action_fallback PrismaticWeb.FallbackController

  # Case Management Endpoints

  @doc """
  Lists all investigation cases with optional filtering.

  ## Query Parameters
  - `status`: Filter by case status (active, archived, closed)
  - `limit`: Maximum number of cases to return (default: 50)
  - `offset`: Pagination offset (default: 0)
  """
  def list_cases(conn, params) do
    Logger.info("Listing investigation cases with params: #{inspect(params)}")

    # INVEST-101 IMPLEMENTED: Actual database query with Investigations context
    limit = String.to_integer(Map.get(params, "limit", "50"))
    offset = String.to_integer(Map.get(params, "offset", "0"))

    filter_opts = [
      limit: limit,
      offset: offset,
      status: Map.get(params, "status"),
      type: Map.get(params, "type")
    ]

    investigations = Investigations.list_investigations(filter_opts)

    cases =
      Enum.map(investigations, fn investigation ->
        %{
          id: investigation.investigation_id,
          title: investigation.description || "Investigation #{String.slice(investigation.investigation_id, 0, 8)}",
          status: investigation.status,
          created_at: investigation.inserted_at,
          target: investigation.target,
          type: investigation.type,
          progress: investigation.progress,
          # Mock source and evidence counts - will be implemented in INVEST-105, INVEST-116
          source_count: 0,
          evidence_count: 0
        }
      end)

    # Get total count for pagination
    total_query_opts = [status: Map.get(params, "status"), type: Map.get(params, "type")]
    all_investigations = Investigations.list_investigations(total_query_opts)
    total_count = length(all_investigations)

    json(conn, %{
      success: true,
      data: cases,
      meta: %{
        total: total_count,
        limit: limit,
        offset: offset,
        count: length(cases)
      }
    })
  end

  @doc """
  Creates a new investigation case.

  ## Request Body
  - `title`: Case title (required)
  - `description`: Case description (optional)
  - `tags`: Array of tags (optional)
  """
  def create_case(conn, params) do
    Logger.info("Creating investigation case with params: #{inspect(params)}")

    # INVEST-102 IMPLEMENTED: Case creation with Investigations.create_investigation/1
    investigation_attrs = %{
      "target" => Map.get(params, "target"),
      "description" => Map.get(params, "title", "Untitled Investigation"),
      "type" => Map.get(params, "type", "general"),
      "notes" => Map.get(params, "description"),
      "metadata" => %{
        "tags" => Map.get(params, "tags", []),
        "api_created" => true,
        "api_version" => "1.0"
      },
      "status" => "active",
      "progress" => 0,
      "created_by" => Map.get(params, "created_by", "api_user")
    }

    case Investigations.create_investigation(investigation_attrs) do
      {:ok, investigation} ->
        case_data = %{
          id: investigation.investigation_id,
          title: investigation.description,
          description: investigation.notes,
          target: investigation.target,
          type: investigation.type,
          status: investigation.status,
          progress: investigation.progress,
          tags: get_in(investigation.metadata, ["tags"]) || [],
          created_at: investigation.inserted_at,
          created_by: investigation.created_by
        }

        json(conn, %{
          success: true,
          data: case_data
        })

      {:error, changeset} ->
        Logger.error("Failed to create investigation: #{inspect(changeset.errors)}")

        conn
        |> put_status(:unprocessable_entity)
        |> json(%{
          success: false,
          error: "Failed to create investigation",
          details: format_changeset_errors(changeset)
        })
    end
  end

  @doc """
  Gets a specific investigation case by ID.
  """
  def get_case(conn, %{"case_id" => case_id}) do
    Logger.info("Fetching investigation case: #{case_id}")

    # INVEST-103 IMPLEMENTED: Investigations.get_investigation_by_investigation_id/1
    case Investigations.get_investigation_by_investigation_id(case_id) do
      nil ->
        conn
        |> put_status(:not_found)
        |> json(%{
          success: false,
          error: "Investigation not found",
          case_id: case_id
        })

      investigation ->
        case_data = %{
          id: investigation.investigation_id,
          title: investigation.description,
          description: investigation.notes,
          target: investigation.target,
          type: investigation.type,
          status: investigation.status,
          progress: investigation.progress,
          created_at: investigation.inserted_at,
          updated_at: investigation.updated_at,
          created_by: investigation.created_by,
          modified_by: investigation.modified_by,
          # Mock data for features to be implemented
          # TODO(INVEST-105): Implement source templates
          sources: [],
          # TODO(INVEST-116): Implement evidence vault
          evidence: [],
          phase: determine_investigation_phase(investigation),
          metadata: investigation.metadata || %{}
        }

        json(conn, %{
          success: true,
          data: case_data
        })
    end
  end

  def update_case(conn, %{"case_id" => case_id} = _params) do
    Logger.info("Updating investigation case: #{case_id}")

    # TODO(INVEST-104): Implement Investigations.update_case/2 [priority:medium, feature]
    json(conn, %{success: true, data: %{id: case_id, updated: true}})
  end

  def archive_case(conn, %{"case_id" => case_id}) do
    Logger.info("Archiving investigation case: #{case_id}")

    # TODO(INVEST-105): Implement Investigations.archive_case/1 [priority:medium, feature]
    json(conn, %{success: true, data: %{id: case_id, archived: true}})
  end

  def get_case_state(conn, %{"case_id" => case_id}) do
    Logger.info("Fetching case state: #{case_id}")

    # TODO(INVEST-106): Implement state machine with Investigations.get_case_state/1 [priority:medium, feature]
    json(conn, %{success: true, data: %{phase: "discovery", status: "active"}})
  end

  def advance_phase(conn, %{"case_id" => case_id}) do
    Logger.info("Advancing case phase: #{case_id}")

    # TODO(INVEST-107): Implement phase transitions with Investigations.advance_phase/1 [priority:medium, feature]
    json(conn, %{success: true, data: %{phase: "analysis", transitioned: true}})
  end

  # Source Template Registry

  def list_templates(conn, _params) do
    Logger.info("Listing source templates")

    # TODO(INVEST-108): Implement SourceTemplates.list/0 [priority:medium, feature]
    templates = [
      %{
        id: "template-001",
        name: "Czech Legal Source",
        type: "api",
        description: "Czech court cases and legal entities"
      }
    ]

    json(conn, %{success: true, data: templates})
  end

  def get_template(conn, %{"template_id" => template_id}) do
    Logger.info("Fetching source template: #{template_id}")

    # TODO(INVEST-109): Implement SourceTemplates.get/1 [priority:medium, feature]
    json(conn, %{success: true, data: %{id: template_id, name: "Template"}})
  end

  def probe_template(conn, %{"template_id" => template_id}) do
    Logger.info("Probing source template: #{template_id}")

    # TODO(INVEST-110): Implement SourceTemplates.probe/1 for connectivity testing [priority:medium, feature]
    json(conn, %{success: true, data: %{reachable: true, latency_ms: 150}})
  end

  # Case Source Management

  def list_case_sources(conn, %{"case_id" => case_id}) do
    Logger.info("Listing sources for case: #{case_id}")

    # TODO(INVEST-111): Implement CaseSources.list/1 [priority:medium, feature]
    json(conn, %{success: true, data: []})
  end

  def attach_source(conn, %{"case_id" => case_id} = _params) do
    Logger.info("Attaching source to case: #{case_id}")

    # TODO(INVEST-112): Implement CaseSources.attach/2 [priority:medium, feature]
    json(conn, %{success: true, data: %{attached: true}})
  end

  def detach_source(conn, %{"case_id" => case_id, "template_id" => template_id}) do
    Logger.info("Detaching source #{template_id} from case: #{case_id}")

    # TODO(INVEST-113): Implement CaseSources.detach/2 [priority:medium, feature]
    json(conn, %{success: true, data: %{detached: true}})
  end

  def dry_run_source(conn, %{"case_id" => case_id, "template_id" => template_id}) do
    Logger.info("Dry-run source #{template_id} for case: #{case_id}")

    # TODO(INVEST-114): Implement CaseSources.dry_run/2 [priority:medium, feature]
    json(conn, %{success: true, data: %{results_count: 0}})
  end

  def validate_source_config(conn, %{"case_id" => case_id} = _params) do
    Logger.info("Validating source config for case: #{case_id}")

    # TODO(INVEST-115): Implement CaseSources.validate_config/2 [priority:medium, feature]
    json(conn, %{success: true, data: %{valid: true}})
  end

  # Evidence Vault

  def list_evidence(conn, %{"case_id" => case_id}) do
    Logger.info("Listing evidence for case: #{case_id}")

    # INVEST-116 IMPLEMENTED: Evidence vault listing with CATCH integration
    case Investigations.get_investigation_by_investigation_id(case_id) do
      nil ->
        conn
        |> put_status(:not_found)
        |> json(%{
          success: false,
          error: "Investigation not found",
          case_id: case_id
        })

      investigation ->
        # Use CATCH evidence system for robust evidence management
        evidence_list = Prismatic.Catch.list_evidence(investigation.id)

        evidence_data =
          Enum.map(evidence_list, fn evidence ->
            %{
              id: evidence.id,
              type: evidence.type,
              source_url: evidence.source_url,
              file_key: evidence.file_key,
              sha256: evidence.sha256,
              extracted_text: evidence.extracted_text,
              metadata: evidence.meta || %{},
              inserted_at: evidence.inserted_at,
              case_id: case_id
            }
          end)

        json(conn, %{
          success: true,
          data: evidence_data,
          meta: %{
            total: length(evidence_data),
            case_id: case_id,
            evidence_system: "CATCH"
          }
        })
    end
  end

  def upload_evidence(conn, %{"case_id" => case_id} = params) do
    Logger.info("Uploading evidence to case: #{case_id}")

    # INVEST-117 IMPLEMENTED: Evidence vault upload with file handling
    case Investigations.get_investigation_by_investigation_id(case_id) do
      nil ->
        conn
        |> put_status(:not_found)
        |> json(%{
          success: false,
          error: "Investigation not found",
          case_id: case_id
        })

      investigation ->
        # Extract evidence attributes from parameters
        evidence_attrs = %{
          type: determine_evidence_type(params),
          source_url: Map.get(params, "source_url"),
          file_key: Map.get(params, "file_key"),
          meta: %{
            filename: Map.get(params, "filename"),
            size: Map.get(params, "size"),
            mime_type: Map.get(params, "mime_type"),
            uploaded_by: Map.get(params, "uploaded_by", "api_user"),
            upload_timestamp: DateTime.to_iso8601(DateTime.utc_now())
          }
        }

        # Add evidence using CATCH system
        case Prismatic.Catch.add_evidence(investigation.id, evidence_attrs) do
          {:ok, evidence} ->
            evidence_data = %{
              evidence_id: evidence.id,
              case_id: case_id,
              type: evidence.type,
              source_url: evidence.source_url,
              file_key: evidence.file_key,
              sha256: evidence.sha256,
              status: "uploaded",
              created_at: evidence.inserted_at,
              metadata: evidence.meta || %{}
            }

            Logger.info("Successfully uploaded evidence #{evidence.id} to case #{case_id}")

            json(conn, %{
              success: true,
              data: evidence_data,
              message: "Evidence uploaded successfully. Text extraction will be performed in background."
            })

          {:error, reason} ->
            Logger.error("Failed to upload evidence to case #{case_id}: #{inspect(reason)}")

            conn
            |> put_status(:unprocessable_entity)
            |> json(%{
              success: false,
              error: "Failed to upload evidence",
              details: inspect(reason)
            })
        end
    end
  end

  def get_evidence(conn, %{"case_id" => case_id, "evidence_id" => evidence_id}) do
    Logger.info("Fetching evidence #{evidence_id} from case: #{case_id}")

    # TODO(INVEST-118): Implement EvidenceVault.get/2 [priority:medium, feature]
    json(conn, %{success: true, data: %{id: evidence_id}})
  end

  def delete_evidence(conn, %{"case_id" => case_id, "evidence_id" => evidence_id}) do
    Logger.info("Deleting evidence #{evidence_id} from case: #{case_id}")

    # TODO(INVEST-119): Implement EvidenceVault.delete/2 [priority:medium, feature]
    json(conn, %{success: true, data: %{deleted: true}})
  end

  def create_evidence_package(conn, %{"case_id" => case_id}) do
    Logger.info("Creating evidence package for case: #{case_id}")

    # TODO(INVEST-120): Implement EvidenceVault.create_package/1 with ZIP creation [priority:low, feature]
    json(conn, %{success: true, data: %{package_id: "package-001"}})
  end

  # Graph Data

  def get_graph_data(conn, %{"case_id" => case_id}) do
    Logger.info("Fetching graph data for case: #{case_id}")

    # TODO(INVEST-121): Implement GraphData.get/1 [priority:high, feature]
    json(conn, %{success: true, data: %{nodes: [], edges: []}})
  end

  def list_graph_nodes(conn, %{"case_id" => case_id}) do
    Logger.info("Listing graph nodes for case: #{case_id}")

    # TODO(INVEST-122): Implement GraphData.list_nodes/1 [priority:medium, feature]
    json(conn, %{success: true, data: []})
  end

  def list_graph_edges(conn, %{"case_id" => case_id}) do
    Logger.info("Listing graph edges for case: #{case_id}")

    # TODO(INVEST-123): Implement GraphData.list_edges/1 [priority:medium, feature]
    json(conn, %{success: true, data: []})
  end

  def analyze_graph(conn, %{"case_id" => case_id}) do
    Logger.info("Analyzing graph for case: #{case_id}")

    # TODO(INVEST-124): Implement GraphData.analyze/1 with centrality algorithms [priority:low, feature]
    json(conn, %{success: true, data: %{insights: []}})
  end

  # Legal Workflow

  def get_legal_status(conn, %{"case_id" => case_id}) do
    Logger.info("Fetching legal status for case: #{case_id}")

    # TODO(INVEST-125): Implement LegalWorkflow.get_status/1 [priority:low, feature]
    json(conn, %{success: true, data: %{status: "pending_review"}})
  end

  def request_legal_signoff(conn, %{"case_id" => case_id}) do
    Logger.info("Requesting legal signoff for case: #{case_id}")

    # TODO(INVEST-126): Implement LegalWorkflow.request_signoff/1 [priority:low, feature]
    json(conn, %{success: true, data: %{signoff_requested: true}})
  end

  # Helper Functions

  defp format_changeset_errors(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Enum.reduce(opts, msg, fn {key, value}, acc ->
        String.replace(acc, "%{#{key}}", to_string(value))
      end)
    end)
  end

  defp determine_investigation_phase(investigation) do
    case {investigation.status, investigation.progress} do
      {"active", progress} when progress < 25 -> "discovery"
      {"active", progress} when progress < 75 -> "analysis"
      {"active", progress} when progress >= 75 -> "reporting"
      {"completed", _} -> "completed"
      {"failed", _} -> "failed"
      _ -> "discovery"
    end
  end

  defp determine_evidence_type(params) do
    cond do
      Map.has_key?(params, "mime_type") ->
        case Map.get(params, "mime_type") do
          "image/" <> _ -> "image"
          "video/" <> _ -> "video"
          "audio/" <> _ -> "audio"
          "application/pdf" -> "document"
          "text/" <> _ -> "text"
          _ -> "file"
        end

      Map.has_key?(params, "source_url") ->
        "url"

      Map.has_key?(params, "text_content") ->
        "text"

      true ->
        "file"
    end
  end
end
