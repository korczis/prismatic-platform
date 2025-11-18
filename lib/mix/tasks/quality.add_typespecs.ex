defmodule Mix.Tasks.Quality.AddTypespecs do
  @moduledoc """
  Automatically adds @spec declarations to functions missing them.

  This task analyzes Elixir source files using AST parsing and generates
  appropriate typespec declarations for all public functions that don't
  have them.

  ## Usage

      # Process a specific app
      mix quality.add_typespecs --app prismatic_storage_core

      # Process a specific file
      mix quality.add_typespecs --file apps/prismatic/lib/prismatic.ex

      # Process all apps
      mix quality.add_typespecs --all

      # Dry run (show what would be changed)
      mix quality.add_typespecs --all --dry-run

  ## Options

    * `--app` - Process a specific app (e.g., prismatic_storage_core)
    * `--file` - Process a specific file
    * `--all` - Process all apps in the umbrella
    * `--dry-run` - Show changes without modifying files
    * `--verbose` - Show detailed progress
  """

  use Mix.Task

  @shortdoc "Add @spec declarations to functions missing them"

  @impl Mix.Task
  def run(args) do
    {opts, _rest} =
      OptionParser.parse!(args,
        strict: [
          app: :string,
          file: :string,
          all: :boolean,
          dry_run: :boolean,
          verbose: :boolean
        ]
      )

    Mix.shell().info("")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("🔧 AUTOMATED TYPESPEC GENERATION")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")

    cond do
      opts[:file] ->
        process_file(opts[:file], opts)

      opts[:app] ->
        process_app(opts[:app], opts)

      opts[:all] ->
        process_all_apps(opts)

      true ->
        Mix.shell().error("Error: Must specify --app, --file, or --all")
        Mix.shell().info("")
        Mix.shell().info("Usage:")
        Mix.shell().info("  mix quality.add_typespecs --app prismatic_storage_core")
        Mix.shell().info("  mix quality.add_typespecs --file apps/prismatic/lib/prismatic.ex")
        Mix.shell().info("  mix quality.add_typespecs --all")
        System.halt(1)
    end
  end

  defp process_all_apps(opts) do
    Mix.shell().info("Processing all apps...")
    Mix.shell().info("")

    apps = get_all_apps()

    stats =
      Enum.reduce(apps, %{files: 0, functions: 0, specs_added: 0}, fn app, acc ->
        app_stats = process_app(app, opts)
        %{
          files: acc.files + app_stats.files,
          functions: acc.functions + app_stats.functions,
          specs_added: acc.specs_added + app_stats.specs_added
        }
      end)

    display_summary(stats, opts)
  end

  defp process_app(app_name, opts) do
    Mix.shell().info("📦 Processing app: #{app_name}")

    app_path = Path.join(["apps", app_name, "lib"])

    if File.exists?(app_path) do
      files = Path.wildcard(Path.join(app_path, "**/*.ex"))
      process_files(files, opts)
    else
      Mix.shell().error("   ❌ App path not found: #{app_path}")
      %{files: 0, functions: 0, specs_added: 0}
    end
  end

  defp process_files(files, opts) do
    Enum.reduce(files, %{files: 0, functions: 0, specs_added: 0}, fn file, acc ->
      file_stats = process_file(file, opts)
      %{
        files: acc.files + file_stats.files,
        functions: acc.functions + file_stats.functions,
        specs_added: acc.specs_added + file_stats.specs_added
      }
    end)
  end

  defp process_file(file_path, opts) do
    if opts[:verbose] do
      Mix.shell().info("   📝 #{Path.relative_to_cwd(file_path)}")
    end

    content = File.read!(file_path)

    case analyze_and_generate_specs(content, file_path) do
      {:ok, new_content, stats} ->
        if stats.specs_added > 0 do
          if not opts[:dry_run] do
            File.write!(file_path, new_content)
          end

          if opts[:verbose] or stats.specs_added > 0 do
            Mix.shell().info("      ✅ Added #{stats.specs_added} typespecs")
          end
        end

        %{
          files: 1,
          functions: stats.total_functions,
          specs_added: stats.specs_added
        }

      {:error, reason} ->
        Mix.shell().error("      ❌ Error: #{inspect(reason)}")
        %{files: 0, functions: 0, specs_added: 0}
    end
  end

  defp analyze_and_generate_specs(content, file_path) do
    try do
      # Parse the AST
      {:ok, ast} = Code.string_to_quoted(content)

      # Extract module information
      module_info = extract_module_info(ast)

      # Find functions without specs
      functions_without_specs = find_functions_without_specs(ast, module_info)

      # Generate new content with specs
      new_content = insert_typespecs(content, functions_without_specs)

      stats = %{
        total_functions: length(module_info.functions),
        specs_added: length(functions_without_specs)
      }

      {:ok, new_content, stats}
    rescue
      e ->
        {:error, Exception.message(e)}
    end
  end

  defp extract_module_info(ast) do
    %{
      module_name: extract_module_name(ast),
      types: extract_types(ast),
      functions: extract_functions(ast),
      specs: extract_specs(ast)
    }
  end

  defp extract_module_name(ast) do
    {_ast, module_name} =
      Macro.prewalk(ast, nil, fn
        {:defmodule, _, [{:__aliases__, _, name_parts}, _body]}, nil ->
          {nil, Module.concat(name_parts)}

        node, acc ->
          {node, acc}
      end)

    module_name
  end

  defp extract_types(ast) do
    {_ast, types} =
      Macro.prewalk(ast, [], fn
        {:@, _, [{:type, _, [{:"::", _, [{name, _, _}, _type_def]}]}]} = node, acc ->
          {node, [name | acc]}

        {:@, _, [{:typep, _, _}]} = node, acc ->
          {node, acc}

        node, acc ->
          {node, acc}
      end)

    Enum.reverse(types)
  end

  defp extract_functions(ast) do
    {_ast, functions} =
      Macro.prewalk(ast, [], fn
        {:def, meta, [{name, _, args}, _body]} = node, acc when is_atom(name) ->
          arity = if is_list(args), do: length(args), else: 0
          line = Keyword.get(meta, :line, 0)
          {node, [{name, arity, line} | acc]}

        node, acc ->
          {node, acc}
      end)

    Enum.reverse(functions)
  end

  defp extract_specs(ast) do
    {_ast, specs} =
      Macro.prewalk(ast, [], fn
        {:@, _, [{:spec, _, [{:"::", _, [{name, _, _}, _spec_def]}]}]} = node, acc ->
          {node, [name | acc]}

        {:@, _, [{:spec, _, [{name, _, _}]}]} = node, acc when is_atom(name) ->
          {node, [name | acc]}

        node, acc ->
          {node, acc}
      end)

    Enum.reverse(specs)
  end

  defp find_functions_without_specs(ast, module_info) do
    # Get functions that don't have specs
    functions_with_specs = MapSet.new(module_info.specs)

    module_info.functions
    |> Enum.reject(fn {name, _arity, _line} ->
      MapSet.member?(functions_with_specs, name) or
        ignore_function?(name)
    end)
  end

  defp ignore_function?(name) do
    # Functions to ignore (callbacks, private, generated)
    name in [
      :__struct__,
      :__info__,
      :init,
      :handle_call,
      :handle_cast,
      :handle_info,
      :handle_continue,
      :terminate,
      :code_change,
      :start_link,
      :start,
      :child_spec
    ] or String.starts_with?(Atom.to_string(name), "__")
  end

  defp insert_typespecs(content, functions_without_specs) do
    lines = String.split(content, "\n")

    # Group functions by line number for efficient insertion
    specs_by_line =
      functions_without_specs
      |> Enum.map(fn {name, arity, line} ->
        {line, generate_typespec(name, arity)}
      end)
      |> Enum.into(%{})

    # Insert specs before their functions
    new_lines =
      lines
      |> Enum.with_index(1)
      |> Enum.flat_map(fn {line, line_num} ->
        case Map.get(specs_by_line, line_num) do
          nil ->
            [line]

          typespec ->
            indent = get_indent(line)
            [indent <> typespec, line]
        end
      end)

    Enum.join(new_lines, "\n")
  end

  defp generate_typespec(func_name, arity) do
    param_types = List.duplicate("term()", arity) |> Enum.join(", ")
    return_type = infer_return_type(func_name)

    if arity == 0 do
      "@spec #{func_name}() :: #{return_type}"
    else
      "@spec #{func_name}(#{param_types}) :: #{return_type}"
    end
  end

  defp infer_return_type(func_name) do
    func_str = Atom.to_string(func_name)

    cond do
      # Boolean predicates
      String.starts_with?(func_str, "is_") -> "boolean()"
      String.starts_with?(func_str, "has_") -> "boolean()"
      String.starts_with?(func_str, "can_") -> "boolean()"
      String.ends_with?(func_str, "?") -> "boolean()"

      # Common patterns
      String.starts_with?(func_str, "get_") -> "{:ok, term()} | {:error, term()}"
      String.starts_with?(func_str, "fetch_") -> "{:ok, term()} | {:error, term()}"
      String.starts_with?(func_str, "find_") -> "term() | nil"
      String.starts_with?(func_str, "list_") -> "list()"
      String.starts_with?(func_str, "all_") -> "list()"
      String.starts_with?(func_str, "count_") -> "non_neg_integer()"
      String.starts_with?(func_str, "create_") -> "{:ok, term()} | {:error, term()}"
      String.starts_with?(func_str, "insert_") -> "{:ok, term()} | {:error, term()}"
      String.starts_with?(func_str, "update_") -> "{:ok, term()} | {:error, term()}"
      String.starts_with?(func_str, "delete_") -> ":ok | {:error, term()}"
      String.starts_with?(func_str, "validate_") -> ":ok | {:error, term()}"
      String.starts_with?(func_str, "start_") -> "{:ok, pid()} | {:error, term()}"
      String.starts_with?(func_str, "stop_") -> ":ok"
      func_str == "new" -> "t()"

      # Default
      true -> "term()"
    end
  end

  defp get_indent(line) do
    case Regex.run(~r/^(\s*)/, line) do
      [_, indent] -> indent
      _ -> "  "
    end
  end

  defp get_all_apps do
    Path.wildcard("apps/*")
    |> Enum.map(&Path.basename/1)
    |> Enum.filter(fn app ->
      File.dir?(Path.join(["apps", app, "lib"]))
    end)
    |> Enum.sort()
  end

  defp display_summary(stats, opts) do
    Mix.shell().info("")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("📊 TYPESPEC GENERATION SUMMARY")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")
    Mix.shell().info("Files processed:     #{stats.files}")
    Mix.shell().info("Functions analyzed:  #{stats.functions}")
    Mix.shell().info("Typespecs added:     #{stats.specs_added}")

    if opts[:dry_run] do
      Mix.shell().info("")
      Mix.shell().info("🔍 DRY RUN - No files were modified")
    end

    Mix.shell().info("")
    Mix.shell().info("✅ Complete!")
    Mix.shell().info("")
  end
end
