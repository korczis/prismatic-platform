#!/usr/bin/env elixir

<<<<<<< HEAD
# Systematic Typespec Addition Script
# This script analyzes Elixir files and adds missing typespecs for public functions

defmodule TypespecAdder do
  @moduledoc """
  Automatically adds typespecs to Elixir modules.

  This script:
  1. Parses Elixir source files
  2. Identifies public functions without @spec annotations
  3. Generates appropriate typespecs based on function signatures
  4. Adds the typespecs to the source file
  """

  def process_file(file_path) do
    IO.puts("Processing: #{file_path}")

    content = File.read!(file_path)

    # Check if file already has typespecs
    if has_typespecs?(content) do
      IO.puts("  ✓ Already has typespecs")
      {:ok, :skipped}
    else
      # Analyze and add typespecs
      case add_typespecs(content) do
        {:ok, new_content} ->
          File.write!(file_path, new_content)
          IO.puts("  ✓ Added typespecs")
          {:ok, :updated}

        {:error, reason} ->
          IO.puts("  ✗ Error: #{inspect(reason)}")
          {:error, reason}
      end
    end
  end

  def has_typespecs?(content) do
    String.contains?(content, "@spec ")
  end

  def add_typespecs(content) do
    # Parse the module and extract function definitions
    lines = String.split(content, "\n")

    # Find all public function definitions (def, not defp)
    functions = extract_public_functions(lines)

    if Enum.empty?(functions) do
      {:ok, content}
    else
      # Generate typespecs for functions
      new_content = insert_typespecs(content, functions)
      {:ok, new_content}
    end
  end

  def extract_public_functions(lines) do
    lines
    |> Enum.with_index()
    |> Enum.filter(fn {line, _idx} ->
      String.match?(line, ~r/^\s+def\s+\w+/)
    end)
    |> Enum.map(fn {line, idx} ->
      %{
        line: line,
        index: idx,
        function_name: extract_function_name(line),
        arity: extract_arity(line)
      }
    end)
  end

  def extract_function_name(line) do
    case Regex.run(~r/def\s+(\w+)/, line) do
      [_, name] -> name
      _ -> nil
    end
  end

  def extract_arity(line) do
    # Count parameters between ( and )
    case Regex.run(~r/def\s+\w+\((.*?)\)/, line) do
      [_, params] ->
        if String.trim(params) == "" do
          0
        else
          params
          |> String.split(",")
          |> length()
        end
      _ ->
        0
    end
  end

  def insert_typespecs(content, functions) do
    lines = String.split(content, "\n")

    # Insert @spec before each function
    new_lines = Enum.reduce(Enum.reverse(functions), lines, fn func, acc ->
      insert_spec_at_line(acc, func)
    end)

    Enum.join(new_lines, "\n")
  end

  def insert_spec_at_line(lines, func) do
    spec_line = generate_spec(func)
    List.insert_at(lines, func.index, spec_line)
  end

  def generate_spec(%{function_name: name, arity: arity}) do
    # Generate a generic typespec
    params = if arity == 0 do
      ""
    else
      Enum.map(1..arity, fn _ -> "term()" end)
      |> Enum.join(", ")
    end

    "  @spec #{name}(#{params}) :: term()"
  end
end

# Main execution
case System.argv() do
  [file_path] ->
    TypespecAdder.process_file(file_path)

  [] ->
    IO.puts("Usage: ./add_typespecs.exs <file_path>")
    IO.puts("   or: find apps -name \"*.ex\" | xargs -I {} ./add_typespecs.exs {}")

  _ ->
    IO.puts("Error: Too many arguments")
end
=======
# Automated Typespec Generation Script
# Adds @spec declarations to all public functions missing them

