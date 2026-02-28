defmodule Prismatic.MCP.Exec.IntrospectionHandler do
  @moduledoc """
  MCP Exec handler for introspection tools.

  Handles execution of runtime introspection tools:
  - introspect.modules
  - introspect.module.analyze
  - introspect.supervision_tree
  - introspect.processes
  - introspect.dependencies
  - introspect.code_path
  """

  require Logger
  alias Prismatic.MCP.Introspection

  @doc """
  Execute an introspection tool.

  ## Examples

      iex> execute("introspect.modules", %{pattern: "Prismatic.*"})
      {:ok, %{modules: [...], count: 42}}

      iex> execute("introspect.module.analyze", %{module: "Prismatic.MCP.Introspection"})
      {:ok, %{module: ..., functions: [...], ...}}
  """
  @spec execute(String.t(), map()) :: {:ok, map()} | {:error, term()}
  def execute("introspect.modules", args) do
    opts = build_module_opts(args)

    case Introspection.list_modules(opts) do
      {:ok, modules} ->
        {:ok,
         %{
           modules: Enum.map(modules, &to_string/1),
           count: length(modules)
         }}

      error ->
        error
    end
  end

  @spec execute(term(), term()) :: term()
  def execute("introspect.module.analyze", %{"module" => module_str}) do
    module = String.to_existing_atom(module_str)

    case Introspection.analyze_module(module) do
      {:ok, info} -> {:ok, serialize_module_info(info)}
      error -> error
    end
  rescue
    ArgumentError -> {:error, {:invalid_module, module_str}}
  end

  @spec execute(term(), term()) :: term()
  def execute("introspect.supervision_tree", %{"supervisor" => supervisor_str}) do
    supervisor =
      case supervisor_str do
        "pid:" <> pid_str ->
          # Parse PID string
          pid_str |> :erlang.list_to_pid() |> String.to_charlist()

        _ ->
          String.to_existing_atom(supervisor_str)
      end

    case Introspection.supervision_tree(supervisor) do
      {:ok, tree} -> {:ok, serialize_supervision_tree(tree)}
      error -> error
    end
  rescue
    ArgumentError -> {:error, {:invalid_supervisor, supervisor_str}}
  end

  @spec execute(term(), term()) :: term()
  def execute("introspect.processes", args) do
    case Introspection.list_genservers() do
      {:ok, processes} ->
        filtered = filter_processes(processes, args["filter"])

        {:ok,
         %{
           processes: Enum.map(filtered, &serialize_process_info/1),
           count: length(filtered)
         }}

      error ->
        error
    end
  end

  @spec execute(term(), term()) :: term()
  def execute("introspect.dependencies", %{"module" => module_str} = args) do
    module = String.to_existing_atom(module_str)
    direction = Map.get(args, "direction", "both")

    result =
      case direction do
        "forward" ->
          with {:ok, deps} <- Introspection.module_dependencies(module) do
            {:ok,
             %{
               module: module_str,
               forward_dependencies: Enum.map(deps, &to_string/1),
               reverse_dependencies: []
             }}
          end

        "reverse" ->
          with {:ok, deps} <- Introspection.reverse_dependencies(module) do
            {:ok,
             %{
               module: module_str,
               forward_dependencies: [],
               reverse_dependencies: Enum.map(deps, &to_string/1)
             }}
          end

        "both" ->
          with {:ok, forward} <- Introspection.module_dependencies(module),
               {:ok, reverse} <- Introspection.reverse_dependencies(module) do
            {:ok,
             %{
               module: module_str,
               forward_dependencies: Enum.map(forward, &to_string/1),
               reverse_dependencies: Enum.map(reverse, &to_string/1)
             }}
          end
      end

    result
  rescue
    ArgumentError -> {:error, {:invalid_module, module_str}}
  end

  @spec execute(term(), term()) :: term()
  def execute("introspect.code_path", _args) do
    Introspection.code_path_info()
  end

  @spec execute(term(), term()) :: term()
  def execute(tool, _args) do
    {:error, {:unknown_introspection_tool, tool}}
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  defp build_module_opts(args) do
    opts = []

    opts =
      if pattern = args["pattern"] do
        Keyword.put(opts, :pattern, Regex.compile!(pattern))
      else
        opts
      end

    opts =
      if app = args["application"] do
        Keyword.put(opts, :application, String.to_existing_atom(app))
      else
        opts
      end

    opts =
      if behaviours = args["behaviours"] do
        Keyword.put(opts, :behaviours, Enum.map(behaviours, &String.to_existing_atom/1))
      else
        opts
      end

    opts
  rescue
    _ -> []
  end

  defp serialize_module_info(info) do
    %{
      module: to_string(info.module),
      path: info.path,
      functions: serialize_functions(info.functions),
      types: serialize_types(info.types),
      behaviours: Enum.map(info.behaviours, &to_string/1),
      attributes: serialize_attributes(info.attributes),
      docs: info.docs,
      compilation_info: serialize_compilation_info(info.compilation_info),
      version: serialize_version(info.version),
      size: info.size
    }
  end

  defp serialize_functions(functions) do
    Enum.map(functions, fn {name, arity} ->
      %{name: to_string(name), arity: arity}
    end)
  end

  defp serialize_types(types) do
    Enum.map(types, fn
      {:type, type_def} ->
        %{kind: "type", definition: inspect(type_def)}

      {:opaque, type_def} ->
        %{kind: "opaque", definition: inspect(type_def)}

      {:typep, type_def} ->
        %{kind: "typep", definition: inspect(type_def)}

      other ->
        %{kind: "unknown", definition: inspect(other)}
    end)
  end

  defp serialize_attributes(attrs) do
    attrs
    |> Enum.into(%{}, fn {key, val} ->
      {to_string(key), serialize_attribute_value(val)}
    end)
  end

  defp serialize_attribute_value(val) when is_list(val) do
    Enum.map(val, &serialize_attribute_value/1)
  end

  defp serialize_attribute_value(val) when is_atom(val), do: to_string(val)
  defp serialize_attribute_value(val) when is_binary(val), do: val
  defp serialize_attribute_value(val), do: inspect(val)

  defp serialize_compilation_info(info) do
    info
    |> Enum.into(%{}, fn {key, val} ->
      {to_string(key), serialize_attribute_value(val)}
    end)
  end

  defp serialize_version(nil), do: nil

  defp serialize_version(version) when is_list(version) do
    version |> :erlang.md5() |> Base.encode16(case: :lower)
  end

  defp serialize_version(version), do: to_string(version)

  defp serialize_supervision_tree(tree) do
    %{
      supervisor: serialize_process_name(tree.supervisor),
      pid: serialize_pid(tree.pid),
      children:
        Enum.map(tree.children, fn child ->
          base = %{
            name: serialize_process_name(child.name),
            pid: serialize_pid(child.pid),
            type: to_string(child.type),
            modules: Enum.map(child.modules, &to_string/1)
          }

          if Map.get(child, :children) do
            Map.put(base, :children, Enum.map(child.children, &serialize_supervision_tree/1))
          else
            base
          end
        end)
    }
  end

  defp serialize_process_info(info) do
    %{
      name: serialize_process_name(info.name),
      pid: serialize_pid(info.pid),
      memory: info.memory,
      message_queue_len: info.message_queue_len
    }
  end

  defp serialize_process_name(name) when is_atom(name), do: to_string(name)
  defp serialize_process_name(name) when is_pid(name), do: serialize_pid(name)
  defp serialize_process_name(name), do: inspect(name)

  defp serialize_pid(pid) when is_pid(pid) do
    pid |> :erlang.pid_to_list() |> to_string()
  end

  defp serialize_pid(other), do: inspect(other)

  defp filter_processes(processes, nil), do: processes

  defp filter_processes(processes, filter) when is_binary(filter) do
    regex = Regex.compile!(filter, "i")

    Enum.filter(processes, fn proc ->
      name_str = serialize_process_name(proc.name)
      Regex.match?(regex, name_str)
    end)
  rescue
    _ -> processes
  end
end
