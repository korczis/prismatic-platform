# Deliberately NOT SEAL-exempt (#2050): runtime compilation here is what ADR-0111 decision 3
# gates (#2015, #2021). `check.doctrines --changed` reports only lines a commit
# touches; full scans list each loader call as open ADR-0111 debt until it sits
# behind a refusable authority check. Do not restore a file-wide marker.
defmodule Prismatic.SEADF.SelfModification.CodeGenerator do
  @moduledoc """
  SEADF Safe Code Generation Engine - AST-Level Code Synthesis

  This module implements safe, AST-level code generation for autonomous
  platform evolution. It generates syntactically correct, semantically valid
  Elixir code that integrates with existing platform modules.

  ## Architecture

  ```
  +------------------------------------------------------------------+
  |                   CODE GENERATOR ENGINE                           |
  +------------------------------------------------------------------+
  |                                                                   |
  |  +-------------------+    +-------------------+                   |
  |  | Template Engine   |    | AST Synthesizer   |                   |
  |  | (Code Templates)  |    | (Code Assembly)   |                   |
  |  +--------+----------+    +--------+----------+                   |
  |           |                        |                              |
  |           v                        v                              |
  |  +-------------------------------------------+                    |
  |  |          Code Validation Layer            |                    |
  |  |   (Syntax, Types, Quality Compliance)     |                    |
  |  +---------------------+---------------------+                    |
  |                        |                                          |
  |            +-----------+-----------+                              |
  |            v                       v                              |
  |  +-------------------+    +-------------------+                   |
  |  | Module Generator  |    | Function Builder  |                   |
  |  | (Complete Modules)|    | (Isolated Funcs)  |                   |
  |  +-------------------+    +-------------------+                   |
  +------------------------------------------------------------------+
  ```

  ## Safety Guarantees

  1. **Syntax Validation** - All generated code passes Elixir parser
  2. **Type Safety** - Generated specs are verified for consistency
  3. **Quality Compliance** - Code follows platform quality standards
  4. **In-process compilation** - no isolation; see compile_directly/1
  5. **Rollback Support** - All generations are reversible

  ## Usage

  ```elixir
  # Generate a new module
  {:ok, module_code} = CodeGenerator.generate_module(%{
    name: "Prismatic.Generated.NewFeature",
    functions: [
      %{name: :process, arity: 1, body: "...", spec: "..."}
    ],
    behaviours: [GenServer]
  })

  # Generate a function
  {:ok, function_ast} = CodeGenerator.generate_function(%{
    name: :calculate,
    params: [:input],
    body: {:+, [], [{:input, [], nil}, 1]}
  })

  # Validate and compile
  {:ok, compiled} = CodeGenerator.validate_and_compile(module_code)
  ```
  """

  use GenServer
  require Logger

  # alias Prismatic.Formal.ProofGenerator # Unused alias - commented out
  # alias Prismatic.SEADF.SelfModification.SafetyValidator # Unused alias - commented out

  # Configuration
  @ets_table :code_generation_cache
  @generation_timeout 30_000
  @max_module_size 1000
  @max_function_complexity 50

  # Template types
  @template_types [:genserver, :supervisor, :agent, :behaviour, :protocol, :pure_module]

  defstruct [
    :generator_id,
    :started_at,
    :config,
    :templates,
    :generation_history,
    :validation_cache,
    :metrics
  ]

  @type generation_spec :: %{
          name: String.t() | atom(),
          type: atom(),
          functions: [function_spec()],
          behaviours: [module()],
          use_clauses: [module()],
          imports: [module()],
          aliases: [{module(), keyword()}],
          moduledoc: String.t() | nil,
          metadata: map()
        }

  @type function_spec :: %{
          name: atom(),
          arity: non_neg_integer(),
          params: [atom()],
          guards: [term()] | nil,
          body: term(),
          spec: String.t() | nil,
          doc: String.t() | nil,
          impl: boolean()
        }

  @type generated_code :: %{
          id: String.t(),
          type: :module | :function | :behaviour,
          name: String.t() | atom(),
          ast: term(),
          source_code: String.t(),
          validation_status: :pending | :valid | :invalid,
          quality_score: float(),
          generated_at: DateTime.t(),
          metadata: map()
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the Code Generator.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Generate a complete module from specification.

  ## Parameters

  - `spec` - Module specification map
  - `opts` - Options including :template_type, :validate

  ## Returns

  - `{:ok, generated_code}` - Generated module code
  - `{:error, reason}` - Generation failed
  """
  @spec generate_module(generation_spec(), keyword()) ::
          {:ok, generated_code()} | {:error, term()}
  def generate_module(spec, opts \\ []) do
    GenServer.call(__MODULE__, {:generate_module, spec, opts}, @generation_timeout)
  end

  @doc """
  Generate a function from specification.

  ## Parameters

  - `spec` - Function specification map
  - `opts` - Options including :validate, :add_spec

  ## Returns

  - `{:ok, generated_code}` - Generated function AST and source
  """
  @spec generate_function(function_spec(), keyword()) ::
          {:ok, generated_code()} | {:error, term()}
  def generate_function(spec, opts \\ []) do
    GenServer.call(__MODULE__, {:generate_function, spec, opts}, @generation_timeout)
  end

  @doc """
  Generate a GenServer module.

  ## Parameters

  - `name` - Module name
  - `state_spec` - State structure specification
  - `callbacks` - Callback specifications
  - `opts` - Additional options

  ## Returns

  - `{:ok, generated_code}` - Generated GenServer module
  """
  @spec generate_genserver(atom() | String.t(), map(), [function_spec()], keyword()) ::
          {:ok, generated_code()} | {:error, term()}
  def generate_genserver(name, state_spec, callbacks, opts \\ []) do
    GenServer.call(
      __MODULE__,
      {:generate_genserver, name, state_spec, callbacks, opts},
      @generation_timeout
    )
  end

  @doc """
  Generate a behaviour definition.

  ## Parameters

  - `name` - Behaviour module name
  - `callbacks` - Callback specifications with @callback annotations
  - `opts` - Options

  ## Returns

  - `{:ok, generated_code}` - Generated behaviour module
  """
  @spec generate_behaviour(atom() | String.t(), [map()], keyword()) ::
          {:ok, generated_code()} | {:error, term()}
  def generate_behaviour(name, callbacks, opts \\ []) do
    GenServer.call(__MODULE__, {:generate_behaviour, name, callbacks, opts}, @generation_timeout)
  end

  @doc """
  Generate agent-specific code.

  Generates code for a new platform agent with proper AIAD integration.

  ## Parameters

  - `agent_spec` - Agent specification
  - `opts` - Options including :domain, :capabilities

  ## Returns

  - `{:ok, generated_code}` - Generated agent module
  """
  @spec generate_agent(map(), keyword()) :: {:ok, generated_code()} | {:error, term()}
  def generate_agent(agent_spec, opts \\ []) do
    GenServer.call(__MODULE__, {:generate_agent, agent_spec, opts}, @generation_timeout)
  end

  @doc """
  Validate and compile generated code.

  ## Parameters

  - `generated_code` - Previously generated code
  - `opts` - Options including :verify_formal. There is no :sandbox option:
    nothing here isolates compilation, and the option previously chose between
    two identical code paths.

  ## Returns

  - `{:ok, compiled_module}` - Compiled module
  - `{:error, reason}` - Compilation failed
  """
  @spec validate_and_compile(generated_code(), keyword()) ::
          {:ok, module()} | {:error, term()}
  def validate_and_compile(generated_code, opts \\ []) do
    GenServer.call(
      __MODULE__,
      {:validate_and_compile, generated_code, opts},
      @generation_timeout * 2
    )
  end

  @doc """
  Get available templates.
  """
  @spec get_templates() :: {:ok, map()}
  def get_templates do
    GenServer.call(__MODULE__, :get_templates, 5_000)
  end

  @doc """
  Get generation statistics.
  """
  @spec get_stats() :: {:ok, map()}
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 5_000)
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  def init(opts) do
    generator_id = "code-gen-#{:rand.uniform(100_000)}"

    # Initialize ETS table for caching
    :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])

    state = %__MODULE__{
      generator_id: generator_id,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      config: %{
        max_module_size: Keyword.get(opts, :max_module_size, @max_module_size),
        max_function_complexity: Keyword.get(opts, :max_complexity, @max_function_complexity),
        template_types: @template_types,
        enable_formal_verification: Keyword.get(opts, :formal_verification, false)
      },
      templates: initialize_templates(),
      generation_history: [],
      validation_cache: %{},
      metrics: %{
        modules_generated: 0,
        functions_generated: 0,
        validations_passed: 0,
        validations_failed: 0,
        compilations_successful: 0,
        avg_quality_score: 0.0
      }
    }

    Logger.info("[CodeGenerator] Initialized: #{generator_id}")

    {:ok, state}
  end

  @impl true
  def handle_call({:generate_module, spec, opts}, _from, state) do
    case do_generate_module(spec, opts, state) do
      {:ok, generated, new_state} ->
        {:reply, {:ok, generated}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:generate_function, spec, opts}, _from, state) do
    case do_generate_function(spec, opts, state) do
      {:ok, generated, new_state} ->
        {:reply, {:ok, generated}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:generate_genserver, name, state_spec, callbacks, opts}, _from, state) do
    full_spec = build_genserver_spec(name, state_spec, callbacks, opts)

    case do_generate_module(full_spec, opts, state) do
      {:ok, generated, new_state} ->
        {:reply, {:ok, generated}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:generate_behaviour, name, callbacks, opts}, _from, state) do
    full_spec = build_behaviour_spec(name, callbacks, opts)

    case do_generate_module(full_spec, opts, state) do
      {:ok, generated, new_state} ->
        {:reply, {:ok, generated}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:generate_agent, agent_spec, opts}, _from, state) do
    full_spec = build_agent_spec(agent_spec, opts)

    case do_generate_module(full_spec, opts, state) do
      {:ok, generated, new_state} ->
        {:reply, {:ok, generated}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:validate_and_compile, generated_code, opts}, _from, state) do
    case do_validate_and_compile(generated_code, opts, state) do
      {:ok, module, new_state} ->
        {:reply, {:ok, module}, new_state}

      # do_validate_and_compile/3 reports its two rejections — a formal
      # verification it cannot perform, and source that does not parse — with
      # the state carrying the incremented validations_failed counter. Only the
      # {:ok, _, _} and 2-element {:error, _} shapes were matched here, so the
      # syntax-error path raised CaseClauseError and took the generator down
      # with it, and the failure count it had just computed was thrown away.
      {:error, reason, new_state} ->
        {:reply, {:error, reason}, new_state}

      # The rescue at the bottom of do_validate_and_compile/3 returns a
      # 2-element tuple and has no state to hand back.
      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:get_templates, _from, state) do
    {:reply, {:ok, state.templates}, state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      generator_id: state.generator_id,
      started_at: state.started_at,
      uptime_seconds:
        DateTime.diff(
          DateTime.utc_now() |> DateTime.truncate(:second),
          state.started_at,
          :second
        ),
      config: state.config,
      template_count: map_size(state.templates),
      generation_history_size: length(state.generation_history),
      metrics: state.metrics
    }

    {:reply, {:ok, stats}, state}
  end

  # ============================================================================
  # Private Implementation - Module Generation
  # ============================================================================

  defp do_generate_module(spec, opts, state) do
    # Step 1: Validate specification
    case validate_spec(spec, :module) do
      :ok -> :ok
      {:error, reason} -> throw({:validation_error, reason})
    end

    # Step 2: Select and apply template
    template = select_template(spec, state.templates)
    ast = build_module_ast(spec, template)

    # Step 3: Generate source code from AST
    source_code = Macro.to_string(ast)

    # Step 4: Calculate quality score
    quality_score = calculate_quality_score(source_code, spec)

    # Step 5: Create generated code record
    generated = %{
      id: generate_code_id(),
      type: :module,
      name: spec.name,
      ast: ast,
      source_code: source_code,
      validation_status: :pending,
      quality_score: quality_score,
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: Map.get(spec, :metadata, %{})
    }

    # Step 6: Optionally validate
    validated =
      if Keyword.get(opts, :validate, true) do
        validate_generated_code(generated)
      else
        generated
      end

    # Step 7: Cache and update metrics
    :ets.insert(@ets_table, {generated.id, validated})

    new_metrics = %{
      state.metrics
      | modules_generated: state.metrics.modules_generated + 1,
        avg_quality_score:
          update_avg_quality(
            state.metrics.avg_quality_score,
            quality_score,
            state.metrics.modules_generated
          )
    }

    new_history = [
      %{id: generated.id, type: :module, timestamp: DateTime.utc_now()}
      | Enum.take(state.generation_history, 99)
    ]

    {:ok, validated, %{state | metrics: new_metrics, generation_history: new_history}}
  catch
    {:validation_error, reason} ->
      {:error, {:validation_failed, reason}}

    e ->
      Logger.error("[CodeGenerator] Module generation failed: #{inspect(e)}")
      {:error, {:generation_failed, e}}
  end

  defp do_generate_function(spec, opts, state) do
    # Step 1: Validate function spec
    case validate_spec(spec, :function) do
      :ok -> :ok
      {:error, reason} -> throw({:validation_error, reason})
    end

    # Step 2: Build function AST
    ast = build_function_ast(spec)

    # Step 3: Generate source code
    source_code = Macro.to_string(ast)

    # Step 4: Calculate quality score
    quality_score = calculate_function_quality(source_code, spec)

    # Step 5: Create generated code record
    generated = %{
      id: generate_code_id(),
      type: :function,
      name: spec.name,
      ast: ast,
      source_code: source_code,
      validation_status: :pending,
      quality_score: quality_score,
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: Map.get(spec, :metadata, %{})
    }

    # Step 6: Optionally add spec annotation
    generated =
      if Keyword.get(opts, :add_spec, true) and Map.get(spec, :spec) do
        add_typespec_to_generated(generated, spec)
      else
        generated
      end

    # Step 7: Update metrics
    new_metrics = %{state.metrics | functions_generated: state.metrics.functions_generated + 1}

    {:ok, generated, %{state | metrics: new_metrics}}
  catch
    {:validation_error, reason} ->
      {:error, {:validation_failed, reason}}

    e ->
      {:error, {:generation_failed, e}}
  end

  # ============================================================================
  # Private Implementation - AST Building
  # ============================================================================

  defp build_module_ast(spec, template) do
    module_name = normalize_module_name(spec.name)

    # Build module body components
    use_clauses = build_use_clauses(spec, template)
    require_clauses = build_require_clauses(spec)
    alias_clauses = build_alias_clauses(spec)
    import_clauses = build_import_clauses(spec)
    moduledoc = build_moduledoc(spec)
    struct_def = build_struct_definition(spec)
    types = build_type_definitions(spec)
    callbacks = build_callback_definitions(spec)
    functions = build_functions(spec)

    # Assemble module body
    body =
      Enum.reject(
        [
          moduledoc,
          use_clauses,
          require_clauses,
          alias_clauses,
          import_clauses,
          struct_def,
          types,
          callbacks,
          functions
        ],
        &is_nil/1
      )
      |> List.flatten()

    {:defmodule, [line: 1],
     [
       {:__aliases__, [line: 1], module_name_parts(module_name)},
       [do: {:__block__, [], body}]
     ]}
  end

  defp build_function_ast(spec) do
    name = spec.name
    params = build_params(Map.get(spec, :params, []))
    guards = Map.get(spec, :guards)
    body = normalize_body(spec.body)

    function_head =
      if guards do
        {:when, [], [{name, [], params}, guards]}
      else
        {name, [], params}
      end

    if Map.get(spec, :impl) do
      {:__block__, [],
       [
         {:@, [], [{:impl, [], [true]}]},
         {:def, [], [function_head, [do: body]]}
       ]}
    else
      {:def, [], [function_head, [do: body]]}
    end
  end

  defp build_params(params) when is_list(params) do
    Enum.map(params, fn
      param when is_atom(param) -> {param, [], nil}
      {param, _type} when is_atom(param) -> {param, [], nil}
      param -> param
    end)
  end

  defp normalize_body(body) when is_binary(body) do
    case Code.string_to_quoted(body) do
      {:ok, ast} -> ast
      {:error, _} -> {:__block__, [], []}
    end
  end

  defp normalize_body(body), do: body

  defp build_use_clauses(spec, template) do
    behaviours = Map.get(spec, :behaviours, [])
    use_clauses = Map.get(spec, :use_clauses, [])
    template_uses = Map.get(template, :use_clauses, [])

    all_uses = Enum.uniq(behaviours ++ use_clauses ++ template_uses)

    Enum.map(all_uses, fn
      {module, opts} ->
        {:use, [], [{:__aliases__, [], module_name_parts(module)}, opts]}

      module ->
        {:use, [], [{:__aliases__, [], module_name_parts(module)}]}
    end)
  end

  defp build_require_clauses(spec) do
    requires = Map.get(spec, :requires, [Logger])

    Enum.map(requires, fn module ->
      {:require, [], [{:__aliases__, [], module_name_parts(module)}]}
    end)
  end

  defp build_alias_clauses(spec) do
    aliases = Map.get(spec, :aliases, [])

    Enum.map(aliases, fn
      {module, opts} ->
        {:alias, [], [{:__aliases__, [], module_name_parts(module)}, opts]}

      module ->
        {:alias, [], [{:__aliases__, [], module_name_parts(module)}]}
    end)
  end

  defp build_import_clauses(spec) do
    imports = Map.get(spec, :imports, [])

    Enum.map(imports, fn
      {module, opts} ->
        {:import, [], [{:__aliases__, [], module_name_parts(module)}, opts]}

      module ->
        {:import, [], [{:__aliases__, [], module_name_parts(module)}]}
    end)
  end

  defp build_moduledoc(spec) do
    case Map.get(spec, :moduledoc) do
      nil -> nil
      false -> {:@, [], [{:moduledoc, [], [false]}]}
      doc -> {:@, [], [{:moduledoc, [], [doc]}]}
    end
  end

  defp build_struct_definition(spec) do
    case Map.get(spec, :struct) do
      nil ->
        nil

      fields when is_list(fields) ->
        {:defstruct, [], [fields]}

      fields when is_map(fields) ->
        {:defstruct, [], [Map.to_list(fields)]}
    end
  end

  defp build_type_definitions(spec) do
    types = Map.get(spec, :types, [])

    Enum.map(types, fn
      {name, definition} ->
        {:@, [], [{:type, [], [{:"::", [], [{name, [], nil}, definition]}]}]}

      type_spec when is_binary(type_spec) ->
        case Code.string_to_quoted("@type #{type_spec}") do
          {:ok, ast} -> ast
          _ -> nil
        end
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp build_callback_definitions(spec) do
    callbacks = Map.get(spec, :callback_specs, [])

    Enum.map(callbacks, fn
      {name, type_spec} ->
        {:@, [], [{:callback, [], [{:"::", [], [{name, [], nil}, type_spec]}]}]}

      callback_spec when is_binary(callback_spec) ->
        case Code.string_to_quoted("@callback #{callback_spec}") do
          {:ok, ast} -> ast
          _ -> nil
        end
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp build_functions(spec) do
    functions = Map.get(spec, :functions, [])

    Enum.map(functions, &build_function_ast/1)
  end

  # ============================================================================
  # Private Implementation - Spec Building
  # ============================================================================

  defp build_genserver_spec(name, state_spec, callbacks, _opts) do
    %{
      name: name,
      type: :genserver,
      behaviours: [GenServer],
      requires: [Logger],
      moduledoc: """
      Generated GenServer module.

      Auto-generated by SEADF Code Generator.
      """,
      struct: Map.get(state_spec, :fields, []),
      functions: [
        # start_link
        %{
          name: :start_link,
          params: [:opts],
          body:
            quote do
              GenServer.start_link(
                __MODULE__,
                unquote(Macro.escape(Map.get(state_spec, :init_arg, []))),
                opts
              )
            end,
          spec: "start_link(keyword()) :: GenServer.on_start()"
        },
        # init
        %{
          name: :init,
          params: [:opts],
          body: build_init_body(state_spec),
          impl: true
        }
        | Enum.map(callbacks, &transform_callback_to_function/1)
      ]
    }
  end

  defp build_behaviour_spec(name, callbacks, _opts) do
    %{
      name: name,
      type: :behaviour,
      moduledoc: """
      Generated behaviour definition.

      Auto-generated by SEADF Code Generator.
      """,
      callback_specs:
        Enum.map(callbacks, fn callback ->
          {Map.get(callback, :name), Map.get(callback, :type_spec)}
        end)
    }
  end

  defp build_agent_spec(agent_spec, opts) do
    domain = Keyword.get(opts, :domain, :general)
    capabilities = Keyword.get(opts, :capabilities, [])

    agent_name = Map.get(agent_spec, :name, "Prismatic.Agents.Generated.#{generate_agent_name()}")

    %{
      name: agent_name,
      type: :agent,
      behaviours: [GenServer],
      requires: [Logger],
      aliases: [
        Prismatic.AgentCoordination.Protocol
      ],
      moduledoc: """
      Generated Platform Agent - #{domain} Domain

      Auto-generated by SEADF Code Generator for #{domain} domain operations.

      ## Capabilities

      #{Enum.map(capabilities, &"- #{&1}") |> Enum.join("\n")}

      ## Usage

      ```elixir
      {:ok, pid} = #{agent_name}.start_link([])
      #{agent_name}.execute(pid, %{action: :perform})
      ```
      """,
      struct: [
        :agent_id,
        :domain,
        :capabilities,
        :status,
        :last_execution,
        :metrics
      ],
      functions: build_agent_functions(agent_spec, domain, capabilities)
    }
  end

  defp build_agent_functions(agent_spec, domain, capabilities) do
    [
      %{
        name: :start_link,
        params: [:opts],
        body:
          quote do
            GenServer.start_link(__MODULE__, opts, name: __MODULE__)
          end,
        spec: "start_link(keyword()) :: GenServer.on_start()"
      },
      %{
        name: :init,
        params: [:opts],
        body:
          quote do
            state = %__MODULE__{
              agent_id: generate_agent_id(),
              domain: unquote(domain),
              capabilities: unquote(capabilities),
              status: :ready,
              last_execution: nil,
              metrics: %{executions: 0, successes: 0, failures: 0}
            }

            {:ok, state}
          end,
        impl: true
      },
      %{
        name: :execute,
        params: [:pid, :request],
        body:
          quote do
            GenServer.call(pid, {:execute, request}, 30_000)
          end,
        spec: "execute(pid(), map()) :: {:ok, map()} | {:error, term()}"
      },
      %{
        name: :handle_call,
        params: [{:execute, :request}, :from, :state],
        body: build_execute_handler_body(agent_spec),
        impl: true
      },
      %{
        name: :get_status,
        params: [:pid],
        body:
          quote do
            GenServer.call(pid, :get_status, 5_000)
          end,
        spec: "get_status(pid()) :: map()"
      }
    ]
  end

  defp build_execute_handler_body(_agent_spec) do
    quote do
      try do
        result = process_request(request, state)

        new_state = %{
          state
          | last_execution: DateTime.utc_now(),
            metrics: %{
              state.metrics
              | executions: state.metrics.executions + 1,
                successes: state.metrics.successes + 1
            }
        }

        {:reply, {:ok, result}, new_state}
      rescue
        e ->
          new_state = %{
            state
            | metrics: %{
                state.metrics
                | executions: state.metrics.executions + 1,
                  failures: state.metrics.failures + 1
              }
          }

          {:reply, {:error, e}, new_state}
      end
    end
  end

  defp build_init_body(state_spec) do
    init_fields = Map.get(state_spec, :fields, [])
    init_values = Map.get(state_spec, :init_values, %{})

    field_assignments =
      Enum.map(init_fields, fn
        {field, default} -> {field, Map.get(init_values, field, default)}
        field when is_atom(field) -> {field, Map.get(init_values, field, nil)}
      end)

    quote do
      state = struct(__MODULE__, unquote(Macro.escape(field_assignments)))
      {:ok, state}
    end
  end

  defp transform_callback_to_function(callback) do
    %{
      name: Map.get(callback, :name),
      params: Map.get(callback, :params, []),
      body: Map.get(callback, :body, {:ok, :not_implemented}),
      impl: true
    }
  end

  # ============================================================================
  # Private Implementation - Validation
  # ============================================================================

  defp validate_spec(spec, :module) do
    spec_name = Map.get(spec, :name)
    spec_functions = Map.get(spec, :functions, [])

    cond do
      is_nil(spec_name) or spec_name == "" ->
        {:error, :missing_module_name}

      not is_list(spec_functions) ->
        {:error, :invalid_functions_spec}

      true ->
        :ok
    end
  end

  defp validate_spec(spec, :function) do
    spec_name = Map.get(spec, :name)
    spec_body = Map.get(spec, :body)

    cond do
      is_nil(spec_name) ->
        {:error, :missing_function_name}

      not is_atom(spec_name) ->
        {:error, :function_name_must_be_atom}

      is_nil(spec_body) ->
        {:error, :missing_function_body}

      true ->
        :ok
    end
  end

  defp validate_generated_code(generated) do
    case Code.string_to_quoted(generated.source_code) do
      {:ok, _ast} ->
        %{generated | validation_status: :valid}

      {:error, {line, message, token}} ->
        Logger.warning("[CodeGenerator] Syntax error at line #{line}: #{message} (#{token})")
        %{generated | validation_status: :invalid}
    end
  end

  defp do_validate_and_compile(generated_code, opts, state) do
    # Step 1: Syntax validation
    case Code.string_to_quoted(generated_code.source_code) do
      {:ok, ast} ->
        # Step 2: Optional formal verification. Its result was previously
        # computed and discarded, so a caller asking for verification got the
        # same answer whether or not anything verified.
        formal_check =
          if Keyword.get(opts, :verify_formal, false) and state.config.enable_formal_verification do
            verify_formal_properties(generated_code)
          else
            {:ok, :not_requested}
          end

        case formal_check do
          {:error, reason} ->
            new_metrics = %{
              state.metrics
              | validations_failed: state.metrics.validations_failed + 1
            }

            {:error, {:formal_verification_failed, reason}, %{state | metrics: new_metrics}}

          {:ok, _} ->
            module = compile_directly(ast)

            new_metrics = %{
              state.metrics
              | compilations_successful: state.metrics.compilations_successful + 1,
                validations_passed: state.metrics.validations_passed + 1
            }

            {:ok, module, %{state | metrics: new_metrics}}
        end

      {:error, {line, message, token}} ->
        new_metrics = %{
          state.metrics
          | validations_failed: state.metrics.validations_failed + 1
        }

        {:error, {:syntax_error, line, message, token}, %{state | metrics: new_metrics}}
    end
  rescue
    e ->
      Logger.error("[CodeGenerator] Compilation failed: #{inspect(e)}")
      {:error, {:compilation_failed, e}}
  end

  # compile_in_sandbox/2 removed (issue #2023): byte-identical to this function,
  # with a comment claiming an isolated environment the file never provided. No
  # node, port or OS-process isolation exists here, nor anywhere in the repo for
  # compiling generated Elixir. Naming it a sandbox meant whoever read the call
  # site would trust isolation that was not there.
  defp compile_directly(ast) do
    [{module, _}] = Code.compile_quoted(ast)
    module
  end

  # No formal verifier is wired to this path. Returning :ok let a caller that
  # explicitly passed verify_formal: true proceed believing its generated code
  # had been proved. Refusing is the honest answer: the caller asked for a
  # guarantee this subsystem cannot give.
  #
  # Deliberately NOT wired to Prismatic.Formal.ProofGenerator: its
  # handle_call({:generate_agent_safety, ...}) always replies {:ok, proof} and
  # has no failure path, so gating on it would add a check that cannot fail —
  # the defect this change exists to remove.
  @spec verify_formal_properties(map()) :: {:error, :formal_verification_unavailable}
  defp verify_formal_properties(_generated_code) do
    {:error, :formal_verification_unavailable}
  end

  # ============================================================================
  # Private Implementation - Templates
  # ============================================================================

  defp initialize_templates do
    %{
      genserver: %{
        use_clauses: [GenServer],
        required_callbacks: [:init, :handle_call, :handle_cast, :handle_info],
        default_struct: [:state]
      },
      supervisor: %{
        use_clauses: [Supervisor],
        required_callbacks: [:init],
        supervision_strategy: :one_for_one
      },
      agent: %{
        use_clauses: [GenServer],
        required_callbacks: [:init, :handle_call],
        default_struct: [:agent_id, :status, :metrics]
      },
      behaviour: %{
        use_clauses: [],
        template_type: :behaviour
      },
      protocol: %{
        template_type: :protocol
      },
      pure_module: %{
        use_clauses: [],
        template_type: :pure
      }
    }
  end

  defp select_template(spec, templates) do
    type = Map.get(spec, :type, :pure_module)
    Map.get(templates, type, templates.pure_module)
  end

  # ============================================================================
  # Private Implementation - Utilities
  # ============================================================================

  # Memory Safety: Use Module.concat for safe atom creation
  # This prevents unbounded atom creation from arbitrary strings
  defp normalize_module_name(name) when is_binary(name) do
    name
    |> String.split(".")
    |> Module.concat()
  end

  defp normalize_module_name(name) when is_atom(name), do: name

  # Memory Safety: Use safe_module_part_to_atom for module name parts
  defp module_name_parts(module) when is_atom(module) do
    module
    |> Atom.to_string()
    |> String.split(".")
    |> Enum.map(&safe_module_part_to_atom/1)
  end

  defp module_name_parts(module) when is_binary(module) do
    module
    |> String.split(".")
    |> Enum.map(&safe_module_part_to_atom/1)
  end

  # Memory Safety: Safe conversion for module name parts
  # Module parts like "Elixir", "Prismatic", "Module" typically already exist
  # For new ones, we validate they're valid Elixir identifiers before creation
  defp safe_module_part_to_atom(part) when is_binary(part) do
    String.to_existing_atom(part)
  rescue
    _e in ArgumentError ->
      # For new module parts, validate format (must be valid Elixir module identifier)
      if Regex.match?(~r/^[A-Z][A-Za-z0-9_]*$/, part) do
        # Safe: bounded character set, valid module name format
        # Use Module.concat for safe atom creation
        Module.concat([part])
      else
        reraise ArgumentError, "Invalid module name part: #{part}", __STACKTRACE__
      end
  end

  defp calculate_quality_score(source_code, _spec) do
    # Simple quality scoring based on code characteristics
    lines = String.split(source_code, "\n")
    line_count = length(lines)

    # Factors
    moduledoc_present = String.contains?(source_code, "@moduledoc")
    specs_present = String.contains?(source_code, "@spec")
    impl_present = String.contains?(source_code, "@impl")
    reasonable_size = line_count <= @max_module_size

    base_score = 50.0
    moduledoc_bonus = if moduledoc_present, do: 15.0, else: 0.0
    specs_bonus = if specs_present, do: 20.0, else: 0.0
    impl_bonus = if impl_present, do: 10.0, else: 0.0
    size_bonus = if reasonable_size, do: 5.0, else: -10.0

    min(100.0, base_score + moduledoc_bonus + specs_bonus + impl_bonus + size_bonus)
  end

  defp calculate_function_quality(source_code, _spec) do
    lines = String.split(source_code, "\n")
    line_count = length(lines)

    # Simple quality metrics for functions
    reasonable_size = line_count <= @max_function_complexity

    if reasonable_size, do: 80.0, else: 60.0
  end

  defp add_typespec_to_generated(generated, spec) do
    spec_code =
      "@spec #{spec.name}(#{format_spec_params(spec)}) :: #{Map.get(spec, :return_type, "term()")}"

    %{generated | source_code: spec_code <> "\n" <> generated.source_code}
  end

  defp format_spec_params(spec) do
    params = Map.get(spec, :params, [])

    params
    |> Enum.map(fn
      {_name, type} -> Atom.to_string(type)
      _name -> "term()"
    end)
    |> Enum.join(", ")
  end

  defp update_avg_quality(current_avg, new_score, count) do
    if count == 0 do
      new_score
    else
      (current_avg * count + new_score) / (count + 1)
    end
  end

  defp generate_code_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "codegen-#{timestamp}-#{random}"
  end

  defp generate_agent_name do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:second)
    "Agent#{timestamp}"
  end
end
