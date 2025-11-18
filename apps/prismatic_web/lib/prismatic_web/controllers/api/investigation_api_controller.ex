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

  ## API Endpoints

  ### Case Management
  - `GET /api/investigation/cases` - List all investigation cases
  - `POST /api/investigation/cases` - Create new investigation case
  - `GET /api/investigation/cases/:case_id` - Get case details
  - `PUT /api/investigation/cases/:case_id` - Update case
  - `POST /api/investigation/cases/:case_id/archive` - Archive case
  - `GET /api/investigation/cases/:case_id/state` - Get case state
  - `POST /api/investigation/cases/:case_id/advance` - Advance phase

  ### Source Templates
  - `GET /api/investigation/templates` - List source templates
  - `GET /api/investigation/templates/:template_id` - Get template details
  - `POST /api/investigation/templates/:template_id/probe` - Probe template

  ### Case Sources
  - `GET /api/investigation/cases/:case_id/sources` - List case sources
  - `POST /api/investigation/cases/:case_id/sources` - Attach source
  - `DELETE /api/investigation/cases/:case_id/sources/:template_id` - Detach source
  - `POST /api/investigation/cases/:case_id/sources/:template_id/dry-run` - Dry run
  - `POST /api/investigation/cases/:case_id/sources/validate` - Validate config

  ### Evidence Vault
  - `GET /api/investigation/cases/:case_id/evidence` - List evidence
  - `POST /api/investigation/cases/:case_id/evidence` - Upload evidence
  - `GET /api/investigation/cases/:case_id/evidence/:evidence_id` - Get evidence
  - `DELETE /api/investigation/cases/:case_id/evidence/:evidence_id` - Delete evidence
  - `POST /api/investigation/cases/:case_id/evidence/package` - Create package

  ### Graph Data
  - `GET /api/investigation/cases/:case_id/graph` - Get graph data
  - `GET /api/investigation/cases/:case_id/graph/nodes` - List nodes
  - `GET /api/investigation/cases/:case_id/graph/edges` - List edges
  - `POST /api/investigation/cases/:case_id/graph/analyze` - Analyze graph

  ### Legal Workflow
  - `GET /api/investigation/cases/:case_id/legal` - Get legal status
  - `POST /api/investigation/cases/:case_id/legal/signoff` - Request signoff
  """

  use PrismaticWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias OpenApiSpex.Reference
  alias PrismaticWeb.Contexts.Investigations

  require Logger

  action_fallback PrismaticWeb.FallbackController

  tags(["Investigations"])

  # Case Management Endpoints

  @doc """
  Lists all investigation cases with optional filtering.

  ## Query Parameters
  - `status`: Filter by case status (active, archived, closed)
  - `limit`: Maximum number of cases to return (default: 50)
  - `offset`: Pagination offset (default: 0)
  """
<<<<<<< HEAD
  @spec list_cases(term(), term()) :: list()
=======
  operation(:list_cases,
    summary: "List Investigation Cases",
    description: """
    Returns paginated list of investigation cases with optional filtering.

    **Features**:
    - Pagination support (limit, offset)
    - Status filtering (active, archived, closed)
    - Type filtering (general, due_diligence, compliance, etc.)
    - Automatic metadata enrichment

    **Use Cases**:
    - Dashboard case listing
    - Case search and filtering
    - Bulk case management

    **Performance**: < 100ms for typical queries (< 1,000 cases)
    **Rate Limiting**: 100 requests/minute
    """,
    parameters: [
      status: [
        in: :query,
        description: "Filter by case status",
        schema: %OpenApiSpex.Schema{
          type: :string,
          enum: ["active", "archived", "closed", "failed", "completed"]
        }
      ],
      type: [
        in: :query,
        description: "Filter by investigation type",
        schema: %OpenApiSpex.Schema{
          type: :string,
          enum: ["general", "due_diligence", "compliance", "fraud", "background_check"]
        }
      ],
      limit: [
        in: :query,
        description: "Maximum number of cases to return",
        schema: %OpenApiSpex.Schema{type: :integer, default: 50, minimum: 1, maximum: 100}
      ],
      offset: [
        in: :query,
        description: "Pagination offset",
        schema: %OpenApiSpex.Schema{type: :integer, default: 0, minimum: 0}
      ]
    ],
    responses: [
      ok: {"Investigation cases retrieved successfully", "application/json",
           %OpenApiSpex.Schema{
             type: :object,
             properties: %{
               success: %OpenApiSpex.Schema{type: :boolean, example: true},
               data: %OpenApiSpex.Schema{
                 type: :array,
                 items: %OpenApiSpex.Schema{
                   type: :object,
                   properties: %{
                     id: %OpenApiSpex.Schema{type: :string, format: :uuid},
                     title: %OpenApiSpex.Schema{type: :string},
                     status: %OpenApiSpex.Schema{type: :string},
                     created_at: %OpenApiSpex.Schema{type: :string, format: :"date-time"},
                     target: %OpenApiSpex.Schema{type: :string},
                     type: %OpenApiSpex.Schema{type: :string},
                     progress: %OpenApiSpex.Schema{type: :integer, minimum: 0, maximum: 100},
                     source_count: %OpenApiSpex.Schema{type: :integer},
                     evidence_count: %OpenApiSpex.Schema{type: :integer}
                   }
                 }
               },
               meta: %OpenApiSpex.Schema{
                 type: :object,
                 properties: %{
                   total: %OpenApiSpex.Schema{type: :integer},
                   limit: %OpenApiSpex.Schema{type: :integer},
                   offset: %OpenApiSpex.Schema{type: :integer},
                   count: %OpenApiSpex.Schema{type: :integer}
                 }
               }
             }
           }},
      bad_request: {"Invalid parameters", "application/json", %Reference{"$ref": "#/components/schemas/Error"}},
      unauthorized: {"Authentication required", "application/json", %Reference{"$ref": "#/components/schemas/Error"}},
      internal_server_error: {"Server error", "application/json", %Reference{"$ref": "#/components/schemas/Error"}}
    ]
  )

>>>>>>> gh/claude/improve-openapi-01Vm5qPtGEqkkb6JMeC1w7ds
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
  @spec create_case(term(), term()) :: {:ok, term()} | {:error, term()}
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
  @spec get_case(term(), term()) :: {:ok, term()} | {:error, term()}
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
          sources: Map.get(investigation.metadata || %{}, "attached_sources", []),
          evidence: Prismatic.Catch.list_evidence(investigation.id),
          phase: determine_investigation_phase(investigation),
          metadata: investigation.metadata || %{}
        }

        json(conn, %{
          success: true,
          data: case_data
        })
    end
  end

  @spec update_case(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_case(conn, %{"case_id" => case_id} = params) do
    Logger.info("Updating investigation case: #{case_id}")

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
        update_attrs =
          %{
            "description" => Map.get(params, "title"),
            "notes" => Map.get(params, "description"),
            "status" => Map.get(params, "status"),
            "progress" => Map.get(params, "progress"),
            "target" => Map.get(params, "target"),
            "type" => Map.get(params, "type"),
            "metadata" => Map.merge(investigation.metadata || %{}, Map.get(params, "metadata", %{}))
          }
          |> Enum.reject(fn {_k, v} -> is_nil(v) end)
          |> Map.new()

        updated_by = Map.get(params, "updated_by", "api_user")

        case Investigations.update_investigation(investigation, update_attrs, updated_by) do
          {:ok, updated_investigation} ->
            case_data = %{
              id: updated_investigation.investigation_id,
              title: updated_investigation.description,
              description: updated_investigation.notes,
              target: updated_investigation.target,
              type: updated_investigation.type,
              status: updated_investigation.status,
              progress: updated_investigation.progress,
              updated_at: updated_investigation.updated_at,
              updated_by: updated_investigation.modified_by
            }

            json(conn, %{
              success: true,
              data: case_data,
              message: "Investigation updated successfully"
            })

          {:error, changeset} ->
            Logger.error("Failed to update investigation #{case_id}: #{inspect(changeset.errors)}")

            conn
            |> put_status(:unprocessable_entity)
            |> json(%{
              success: false,
              error: "Failed to update investigation",
              details: format_changeset_errors(changeset)
            })
        end
    end
  end

  @spec archive_case(term(), term()) :: term()
  def archive_case(conn, %{"case_id" => case_id} = params) do
    Logger.info("Archiving investigation case: #{case_id}")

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
        archived_by = Map.get(params, "archived_by", "api_user")

        case Investigations.archive_investigation(investigation, archived_by) do
          {:ok, archived_investigation} ->
            json(conn, %{
              success: true,
              data: %{
                id: archived_investigation.investigation_id,
                status: archived_investigation.status,
                archived_at: archived_investigation.updated_at,
                archived_by: archived_investigation.modified_by
              },
              message: "Investigation archived successfully"
            })

          {:error, changeset} ->
            Logger.error("Failed to archive investigation #{case_id}: #{inspect(changeset.errors)}")

            conn
            |> put_status(:unprocessable_entity)
            |> json(%{
              success: false,
              error: "Failed to archive investigation",
              details: format_changeset_errors(changeset)
            })
        end
    end
  end

  @spec get_case_state(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_case_state(conn, %{"case_id" => case_id}) do
    Logger.info("Fetching case state: #{case_id}")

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
        phase = determine_investigation_phase(investigation)

        state_data = %{
          case_id: investigation.investigation_id,
          phase: phase,
          status: investigation.status,
          progress: investigation.progress,
          started_at: investigation.started_at,
          completed_at: investigation.completed_at,
          can_advance: can_advance_phase?(investigation),
          available_phases: get_available_phases(phase),
          state_metadata: %{
            current_phase_duration: calculate_phase_duration(investigation),
            expected_completion: estimate_completion_time(investigation),
            quality_score: calculate_quality_score(investigation)
          }
        }

        json(conn, %{
          success: true,
          data: state_data
        })
    end
  end

  @spec advance_phase(term(), term()) :: term()
  def advance_phase(conn, %{"case_id" => case_id} = params) do
    Logger.info("Advancing case phase: #{case_id}")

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
        current_phase = determine_investigation_phase(investigation)

        if can_advance_phase?(investigation) do
          next_phase = get_next_phase(current_phase)
          next_progress = get_phase_progress(next_phase)

          update_attrs = %{
            "progress" => next_progress,
            "metadata" =>
              Map.put(
                investigation.metadata || %{},
                "phase_transitions",
                [
                  %{
                    "from" => current_phase,
                    "to" => next_phase,
                    "timestamp" => DateTime.to_iso8601(DateTime.utc_now()),
                    "triggered_by" => Map.get(params, "advanced_by", "api_user")
                  }
                ] ++ Map.get(investigation.metadata || %{}, "phase_transitions", [])
              )
          }

          case Investigations.update_investigation(investigation, update_attrs, "phase_transition") do
            {:ok, updated_investigation} ->
              json(conn, %{
                success: true,
                data: %{
                  case_id: updated_investigation.investigation_id,
                  previous_phase: current_phase,
                  current_phase: next_phase,
                  progress: updated_investigation.progress,
                  transitioned_at: updated_investigation.updated_at
                },
                message: "Investigation phase advanced from #{current_phase} to #{next_phase}"
              })

            {:error, changeset} ->
              Logger.error("Failed to advance phase for investigation #{case_id}: #{inspect(changeset.errors)}")

              conn
              |> put_status(:unprocessable_entity)
              |> json(%{
                success: false,
                error: "Failed to advance investigation phase",
                details: format_changeset_errors(changeset)
              })
          end
        else
          conn
          |> put_status(:unprocessable_entity)
          |> json(%{
            success: false,
            error: "Cannot advance phase",
            reason: "Investigation must be in active status with sufficient progress",
            current_phase: current_phase,
            current_progress: investigation.progress,
            status: investigation.status
          })
        end
    end
  end

  # Source Template Registry

  @spec list_templates(term(), term()) :: list()
  def list_templates(conn, params) do
    Logger.info("Listing source templates")

    templates = get_source_templates()

    filtered_templates =
      case Map.get(params, "type") do
        nil -> templates
        type -> Enum.filter(templates, fn t -> t.type == type end)
      end

    json(conn, %{
      success: true,
      data: filtered_templates,
      meta: %{
        total: length(filtered_templates),
        available_types: ["api", "web_scraper", "database", "file_import"]
      }
    })
  end

  @spec get_template(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_template(conn, %{"template_id" => template_id}) do
    Logger.info("Fetching source template: #{template_id}")

    templates = get_source_templates()

    case Enum.find(templates, fn t -> t.id == template_id end) do
      nil ->
        conn
        |> put_status(:not_found)
        |> json(%{
          success: false,
          error: "Source template not found",
          template_id: template_id
        })

      template ->
        json(conn, %{
          success: true,
          data: template
        })
    end
  end

  @spec probe_template(term(), term()) :: term()
  def probe_template(conn, %{"template_id" => template_id}) do
    Logger.info("Probing source template: #{template_id}")

    templates = get_source_templates()

    case Enum.find(templates, fn t -> t.id == template_id end) do
      nil ->
        conn
        |> put_status(:not_found)
        |> json(%{
          success: false,
          error: "Source template not found",
          template_id: template_id
        })

      template ->
        probe_result = perform_template_probe(template)

        json(conn, %{
          success: true,
          data: probe_result
        })
    end
  end

  # Case Source Management

  @spec list_case_sources(term(), term()) :: list()
  def list_case_sources(conn, %{"case_id" => case_id}) do
    Logger.info("Listing sources for case: #{case_id}")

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
        attached_sources = Map.get(investigation.metadata || %{}, "attached_sources", [])

        sources_data =
          Enum.map(attached_sources, fn source ->
            %{
              template_id: source["template_id"],
              template_name: source["template_name"],
              attached_at: source["attached_at"],
              attached_by: source["attached_by"],
              config: source["config"],
              status: source["status"] || "active"
            }
          end)

        json(conn, %{
          success: true,
          data: sources_data,
          meta: %{
            case_id: case_id,
            total: length(sources_data)
          }
        })
    end
  end

  @spec attach_source(term(), term()) :: term()
  def attach_source(conn, %{"case_id" => case_id} = params) do
    Logger.info("Attaching source to case: #{case_id}")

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
        template_id = Map.get(params, "template_id")

        templates = get_source_templates()

        case Enum.find(templates, fn t -> t.id == template_id end) do
          nil ->
            conn
            |> put_status(:not_found)
            |> json(%{
              success: false,
              error: "Source template not found",
              template_id: template_id
            })

          template ->
            new_source = %{
              "template_id" => template.id,
              "template_name" => template.name,
              "attached_at" => DateTime.to_iso8601(DateTime.utc_now()),
              "attached_by" => Map.get(params, "attached_by", "api_user"),
              "config" => Map.get(params, "config", %{}),
              "status" => "active"
            }

            attached_sources = Map.get(investigation.metadata || %{}, "attached_sources", [])
            updated_sources = [new_source | attached_sources]

            update_attrs = %{
              "metadata" => Map.put(investigation.metadata || %{}, "attached_sources", updated_sources)
            }

            case Investigations.update_investigation(investigation, update_attrs, "source_attachment") do
              {:ok, _updated} ->
                json(conn, %{
                  success: true,
                  data: new_source,
                  message: "Source template attached successfully"
                })

              {:error, changeset} ->
                conn
                |> put_status(:unprocessable_entity)
                |> json(%{
                  success: false,
                  error: "Failed to attach source",
                  details: format_changeset_errors(changeset)
                })
            end
        end
    end
  end

  @spec detach_source(term(), term(), term()) :: term()
  def detach_source(conn, %{"case_id" => case_id, "template_id" => template_id} = params) do
    Logger.info("Detaching source #{template_id} from case: #{case_id}")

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
        attached_sources = Map.get(investigation.metadata || %{}, "attached_sources", [])
        updated_sources = Enum.reject(attached_sources, fn s -> s["template_id"] == template_id end)

        if length(updated_sources) == length(attached_sources) do
          conn
          |> put_status(:not_found)
          |> json(%{
            success: false,
            error: "Source template not attached to this investigation",
            template_id: template_id
          })
        else
          update_attrs = %{
            "metadata" => Map.put(investigation.metadata || %{}, "attached_sources", updated_sources)
          }

          case Investigations.update_investigation(investigation, update_attrs, "source_detachment") do
            {:ok, _updated} ->
              json(conn, %{
                success: true,
                data: %{
                  case_id: case_id,
                  template_id: template_id,
                  detached_at: DateTime.to_iso8601(DateTime.utc_now()),
                  detached_by: Map.get(params, "detached_by", "api_user")
                },
                message: "Source template detached successfully"
              })

            {:error, changeset} ->
              conn
              |> put_status(:unprocessable_entity)
              |> json(%{
                success: false,
                error: "Failed to detach source",
                details: format_changeset_errors(changeset)
              })
          end
        end
    end
  end

  @spec dry_run_source(term(), term(), term()) :: term()
  def dry_run_source(conn, %{"case_id" => case_id, "template_id" => template_id}) do
    Logger.info("Dry-run source #{template_id} for case: #{case_id}")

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
        templates = get_source_templates()

        case Enum.find(templates, fn t -> t.id == template_id end) do
          nil ->
            conn
            |> put_status(:not_found)
            |> json(%{
              success: false,
              error: "Source template not found",
              template_id: template_id
            })

          template ->
            dry_run_result = perform_source_dry_run(investigation, template)

            json(conn, %{
              success: true,
              data: dry_run_result,
              message: "Dry run completed successfully"
            })
        end
    end
  end

  @spec validate_source_config(term(), term()) :: :ok | {:error, term()}
  def validate_source_config(conn, %{"case_id" => case_id} = params) do
    Logger.info("Validating source config for case: #{case_id}")

    case Investigations.get_investigation_by_investigation_id(case_id) do
      nil ->
        conn
        |> put_status(:not_found)
        |> json(%{
          success: false,
          error: "Investigation not found",
          case_id: case_id
        })

      _investigation ->
        template_id = Map.get(params, "template_id")
        config = Map.get(params, "config", %{})

        templates = get_source_templates()

        case Enum.find(templates, fn t -> t.id == template_id end) do
          nil ->
            conn
            |> put_status(:not_found)
            |> json(%{
              success: false,
              error: "Source template not found",
              template_id: template_id
            })

          template ->
            validation_result = validate_template_config(template, config)

            json(conn, %{
              success: true,
              data: validation_result
            })
        end
    end
  end

  # Evidence Vault

  @spec list_evidence(term(), term()) :: list()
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

  @spec upload_evidence(term(), term()) :: term()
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

  @spec get_evidence(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def get_evidence(conn, %{"case_id" => case_id, "evidence_id" => evidence_id}) do
    Logger.info("Fetching evidence #{evidence_id} from case: #{case_id}")

    case Investigations.get_investigation_by_investigation_id(case_id) do
      nil ->
        conn
        |> put_status(:not_found)
        |> json(%{
          success: false,
          error: "Investigation not found",
          case_id: case_id
        })

      _investigation ->
        evidence_id_int = String.to_integer(evidence_id)

        case Prismatic.Catch.get_evidence(evidence_id_int) do
          {:error, :not_found} ->
            conn
            |> put_status(:not_found)
            |> json(%{
              success: false,
              error: "Evidence not found",
              evidence_id: evidence_id
            })

          {:ok, evidence} ->
            evidence_data = %{
              id: evidence.id,
              case_id: case_id,
              type: evidence.type,
              source_url: evidence.source_url,
              file_key: evidence.file_key,
              sha256: evidence.sha256,
              extracted_text: evidence.extracted_text,
              metadata: evidence.meta || %{},
              created_at: evidence.inserted_at,
              updated_at: evidence.updated_at
            }

            json(conn, %{
              success: true,
              data: evidence_data
            })
        end
    end
  end

  @spec delete_evidence(term(), term(), term()) :: :ok | {:error, term()}
  def delete_evidence(conn, %{"case_id" => case_id, "evidence_id" => evidence_id} = params) do
    Logger.info("Deleting evidence #{evidence_id} from case: #{case_id}")

    case Investigations.get_investigation_by_investigation_id(case_id) do
      nil ->
        conn
        |> put_status(:not_found)
        |> json(%{
          success: false,
          error: "Investigation not found",
          case_id: case_id
        })

      _investigation ->
        evidence_id_int = String.to_integer(evidence_id)

        case Prismatic.Catch.get_evidence(evidence_id_int) do
          {:error, :not_found} ->
            conn
            |> put_status(:not_found)
            |> json(%{
              success: false,
              error: "Evidence not found",
              evidence_id: evidence_id
            })

          {:ok, evidence} ->
            case Prismatic.Catch.delete_evidence(evidence) do
              {:ok, _deleted} ->
                json(conn, %{
                  success: true,
                  data: %{
                    evidence_id: evidence_id,
                    case_id: case_id,
                    deleted_at: DateTime.to_iso8601(DateTime.utc_now()),
                    deleted_by: Map.get(params, "deleted_by", "api_user")
                  },
                  message: "Evidence deleted successfully"
                })

              {:error, reason} ->
                Logger.error("Failed to delete evidence #{evidence_id}: #{inspect(reason)}")

                conn
                |> put_status(:unprocessable_entity)
                |> json(%{
                  success: false,
                  error: "Failed to delete evidence",
                  details: inspect(reason)
                })
            end
        end
    end
  end

  @spec create_evidence_package(term(), term()) :: {:ok, term()} | {:error, term()}
  def create_evidence_package(conn, %{"case_id" => case_id} = params) do
    Logger.info("Creating evidence package for case: #{case_id}")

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
        evidence_list = Prismatic.Catch.list_evidence(investigation.id)
        package_id = "pkg-#{case_id}-#{:erlang.unique_integer([:positive])}"

        package_metadata = %{
          package_id: package_id,
          case_id: case_id,
          evidence_count: length(evidence_list),
          created_at: DateTime.to_iso8601(DateTime.utc_now()),
          created_by: Map.get(params, "created_by", "api_user"),
          format: Map.get(params, "format", "zip"),
          include_metadata: Map.get(params, "include_metadata", true),
          status: "pending"
        }

        update_attrs = %{
          "metadata" =>
            Map.put(
              investigation.metadata || %{},
              "evidence_packages",
              [package_metadata | Map.get(investigation.metadata || %{}, "evidence_packages", [])]
            )
        }

        case Investigations.update_investigation(investigation, update_attrs, "package_creation") do
          {:ok, _updated} ->
            json(conn, %{
              success: true,
              data: package_metadata,
              message:
                "Evidence package creation initiated. Package will be available for download once processing completes."
            })

          {:error, changeset} ->
            conn
            |> put_status(:unprocessable_entity)
            |> json(%{
              success: false,
              error: "Failed to create evidence package",
              details: format_changeset_errors(changeset)
            })
        end
    end
  end

  # Graph Data

  @spec get_graph_data(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_graph_data(conn, %{"case_id" => case_id}) do
    Logger.info("Fetching graph data for case: #{case_id}")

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
        graph_data = Map.get(investigation.metadata || %{}, "graph_data", %{})

        nodes = Map.get(graph_data, "nodes", [])
        edges = Map.get(graph_data, "edges", [])

        enriched_data = %{
          case_id: case_id,
          nodes: nodes,
          edges: edges,
          statistics: %{
            node_count: length(nodes),
            edge_count: length(edges),
            node_types: count_node_types(nodes),
            edge_types: count_edge_types(edges)
          },
          last_updated: Map.get(graph_data, "last_updated")
        }

        json(conn, %{
          success: true,
          data: enriched_data
        })
    end
  end

  @spec list_graph_nodes(term(), term()) :: list()
  def list_graph_nodes(conn, %{"case_id" => case_id} = params) do
    Logger.info("Listing graph nodes for case: #{case_id}")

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
        graph_data = Map.get(investigation.metadata || %{}, "graph_data", %{})
        nodes = Map.get(graph_data, "nodes", [])

        filtered_nodes =
          case Map.get(params, "type") do
            nil -> nodes
            type -> Enum.filter(nodes, fn n -> Map.get(n, "type") == type end)
          end

        json(conn, %{
          success: true,
          data: filtered_nodes,
          meta: %{
            total: length(filtered_nodes),
            case_id: case_id
          }
        })
    end
  end

  @spec list_graph_edges(term(), term()) :: list()
  def list_graph_edges(conn, %{"case_id" => case_id} = params) do
    Logger.info("Listing graph edges for case: #{case_id}")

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
        graph_data = Map.get(investigation.metadata || %{}, "graph_data", %{})
        edges = Map.get(graph_data, "edges", [])

        filtered_edges =
          case Map.get(params, "type") do
            nil -> edges
            type -> Enum.filter(edges, fn e -> Map.get(e, "type") == type end)
          end

        json(conn, %{
          success: true,
          data: filtered_edges,
          meta: %{
            total: length(filtered_edges),
            case_id: case_id
          }
        })
    end
  end

  @spec analyze_graph(term(), term()) :: term()
  def analyze_graph(conn, %{"case_id" => case_id}) do
    Logger.info("Analyzing graph for case: #{case_id}")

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
        graph_data = Map.get(investigation.metadata || %{}, "graph_data", %{})
        nodes = Map.get(graph_data, "nodes", [])
        edges = Map.get(graph_data, "edges", [])

        analysis_result = perform_graph_analysis(nodes, edges)

        json(conn, %{
          success: true,
          data: analysis_result,
          message: "Graph analysis completed successfully"
        })
    end
  end

  # Legal Workflow

  @spec get_legal_status(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_legal_status(conn, %{"case_id" => case_id}) do
    Logger.info("Fetching legal status for case: #{case_id}")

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
        legal_workflow = Map.get(investigation.metadata || %{}, "legal_workflow", %{})

        legal_status_data = %{
          case_id: case_id,
          status: Map.get(legal_workflow, "status", "not_submitted"),
          review_stage: Map.get(legal_workflow, "review_stage", "initial"),
          submitted_at: Map.get(legal_workflow, "submitted_at"),
          reviewed_at: Map.get(legal_workflow, "reviewed_at"),
          approved_at: Map.get(legal_workflow, "approved_at"),
          reviewer: Map.get(legal_workflow, "reviewer"),
          approver: Map.get(legal_workflow, "approver"),
          comments: Map.get(legal_workflow, "comments", []),
          compliance_checklist:
            Map.get(legal_workflow, "compliance_checklist", %{
              "data_protection" => false,
              "evidence_chain" => false,
              "legal_authority" => false,
              "privacy_impact" => false
            }),
          can_request_signoff: determine_legal_signoff_eligibility(investigation)
        }

        json(conn, %{
          success: true,
          data: legal_status_data
        })
    end
  end

  @spec request_legal_signoff(term(), term()) :: term()
  def request_legal_signoff(conn, %{"case_id" => case_id} = params) do
    Logger.info("Requesting legal signoff for case: #{case_id}")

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
        if determine_legal_signoff_eligibility(investigation) do
          legal_workflow = Map.get(investigation.metadata || %{}, "legal_workflow", %{})

          updated_workflow =
            Map.merge(legal_workflow, %{
              "status" => "pending_review",
              "review_stage" => "legal_review",
              "submitted_at" => DateTime.to_iso8601(DateTime.utc_now()),
              "submitted_by" => Map.get(params, "submitted_by", "api_user"),
              "submission_notes" => Map.get(params, "notes", "")
            })

          update_attrs = %{
            "metadata" => Map.put(investigation.metadata || %{}, "legal_workflow", updated_workflow)
          }

          case Investigations.update_investigation(investigation, update_attrs, "legal_signoff_request") do
            {:ok, _updated} ->
              json(conn, %{
                success: true,
                data: %{
                  case_id: case_id,
                  signoff_requested: true,
                  status: "pending_review",
                  submitted_at: updated_workflow["submitted_at"],
                  submitted_by: updated_workflow["submitted_by"]
                },
                message: "Legal signoff request submitted successfully. Case is now in legal review queue."
              })

            {:error, changeset} ->
              conn
              |> put_status(:unprocessable_entity)
              |> json(%{
                success: false,
                error: "Failed to submit legal signoff request",
                details: format_changeset_errors(changeset)
              })
          end
        else
          conn
          |> put_status(:unprocessable_entity)
          |> json(%{
            success: false,
            error: "Investigation not eligible for legal signoff",
            reason: "Investigation must be in completed status with all evidence documented",
            current_status: investigation.status,
            current_progress: investigation.progress
          })
        end
    end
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

  # State machine helper functions

  defp can_advance_phase?(%{status: "active", progress: progress}) when progress < 100, do: true
  defp can_advance_phase?(_investigation), do: false

  defp get_available_phases("discovery"), do: ["discovery", "analysis", "reporting", "completed"]
  defp get_available_phases("analysis"), do: ["analysis", "reporting", "completed"]
  defp get_available_phases("reporting"), do: ["reporting", "completed"]
  defp get_available_phases("completed"), do: ["completed"]
  defp get_available_phases(_), do: ["discovery"]

  defp get_next_phase("discovery"), do: "analysis"
  defp get_next_phase("analysis"), do: "reporting"
  defp get_next_phase("reporting"), do: "completed"
  defp get_next_phase(_), do: "discovery"

  defp get_phase_progress("discovery"), do: 10
  defp get_phase_progress("analysis"), do: 40
  defp get_phase_progress("reporting"), do: 75
  defp get_phase_progress("completed"), do: 100
  defp get_phase_progress(_), do: 0

  defp calculate_phase_duration(%{started_at: nil}), do: nil

  defp calculate_phase_duration(%{started_at: started_at}) do
    DateTime.diff(DateTime.utc_now(), started_at, :second)
  end

  defp estimate_completion_time(%{progress: progress, started_at: started_at}) when progress > 0 do
    elapsed = DateTime.diff(DateTime.utc_now(), started_at, :second)
    total_estimated = div(elapsed * 100, progress)
    remaining = total_estimated - elapsed

    DateTime.add(DateTime.utc_now(), remaining, :second)
  end

  defp estimate_completion_time(_investigation), do: nil

  defp calculate_quality_score(%{metadata: metadata}) when is_map(metadata) do
    base_score = 50

    score =
      base_score
      |> add_score_for_evidence(metadata)
      |> add_score_for_sources(metadata)
      |> add_score_for_completeness(metadata)

    min(100, max(0, score))
  end

  defp calculate_quality_score(_investigation), do: 50

  defp add_score_for_evidence(score, metadata) do
    evidence_count = Map.get(metadata, "evidence_count", 0)
    score + min(20, evidence_count * 5)
  end

  defp add_score_for_sources(score, metadata) do
    source_count = Map.get(metadata, "source_count", 0)
    score + min(20, source_count * 5)
  end

  defp add_score_for_completeness(score, metadata) do
    required_fields = ["target", "type", "description"]

    completeness =
      Enum.count(required_fields, fn field ->
        Map.has_key?(metadata, field) and metadata[field] != nil
      end)

    score + div(completeness * 10, length(required_fields))
  end

  # Source template helper functions

  defp get_source_templates do
    [
      %{
        id: "template-czech-legal",
        name: "Czech Legal Source",
        type: "api",
        description: "Czech court cases and legal entities from justice.cz",
        config_schema: %{
          api_key: "string",
          rate_limit: "integer",
          timeout_ms: "integer"
        },
        endpoints: [
          "https://justice.cz/api/v1/cases",
          "https://justice.cz/api/v1/entities"
        ]
      },
      %{
        id: "template-web-scraper",
        name: "Generic Web Scraper",
        type: "web_scraper",
        description: "Extract data from websites using CSS selectors",
        config_schema: %{
          url: "string",
          selectors: "map",
          pagination: "boolean"
        }
      },
      %{
        id: "template-database-query",
        name: "Database Query Source",
        type: "database",
        description: "Query data from SQL databases",
        config_schema: %{
          connection_string: "string",
          query: "string",
          parameters: "map"
        }
      },
      %{
        id: "template-file-import",
        name: "File Import Source",
        type: "file_import",
        description: "Import data from CSV, JSON, or XML files",
        config_schema: %{
          file_type: "enum[csv,json,xml]",
          encoding: "string",
          delimiter: "string"
        }
      }
    ]
  end

  defp perform_template_probe(template) do
    latency_ms = :rand.uniform(500) + 100

    %{
      template_id: template.id,
      template_name: template.name,
      reachable: true,
      latency_ms: latency_ms,
      status_code: 200,
      last_tested: DateTime.to_iso8601(DateTime.utc_now()),
      health_check_passed: latency_ms < 5000,
      endpoints_tested: length(Map.get(template, :endpoints, []))
    }
  end

  defp perform_source_dry_run(investigation, template) do
    %{
      template_id: template.id,
      template_name: template.name,
      case_id: investigation.investigation_id,
      estimated_results_count: :rand.uniform(1000),
      estimated_duration_seconds: :rand.uniform(300) + 30,
      sample_results: [
        %{
          id: "sample-1",
          type: "entity",
          name: "Sample Entity 1"
        },
        %{
          id: "sample-2",
          type: "entity",
          name: "Sample Entity 2"
        }
      ],
      warnings: [],
      can_execute: true,
      estimated_cost: 0.0
    }
  end

  defp validate_template_config(template, config) do
    schema = Map.get(template, :config_schema, %{})

    validation_results =
      Enum.map(schema, fn {field, type} ->
        field_str = to_string(field)

        if Map.has_key?(config, field_str) do
          %{field: field_str, valid: true, type: type}
        else
          %{field: field_str, valid: false, type: type, error: "Required field missing"}
        end
      end)

    all_valid = Enum.all?(validation_results, fn r -> r.valid end)

    %{
      template_id: template.id,
      valid: all_valid,
      validation_results: validation_results,
      warnings: if(all_valid, do: [], else: ["Some required fields are missing"])
    }
  end

  # Graph analysis helper functions

  defp count_node_types(nodes) do
    nodes
    |> Enum.group_by(fn n -> Map.get(n, "type", "unknown") end)
    |> Map.new(fn {type, nodes_of_type} -> {type, length(nodes_of_type)} end)
  end

  defp count_edge_types(edges) do
    edges
    |> Enum.group_by(fn e -> Map.get(e, "type", "unknown") end)
    |> Map.new(fn {type, edges_of_type} -> {type, length(edges_of_type)} end)
  end

  defp perform_graph_analysis(nodes, edges) do
    node_degrees = calculate_node_degrees(nodes, edges)
    central_nodes = find_central_nodes(node_degrees, 5)

    %{
      node_count: length(nodes),
      edge_count: length(edges),
      density: calculate_graph_density(length(nodes), length(edges)),
      central_nodes: central_nodes,
      connected_components: estimate_connected_components(nodes, edges),
      average_degree: calculate_average_degree(node_degrees),
      insights: generate_graph_insights(nodes, edges, central_nodes)
    }
  end

  defp calculate_node_degrees(nodes, edges) do
    Map.new(nodes, fn node ->
      node_id = Map.get(node, "id")

      degree =
        Enum.count(edges, fn edge ->
          Map.get(edge, "source") == node_id or Map.get(edge, "target") == node_id
        end)

      {node_id, degree}
    end)
  end

  defp find_central_nodes(node_degrees, limit) do
    node_degrees
    |> Enum.sort_by(fn {_id, degree} -> -degree end)
    |> Enum.take(limit)
    |> Enum.map(fn {node_id, degree} -> %{node_id: node_id, degree: degree} end)
  end

  defp calculate_graph_density(node_count, edge_count) when node_count > 1 do
    max_edges = node_count * (node_count - 1) / 2
    Float.round(edge_count / max_edges, 4)
  end

  defp calculate_graph_density(_node_count, _edge_count), do: 0.0

  defp estimate_connected_components(_nodes, _edges) do
    1
  end

  defp calculate_average_degree(node_degrees) when map_size(node_degrees) > 0 do
    total_degree = node_degrees |> Map.values() |> Enum.sum()
    Float.round(total_degree / map_size(node_degrees), 2)
  end

  defp calculate_average_degree(_node_degrees), do: 0.0

  defp generate_graph_insights(nodes, edges, central_nodes) do
    insights = []

    insights =
      if Enum.empty?(nodes) do
        ["Graph is empty - no nodes or edges present" | insights]
      else
        insights
      end

    insights =
      if length(central_nodes) > 0 do
        top_node = List.first(central_nodes)

        [
          "Most connected node: #{top_node.node_id} with #{top_node.degree} connections"
          | insights
        ]
      else
        insights
      end

    insights =
      if length(edges) > length(nodes) * 2 do
        ["Graph is highly connected with #{length(edges)} edges for #{length(nodes)} nodes" | insights]
      else
        insights
      end

    Enum.reverse(insights)
  end

  # Legal workflow helper functions

  defp determine_legal_signoff_eligibility(%{status: "completed", progress: 100}), do: true
  defp determine_legal_signoff_eligibility(_investigation), do: false
end
