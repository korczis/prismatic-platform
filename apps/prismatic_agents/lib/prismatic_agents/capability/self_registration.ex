defmodule PrismaticAgents.Capability.SelfRegistration do
  @moduledoc """
  Framework for agents to self-register their capabilities.

  Provides macros and utilities for agents to declare and register
  their capabilities automatically on startup.

  ## Usage

      defmodule MyApp.Agents.OsintInvestigator do
        use PrismaticAgents.Capability.SelfRegistration

        declare_capabilities([
          %{domain: :osint, action: :investigate, confidence: 0.95},
          %{domain: :osint, action: :report, confidence: 0.90}
        ])

        # Agent implementation...
      end

  ## AIAD Integration

  Capabilities can also be extracted from AIAD agent specifications:

      # .aiad/agents/osint-investigator.agent.md frontmatter:
      # capabilities:
      #   - domain: osint
      #     action: investigate
      #     confidence: 0.95
  """

  alias PrismaticAgents.Capability
  alias PrismaticAgents.Capability.Registry

  require Logger

  defmacro __using__(_opts) do
    quote do
      import PrismaticAgents.Capability.SelfRegistration,
        only: [declare_capabilities: 1]

      @before_compile PrismaticAgents.Capability.SelfRegistration
      Module.register_attribute(__MODULE__, :declared_capabilities, accumulate: true)
    end
  end

  @doc """
  Declares capabilities for an agent module.

  ## Example

      declare_capabilities([
        %{domain: :osint, action: :investigate, confidence: 0.95},
        %{domain: :osint, action: :report, confidence: 0.90}
      ])
  """
  defmacro declare_capabilities(capabilities) do
    quote do
      @declared_capabilities unquote(capabilities)
    end
  end

  defmacro __before_compile__(env) do
    capabilities = Module.get_attribute(env.module, :declared_capabilities, [])
    capabilities = List.flatten(capabilities)

    quote do
      @doc """
      Returns the declared capabilities for this agent module.
      """
      def __capabilities__ do
        unquote(Macro.escape(capabilities))
      end

      @doc """
      Returns the agent ID derived from the module name.
      """
      def __agent_id__ do
        __MODULE__
        |> Module.split()
        |> List.last()
        |> Macro.underscore()
        |> String.to_existing_atom()
      end
    end
  end

  @doc """
  Registers an agent's capabilities from its module definition.

  Typically called from the agent's init/1 callback.

  ## Example

      def init(opts) do
        SelfRegistration.register_on_startup(__MODULE__, opts)
        {:ok, %{}}
      end
  """
  @spec register_on_startup(module(), keyword()) :: :ok | {:error, term()}
  def register_on_startup(module, opts \\ []) do
    agent_id = Keyword.get_lazy(opts, :agent_id, fn -> derive_agent_id(module) end)

    capabilities =
      if function_exported?(module, :__capabilities__, 0) do
        module.__capabilities__()
      else
        []
      end

    case capabilities do
      [] ->
        Logger.debug("[SelfRegistration] No capabilities declared for #{inspect(module)}")
        :ok

      _ ->
        validated_capabilities =
          capabilities
          |> Enum.map(&normalize_capability_attrs/1)
          |> Enum.map(&Capability.new/1)
          |> Enum.filter(fn
            {:ok, _} -> true
            {:error, _} -> false
          end)
          |> Enum.map(fn {:ok, cap} -> cap end)

        case validated_capabilities do
          [] ->
            Logger.warning("[SelfRegistration] All capabilities failed validation for #{inspect(module)}")
            {:error, :no_valid_capabilities}

          _ ->
            Registry.register_agent(agent_id, validated_capabilities)
            Logger.info("[SelfRegistration] Registered #{length(validated_capabilities)} capabilities for #{inspect(agent_id)}")
            :ok
        end
    end
  end

  @doc """
  Parses capabilities from AIAD agent frontmatter.

  ## Example

      frontmatter = %{
        "capabilities" => [
          %{"domain" => "osint", "action" => "investigate"},
          %{"domain" => "osint", "action" => "report"}
        ]
      }

      capabilities = parse_capabilities_from_frontmatter(frontmatter)
  """
  @spec parse_capabilities_from_frontmatter(map()) :: [map()]
  def parse_capabilities_from_frontmatter(frontmatter) when is_map(frontmatter) do
    frontmatter
    |> Map.get("capabilities", [])
    |> Enum.map(&normalize_capability_attrs/1)
  end

  @doc """
  Registers capabilities from an AIAD agent specification file.
  """
  @spec register_from_aiad_spec(String.t()) :: :ok | {:error, term()}
  def register_from_aiad_spec(spec_path) do
    with {:ok, content} <- File.read(spec_path),
         {:ok, frontmatter} <- parse_aiad_frontmatter(content) do
      agent_id =
        frontmatter
        |> Map.get("id", Path.basename(spec_path, ".agent.md"))
        |> normalize_agent_id()

      capabilities =
        frontmatter
        |> parse_capabilities_from_frontmatter()
        |> Enum.map(&Capability.new/1)
        |> Enum.filter(fn
          {:ok, _} -> true
          {:error, _} -> false
        end)
        |> Enum.map(fn {:ok, cap} -> cap end)

      case capabilities do
        [] ->
          {:error, :no_capabilities}

        _ ->
          Registry.register_agent(agent_id, capabilities)
      end
    end
  end

  @doc """
  Batch registers all AIAD agents from a directory.
  """
  @spec register_all_from_directory(String.t()) :: {:ok, non_neg_integer()} | {:error, term()}
  def register_all_from_directory(directory) do
    case File.ls(directory) do
      {:ok, files} ->
        agent_files =
          files
          |> Enum.filter(&String.ends_with?(&1, ".agent.md"))
          |> Enum.map(&Path.join(directory, &1))

        results =
          Enum.map(agent_files, fn path ->
            case register_from_aiad_spec(path) do
              :ok -> :ok
              {:error, _} -> :error
            end
          end)

        success_count = Enum.count(results, &(&1 == :ok))
        Logger.info("[SelfRegistration] Registered #{success_count}/#{length(agent_files)} agents from #{directory}")

        {:ok, success_count}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Discovers and registers all agents with declared capabilities.

  Scans loaded modules for __capabilities__/0 function and registers them.
  """
  @spec discover_and_register_all() :: {:ok, non_neg_integer()}
  def discover_and_register_all do
    # Get all loaded modules
    modules = :code.all_loaded() |> Enum.map(&elem(&1, 0))

    # Filter modules with __capabilities__/0
    agent_modules =
      Enum.filter(modules, fn module ->
        function_exported?(module, :__capabilities__, 0)
      end)

    # Register each agent
    results =
      Enum.map(agent_modules, fn module ->
        register_on_startup(module)
      end)

    success_count = Enum.count(results, &(&1 == :ok))
    Logger.info("[SelfRegistration] Discovered and registered #{success_count} agents")

    {:ok, success_count}
  end

  # Private Functions

  defp derive_agent_id(module) do
    module
    |> Module.split()
    |> List.last()
    |> Macro.underscore()
    |> String.to_existing_atom()
  end

  defp normalize_capability_attrs(attrs) when is_map(attrs) do
    %{
      domain: normalize_atom_field(attrs, "domain", :domain),
      action: normalize_atom_field(attrs, "action", :action),
      input_types: normalize_atom_list(attrs, "input_types", :input_types),
      output_types: normalize_atom_list(attrs, "output_types", :output_types),
      confidence: normalize_float_field(attrs, "confidence", :confidence, 1.0),
      complexity: normalize_complexity(attrs),
      constraints: Map.get(attrs, "constraints", Map.get(attrs, :constraints, %{})),
      metadata: Map.get(attrs, "metadata", Map.get(attrs, :metadata, %{}))
    }
  end

  defp normalize_atom_field(attrs, string_key, atom_key) do
    value = Map.get(attrs, string_key, Map.get(attrs, atom_key))

    cond do
      is_atom(value) -> value
      is_binary(value) -> safe_string_to_atom(value)
      true -> nil
    end
  end

  defp normalize_atom_list(attrs, string_key, atom_key) do
    value = Map.get(attrs, string_key, Map.get(attrs, atom_key, []))

    if is_list(value) do
      Enum.map(value, fn
        v when is_atom(v) -> v
        v when is_binary(v) -> safe_string_to_atom(v)
        _ -> nil
      end)
      |> Enum.reject(&is_nil/1)
    else
      []
    end
  end

  defp normalize_float_field(attrs, string_key, atom_key, default) do
    value = Map.get(attrs, string_key, Map.get(attrs, atom_key, default))

    cond do
      is_float(value) -> value
      is_integer(value) -> value / 1.0
      is_binary(value) -> String.to_float(value)
      true -> default
    end
  end

  defp normalize_complexity(attrs) do
    value = Map.get(attrs, "complexity", Map.get(attrs, :complexity, :medium))

    valid_complexities = [:low, :medium, :high, :extreme]

    cond do
      value in valid_complexities -> value
      is_binary(value) -> safe_complexity_to_atom(value)
      true -> :medium
    end
  end

  defp normalize_agent_id(id) when is_binary(id) do
    id
    |> String.replace("-", "_")
    |> safe_string_to_atom()
  end

  defp normalize_agent_id(id) when is_atom(id), do: id

  # Memory Safety: Whitelist-based atom conversion
  # Prevents atom table exhaustion from untrusted input
  # Known AIAD capability domains and actions
  @known_aiad_atoms ~w(
    osint intelligence analysis security research development testing
    documentation coordination quality automation integration monitoring
    code review architecture deployment operations storage web agents
    workflow pipeline command policy adapter bootstrap
    low medium high extreme critical normal any unknown
  )a

  defp safe_string_to_atom(str) when is_binary(str) do
    # Capability domains and actions are pre-defined in system
    try do
      String.to_existing_atom(str)
    rescue
      ArgumentError ->
        # Memory Safety: Only allow known AIAD atoms, return :unknown for others
        normalized = str |> String.downcase() |> String.replace(~r/[^a-z0-9_]/, "_")

        try do
          atom = String.to_existing_atom(normalized)
          if atom in @known_aiad_atoms, do: atom, else: :unknown
        rescue
          ArgumentError -> :unknown
        end
    end
  end

  defp safe_complexity_to_atom(str) when is_binary(str) do
    case str do
      "low" -> :low
      "medium" -> :medium
      "high" -> :high
      "extreme" -> :extreme
      _ -> :medium  # Safe default
    end
  end

  defp parse_aiad_frontmatter(content) do
    # Simple YAML frontmatter parser
    # Expects content starting with ---
    case Regex.run(~r/\A---\n(.+?)\n---/s, content) do
      [_, yaml_content] ->
        # Try to use YamlElixir if available, otherwise simple parsing
        if yaml_elixir_available?() do
          apply(YamlElixir, :read_from_string, [yaml_content])
        else
          parse_simple_yaml(yaml_content)
        end

      nil ->
        {:error, :no_frontmatter}
    end
  end

  defp yaml_elixir_available? do
    case Code.ensure_loaded(YamlElixir) do
      {:module, _} -> true
      {:error, _} -> false
    end
  end

  defp parse_simple_yaml(content) do
    # Very basic YAML parsing for simple key-value pairs
    result =
      content
      |> String.split("\n")
      |> Enum.reduce(%{}, fn line, acc ->
        case String.split(line, ":", parts: 2) do
          [key, value] ->
            key = String.trim(key)
            value = String.trim(value)
            Map.put(acc, key, value)

          _ ->
            acc
        end
      end)

    {:ok, result}
  end
end
