defmodule PrismaticWeb.EscriptTestHelper do
  @moduledoc """
  Helper module for testing escript executable files.

  Provides utilities to:
  - Validate escript file existence and permissions
  - Parse escript shebang and module structure
  - Extract main/1 function and CLI argument handling
  - Verify escript can be executed
  - Check for proper error handling and exit codes
  """

  @doc """
  Parses an escript file and extracts metadata.
  """
  def parse_escript(path) do
    case File.read(path) do
      {:ok, content} ->
        %{
          path: path,
          exists: true,
          executable: File.stat!(path).mode |> is_executable?(),
          content: content,
          has_shebang: has_shebang?(content),
          main_module: extract_main_module(content),
          has_main_function: has_main_function?(content),
          cli_args: extract_cli_args(content),
          valid: validate_structure(content)
        }

      {:error, _} ->
        %{path: path, exists: false, valid: false}
    end
  end

  @doc """
  Checks if a file has executable permissions.
  """
  def is_executable?(mode) do
    # Check if owner, group, or others have execute permission
    (mode &&& 0o111) != 0
  end

  @doc """
  Checks if escript has proper shebang line.
  """
  def has_shebang?(content) do
    String.starts_with?(content, "#!/") or
      String.contains?(content, "#!/usr/bin/env elixir") or
      String.contains?(content, "#!/usr/bin/env escript")
  end

  @doc """
  Extracts the main module name from escript.
  """
  def extract_main_module(content) do
    case Regex.run(~r/defmodule\s+([A-Z][A-Za-z0-9.]*)\s+do/, content) do
      [_, module_name] -> module_name
      _ -> nil
    end
  end

  @doc """
  Checks if escript has a main/1 function.
  """
  def has_main_function?(content) do
    Regex.match?(~r/def\s+main\(/, content) or
      Regex.match?(~r/def\s+main\s*\(\s*args/, content)
  end

  @doc """
  Extracts CLI argument definitions from escript.
  """
  def extract_cli_args(content) do
    # Look for OptionParser definitions
    case Regex.run(~r/OptionParser\.parse.*?switches:\s*\[(.*?)\]/s, content) do
      [_, switches_str] ->
        switches_str
        |> String.split(",")
        |> Enum.map(&String.trim/1)
        |> Enum.filter(&(&1 != ""))

      _ ->
        []
    end
  end

  @doc """
  Validates basic escript structure.
  """
  def validate_structure(content) do
    has_shebang = has_shebang?(content)
    has_module = String.contains?(content, "defmodule")
    has_main = has_main_function?(content)

    has_shebang and has_module and has_main
  end

  @doc """
  Checks if escript imports required modules.
  """
  def has_required_imports?(content) do
    # Common imports for escripts
    required_imports = [
      "IO",
      "File",
      "System"
    ]

    Enum.any?(required_imports, fn mod ->
      Regex.match?(~r/#{mod}\./, content)
    end)
  end

  @doc """
  Extracts documentation from escript @moduledoc.
  """
  def extract_moduledoc(content) do
    case Regex.run(~r/@moduledoc\s+"""(.*?)"""/s, content) do
      [_, doc] -> String.trim(doc)
      _ -> nil
    end
  end

  @doc """
  Checks if escript has proper error handling.
  """
  def has_error_handling?(content) do
    # Look for common error handling patterns
    Regex.match?(~r/System\.halt/, content) or
      Regex.match?(~r/{:error,/, content) or
      Regex.match?(~r/rescue/, content) or
      Regex.match?(~r/try\s+do/, content)
  end

  @doc """
  Validates that an escript file exists and has minimum required structure.
  """
  def validate_escript_file(path) do
    escript = parse_escript(path)

    cond do
      not escript.exists ->
        {:error, :not_found}

      not escript.valid ->
        {:error, :invalid_structure}

      true ->
        {:ok, escript}
    end
  end

  @doc """
  Attempts to execute an escript with given arguments (for testing).
  Runs in isolated environment with timeout.
  """
  def execute_escript(path, args \\ [], opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 5000)

    case System.cmd("elixir", [path | args], stderr_to_stdout: true, timeout: timeout) do
      {output, 0} ->
        {:ok, output}

      {output, exit_code} ->
        {:error, {exit_code, output}}
    end
  rescue
    e -> {:error, {:exception, e}}
  end

  @doc """
  Checks if escript has usage/help documentation.
  """
  def has_usage_docs?(content) do
    Regex.match?(~r/usage|help|--help|-h/i, content) or
      Regex.match?(~r/@doc\s+""".*?[Uu]sage/s, content)
  end

  @doc """
  Extracts all function definitions from escript.
  """
  def extract_functions(content) do
    ~r/def\s+([a-z_][a-z0-9_]*)/
    |> Regex.scan(content, capture: :all_but_first)
    |> Enum.map(&List.first/1)
    |> Enum.uniq()
  end
end