defmodule TypespecAdder do
  @moduledoc """
  Automatically generates and adds @spec declarations to Elixir files.

  This script analyzes function signatures and generates appropriate typespecs
  based on:
  - Function arity
  - Parameter patterns
  - Guard clauses
  - Common return patterns
  - Existing type definitions in the module
  """

  defstruct [
    :file_path,
    :content,
    :lines,
    :module_types,
    :functions_without_specs,
    :modified_lines
  ]

  @type t :: %__MODULE__{
    file_path: String.t(),
    content: String.t(),
    lines: [String.t()],
    module_types: map(),
    functions_without_specs: [map()],
    modified_lines: [String.t()]
  }

  @doc """
  Main entry point - processes a single file or directory.
  """
  @spec run([String.t()]) :: :ok
  def run([]) do
    IO.puts """
    Usage: ./scripts/add_typespecs.exs <path>

    Examples:
      ./scripts/add_typespecs.exs apps/prismatic_storage_core/lib/
      ./scripts/add_typespecs.exs apps/prismatic_storage_ets/lib/prismatic_storage_ets.ex
    """
  end

  def run([path | _rest]) do
    cond do
      File.dir?(path) ->
        process_directory(path)
      File.regular?(path) and String.ends_with?(path, ".ex") ->
        process_file(path)
      true ->
        IO.puts "Error: Path must be a directory or .ex file"
        System.halt(1)
    end
  end

  @spec process_directory(String.t()) :: :ok
  defp process_directory(dir_path) do
    IO.puts "Processing directory: #{dir_path}"

    Path.wildcard(Path.join(dir_path, "**/*.ex"))
    |> Enum.filter(&(not String.contains?(&1, "/test/")))
    |> Enum.each(&process_file/1)

    :ok
  end

  @spec process_file(String.t()) :: :ok
  defp process_file(file_path) do
    IO.puts "\n📝 Processing: #{file_path}"

    state = %__MODULE__{
      file_path: file_path,
      content: File.read!(file_path),
      lines: [],
      module_types: %{},
      functions_without_specs: [],
      modified_lines: []
    }

    state = %{state | lines: String.split(state.content, "\n")}

    # Step 1: Extract existing type definitions
    state = extract_module_types(state)

    # Step 2: Find functions without specs
    state = find_functions_without_specs(state)

    if Enum.empty?(state.functions_without_specs) do
      IO.puts "   ✅ All public functions have typespecs"
      :ok
    else
      IO.puts "   Found #{length(state.functions_without_specs)} functions without @spec"

      # Step 3: Generate and insert typespecs
      state = generate_and_insert_typespecs(state)

      # Step 4: Write modified content
      write_modified_file(state)

      IO.puts "   ✅ Added #{length(state.functions_without_specs)} typespecs"
    end

    :ok
  end

  @spec extract_module_types(%__MODULE__{}) :: %__MODULE__{}
  defp extract_module_types(state) do
    types =
      state.lines
      |> Enum.with_index(1)
      |> Enum.reduce(%{}, fn {line, _line_num}, acc ->
        case Regex.run(~r/^\s*@type\s+(\w+).*::\s*(.+)$/, line) do
          [_, type_name, type_def] ->
            Map.put(acc, type_name, String.trim(type_def))
          _ ->
            acc
        end
      end)

    %{state | module_types: types}
  end

  @spec find_functions_without_specs(%__MODULE__{}) :: %__MODULE__{}
  defp find_functions_without_specs(state) do
    functions =
      state.lines
      |> Enum.with_index(1)
      |> Enum.reduce([], fn {line, line_num}, acc ->
        # Check if this is a public function definition
        case Regex.run(~r/^\s*def\s+(\w+)(\(.*)$/, line) do
          [_, func_name, params_part] ->
            # Check if previous line has @spec for this function
            prev_line = Enum.at(state.lines, line_num - 2, "")
            has_spec = Regex.match?(~r/@spec\s+#{func_name}/, prev_line)

            if not has_spec and not ignore_function?(func_name) do
              [%{
                name: func_name,
                line_num: line_num,
                params: extract_params(params_part),
                full_line: line
              } | acc]
            else
              acc
            end
          _ ->
            acc
        end
      end)
      |> Enum.reverse()

    %{state | functions_without_specs: functions}
  end

  @spec ignore_function?(String.t()) :: boolean()
  defp ignore_function?(func_name) do
    # GenServer and other framework callbacks
    func_name in [
      "init", "handle_call", "handle_cast", "handle_info",
      "terminate", "code_change", "handle_continue",
      "start_link", "start", "child_spec"
    ] or String.starts_with?(func_name, "__")
  end

  @spec extract_params(String.t()) :: [String.t()]
  defp extract_params(params_part) do
    params_part
    |> String.replace(~r/\s+when\s+.*/, "")  # Remove guards
    |> String.replace("(", "")
    |> String.replace(")", "")
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
  end

  @spec generate_and_insert_typespecs(%__MODULE__{}) :: %__MODULE__{}
  defp generate_and_insert_typespecs(state) do
    modified_lines =
      state.lines
      |> Enum.with_index(1)
      |> Enum.flat_map(fn {line, line_num} ->
        # Check if we need to insert a typespec before this line
        function_info = Enum.find(state.functions_without_specs, &(&1.line_num == line_num))

        if function_info do
          # Generate typespec for this function
          typespec = generate_typespec(function_info, state)
          indent = get_indent(line)
          [indent <> typespec, line]
        else
          [line]
        end
      end)

    %{state | modified_lines: modified_lines}
  end

  @spec generate_typespec(map(), %__MODULE__{}) :: String.t()
  defp generate_typespec(func_info, _state) do
    param_count = length(func_info.params)

    # Generate parameter types
    param_types =
      func_info.params
      |> Enum.map(&infer_param_type/1)
      |> Enum.join(", ")

    # Generate return type based on common patterns
    return_type = infer_return_type(func_info.name)

    if param_count == 0 do
      "@spec #{func_info.name}() :: #{return_type}"
    else
      "@spec #{func_info.name}(#{param_types}) :: #{return_type}"
    end
  end

  @spec infer_param_type(String.t()) :: String.t()
  defp infer_param_type(param) do
    cond do
      # Check for pattern matches that indicate types
      param =~ ~r/%\{/ -> "map()"
      param =~ ~r/%\w+\{/ -> "struct()"
      param =~ ~r/^\[/ -> "list()"
      param =~ ~r/^"/ -> "String.t()"
      param =~ ~r/^:/ -> "atom()"
      param =~ ~r/^\d/ -> "integer()"
      param =~ ~r/opts$|options$/ -> "keyword()"
      param =~ ~r/config/ -> "map() | keyword()"
      param =~ ~r/pid/ -> "pid()"
      param =~ ~r/timeout/ -> "timeout()"
      param =~ ~r/_id$/ -> "String.t() | integer()"
      true -> "term()"  # Generic fallback
    end
  end

  @spec infer_return_type(String.t()) :: String.t()
  defp infer_return_type(func_name) do
    cond do
      # Boolean predicates
      func_name =~ ~r/^is_|^has_|^can_/ -> "boolean()"
      func_name =~ ~r/\?$/ -> "boolean()"

      # Common patterns
      func_name =~ ~r/^get_/ -> "{:ok, term()} | {:error, term()}"
      func_name =~ ~r/^fetch_/ -> "{:ok, term()} | {:error, term()}"
      func_name =~ ~r/^find_/ -> "term() | nil"
      func_name =~ ~r/^list_|^all_/ -> "list()"
      func_name =~ ~r/^count_/ -> "non_neg_integer()"
      func_name =~ ~r/^create_|^insert_/ -> "{:ok, term()} | {:error, term()}"
      func_name =~ ~r/^update_/ -> "{:ok, term()} | {:error, term()}"
      func_name =~ ~r/^delete_/ -> ":ok | {:error, term()}"
      func_name =~ ~r/^validate_/ -> ":ok | {:error, term()}"
      func_name =~ ~r/^start_/ -> "{:ok, pid()} | {:error, term()}"
      func_name =~ ~r/^stop_/ -> ":ok"
      func_name =~ ~r/^new$/ -> "t()"

      # Default
      true -> "term()"
    end
  end

  @spec get_indent(String.t()) :: String.t()
  defp get_indent(line) do
    case Regex.run(~r/^(\s*)/, line) do
      [_, indent] -> indent
      _ -> "  "
    end
  end

  @spec write_modified_file(%__MODULE__{}) :: :ok
  defp write_modified_file(state) do
    new_content = Enum.join(state.modified_lines, "\n")
    File.write!(state.file_path, new_content)
    :ok
  end
end

# Run the script
TypespecAdder.run(System.argv())
>>>>>>> gh/claude/add-typespec-every-017U7fUbbPXA4LRT2pqKEDnP
