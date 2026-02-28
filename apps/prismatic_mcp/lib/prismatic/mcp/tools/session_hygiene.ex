defmodule Prismatic.MCP.Tools.SessionHygiene do
  @moduledoc """
  Production MCP Tools for Session Hygiene Operations (PLAT-103).

  Provides Model Context Protocol (MCP) tools for managing session context files,
  including compression, archival, and health monitoring.

  ## Overview

  This module implements automatic session compressor enforcement as part of
  ABSOLUTE ENFORCEMENT v6.0. It enables Claude Code instances to monitor and
  manage session context file hygiene through MCP tool calls.

  ## Tool Categories

  ### Monitoring Tools
  - `session.status` - Get current session hygiene status
  - `session.stats` - Get detailed session statistics
  - `session.list` - List all session files with metadata

  ### Compression Tools
  - `session.compress` - Compress a specific session file
  - `session.compress_large` - Auto-compress all large sessions

  ### Archival Tools
  - `session.archive` - Archive a specific session file
  - `session.archive_old` - Auto-archive all old sessions

  ### Health Tools
  - `session.health` - Get health status of session directory
  - `session.cleanup` - Run full cleanup (compress + archive)

  ## Configuration

  - Size threshold: 100KB (require compression)
  - Warning threshold: 75KB (advisory)
  - Age limit: 30 days (archive)
  - Max active sessions: 50
  - Max total size: 50MB

  ## Response Format

  All successful operations return:

      {:ok, %{
        "success" => true,
        "data" => %{...},
        "metadata" => %{
          "timestamp" => "2025-12-11T...",
          "execution_time_ms" => 1.2,
          "operation" => "compress"
        }
      }}

  ## Examples

      # Via MCP JSON-RPC
      {
        "jsonrpc": "2.0",
        "method": "tools/call",
        "params": {
          "name": "session.status",
          "arguments": {}
        }
      }

      # Via direct call
      {:ok, result} = SessionHygiene.execute_tool("session.status", %{})
  """

  require Logger

  @vsn "1.0.0"

  @session_dir ".claude/session-context"
  @archive_dir ".claude/session-context/archive"
  @compressed_dir ".claude/session-context/compressed"

  # Thresholds
  @size_threshold_kb 100
  @warn_threshold_kb 75
  @max_active_sessions 50
  @session_age_days 30
  @total_dir_size_mb 50

  # Error codes
  @error_file_not_found "FILE_NOT_FOUND"
  @error_compression_failed "COMPRESSION_FAILED"
  @error_archive_failed "ARCHIVE_FAILED"
  @error_invalid_params "INVALID_PARAMS"

  # ===========================================================================
  # Tool Definitions
  # ===========================================================================

  @doc """
  Returns the list of available session hygiene tools with their schemas.
  """
  @spec list_tools() :: [map()]
  def list_tools do
    [
      # Monitoring Tools
      %{
        name: "session.status",
        description: "Get current session hygiene status and violation count",
        inputSchema: %{
          type: "object",
          properties: %{},
          required: []
        }
      },
      %{
        name: "session.stats",
        description: "Get detailed session statistics including sizes and ages",
        inputSchema: %{
          type: "object",
          properties: %{
            verbose: %{
              type: "boolean",
              description: "Include per-file details",
              default: false
            }
          },
          required: []
        }
      },
      %{
        name: "session.list",
        description: "List all session files with metadata",
        inputSchema: %{
          type: "object",
          properties: %{
            sort_by: %{
              type: "string",
              enum: ["name", "size", "age"],
              description: "Sort order for sessions",
              default: "name"
            },
            limit: %{
              type: "integer",
              description: "Maximum number of sessions to return",
              default: 50
            }
          },
          required: []
        }
      },

      # Compression Tools
      %{
        name: "session.compress",
        description: "Compress a specific session file",
        inputSchema: %{
          type: "object",
          properties: %{
            file: %{
              type: "string",
              description: "Session filename or path to compress"
            }
          },
          required: ["file"]
        }
      },
      %{
        name: "session.compress_large",
        description: "Auto-compress all sessions exceeding size threshold",
        inputSchema: %{
          type: "object",
          properties: %{
            threshold_kb: %{
              type: "integer",
              description: "Size threshold in KB (default: 100)",
              default: 100
            },
            dry_run: %{
              type: "boolean",
              description: "Only report what would be compressed",
              default: false
            }
          },
          required: []
        }
      },

      # Archival Tools
      %{
        name: "session.archive",
        description: "Archive a specific session file",
        inputSchema: %{
          type: "object",
          properties: %{
            file: %{
              type: "string",
              description: "Session filename or path to archive"
            }
          },
          required: ["file"]
        }
      },
      %{
        name: "session.archive_old",
        description: "Auto-archive all sessions older than threshold",
        inputSchema: %{
          type: "object",
          properties: %{
            older_than_days: %{
              type: "integer",
              description: "Age threshold in days (default: 30)",
              default: 30
            },
            dry_run: %{
              type: "boolean",
              description: "Only report what would be archived",
              default: false
            }
          },
          required: []
        }
      },

      # Health Tools
      %{
        name: "session.health",
        description: "Get health status of session directory",
        inputSchema: %{
          type: "object",
          properties: %{},
          required: []
        }
      },
      %{
        name: "session.cleanup",
        description: "Run full cleanup (compress large + archive old)",
        inputSchema: %{
          type: "object",
          properties: %{
            dry_run: %{
              type: "boolean",
              description: "Only report what would be done",
              default: false
            }
          },
          required: []
        }
      }
    ]
  end

  # ===========================================================================
  # Tool Execution
  # ===========================================================================

  @doc """
  Execute a session hygiene tool with the given arguments.
  """
  @spec execute_tool(String.t(), map()) :: {:ok, map()} | {:error, map()}
  def execute_tool(tool_name, args \\ %{}) do
    start_time = System.monotonic_time(:microsecond)

    result =
      case tool_name do
        "session.status" -> execute_status(args)
        "session.stats" -> execute_stats(args)
        "session.list" -> execute_list(args)
        "session.compress" -> execute_compress(args)
        "session.compress_large" -> execute_compress_large(args)
        "session.archive" -> execute_archive(args)
        "session.archive_old" -> execute_archive_old(args)
        "session.health" -> execute_health(args)
        "session.cleanup" -> execute_cleanup(args)
        _ -> {:error, error_response(@error_invalid_params, "Unknown tool: #{tool_name}")}
      end

    end_time = System.monotonic_time(:microsecond)
    execution_time_ms = (end_time - start_time) / 1000

    # Add metadata to response
    case result do
      {:ok, data} ->
        {:ok,
         %{
           "success" => true,
           "data" => data,
           "metadata" => %{
             "timestamp" =>
               DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
             "execution_time_ms" => Float.round(execution_time_ms, 2),
             "operation" => tool_name,
             "version" => @vsn
           }
         }}

      {:error, error} ->
        {:error,
         %{
           "success" => false,
           "error" => error,
           "metadata" => %{
             "timestamp" =>
               DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
             "execution_time_ms" => Float.round(execution_time_ms, 2),
             "operation" => tool_name
           }
         }}
    end
  end

  # ===========================================================================
  # Monitoring Tool Implementations
  # ===========================================================================

  defp execute_status(_args) do
    ensure_directories()

    sessions = list_session_files()

    large_sessions =
      sessions
      |> Enum.filter(fn file ->
        size_kb = div(File.stat!(file).size, 1024)
        size_kb > @warn_threshold_kb
      end)
      |> length()

    critical_sessions =
      sessions
      |> Enum.filter(fn file ->
        size_kb = div(File.stat!(file).size, 1024)
        size_kb > @size_threshold_kb
      end)
      |> length()

    old_sessions = count_old_sessions(sessions)

    total_size_mb =
      sessions
      |> Enum.map(&File.stat!(&1).size)
      |> Enum.sum()
      |> Kernel./(1_048_576)
      |> Float.round(2)

    violations =
      critical_sessions +
        if(length(sessions) > @max_active_sessions, do: 1, else: 0) +
        if total_size_mb > @total_dir_size_mb, do: 1, else: 0

    status =
      cond do
        critical_sessions > 0 -> "critical"
        large_sessions > 0 or old_sessions > 0 -> "warning"
        true -> "healthy"
      end

    {:ok,
     %{
       "status" => status,
       "total_sessions" => length(sessions),
       "large_sessions" => large_sessions,
       "critical_sessions" => critical_sessions,
       "old_sessions" => old_sessions,
       "total_size_mb" => total_size_mb,
       "violations" => violations,
       "thresholds" => %{
         "size_warning_kb" => @warn_threshold_kb,
         "size_critical_kb" => @size_threshold_kb,
         "max_sessions" => @max_active_sessions,
         "max_age_days" => @session_age_days,
         "max_total_mb" => @total_dir_size_mb
       }
     }}
  end

  defp execute_stats(args) do
    ensure_directories()
    verbose = Map.get(args, "verbose", false)

    sessions = list_session_files()

    session_details =
      sessions
      |> Enum.map(fn file ->
        stat = File.stat!(file)
        age_days = calculate_age_days(stat.mtime)

        %{
          "file" => Path.basename(file),
          "size_bytes" => stat.size,
          "size_kb" => div(stat.size, 1024),
          "age_days" => age_days,
          "status" =>
            cond do
              div(stat.size, 1024) > @size_threshold_kb -> "critical"
              div(stat.size, 1024) > @warn_threshold_kb -> "warning"
              age_days > @session_age_days -> "old"
              true -> "ok"
            end
        }
      end)
      |> Enum.sort_by(& &1["size_bytes"], :desc)

    total_bytes = Enum.sum(Enum.map(session_details, & &1["size_bytes"]))
    avg_size = if !Enum.empty?(sessions), do: div(total_bytes, length(sessions)), else: 0

    archive_count = count_archive_files()
    compressed_count = count_compressed_files()

    result = %{
      "summary" => %{
        "total_sessions" => length(sessions),
        "total_bytes" => total_bytes,
        "total_kb" => div(total_bytes, 1024),
        "total_mb" => Float.round(total_bytes / 1_048_576, 2),
        "average_size_kb" => div(avg_size, 1024),
        "archived_count" => archive_count,
        "compressed_count" => compressed_count
      },
      "by_status" => %{
        "critical" => Enum.count(session_details, &(&1["status"] == "critical")),
        "warning" => Enum.count(session_details, &(&1["status"] == "warning")),
        "old" => Enum.count(session_details, &(&1["status"] == "old")),
        "ok" => Enum.count(session_details, &(&1["status"] == "ok"))
      }
    }

    if verbose do
      {:ok, Map.put(result, "sessions", session_details)}
    else
      {:ok, result}
    end
  end

  defp execute_list(args) do
    ensure_directories()

    sort_by = Map.get(args, "sort_by", "name")
    limit = Map.get(args, "limit", 50)

    sessions = list_session_files()

    session_list =
      sessions
      |> Enum.map(fn file ->
        stat = File.stat!(file)

        %{
          "file" => Path.basename(file),
          "path" => file,
          "size_kb" => div(stat.size, 1024),
          "age_days" => calculate_age_days(stat.mtime),
          "modified" => stat.mtime |> NaiveDateTime.from_erl!() |> NaiveDateTime.to_iso8601()
        }
      end)
      |> sort_sessions(sort_by)
      |> Enum.take(limit)

    {:ok,
     %{"sessions" => session_list, "total" => length(sessions), "showing" => length(session_list)}}
  end

  # ===========================================================================
  # Compression Tool Implementations
  # ===========================================================================

  defp execute_compress(args) do
    file = Map.get(args, "file")

    if is_nil(file) do
      {:error, error_response(@error_invalid_params, "file parameter is required")}
    else
      full_path = resolve_session_path(file)

      if File.exists?(full_path) do
        compress_session_file(full_path)
      else
        {:error, error_response(@error_file_not_found, "Session file not found: #{file}")}
      end
    end
  end

  defp execute_compress_large(args) do
    threshold_kb = Map.get(args, "threshold_kb", @size_threshold_kb)
    dry_run = Map.get(args, "dry_run", false)

    sessions = list_session_files()

    large_sessions =
      sessions
      |> Enum.filter(fn file ->
        size_kb = div(File.stat!(file).size, 1024)
        size_kb > threshold_kb
      end)
      |> Enum.map(fn file ->
        %{
          "file" => Path.basename(file),
          "size_kb" => div(File.stat!(file).size, 1024)
        }
      end)

    if dry_run do
      {:ok,
       %{
         "dry_run" => true,
         "would_compress" => length(large_sessions),
         "sessions" => large_sessions
       }}
    else
      compressed_results =
        large_sessions
        |> Enum.map(fn session ->
          full_path = resolve_session_path(session["file"])

          case compress_session_file(full_path) do
            {:ok, _result} -> Map.put(session, "result", "compressed")
            {:error, _} -> Map.put(session, "result", "failed")
          end
        end)

      {:ok,
       %{
         "compressed" => Enum.count(compressed_results, &(&1["result"] == "compressed")),
         "failed" => Enum.count(compressed_results, &(&1["result"] == "failed")),
         "sessions" => compressed_results
       }}
    end
  end

  defp compress_session_file(file) do
    basename = Path.basename(file, ".md")

    # Try Elixir compressor first
    result =
      if Code.ensure_loaded?(PrismaticClaude.SessionContext.Compressor) do
        content = File.read!(file)

        # Use Mix task for compression instead of undefined module
        compressed_path = Path.join(@compressed_dir, "#{basename}-compressed.md")

        case System.cmd("gzip", ["-c", file], stderr_to_stdout: true) do
          {compressed_content, 0} ->
            File.write!(compressed_path, compressed_content)
            original_size = byte_size(content)
            compressed_size = byte_size(compressed_content)
            ratio = compressed_size / original_size
            {:ok, %{"ratio" => ratio, "method" => "gzip"}}

          {_, _} ->
            :fallback
        end
      else
        :fallback
      end

    case result do
      {:ok, data} ->
        {:ok, data}

      :fallback ->
        # Fallback to gzip
        content = File.read!(file)
        compressed = :zlib.gzip(content)
        compressed_path = Path.join(@compressed_dir, "#{basename}.md.gz")
        File.write!(compressed_path, compressed)
        ratio = Float.round(byte_size(content) / byte_size(compressed), 2)
        {:ok, %{"ratio" => ratio, "method" => "gzip"}}
    end
  rescue
    e ->
      {:error, error_response(@error_compression_failed, "Compression failed: #{inspect(e)}")}
  end

  # ===========================================================================
  # Archival Tool Implementations
  # ===========================================================================

  defp execute_archive(args) do
    file = Map.get(args, "file")

    if is_nil(file) do
      {:error, error_response(@error_invalid_params, "file parameter is required")}
    else
      full_path = resolve_session_path(file)

      if File.exists?(full_path) do
        archive_session_file(full_path)
      else
        {:error, error_response(@error_file_not_found, "Session file not found: #{file}")}
      end
    end
  end

  defp execute_archive_old(args) do
    older_than_days = Map.get(args, "older_than_days", @session_age_days)
    dry_run = Map.get(args, "dry_run", false)

    sessions = list_session_files()

    old_sessions =
      sessions
      |> Enum.filter(fn file ->
        age_days = calculate_age_days(File.stat!(file).mtime)
        age_days > older_than_days
      end)
      |> Enum.map(fn file ->
        %{
          "file" => Path.basename(file),
          "age_days" => calculate_age_days(File.stat!(file).mtime)
        }
      end)

    if dry_run do
      {:ok,
       %{
         "dry_run" => true,
         "would_archive" => length(old_sessions),
         "sessions" => old_sessions
       }}
    else
      archived_results =
        old_sessions
        |> Enum.map(fn session ->
          full_path = resolve_session_path(session["file"])

          case archive_session_file(full_path) do
            {:ok, _} -> Map.put(session, "result", "archived")
            {:error, _} -> Map.put(session, "result", "failed")
          end
        end)

      {:ok,
       %{
         "archived" => Enum.count(archived_results, &(&1["result"] == "archived")),
         "failed" => Enum.count(archived_results, &(&1["result"] == "failed")),
         "sessions" => archived_results
       }}
    end
  end

  defp archive_session_file(file) do
    basename = Path.basename(file)

    # Extract date prefix for organization
    archive_subdir =
      case Regex.run(~r/^(\d{4}-\d{2})/, basename) do
        [_, year_month] -> Path.join(@archive_dir, year_month)
        nil -> @archive_dir
      end

    File.mkdir_p!(archive_subdir)
    dest = Path.join(archive_subdir, basename)
    File.rename!(file, dest)

    {:ok, %{"archived_to" => dest}}
  rescue
    e ->
      {:error, error_response(@error_archive_failed, "Archive failed: #{inspect(e)}")}
  end

  # ===========================================================================
  # Health Tool Implementations
  # ===========================================================================

  defp execute_health(_args) do
    {:ok, status_result} = execute_status(%{})

    health_score =
      cond do
        status_result["violations"] == 0 -> 100
        status_result["critical_sessions"] > 0 -> 50
        status_result["large_sessions"] > 5 -> 60
        status_result["old_sessions"] > 10 -> 70
        true -> 80
      end

    recommendations =
      []
      |> maybe_add_recommendation(
        status_result["critical_sessions"] > 0,
        "Compress #{status_result["critical_sessions"]} critical sessions (>#{@size_threshold_kb}KB)"
      )
      |> maybe_add_recommendation(
        status_result["old_sessions"] > 0,
        "Archive #{status_result["old_sessions"]} old sessions (>#{@session_age_days} days)"
      )
      |> maybe_add_recommendation(
        status_result["total_sessions"] > @max_active_sessions,
        "Reduce active sessions (#{status_result["total_sessions"]}/#{@max_active_sessions})"
      )
      |> maybe_add_recommendation(
        status_result["total_size_mb"] > @total_dir_size_mb,
        "Total size exceeds limit (#{status_result["total_size_mb"]}MB/#{@total_dir_size_mb}MB)"
      )

    {:ok,
     %{
       "health_score" => health_score,
       "status" => status_result["status"],
       "violations" => status_result["violations"],
       "recommendations" => recommendations,
       "details" => status_result
     }}
  end

  defp execute_cleanup(args) do
    dry_run = Map.get(args, "dry_run", false)

    # Run both compress_large and archive_old
    {:ok, compress_result} = execute_compress_large(%{"dry_run" => dry_run})
    {:ok, archive_result} = execute_archive_old(%{"dry_run" => dry_run})

    {:ok,
     %{
       "dry_run" => dry_run,
       "compression" => compress_result,
       "archival" => archive_result,
       "total_actions" =>
         (compress_result["compressed"] || compress_result["would_compress"] || 0) +
           (archive_result["archived"] || archive_result["would_archive"] || 0)
     }}
  end

  # ===========================================================================
  # Utility Functions
  # ===========================================================================

  defp ensure_directories do
    File.mkdir_p!(@session_dir)
    File.mkdir_p!(@archive_dir)
    File.mkdir_p!(@compressed_dir)
    File.mkdir_p!(Path.join(@session_dir, "ir"))
    File.mkdir_p!(Path.join(@session_dir, "pvm"))
  end

  defp list_session_files do
    if File.dir?(@session_dir) do
      {:ok, files} = PrismaticCore.GitTrees.list_files(@session_dir, extension: ".md")

      files
      |> Enum.reject(
        &(String.contains?(&1, "/archive/") ||
            String.contains?(&1, "/compressed/"))
      )
    else
      []
    end
  end

  defp resolve_session_path(file) do
    if String.starts_with?(file, @session_dir) do
      file
    else
      Path.join(@session_dir, file)
    end
  end

  defp calculate_age_days(mtime) when is_tuple(mtime) do
    {:ok, mtime_dt} = NaiveDateTime.from_erl(mtime)
    now = NaiveDateTime.utc_now()
    NaiveDateTime.diff(now, mtime_dt, :day)
  end

  defp count_old_sessions(sessions) do
    sessions
    |> Enum.count(fn file ->
      age_days = calculate_age_days(File.stat!(file).mtime)
      age_days > @session_age_days
    end)
  end

  defp count_archive_files do
    if File.dir?(@archive_dir) do
      {:ok, files} = PrismaticCore.GitTrees.list_files(@archive_dir)

      files
      |> Enum.filter(fn file ->
        ext = Path.extname(file)
        ext == ".md" or ext == ".gz"
      end)
      |> length()
    else
      0
    end
  end

  defp count_compressed_files do
    if File.dir?(@compressed_dir) do
      {:ok, files} = PrismaticCore.GitTrees.list_files(@compressed_dir)
      length(files)
    else
      0
    end
  end

  defp sort_sessions(sessions, "size"), do: Enum.sort_by(sessions, & &1["size_kb"], :desc)
  defp sort_sessions(sessions, "age"), do: Enum.sort_by(sessions, & &1["age_days"], :desc)
  defp sort_sessions(sessions, _), do: Enum.sort_by(sessions, & &1["file"])

  defp maybe_add_recommendation(list, true, recommendation), do: list ++ [recommendation]
  defp maybe_add_recommendation(list, false, _), do: list

  defp error_response(code, message, details \\ %{}) do
    %{
      "code" => code,
      "message" => message,
      "details" => details
    }
  end
end
