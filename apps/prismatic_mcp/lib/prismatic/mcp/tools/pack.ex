defmodule Prismatic.MCP.Tools.Pack do
  @moduledoc """
  MCP Tool integration for source archive functionality.

  Provides MCP tool endpoints for creating AI-optimized source archives
  that can be uploaded to ChatGPT, Claude, or other LLM services.

  ## Tools Provided

  - `pack.create` - Create source archive with options
  - `pack.fast` - Quick pack for rapid iteration (~50MB)
  - `pack.full` - Complete pack with everything (~400MB)
  - `pack.status` - Get pack status and recent archives
  - `pack.estimate` - Estimate archive size without creating

  ## Usage via MCP

      {
        "jsonrpc": "2.0",
        "id": 1,
        "method": "tools/call",
        "params": {
          "name": "pack.fast",
          "arguments": {
            "manifest": true,
            "quality": true
          }
        }
      }

  ## Integration

  All tools delegate to the pack-sources.sh script and mix pack task,
  ensuring consistent behavior across CLI and MCP invocations.
  """
  require Logger

  @script_path "scripts/pack-sources.sh"

  # ============================================================================
  # Tool Definitions
  # ============================================================================

  @spec tool_definitions() :: [map()]
  def tool_definitions do
    [
      %{
        "name" => "pack.create",
        "description" => "Create AI-optimized source archive for LLM analysis",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{
            "mode" => %{
              "type" => "string",
              "description" => "Pack mode: fast, full, or balanced",
              "enum" => ["fast", "full", "balanced"],
              "default" => "balanced"
            },
            "focus" => %{
              "type" => "string",
              "description" => "Focus area: source, docs, agents, osint, architecture",
              "enum" => ["source", "docs", "agents", "osint", "architecture"]
            },
            "manifest" => %{
              "type" => "boolean",
              "description" => "Generate JSON manifest with checksums",
              "default" => true
            },
            "quality" => %{
              "type" => "boolean",
              "description" => "Include quality score in manifest",
              "default" => true
            },
            "git" => %{
              "type" => "boolean",
              "description" => "Include git history",
              "default" => true
            },
            "git_depth" => %{
              "type" => "integer",
              "description" => "Git history depth (commits)",
              "default" => 5000,
              "minimum" => 10,
              "maximum" => 10_000
            },
            "session" => %{
              "type" => "boolean",
              "description" => "Include session context",
              "default" => true
            },
            "garden" => %{
              "type" => "boolean",
              "description" => "Include Garden legacy repositories",
              "default" => false
            },
            "mycelial" => %{
              "type" => "boolean",
              "description" => "Include mycelial network patterns",
              "default" => false
            },
            "osint" => %{
              "type" => "boolean",
              "description" => "Include OSINT sources metadata",
              "default" => false
            },
            "output_dir" => %{
              "type" => "string",
              "description" => "Output directory for archive",
              "default" => "."
            }
          },
          "required" => []
        }
      },
      %{
        "name" => "pack.fast",
        "description" => "Quick source pack for rapid iteration (~50MB)",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{
            "manifest" => %{
              "type" => "boolean",
              "description" => "Generate JSON manifest",
              "default" => true
            },
            "quality" => %{
              "type" => "boolean",
              "description" => "Include quality score",
              "default" => true
            },
            "output_dir" => %{
              "type" => "string",
              "description" => "Output directory",
              "default" => "."
            }
          }
        }
      },
      %{
        "name" => "pack.full",
        "description" => "Complete source pack with everything (~400MB)",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{
            "manifest" => %{
              "type" => "boolean",
              "description" => "Generate JSON manifest",
              "default" => true
            },
            "quality" => %{
              "type" => "boolean",
              "description" => "Include quality score",
              "default" => true
            },
            "garden" => %{
              "type" => "boolean",
              "description" => "Include Garden repos",
              "default" => false
            },
            "mycelial" => %{
              "type" => "boolean",
              "description" => "Include mycelial patterns",
              "default" => true
            },
            "output_dir" => %{
              "type" => "string",
              "description" => "Output directory",
              "default" => "."
            },
            "split" => %{
              "type" => "boolean",
              "description" => "Split into 450MB parts",
              "default" => false
            }
          }
        }
      },
      %{
        "name" => "pack.status",
        "description" => "Get pack status and list recent archives",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{
            "output_dir" => %{
              "type" => "string",
              "description" => "Directory to scan for archives",
              "default" => "."
            },
            "limit" => %{
              "type" => "integer",
              "description" => "Maximum archives to list",
              "default" => 10,
              "minimum" => 1,
              "maximum" => 50
            }
          }
        }
      },
      %{
        "name" => "pack.estimate",
        "description" => "Estimate archive size without creating",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{
            "mode" => %{
              "type" => "string",
              "description" => "Pack mode to estimate",
              "enum" => ["fast", "full", "balanced"],
              "default" => "balanced"
            },
            "garden" => %{
              "type" => "boolean",
              "description" => "Include Garden repos in estimate",
              "default" => false
            }
          }
        }
      }
    ]
  end

  # ============================================================================
  # Tool Execution
  # ============================================================================

  @spec execute_tool(String.t(), map()) :: {:ok, map()} | {:error, String.t()}
  def execute_tool("pack.create", args) do
    execute_pack(:create, args)
  end

  def execute_tool("pack.fast", args) do
    execute_pack(:fast, args)
  end

  def execute_tool("pack.full", args) do
    execute_pack(:full, args)
  end

  def execute_tool("pack.status", args) do
    execute_status(args)
  end

  def execute_tool("pack.estimate", args) do
    execute_estimate(args)
  end

  def execute_tool(unknown_tool, _args) do
    {:error, "Unknown pack tool: #{unknown_tool}"}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp execute_pack(mode, args) do
    Logger.info("[MCP Pack] Executing #{mode} pack with args: #{inspect(args)}")

    script_args = build_script_args(mode, args)

    unless File.exists?(@script_path) do
      {:error, "Script not found: #{@script_path}"}
    else
      case System.cmd("bash", [@script_path | script_args], stderr_to_stdout: true) do
        {output, 0} ->
          archive_path = extract_archive_path(output)
          manifest_path = extract_manifest_path(output)

          {:ok,
           %{
             status: "success",
             mode: to_string(mode),
             archive: archive_path,
             manifest: manifest_path,
             output: output
           }}

        {output, code} ->
          Logger.error("[MCP Pack] Pack failed with code #{code}: #{output}")
          {:error, "Pack failed with exit code #{code}: #{output}"}
      end
    end
  end

  defp execute_status(args) do
    output_dir = Map.get(args, "output_dir", ".")
    limit = Map.get(args, "limit", 10)

    # Using Path.wildcard for generated zip files (not tracked in git)
    # credo:disable-for-next-line Prismatic.Credo.Check.PathWildcardInLib
    all_zips = Path.wildcard(Path.join(output_dir, "prismatic-platform-*.zip"))

    archives =
      all_zips
      |> Enum.sort()
      |> Enum.reverse()
      |> Enum.take(limit)
      |> Enum.map(fn path ->
        stat = File.stat!(path)

        %{
          path: path,
          name: Path.basename(path),
          size: stat.size,
          size_human: human_size(stat.size),
          created: stat.mtime |> NaiveDateTime.from_erl!() |> NaiveDateTime.to_iso8601()
        }
      end)

    {:ok,
     %{
       status: "success",
       archive_count: length(archives),
       archives: archives,
       output_dir: output_dir
     }}
  end

  defp execute_estimate(args) do
    mode = Map.get(args, "mode", "balanced")
    garden = Map.get(args, "garden", false)

    script_args = ["--estimate"]
    script_args = if mode == "fast", do: ["--fast" | script_args], else: script_args
    script_args = if mode == "full", do: ["--full" | script_args], else: script_args
    script_args = if garden, do: ["--garden" | script_args], else: script_args

    case System.cmd("bash", [@script_path | script_args], stderr_to_stdout: true) do
      {output, 0} ->
        {:ok,
         %{
           status: "success",
           mode: mode,
           estimate: output
         }}

      {output, _code} ->
        {:error, "Estimate failed: #{output}"}
    end
  end

  defp build_script_args(:fast, args) do
    base = ["--fast"]
    add_common_args(base, args)
  end

  defp build_script_args(:full, args) do
    base = ["--full"]
    base = if Map.get(args, "split", false), do: ["--split" | base], else: base
    add_common_args(base, args)
  end

  defp build_script_args(:create, args) do
    base = []

    base =
      case Map.get(args, "mode", "balanced") do
        "fast" -> ["--fast" | base]
        "full" -> ["--full" | base]
        _ -> base
      end

    base =
      case Map.get(args, "focus") do
        nil -> base
        focus -> ["--focus", focus | base]
      end

    base = if Map.get(args, "git", true) == false, do: ["--no-git" | base], else: base

    base =
      case Map.get(args, "git_depth") do
        nil -> base
        depth -> ["--depth", to_string(depth) | base]
      end

    add_common_args(base, args)
  end

  defp add_common_args(base, args) do
    base = if Map.get(args, "manifest", true), do: ["--manifest" | base], else: base
    base = if Map.get(args, "session", true) == false, do: ["--no-session" | base], else: base
    base = if Map.get(args, "garden", false), do: ["--garden" | base], else: base
    base = if Map.get(args, "mycelial", false), do: ["--mycelial" | base], else: base
    base = if Map.get(args, "osint", false), do: ["--osint" | base], else: base

    case Map.get(args, "output_dir") do
      nil -> base
      "." -> base
      dir -> ["--output-dir", dir | base]
    end
  end

  defp extract_archive_path(output) do
    case Regex.run(~r/Path:\s+(.+\.zip)/, output) do
      [_, path] -> String.trim(path)
      _ -> nil
    end
  end

  defp extract_manifest_path(output) do
    case Regex.run(~r/Manifest.*:\s+(.+\.manifest\.json)/, output) do
      [_, path] -> String.trim(path)
      _ -> nil
    end
  end

  defp human_size(bytes) when bytes >= 1_073_741_824 do
    "#{Float.round(bytes / 1_073_741_824, 1)}GB"
  end

  defp human_size(bytes) when bytes >= 1_048_576 do
    "#{Float.round(bytes / 1_048_576, 1)}MB"
  end

  defp human_size(bytes) when bytes >= 1024 do
    "#{Float.round(bytes / 1024, 1)}KB"
  end

  defp human_size(bytes), do: "#{bytes}B"
end
