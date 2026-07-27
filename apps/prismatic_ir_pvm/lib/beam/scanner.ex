defmodule Prismatic.IR.BEAM.Scanner do
  @moduledoc """
  BEAM module scanner for extracting capability information.

  Uses BEAM introspection APIs to scan loaded Elixir modules and extract
  capability information including function signatures, documentation,
  typespecs, and module attributes.

  ## BEAM Introspection APIs Used

  - `:code.all_loaded/0` - Get all loaded modules
  - `:beam_lib.chunks/2` - Extract BEAM chunks (debug info, abstract code)
  - `Module.__info__/1` - Get module information
  - `Code.fetch_docs/1` - Extract documentation
  - `Code.Typespec.fetch_specs/1` - Extract typespecs

  ## Integration with Existing Telemetry

  Integrates with existing telemetry infrastructure:
  - `[:prismatic, :ir, :beam, :scan, :start]` - Scan started
  - `[:prismatic, :ir, :beam, :scan, :stop]` - Scan completed
  - `[:prismatic, :ir, :beam, :capability, :extracted]` - Capability extracted

  ## Usage

      # Scan all loaded modules
      {:ok, capabilities} = Scanner.scan_all()

      # Scan specific modules
      {:ok, capabilities} = Scanner.scan_modules([MyModule, AnotherModule])

      # Scan with filters
      {:ok, capabilities} = Scanner.scan_all(
        filters: [domain: :storage, category: :io_bound]
      )
  """

  alias Prismatic.IR.BEAM.Capability

  require Logger

  @typedoc """
  Scan options.
  """
  @type scan_opts :: [
          filters: keyword(),
          include_private: boolean(),
          include_generated: boolean(),
          max_modules: pos_integer() | :infinity,
          telemetry: boolean()
        ]

  @typedoc """
  Scan result.
  """
  @type scan_result :: {:ok, [Capability.t()]} | {:error, term()}

  @doc """
  Scans all loaded modules and extracts capabilities.
  """
  @spec scan_all(scan_opts()) :: scan_result()
  def scan_all(opts \\ []) do
    telemetry_enabled = Keyword.get(opts, :telemetry, true)

    if telemetry_enabled do
      :telemetry.execute([:prismatic, :ir, :beam, :scan, :start], %{}, %{scope: :all_modules})
    end

    start_time = System.monotonic_time(:millisecond)

    result =
      try do
        modules = get_loaded_modules(opts)
        scan_modules(modules, opts)
        # get_loaded_modules/1's internal `case max_modules do ... end` has no
        # fallback clause, so a caller-supplied :max_modules that is neither
        # :infinity nor an integer raises CaseClauseError here.
      rescue
        e in [CaseClauseError] -> {:error, e}
      end

    if telemetry_enabled do
      duration_ms = System.monotonic_time(:millisecond) - start_time

      case result do
        {:ok, capabilities} ->
          :telemetry.execute(
            [:prismatic, :ir, :beam, :scan, :stop],
            %{duration_ms: duration_ms, capabilities_count: length(capabilities)},
            %{scope: :all_modules, success: true}
          )

        {:error, reason} ->
          :telemetry.execute(
            [:prismatic, :ir, :beam, :scan, :stop],
            %{duration_ms: duration_ms},
            %{scope: :all_modules, success: false, error: reason}
          )
      end
    end

    result
  end

  @doc """
  Scans specific modules and extracts capabilities.
  """
  @spec scan_modules([module()], scan_opts()) :: scan_result()
  def scan_modules(modules, opts \\ []) when is_list(modules) do
    telemetry_enabled = Keyword.get(opts, :telemetry, true)
    include_private = Keyword.get(opts, :include_private, false)
    filters = Keyword.get(opts, :filters, [])

    capabilities =
      modules
      |> Enum.reduce([], fn module, acc ->
        case scan_module(module, include_private, telemetry_enabled) do
          {:ok, module_capabilities} ->
            filtered_capabilities = apply_filters(module_capabilities, filters)
            acc ++ filtered_capabilities

          {:error, reason} ->
            Logger.warning("Failed to scan module #{module}: #{inspect(reason)}")
            acc
        end
      end)

    {:ok, capabilities}
  end

  @doc """
  Scans a single module and extracts all its capabilities.
  """
  @spec scan_module(module(), boolean(), boolean()) :: {:ok, [Capability.t()]} | {:error, term()}
  def scan_module(module, include_private \\ false, telemetry_enabled \\ true) do
    # Get module information
    functions = get_module_functions(module, include_private)
    docs = get_module_docs(module)
    specs = get_module_specs(module)
    attributes = get_module_attributes(module)

    # Extract capabilities for each function
    capabilities =
      functions
      |> Enum.map(fn {function, arity} ->
        extract_capability(module, function, arity, docs, specs, attributes)
      end)
      |> Enum.filter(&(&1 != nil))

    if telemetry_enabled and not Enum.empty?(capabilities) do
      :telemetry.execute(
        [:prismatic, :ir, :beam, :module, :scanned],
        %{capabilities_count: length(capabilities)},
        %{module: module}
      )
    end

    {:ok, capabilities}
    # ZERO:BARE_RESCUE_OK - last-resort net; every sub-helper below already
    # has its own local rescue, residual surface isn't enumerable.
  rescue
    e -> {:error, e}
  end

  # Private helper functions

  defp get_loaded_modules(opts) do
    max_modules = Keyword.get(opts, :max_modules, :infinity)
    include_generated = Keyword.get(opts, :include_generated, false)

    modules =
      :code.all_loaded()
      |> Enum.map(fn {module, _beam_file} -> module end)
      |> Enum.filter(&should_include_module?(&1, include_generated))

    case max_modules do
      :infinity -> modules
      n when is_integer(n) -> Enum.take(modules, n)
    end
  end

  defp should_include_module?(module, include_generated) do
    module_str = to_string(module)

    # Always include Prismatic modules
    cond do
      String.starts_with?(module_str, "Elixir.Prismatic") -> true
      String.starts_with?(module_str, "Elixir.PrismaticStorage") -> true
      String.starts_with?(module_str, "Elixir.PrismaticAgents") -> true
      String.starts_with?(module_str, "Elixir.PrismaticWeb") -> true
      # Exclude Elixir standard library unless generated modules are included
      String.starts_with?(module_str, "Elixir.Elixir") -> include_generated
      String.starts_with?(module_str, "Elixir.Enum") -> include_generated
      String.starts_with?(module_str, "Elixir.Stream") -> include_generated
      String.starts_with?(module_str, "Elixir.GenServer") -> include_generated
      String.starts_with?(module_str, "Elixir.Process") -> include_generated
      # Exclude Erlang modules
      not String.starts_with?(module_str, "Elixir.") -> false
      # Include everything else if generated modules are included
      true -> include_generated
    end
  end

  defp get_module_functions(module, _include_private) do
    # Note: __info__/1 only supports :functions for public functions
    # Private functions cannot be enumerated via __info__ as :private_functions
    # is not a valid key. To get private functions, one would need to use
    # beam_lib to extract them from the BEAM file directly.
    case module.__info__(:functions) do
      functions when is_list(functions) -> functions
      _ -> []
    end

    # module.__info__/1 raises UndefinedFunctionError if the module isn't
    # loaded/compiled, or ArgumentError if `module` isn't an atom.
  rescue
    _ in [UndefinedFunctionError, ArgumentError] -> []
  end

  defp get_module_docs(module) do
    case Code.fetch_docs(module) do
      {:docs_v1, _annotation, _beam_language, _format, _moduledoc, _metadata, docs} ->
        Enum.reduce(docs, %{}, fn
          {{:function, function, arity}, _annotation, _signature, doc, metadata}, acc ->
            Map.put(acc, {function, arity}, {doc, metadata})

          _, acc ->
            acc
        end)

      _ ->
        %{}
    end

    # Code.fetch_docs/1 decodes the BEAM "Docs" chunk via binary_to_term;
    # a malformed/corrupt chunk raises ArgumentError.
  rescue
    _ in [ArgumentError] -> %{}
  end

  defp get_module_specs(module) do
    case Code.Typespec.fetch_specs(module) do
      {:ok, specs} ->
        Enum.reduce(specs, %{}, fn {{function, arity}, spec}, acc ->
          Map.put(acc, {function, arity}, spec)
        end)

      _ ->
        %{}
    end

    # Code.Typespec.fetch_specs/1 decodes a BEAM chunk via binary_to_term;
    # a malformed/corrupt chunk raises ArgumentError.
  rescue
    _ in [ArgumentError] -> %{}
  end

  defp get_module_attributes(module) do
    module.__info__(:attributes)
    # module.__info__/1 raises UndefinedFunctionError if the module isn't
    # loaded/compiled, or ArgumentError if `module` isn't an atom.
  rescue
    _ in [UndefinedFunctionError, ArgumentError] -> []
  end

  defp extract_capability(module, function, arity, docs, specs, attributes) do
    # Get documentation and typespec for this function
    doc_info = Map.get(docs, {function, arity}, {nil, %{}})
    spec_info = Map.get(specs, {function, arity})

    # Extract capability metadata from various sources
    category = infer_category(module, function, doc_info, spec_info, attributes)
    domain = infer_domain(module, function, attributes)
    performance_class = infer_performance_class(module, function, doc_info)

    # Build capability
    capability =
      Capability.new(module, function, arity,
        category: category,
        domain: domain,
        performance_class: performance_class,
        documentation: extract_documentation(doc_info),
        typespec: spec_info,
        attributes: extract_relevant_attributes(attributes, function),
        beam_metadata: %{
          module_file: get_module_file(module),
          function_exported: module_function_exported?(module, function, arity)
        }
      )

    # Emit telemetry for extracted capability
    :telemetry.execute(
      [:prismatic, :ir, :beam, :capability, :extracted],
      %{},
      %{
        module: module,
        function: function,
        arity: arity,
        category: category,
        domain: domain
      }
    )

    capability
    # ZERO:BARE_RESCUE_OK - metadata extraction over every loaded BEAM module
    # (incl. third-party deps/NIFs); residual failure surface isn't enumerable.
  rescue
    e ->
      Logger.warning("Failed to extract capability for #{module}.#{function}/#{arity}: #{inspect(e)}")
      nil
  end

  # Inference functions

  defp infer_category(module, function, {doc, _metadata}, _spec, _attributes) do
    function_str = to_string(function)
    module_str = to_string(module)

    doc_str =
      case doc do
        %{"en" => text} -> String.downcase(text)
        _ -> ""
      end

    cond do
      # I/O bound operations
      String.contains?(function_str, ["read", "write", "fetch", "save", "load", "file"]) -> :io_bound
      String.contains?(module_str, ["Storage", "File", "Database", "Repo"]) -> :io_bound
      String.contains?(doc_str, ["file", "database", "storage", "read", "write"]) -> :io_bound
      # External API calls
      String.contains?(function_str, ["http", "api", "request", "call", "fetch"]) -> :external_api
      String.contains?(module_str, ["HTTP", "API", "Client", "External"]) -> :external_api
      String.contains?(doc_str, ["http", "api", "external", "remote", "network"]) -> :external_api
      # CPU bound operations
      String.contains?(function_str, ["process", "compute", "calculate", "parse", "transform"]) -> :cpu_bound
      String.contains?(doc_str, ["compute", "calculate", "process", "algorithm", "parse"]) -> :cpu_bound
      # Coordination operations
      String.contains?(function_str, ["coordinate", "orchestrate", "manage", "supervise"]) -> :coordination
      String.contains?(module_str, ["Orchestrator", "Coordinator", "Supervisor", "Manager"]) -> :coordination
      # Lookup operations
      String.contains?(function_str, ["get", "find", "lookup", "select", "query"]) -> :lookup
      String.contains?(doc_str, ["lookup", "find", "retrieve", "get"]) -> :lookup
      # Default
      true -> :transformation
    end
  end

  defp infer_domain(module, _function, _attributes) do
    module_str = to_string(module)

    cond do
      String.contains?(module_str, ["Storage", "Ets", "Ecto", "Database"]) -> :storage
      String.contains?(module_str, ["Orchestrator", "Workflow", "PVM", "IR"]) -> :orchestration
      String.contains?(module_str, ["Agent", "Capability"]) -> :agents
      String.contains?(module_str, ["Telemetry", "Metrics", "Monitor"]) -> :telemetry
      String.contains?(module_str, ["OSINT", "Intelligence", "Investigation"]) -> :osint
      String.contains?(module_str, ["Mycelium", "Pattern", "Propagation"]) -> :mycelium
      String.contains?(module_str, ["Mendel", "Genetic", "Evolution", "Darwin"]) -> :mendel
      String.contains?(module_str, ["Web", "Live", "Controller", "Channel"]) -> :web
      String.contains?(module_str, ["MCP", "Server", "Handler"]) -> :mcp
      String.contains?(module_str, ["Quality", "Credo", "Gate"]) -> :quality
      String.contains?(module_str, ["Prismatic", "Core", "Infrastructure"]) -> :infrastructure
      true -> :unknown
    end
  end

  defp infer_performance_class(module, function, {doc, _metadata}) do
    function_str = to_string(function)
    module_str = to_string(module)

    doc_str =
      case doc do
        %{"en" => text} -> String.downcase(text)
        _ -> ""
      end

    cond do
      # Instant operations
      String.contains?(function_str, ["constant", "immediate", "cached"]) -> :instant
      String.contains?(doc_str, ["constant", "immediate", "cache", "instant"]) -> :instant
      # Fast operations
      String.contains?(function_str, ["get", "lookup", "find", "check"]) -> :fast
      String.contains?(module_str, ["ETS", "Cache", "Memory"]) -> :fast
      # Slow operations
      String.contains?(function_str, ["migrate", "backup", "restore", "heavy"]) -> :slow
      String.contains?(doc_str, ["heavy", "expensive", "slow", "complex"]) -> :slow
      # Batch operations
      String.contains?(function_str, ["batch", "bulk", "mass", "all"]) -> :batch
      String.contains?(doc_str, ["batch", "bulk", "all", "mass", "streaming"]) -> :batch
      # Streaming operations
      String.contains?(function_str, ["stream", "flow", "continuous"]) -> :streaming
      String.contains?(doc_str, ["stream", "flow", "continuous", "long-running"]) -> :streaming
      # Default to medium
      true -> :medium
    end
  end

  defp extract_documentation({nil, _}), do: nil
  defp extract_documentation({%{"en" => text}, _}), do: text
  defp extract_documentation({doc, _}) when is_binary(doc), do: doc
  defp extract_documentation(_), do: nil

  defp extract_relevant_attributes(attributes, function) do
    Enum.filter(attributes, fn
      {:ir_capability, _} -> true
      {:doc, {^function, _}} -> true
      {:spec, {^function, _}} -> true
      _ -> false
    end)
  end

  defp get_module_file(module) do
    case :code.which(module) do
      path when is_list(path) -> List.to_string(path)
      _ -> nil
    end

    # :code.which/1 raises FunctionClauseError if `module` isn't an atom.
  rescue
    _ in [FunctionClauseError] -> nil
  end

  defp module_function_exported?(module, function, arity) do
    Kernel.function_exported?(module, function, arity)
    # Kernel.function_exported?/3 raises ArgumentError for non-atom/non-integer args.
  rescue
    _ in [ArgumentError] -> false
  end

  defp apply_filters(capabilities, []), do: capabilities

  defp apply_filters(capabilities, filters) do
    Enum.filter(capabilities, fn capability ->
      Enum.all?(filters, fn {key, expected_value} ->
        actual_value = Map.get(capability, key)
        actual_value == expected_value
      end)
    end)
  end
end
