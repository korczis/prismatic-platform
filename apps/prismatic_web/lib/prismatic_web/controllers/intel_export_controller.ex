defmodule PrismaticWeb.IntelExportController do
  @moduledoc """
  Intelligence Export API Controller - Handles export downloads and API access.

  Provides RESTful API endpoints for:
  - Export downloads with proper content types
  - Export metadata retrieval
  - Export listing with pagination
  - Export status checking
  - Secure access control (admin only)
  """

  use PrismaticWeb, :controller

  alias PrismaticWeb.Intelligence.Exporter

  require Logger

  # Public API endpoints

  @doc """
  Lists available exports with pagination and filtering.
  GET /api/intel-export
  """
  @spec index(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def index(conn, params) do
    limit = String.to_integer(params["limit"] || "50")
    offset = String.to_integer(params["offset"] || "0")

    # Ensure limits are reasonable
    limit = min(limit, 100)
    offset = max(offset, 0)

    case Exporter.list_exports(limit: limit, offset: offset) do
      {:ok, exports} ->
        conn
        |> put_resp_content_type("application/json")
        |> json(%{
          data: exports,
          pagination: %{
            limit: limit,
            offset: offset,
            total: length(exports)
          }
        })

      {:error, reason} ->
        conn
        |> put_status(:internal_server_error)
        |> json(%{error: "Failed to list exports", reason: inspect(reason)})
    end
  end

  @doc """
  Retrieves export metadata by ID.
  GET /api/intel-export/:id
  """
  @spec show(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def show(conn, %{"id" => export_id}) do
    case Exporter.get_export_status(export_id) do
      {:ok, export_info} ->
        conn
        |> put_resp_content_type("application/json")
        |> json(%{data: export_info})

      {:error, :export_not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Export not found"})

      {:error, reason} ->
        conn
        |> put_status(:internal_server_error)
        |> json(%{error: "Failed to retrieve export", reason: inspect(reason)})
    end
  end

  @doc """
  Downloads export content with appropriate content type and headers.
  GET /api/intel-export/:id/download
  """
  @spec download(term(), term()) :: term()
  def download(conn, %{"id" => export_id}) do
    case Exporter.get_export_content(export_id) do
      {:ok, content} ->
        {content_type, filename, file_content} = prepare_download_content(content, export_id)

        conn
        |> put_resp_content_type(content_type)
        |> put_resp_header("content-disposition", "attachment; filename=\"#{filename}\"")
        |> put_resp_header("cache-control", "private, no-cache")
        |> send_resp(200, file_content)

      {:error, :export_not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Export not found"})

      {:error, reason} ->
        Logger.error("Export download failed: #{export_id}, reason: #{inspect(reason)}")

        conn
        |> put_status(:internal_server_error)
        |> json(%{error: "Download failed", reason: inspect(reason)})
    end
  end

  @doc """
  Creates a new export via API.
  POST /api/intel-export
  """
  @spec create(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def create(conn, params) do
    with {:ok, scope} <- parse_scope(params["scope"]),
         {:ok, format} <- parse_format(params["format"]) do
      export_options = parse_export_options(params["options"] || %{})

      case Exporter.export_intelligence(scope, format, export_options) do
        {:ok, export_id} ->
          conn
          |> put_status(:created)
          |> put_resp_header("location", "/api/intel-export/#{export_id}")
          |> json(%{
            data: %{
              export_id: export_id,
              scope: scope,
              format: format,
              status: "started",
              created_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
            }
          })

        {:error, reason} ->
          conn
          |> put_status(:unprocessable_entity)
          |> json(%{error: "Failed to start export", reason: inspect(reason)})
      end
    else
      {:error, error_message} ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: error_message})
    end
  end

  @doc """
  Deletes an export by ID.
  DELETE /api/intel-export/:id
  """
  @spec delete(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def delete(conn, %{"id" => export_id}) do
    case Exporter.delete_export(export_id) do
      :ok ->
        conn
        |> put_status(:no_content)
        |> send_resp(204, "")

      {:error, :export_not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Export not found"})

      {:error, reason} ->
        conn
        |> put_status(:internal_server_error)
        |> json(%{error: "Failed to delete export", reason: inspect(reason)})
    end
  end

  @doc """
  Gets real-time export status with progress information.
  GET /api/intel-export/:id/status
  """
  @spec status(term(), term()) :: term()
  def status(conn, %{"id" => export_id}) do
    case Exporter.get_export_status(export_id) do
      {:ok, status} ->
        conn
        |> put_resp_content_type("application/json")
        |> json(%{data: status})

      {:error, :export_not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Export not found"})

      {:error, reason} ->
        conn
        |> put_status(:internal_server_error)
        |> json(%{error: "Failed to get status", reason: inspect(reason)})
    end
  end

  @doc """
  Gets export preview/summary without downloading full content.
  GET /api/intel-export/:id/preview
  """
  @spec preview(term(), term()) :: term()
  def preview(conn, %{"id" => export_id}) do
    case Exporter.get_export_content(export_id) do
      {:ok, content} ->
        preview_data = extract_preview_data(content)

        conn
        |> put_resp_content_type("application/json")
        |> json(%{data: preview_data})

      {:error, :export_not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Export not found"})

      {:error, reason} ->
        conn
        |> put_status(:internal_server_error)
        |> json(%{error: "Failed to get preview", reason: inspect(reason)})
    end
  end

  # Private helper functions

  defp prepare_download_content(content, export_id) do
    case content do
      %{format: :chunked, chunks: chunks, metadata: metadata} ->
        # Multi-chunk export - create ZIP file
        zip_content = create_chunked_export_zip(chunks, metadata)
        {"application/zip", "#{export_id}-chunked-export.zip", zip_content}

      %{format: :single, content: file_content, metadata: metadata} ->
        {content_type, extension} = determine_content_type_and_extension(metadata)
        filename = "#{export_id}-export.#{extension}"
        {content_type, filename, file_content}

      # Legacy format support
      content when is_binary(content) ->
        {"text/plain", "#{export_id}-export.txt", content}

      _ ->
        # JSON fallback
        json_content = Jason.encode!(content, pretty: true)
        {"application/json", "#{export_id}-export.json", json_content}
    end
  end

  defp create_chunked_export_zip(chunks, metadata) do
    files = [
      {"metadata.json", Jason.encode!(metadata, pretty: true)},
      {"README.md", generate_chunked_readme(chunks, metadata)}
    ]

    chunk_files =
      chunks
      |> Enum.with_index(1)
      |> Enum.map(fn {chunk, index} ->
        filename = "chunk-#{String.pad_leading(to_string(index), 2, "0")}-#{chunk.focus}.md"

        content = """
        # #{chunk.title}

        **Chunk ID**: #{chunk.chunk_id}
        **Focus**: #{chunk.focus}

        ---

        #{chunk.content}
        """

        {filename, content}
      end)

    all_files = files ++ chunk_files

    # Create ZIP in memory
    {:ok, {_filename, zip_binary}} = :zip.create("export.zip", all_files, [:memory])
    zip_binary
  end

  defp generate_chunked_readme(chunks, metadata) do
    """
    # Prismatic Platform Intelligence Export - Chunked Format

    This export has been split into multiple chunks for LLM analysis.

    ## Export Information
    - **Export ID**: #{metadata.export_id || "unknown"}
    - **Created**: #{metadata.export_timestamp || "unknown"}
    - **Total Chunks**: #{length(chunks)}
    - **Format**: Multi-chunk LLM-optimized

    ## Chunk Overview
    #{Enum.map_join(chunks, "\n", fn chunk -> "- **Chunk #{chunk.chunk_id}**: #{chunk.title} (Focus: #{chunk.focus})" end)}

    ## Usage Instructions
    1. Each chunk contains complete context for analysis
    2. Start with Chunk 1 (Strategic Overview) for background
    3. Process chunks sequentially or focus on specific areas
    4. Use cross-references to navigate between chunks

    ## Analysis Recommendations
    - Use each chunk independently for focused analysis
    - Combine insights across chunks for comprehensive understanding
    - Reference metadata.json for technical details

    ---
    Generated by Archer Supreme Intelligence Export System
    """
  end

  defp determine_content_type_and_extension(metadata) do
    case metadata.export_type do
      "llm_optimized" -> {"text/markdown", "md"}
      "markdown" -> {"text/markdown", "md"}
      "json" -> {"application/json", "json"}
      _ -> {"text/plain", "txt"}
    end
  end

  defp extract_preview_data(content) do
    case content do
      %{metadata: metadata, content: file_content} ->
        preview_content = String.slice(to_string(file_content), 0, 1000)

        %{
          metadata: metadata,
          content_preview: preview_content,
          content_truncated: String.length(to_string(file_content)) > 1000
        }

      %{format: :chunked, chunks: chunks, metadata: metadata} ->
        chunk_previews =
          chunks
          # Preview first 3 chunks
          |> Enum.take(3)
          |> Enum.map(fn chunk ->
            %{
              chunk_id: chunk.chunk_id,
              title: chunk.title,
              focus: chunk.focus,
              content_preview: String.slice(chunk.content, 0, 500)
            }
          end)

        %{
          metadata: metadata,
          format: "chunked",
          total_chunks: length(chunks),
          chunk_previews: chunk_previews
        }

      content when is_binary(content) ->
        %{
          content_preview: String.slice(content, 0, 1000),
          content_truncated: String.length(content) > 1000
        }

      _ ->
        %{
          content_preview: "Preview not available",
          content_truncated: false
        }
    end
  end

  defp parse_scope(scope) when is_binary(scope) do
    case String.to_existing_atom(scope) do
      atom when atom in [:full, :recent, :agents, :reports, :osint, :monetization] ->
        {:ok, atom}

      _ ->
        {:error, "Invalid scope. Must be one of: full, recent, agents, reports, osint, monetization"}
    end
  rescue
    ArgumentError ->
      {:error, "Invalid scope format"}
  end

  defp parse_scope(_), do: {:error, "Scope must be a string"}

  defp parse_format(format) when is_binary(format) do
    case String.to_existing_atom(format) do
      atom when atom in [:llm_optimized, :markdown, :json] ->
        {:ok, atom}

      _ ->
        {:error, "Invalid format. Must be one of: llm_optimized, markdown, json"}
    end
  rescue
    ArgumentError ->
      {:error, "Invalid format"}
  end

  defp parse_format(_), do: {:error, "Format must be a string"}

  defp parse_export_options(options) when is_map(options) do
    parsed_options = []

    # Parse target_model if present (safe atom conversion with whitelist)
    parsed_options =
      case options["target_model"] do
        "claude" ->
          [{:target_model, :claude} | parsed_options]

        "gpt4_turbo" ->
          [{:target_model, :gpt4_turbo} | parsed_options]

        "gpt4" ->
          [{:target_model, :gpt4} | parsed_options]

        nil ->
          parsed_options

        _ ->
          parsed_options
      end

    # Parse include_sensitive if present
    parsed_options =
      case options["include_sensitive"] do
        true -> [{:include_sensitive, true} | parsed_options]
        false -> [{:include_sensitive, false} | parsed_options]
        nil -> parsed_options
        _ -> parsed_options
      end

    # Parse analysis_focus if present (safe atom conversion with whitelist)
    parsed_options =
      case options["analysis_focus"] do
        "comprehensive" ->
          [{:analysis_focus, :comprehensive} | parsed_options]

        "architecture" ->
          [{:analysis_focus, :architecture} | parsed_options]

        "business" ->
          [{:analysis_focus, :business} | parsed_options]

        "security" ->
          [{:analysis_focus, :security} | parsed_options]

        nil ->
          parsed_options

        _ ->
          parsed_options
      end

    parsed_options
  end

  defp parse_export_options(_), do: []
end
