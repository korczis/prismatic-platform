# TACH:EXEMPT - DSL infrastructure
defmodule PrismaticAgents.DSL do
  @moduledoc """
  Compile-time validated Agent DSL.

  Provides a declarative macro for defining agents with automatic
  registration and compile-time validation.

  ## Usage

      defmodule MyApp.Agents.Security do
        use PrismaticAgents.DSL

        agent :threat_analyzer do
          tier :tactical
          version "1.0.0"
          description "Analyzes threats using multi-source intelligence"
          capabilities [:threat_analysis, :risk_scoring, :osint]
          tools [:bash, :read, :grep, :web_fetch]
          doctrines [:nmnd, :seal, :zero]
          category :security
          priority :p1
        end
      end

  """

  @valid_tiers [:strategic, :tactical, :operational, :foundation]
  @valid_priorities [:p0, :p1, :p2, :p3]
  @valid_tools [:bash, :read, :write, :edit, :grep, :glob, :web_fetch, :web_search, :task]
  @valid_doctrines [
    :nmnd, :nwb, :zero, :seal, :perf, :docs, :tach, :otel, :gitl,
    :deps, :nclb, :fllm, :m5m, :know, :rdme, :nllb, :_3nl
  ]

  defmacro __using__(_opts) do
    quote do
      import PrismaticAgents.DSL, only: [agent: 2]
      Module.register_attribute(__MODULE__, :_agent_definitions, accumulate: true)
      @before_compile PrismaticAgents.DSL
    end
  end

  @doc """
  Define an agent with compile-time validation.

  Accepts a keyword list block that builds the agent definition.
  """
  defmacro agent(id, do: block) when is_atom(id) do
    # Extract field settings from the block at compile time
    fields = extract_fields(block)

    quote do
      @_agent_definitions %PrismaticAgents.DSL.AgentDefinition{
        id: unquote(id),
        tier: unquote(Keyword.get(fields, :tier, :operational)),
        version: unquote(Keyword.get(fields, :version, "1.0.0")),
        description: unquote(Keyword.get(fields, :description, "")),
        capabilities: unquote(Keyword.get(fields, :capabilities, [])),
        tools: unquote(Keyword.get(fields, :tools, [])),
        doctrines: unquote(Keyword.get(fields, :doctrines, [:nmnd])),
        category: unquote(Keyword.get(fields, :category, :general)),
        priority: unquote(Keyword.get(fields, :priority, :p2)),
        model: unquote(Keyword.get(fields, :model, :"claude-sonnet-4")),
        collaborates_with: unquote(Keyword.get(fields, :collaborates_with, [])),
        reports_to: unquote(Keyword.get(fields, :reports_to, nil)),
        status: unquote(Keyword.get(fields, :status, :active))
      }
    end
  end

  # Extract field calls from the do block AST into a keyword list
  @doc false
  @spec extract_fields(Macro.t()) :: keyword()
  def extract_fields({:__block__, _, calls}) do
    Enum.flat_map(calls, &extract_field/1)
  end

  def extract_fields(single_call) do
    extract_field(single_call)
  end

  @spec extract_field(Macro.t()) :: keyword()
  defp extract_field({field_name, _, [value]})
       when field_name in [
              :tier,
              :version,
              :description,
              :capabilities,
              :tools,
              :doctrines,
              :category,
              :priority,
              :model,
              :collaborates_with,
              :reports_to,
              :status
            ] do
    [{field_name, value}]
  end

  defp extract_field(_), do: []

  defmacro __before_compile__(env) do
    definitions = Module.get_attribute(env.module, :_agent_definitions, [])

    # Compile-time validation
    ids = Enum.map(definitions, & &1.id)
    duplicates = ids -- Enum.uniq(ids)

    if duplicates != [] do
      raise CompileError,
        description: "Duplicate agent IDs in #{inspect(env.module)}: #{inspect(duplicates)}",
        file: env.file,
        line: env.line
    end

    Enum.each(definitions, fn defn ->
      validate_definition!(defn, env)
    end)

    quote do
      @doc """
      Returns all agent definitions in this module.
      """
      @spec __agents__() :: [PrismaticAgents.DSL.AgentDefinition.t()]
      def __agents__, do: @_agent_definitions

      @doc """
      Returns the number of agents defined in this module.
      """
      @spec __agent_count__() :: non_neg_integer()
      def __agent_count__, do: length(@_agent_definitions)

      @after_compile {PrismaticAgents.DSL, :__after_compile__}
    end
  end

  @doc false
  @spec __after_compile__(Macro.Env.t(), binary()) :: :ok
  def __after_compile__(env, _bytecode) do
    if Code.ensure_loaded?(PrismaticAgents.DSL.Registry) do
      agents = env.module.__agents__()

      Enum.each(agents, fn agent ->
        PrismaticAgents.DSL.Registry.register(agent, env.module)
      end)
    end

    :ok
  end

  @spec validate_definition!(PrismaticAgents.DSL.AgentDefinition.t(), Macro.Env.t()) :: :ok
  defp validate_definition!(defn, env) do
    if defn.tier not in @valid_tiers do
      IO.warn(
        "Agent #{defn.id}: invalid tier #{inspect(defn.tier)}. Valid: #{inspect(@valid_tiers)}",
        Macro.Env.stacktrace(env)
      )
    end

    if defn.priority not in @valid_priorities do
      IO.warn(
        "Agent #{defn.id}: invalid priority #{inspect(defn.priority)}. Valid: #{inspect(@valid_priorities)}",
        Macro.Env.stacktrace(env)
      )
    end

    invalid_tools = defn.tools -- @valid_tools

    if invalid_tools != [] do
      IO.warn(
        "Agent #{defn.id}: invalid tools #{inspect(invalid_tools)}",
        Macro.Env.stacktrace(env)
      )
    end

    invalid_doctrines = defn.doctrines -- @valid_doctrines

    if invalid_doctrines != [] do
      IO.warn(
        "Agent #{defn.id}: invalid doctrines #{inspect(invalid_doctrines)}",
        Macro.Env.stacktrace(env)
      )
    end

    :ok
  end
end
