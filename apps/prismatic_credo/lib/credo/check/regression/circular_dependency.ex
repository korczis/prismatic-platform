defmodule Credo.Check.Regression.CircularDependency do
  @moduledoc """
  Detects potential circular dependencies between modules.

  ## Rationale

  Circular dependencies cause compilation issues and indicate poor design.

  ## Historical Context

  - 2025-11-XX: Fixed circular dependencies (commit b5952a3a8)
  - Pattern: Modules that alias each other creating dependency cycles

  ## Example

      # Bad (in module_a.ex)
      defmodule ModuleA do
        alias ModuleB  # ❌ Circular if ModuleB also aliases ModuleA

        def call_b, do: ModuleB.function()
      end

      # Good (use dependency injection)
      defmodule ModuleA do
        def call_module(module) do  # ✅ Inject dependency
          module.function()
        end
      end
  """

  @explanation [check: @moduledoc]
  @default_params [
    known_circular: [
      {"Prismatic", "PrismaticWeb"}
    ]
  ]

  use Credo.Check, category: :design, base_priority: :normal

  @doc false
  @impl true
  def run(source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)
    known_circular = Params.get(params, :known_circular, @default_params)

    module_name = extract_module_name(source_file)
    aliases = extract_aliases(source_file)

    circular_deps =
      Enum.filter(known_circular, fn {mod_a, mod_b} ->
        (module_name == mod_a and mod_b in aliases) or
          (module_name == mod_b and mod_a in aliases)
      end)

    Enum.map(circular_deps, fn {mod_a, mod_b} ->
      issue_for(issue_meta, mod_a, mod_b)
    end)
  end

  defp extract_module_name(source_file) do
    result = Credo.Code.prewalk(source_file, &find_module(&1, &2), nil)

    case result do
      {_ast, module_name} when is_binary(module_name) -> module_name
      {_ast, nil} -> "Unknown"
      module_name when is_binary(module_name) -> module_name
      nil -> "Unknown"
      _ -> "Unknown"
    end
  end

  defp find_module({:defmodule, _, [{:__aliases__, _, parts}, _]} = ast, nil) do
    module_name = Enum.map_join(parts, ".", &Atom.to_string/1)
    {ast, module_name}
  end

  defp find_module(ast, acc), do: {ast, acc}

  defp extract_aliases(source_file) do
    result = Credo.Code.prewalk(source_file, &collect_aliases(&1, &2), [])

    case result do
      {_ast, aliases} when is_list(aliases) -> aliases
      aliases when is_list(aliases) -> aliases
      _ -> []
    end
  end

  defp collect_aliases({:alias, _, [{:__aliases__, _, parts}]} = ast, aliases)
       when is_list(aliases) do
    # Filter out non-atom parts (like {:__MODULE__, ...})
    atom_parts = Enum.filter(parts, &is_atom/1)

    if Enum.empty?(atom_parts) do
      {ast, aliases}
    else
      alias_name = Enum.map_join(atom_parts, ".", &Atom.to_string/1)
      {ast, [alias_name | aliases]}
    end
  end

  defp collect_aliases(ast, aliases), do: {ast, aliases}

  defp issue_for(issue_meta, mod_a, mod_b) do
    format_issue(
      issue_meta,
      message: "Potential circular dependency between #{mod_a} and #{mod_b}",
      trigger: "circular_dependency",
      line_no: 1
    )
  end
end
