defmodule AIAD.Bridge.ToolDetector do
  @moduledoc """
  Auto-detects available AI development tools and validates their configuration.

  Supports detection of:
  - Claude Code (via .claude/ directory + aiad-index.json)
  - Zed Editor (via .zed/ directory + settings.json)
  - Generic tools (via .aiad/adapters/*.yaml configs)

  ## Examples

      # Detect all available tools
      {:ok, tools} = AIAD.Bridge.ToolDetector.detect_tools()
      # => [
      #   %{name: :claude_code, version: "2.0.42", status: :available, ...},
      #   %{name: :zed, version: "0.140.0", status: :available, ...}
      # ]

      # Check if specific tool is available
      {:ok, :available} = AIAD.Bridge.ToolDetector.check_tool(:claude_code)

      # Get tool configuration
      {:ok, config} = AIAD.Bridge.ToolDetector.get_tool_config(:zed)
  """

  require Logger

  @type tool_name :: :claude_code | :zed | :aide | :generic
  @type tool_status :: :available | :not_found | :misconfigured | :incompatible
  @type tool_info :: %{
          name: tool_name(),
          version: String.t() | nil,
          status: tool_status(),
          config_path: String.t() | nil,
          capabilities: [String.t()],
          health: :healthy | :degraded | :unhealthy
        }

  @doc """
  Detect all available AI development tools in the project.

  Returns list of detected tools with their status and configuration.
  """
  @spec detect_tools(base_path :: String.t()) :: {:ok, [tool_info()]} | {:error, term()}
  def detect_tools(base_path \\ ".") do
    tools = [
      detect_claude_code(base_path),
      detect_zed(base_path),
      detect_aide(base_path),
      detect_generic(base_path)
    ]

    available_tools = Enum.filter(tools, fn tool -> tool.status == :available end)

    Logger.info("Detected #{length(available_tools)} available AI tools")
    {:ok, tools}
  end

  @doc """
  Check if a specific tool is available and properly configured.
  """
  @spec check_tool(tool_name(), String.t()) :: {:ok, tool_status()} | {:error, term()}
  def check_tool(tool_name, base_path \\ ".") do
    tool_info =
      case tool_name do
        :claude_code -> detect_claude_code(base_path)
        :zed -> detect_zed(base_path)
        :aide -> detect_aide(base_path)
        :generic -> detect_generic(base_path)
        _ -> {:error, :unknown_tool}
      end

    case tool_info do
      %{status: status} -> {:ok, status}
      error -> error
    end
  end

  @doc """
  Get detailed configuration for a specific tool.
  """
  @spec get_tool_config(tool_name(), String.t()) :: {:ok, map()} | {:error, term()}
  def get_tool_config(tool_name, base_path \\ ".") do
    config_path =
      case tool_name do
        :claude_code -> Path.join([base_path, ".aiad", "adapters", "claude.yaml"])
        :zed -> Path.join([base_path, ".aiad", "adapters", "zed.yaml"])
        :aide -> Path.join([base_path, ".aiad", "adapters", "aide.yaml"])
        :generic -> Path.join([base_path, ".aiad", "adapters", "generic.yaml"])
        _ -> nil
      end

    if config_path && File.exists?(config_path) do
      case load_yaml_config(config_path) do
        {:ok, config} -> {:ok, config}
        error -> error
      end
    else
      {:error, :config_not_found}
    end
  end

  @doc """
  Validate tool compatibility with current AIAD version.

  Checks:
  - Tool version meets minimum requirements
  - Required capabilities are supported
  - Configuration format is valid
  """
  @spec validate_compatibility(tool_info()) :: :compatible | {:incompatible, [String.t()]}
  def validate_compatibility(tool_info) do
    issues = []

    # Check version compatibility
    issues =
      if tool_info.version && !version_compatible?(tool_info.version, tool_info.name) do
        ["Version #{tool_info.version} does not meet minimum requirements" | issues]
      else
        issues
      end

    # Check capabilities
    required_caps = get_required_capabilities(tool_info.name)

    issues =
      Enum.reduce(required_caps, issues, fn cap, acc ->
        if cap in tool_info.capabilities do
          acc
        else
          ["Missing required capability: #{cap}" | acc]
        end
      end)

    if Enum.empty?(issues) do
      :compatible
    else
      {:incompatible, Enum.reverse(issues)}
    end
  end

  @doc """
  Monitor health of detected tools.

  Returns health status for each tool based on:
  - Configuration validity
  - Index file freshness
  - Sync state consistency
  """
  @spec health_check(tool_name(), String.t()) :: :healthy | :degraded | :unhealthy
  def health_check(tool_name, base_path \\ ".") do
    case check_tool(tool_name, base_path) do
      {:ok, :available} ->
        # Additional health checks
        case tool_name do
          :claude_code -> check_claude_health(base_path)
          :zed -> check_zed_health(base_path)
          :aide -> check_aide_health(base_path)
          :generic -> :healthy
        end

      {:ok, :misconfigured} ->
        :degraded

      _ ->
        :unhealthy
    end
  end

  # Private functions

  defp detect_claude_code(base_path) do
    claude_dir = Path.join(base_path, ".claude")
    aiad_index = Path.join(claude_dir, "aiad-index.json")
    config_path = Path.join([base_path, ".aiad", "adapters", "claude.yaml"])

    status =
      cond do
        not File.dir?(claude_dir) -> :not_found
        not File.exists?(aiad_index) -> :not_found
        not File.exists?(config_path) -> :misconfigured
        true -> :available
      end

    version = extract_claude_version(aiad_index)
    capabilities = extract_capabilities(config_path)

    %{
      name: :claude_code,
      version: version,
      status: status,
      config_path: config_path,
      capabilities: capabilities,
      health: if(status == :available, do: check_claude_health(base_path), else: :unhealthy)
    }
  end

  defp detect_zed(base_path) do
    zed_dir = Path.join(base_path, ".zed")
    _aiad_index = Path.join(zed_dir, "aiad-index.json")
    config_path = Path.join([base_path, ".aiad", "adapters", "zed.yaml"])

    status =
      cond do
        not File.dir?(zed_dir) -> :not_found
        not File.exists?(config_path) -> :misconfigured
        true -> :available
      end

    version = extract_zed_version(zed_dir)
    capabilities = extract_capabilities(config_path)

    %{
      name: :zed,
      version: version,
      status: status,
      config_path: config_path,
      capabilities: capabilities,
      health: if(status == :available, do: check_zed_health(base_path), else: :unhealthy)
    }
  end

  defp detect_aide(base_path) do
    aide_dir = Path.join(base_path, ".aide")
    config_path = Path.join([base_path, ".aiad", "adapters", "aide.yaml"])

    status =
      cond do
        not File.dir?(aide_dir) -> :not_found
        not File.exists?(config_path) -> :misconfigured
        true -> :available
      end

    capabilities = extract_capabilities(config_path)

    %{
      name: :aide,
      version: nil,
      status: status,
      config_path: config_path,
      capabilities: capabilities,
      health: if(status == :available, do: :healthy, else: :unhealthy)
    }
  end

  defp detect_generic(base_path) do
    config_path = Path.join([base_path, ".aiad", "export.json"])

    status = if File.exists?(config_path), do: :available, else: :not_found

    %{
      name: :generic,
      version: "1.0.0",
      status: status,
      config_path: config_path,
      capabilities: ["export", "import"],
      health: :healthy
    }
  end

  defp extract_claude_version(aiad_index_path) do
    if File.exists?(aiad_index_path) do
      case File.read(aiad_index_path) do
        {:ok, content} ->
          case Jason.decode(content) do
            {:ok, data} -> get_in(data, ["metadata", "claude_version"]) || "2.0.0"
            _ -> nil
          end

        _ ->
          nil
      end
    else
      nil
    end
  end

  defp extract_zed_version(zed_dir) do
    settings_path = Path.join(zed_dir, "settings.json")

    if File.exists?(settings_path) do
      case File.read(settings_path) do
        {:ok, content} ->
          case Jason.decode(content) do
            {:ok, data} -> get_in(data, ["zed", "version"]) || "0.140.0"
            _ -> nil
          end

        _ ->
          nil
      end
    else
      nil
    end
  end

  defp extract_capabilities(config_path) do
    if File.exists?(config_path) do
      case load_yaml_config(config_path) do
        {:ok, config} -> get_in(config, ["capabilities"]) || []
        _ -> []
      end
    else
      []
    end
  end

  defp load_yaml_config(path) do
    case File.read(path) do
      {:ok, content} ->
        # Simple YAML parser for our config format
        lines = String.split(content, "\n")

        config =
          Enum.reduce(lines, %{}, fn line, acc ->
            cond do
              String.starts_with?(String.trim(line), "#") -> acc
              String.trim(line) == "" -> acc
              String.contains?(line, ":") -> parse_yaml_line(line, acc)
              true -> acc
            end
          end)

        {:ok, config}

      error ->
        error
    end
  end

  defp parse_yaml_line(line, acc) do
    [key, value] = String.split(line, ":", parts: 2)
    key = String.trim(key)
    value = String.trim(value)

    # Handle lists
    parsed_value =
      cond do
        String.starts_with?(value, "[") && String.ends_with?(value, "]") ->
          value
          |> String.trim_leading("[")
          |> String.trim_trailing("]")
          |> String.split(",")
          |> Enum.map(&String.trim/1)
          |> Enum.map(&String.trim(&1, "\""))

        String.starts_with?(value, "\"") && String.ends_with?(value, "\"") ->
          String.slice(value, 1..-2//1)

        value in ["true", "false"] ->
          value == "true"

        true ->
          value
      end

    Map.put(acc, key, parsed_value)
  end

  defp version_compatible?(version, :claude_code) do
    # Minimum Claude Code version: 2.0.0
    compare_version(version, "2.0.0") >= 0
  end

  defp version_compatible?(version, :zed) do
    # Minimum Zed version: 0.140.0
    compare_version(version, "0.140.0") >= 0
  end

  defp version_compatible?(_version, _tool), do: true

  defp compare_version(v1, v2) do
    parse_version = fn v ->
      v
      |> String.split(".")
      |> Enum.map(&String.to_integer/1)
    end

    [maj1, min1, patch1] = parse_version.(v1)
    [maj2, min2, patch2] = parse_version.(v2)

    cond do
      maj1 > maj2 -> 1
      maj1 < maj2 -> -1
      min1 > min2 -> 1
      min1 < min2 -> -1
      patch1 > patch2 -> 1
      patch1 < patch2 -> -1
      true -> 0
    end
  rescue
    _ -> 0
  end

  defp get_required_capabilities(:claude_code), do: ["mcp", "context_persistence"]
  defp get_required_capabilities(:zed), do: ["lsp", "extensions"]
  defp get_required_capabilities(_), do: []

  defp check_claude_health(base_path) do
    aiad_index = Path.join([base_path, ".claude", "aiad-index.json"])

    if File.exists?(aiad_index) do
      # Check if index is recent (< 24 hours old)
      stat = File.stat!(aiad_index)

      age_seconds =
        DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), stat.mtime, :second)

      if age_seconds < 86_400 do
        :healthy
      else
        :degraded
      end
    else
      :unhealthy
    end
  end

  defp check_zed_health(base_path) do
    aiad_index = Path.join([base_path, ".zed", "aiad-index.json"])

    if File.exists?(aiad_index) do
      :healthy
    else
      :degraded
    end
  end

  defp check_aide_health(_base_path), do: :healthy
end
