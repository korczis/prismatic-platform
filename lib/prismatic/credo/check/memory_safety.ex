defmodule Prismatic.Credo.Check.MemorySafety do
  @moduledoc """
  Custom Credo check to enforce memory safety restrictions.

  Detects and reports String.to_atom/1 usage that could cause atom table overflow.

  ## What it checks

  This check will report String.to_atom/1 violations that could exhaust
  the VM's atom table, leading to crashes and memory exhaustion.

  ## Why it matters

  In Elixir/OTP applications:
  - Atoms are never garbage collected
  - The atom table has a fixed size limit (~1M atoms by default)
  - String.to_atom/1 can create unlimited atoms from user input
  - Atom table exhaustion crashes the entire VM

  ## Allowed locations

  - config/ files (for configuration parsing)
  - test/support/ directories (for test helpers)
  - priv/repo/migrations/ (for database migrations)
  - Mix tasks (build-time atom creation)

  ## Recommended replacements

  - Use String.to_existing_atom/1 with explicit whitelist validation
  - Use map-based lookup instead of dynamic atoms
  - Predefine atoms at compile time
  - Use string keys instead of atom keys for dynamic data

  ## Configuration

      {Prismatic.Credo.Check.MemorySafety, [
        priority: :high,
        exclude_paths: ["config/", "test/support/", "priv/repo/migrations/", "lib/mix/"],
        whitelist_modules: [],
        max_violations: 0
      ]}

  ## Examples

  ### Problematic patterns

      # User input directly to atom (DANGEROUS)
      String.to_atom(user_input)

      # Dynamic module/function atoms (RISKY)
      String.to_atom("\#{prefix}_\#{suffix}")

  ### Safe alternatives

      # Use existing atoms with validation
      case user_input do
        "valid_value" -> :valid_value
        "other_valid" -> :other_valid
        _ -> {:error, :invalid_input}
      end

      # Use maps instead of atoms
      %{"#{prefix}_#{suffix}" => value}

      # Predefine atoms at compile time
      @valid_atoms [:option_a, :option_b, :option_c]
  """

  use Credo.Check,
    category: :warning,
    base_priority: :high,
    explanations: [
      check: """
      String.to_atom/1 calls should be avoided in production code as they
      can exhaust the VM's atom table, leading to crashes.

      Problematic patterns:

      - String.to_atom(user_input)
      - String.to_atom("#{dynamic}_atom")
      - Module names: String.to_atom("Elixir.#{module_name}")

      Preferred alternatives:

      - String.to_existing_atom/1 with validation
      - Map-based lookups with string keys
      - Compile-time atom definition
      - Explicit pattern matching on known atoms
      """
    ]

  alias Credo.Check.Params

  @default_params [
    priority: :high,
    exclude_paths: [
      "config/",
      "test/support/",
      "priv/repo/migrations/",
      "lib/mix/tasks/",
      "lib/mix/tasks.ex",
      # Exclude deps/ directories (third-party code)
      "/deps/",
      "deps/",
      # Exclude test helpers and fixtures
      "_build/",
      "test/"
    ],
    whitelist_modules: [
      # Modules where String.to_atom might be acceptable
      "Phoenix.Socket.Transport",
      "Ecto.Migration",
      "Mix.Task"
    ],
    max_violations: 0
  ]

  @impl Credo.Check
  def run(%SourceFile{filename: filename} = source_file, params \\ []) do
    params = Params.merge(@default_params, params)

    if should_check_file?(filename, params) do
      source_file
      |> Credo.Code.prewalk(&traverse(&1, &2, params, source_file))
    else
      []
    end
  end

  defp should_check_file?(filename, params) do
    exclude_paths = Params.get(params, :exclude_paths, [])

    not Enum.any?(exclude_paths, fn exclude_path ->
      String.contains?(filename, exclude_path)
    end)
  end

  defp traverse(
         {{:., _, [{:__aliases__, _, [:String]}, :to_atom]}, meta, _args} = ast,
         issues,
         params,
         source_file
       ) do
    {ast, add_issue(issues, meta, "String.to_atom", params, source_file)}
  end

  # Handle qualified calls like Elixir.String.to_atom
  defp traverse(
         {{:., _, [{:__aliases__, _, [:Elixir, :String]}, :to_atom]}, meta, _args} = ast,
         issues,
         params,
         source_file
       ) do
    {ast, add_issue(issues, meta, "String.to_atom", params, source_file)}
  end

  # Handle unqualified calls (if String is imported)
  defp traverse(
         {:to_atom, meta, [_arg]} = ast,
         issues,
         params,
         source_file
       ) when is_list(meta) do
    # Only flag if it's likely a String.to_atom call
    if context_suggests_string_to_atom?(ast) do
      {ast, add_issue(issues, meta, "to_atom (likely String.to_atom)", params, source_file)}
    else
      {ast, issues}
    end
  end

  defp traverse(ast, issues, _params, _source_file) do
    {ast, issues}
  end

  # Heuristic to detect unqualified to_atom calls that are likely String.to_atom
  defp context_suggests_string_to_atom?({:to_atom, _meta, [arg]}) do
    case arg do
      # String literal
      {_, _, binary} when is_binary(binary) -> true
      # Variable (could be string)
      {variable, _, atom} when is_atom(variable) and is_atom(atom) -> true
      # String interpolation
      {:<<>>, _, _} -> true
      # Function call that returns string
      {{:., _, _}, _, _} -> true
      _ -> false
    end
  end

  defp context_suggests_string_to_atom?(_), do: false

  defp add_issue(issues, meta, pattern, params, source_file) do
    line_no = meta[:line] || 0

    issue = %Issue{
      check: __MODULE__,
      category: :warning,
      filename: source_file.filename,
      line_no: line_no,
      priority: Params.get(params, :priority, :high),
      message: message_for(pattern),
      trigger: pattern,
      scope: nil
    }

    [issue | issues]
  end

  defp message_for("String.to_atom") do
    "String.to_atom/1 can exhaust the atom table. Use String.to_existing_atom/1 with validation instead."
  end

  defp message_for("to_atom (likely String.to_atom)") do
    "to_atom/1 call detected (likely String.to_atom). Use String.to_existing_atom/1 with validation instead."
  end

  @doc false
  def format_issue(%Issue{trigger: trigger, line_no: line_no}, %SourceFile{} = _source_file) do
    "#{trigger} on line #{line_no}"
  end

  @doc """
  Returns suggested fixes for String.to_atom violations.
  """
  def suggest_fix("String.to_atom") do
    """
    Replace String.to_atom/1 with safe alternatives:

    1. Use String.to_existing_atom/1 with validation:
       case String.to_existing_atom(input) do
         atom when atom in @allowed_atoms -> atom
         _ -> {:error, :invalid_atom}
       rescue
         ArgumentError -> {:error, :invalid_atom}
       end

    2. Use map-based lookup:
       @atom_mapping %{"option_a" => :option_a, "option_b" => :option_b}
       Map.get(@atom_mapping, input, {:error, :invalid})

    3. Use pattern matching:
       case input do
         "valid_option" -> :valid_option
         "other_option" -> :other_option
         _ -> {:error, :invalid}
       end
    """
  end
end
