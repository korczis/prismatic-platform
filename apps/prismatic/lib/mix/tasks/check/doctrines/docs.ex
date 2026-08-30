# TACH:EXEMPT - Enforcement infrastructure
# DOCS:NO_DOCTEST_OK - Enforcement module
defmodule Mix.Tasks.Check.Doctrines.Docs do
  @moduledoc """
  DOCS (Documentation Omnipresent Comprehensive Standard) doctrine enforcement.

  Validates: @moduledoc present, @doc on public functions, @spec on public functions,
  iex> doctests on public functions (AST-aware via DoctestAnalyzer).
  """

  alias Mix.Tasks.Check.Doctrines.{DoctestAnalyzer, Helpers}

  @spec check([String.t()], keyword()) :: Helpers.check_result()
  def check(files, opts) do
    files
    |> Helpers.lib_files_only()
    |> Enum.flat_map(&check_file(&1, opts))
    |> Helpers.to_result()
  end

  defp check_file(file, opts) do
    content = Helpers.read_file(file)

    if Helpers.exempt?(content, file, :docs) or Helpers.comment_only_changes?(file, opts) do
      []
    else
      List.flatten([
        check_moduledoc(file, content),
        check_doc_on_public(file, content),
        check_spec_on_public(file, content),
        check_doctest_on_public(file, content)
      ])
    end
  end

  defp check_moduledoc(file, content) do
    if Regex.match?(~r/defmodule\s/, content) and
         not Regex.match?(~r/@moduledoc\s/, content) do
      [Helpers.violation(file, "MISSING_MODULEDOC", "Module missing @moduledoc.", :docs)]
    else
      []
    end
  end

  defp check_doc_on_public(file, content) do
    if Helpers.has_marker?(content, "# DOCS:NO_DOC_OK"), do: [], else: do_check_doc(file, content)
  end

  defp do_check_doc(file, content) do
    lines = String.split(content, "\n")

    lines
    |> Enum.with_index(1)
    |> Enum.flat_map(fn {line, idx} ->
      if Regex.match?(~r/^\s+def\s+[a-z]/, line) and
           not Regex.match?(~r/^\s+defp\s/, line) and
           not Regex.match?(~r/^\s+defmacrop\s/, line) do
        preceding =
          lines
          |> Enum.slice(max(idx - 4, 0), 3)
          |> Enum.join("\n")

        if Regex.match?(~r/@doc/, preceding) do
          []
        else
          [Helpers.violation(file, "MISSING_DOC", "Public function missing @doc.", :docs, idx)]
        end
      else
        []
      end
    end)
  end

  defp check_spec_on_public(file, content) do
    if Helpers.has_marker?(content, "# DOCS:NO_SPEC_OK"),
      do: [],
      else: do_check_spec(file, content)
  end

  defp do_check_spec(file, content) do
    lines = String.split(content, "\n")

    lines
    |> Enum.with_index(1)
    |> Enum.flat_map(fn {line, idx} ->
      if Regex.match?(~r/^\s+def\s+[a-z]/, line) and
           not Regex.match?(~r/^\s+defp\s/, line) do
        case Regex.run(~r/def\s+([a-z_][a-z0-9_?!]*)/, line) do
          [_, func_name] ->
            if Regex.match?(~r/@spec\s+#{Regex.escape(func_name)}/, content) do
              []
            else
              [
                Helpers.violation(
                  file,
                  "MISSING_SPEC",
                  "Public function '#{func_name}' missing @spec.",
                  :docs,
                  idx
                )
              ]
            end

          _ ->
            []
        end
      else
        []
      end
    end)
  end

  defp check_doctest_on_public(file, content) do
    if Helpers.has_marker?(content, "# DOCS:NO_DOCTEST_OK") do
      []
    else
      DoctestAnalyzer.analyze(content)
      |> Enum.reject(& &1.is_callback)
      |> Enum.reject(& &1.is_delegate)
      |> Enum.reject(& &1.doc_is_false)
      |> Enum.reject(&(not &1.has_doc))
      |> Enum.reject(& &1.has_doctest)
      |> Enum.map(fn func ->
        Helpers.violation(
          file,
          "MISSING_DOCTEST",
          "Public function '#{func.name}/#{func.arity}' has @doc but no iex> doctest.",
          :docs,
          func.line
        )
      end)
    end
  end
end
