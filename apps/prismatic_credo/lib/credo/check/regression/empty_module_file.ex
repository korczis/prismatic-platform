defmodule Credo.Check.Regression.EmptyModuleFile do
  @moduledoc """
  Detects empty or near-empty Elixir source files that contain no module definition.

  ## Rationale

  Empty `.ex` or `.exs` files in `lib/` indicate incomplete file creation,
  failed merge resolution, or abandoned scaffolding. Every Elixir source file
  in `lib/` must contain at least one `defmodule` definition.

  The NO MERCY doctrine requires zero stubs, zero placeholders, and zero
  incomplete implementations.

  ## Historical Context

  - 2026-02-22: `developer_portal_live.ex` was a 0-byte empty file after
    a failed rebase conflict resolution, causing confusion and requiring
    manual cleanup.

  ## Example

      # Bad - empty file or file without module
      # (file is 0 bytes or contains only comments/whitespace)

      # Good - file contains actual module definition
      defmodule MyApp.MyModule do
        @moduledoc "Proper module implementation"

        def my_function, do: :ok
      end

  ## Configuration

      {Credo.Check.Regression.EmptyModuleFile, []}
  """

  @explanation [check: @moduledoc]
  @default_params [
    min_lines: 3,
    exclude_paths: ["test/", "config/", "garden/", "priv/"]
  ]

  use Credo.Check, category: :warning, base_priority: :high

  alias Credo.Check.Params
  alias Credo.SourceFile

  @doc false
  @impl true
  def run(%SourceFile{} = source_file, params) do
    issue_meta = IssueMeta.for(source_file, params)
    min_lines = Params.get(params, :min_lines, @default_params)
    exclude_paths = Params.get(params, :exclude_paths, @default_params)

    if should_check?(source_file.filename, exclude_paths) do
      check_file(source_file, min_lines, issue_meta)
    else
      []
    end
  end

  defp should_check?(filename, exclude_paths) do
    is_lib_file = String.contains?(filename, "/lib/") or String.starts_with?(filename, "lib/")
    is_ex_file = String.ends_with?(filename, ".ex")
    is_excluded = Enum.any?(exclude_paths, &String.contains?(filename, &1))

    # Exclude credo check files and quality tooling
    is_quality_tool =
      String.contains?(filename, "mix/tasks/quality/") or
        String.contains?(filename, "prismatic_credo/")

    is_lib_file and is_ex_file and not is_excluded and not is_quality_tool
  end

  defp check_file(source_file, min_lines, issue_meta) do
    lines = SourceFile.lines(source_file)
    non_empty_lines = Enum.reject(lines, fn {_no, text} -> String.trim(text) == "" end)

    cond do
      # Completely empty file
      length(lines) == 0 ->
        [
          format_issue(
            issue_meta,
            message: "Empty source file detected (0 bytes). Remove or implement the module.",
            trigger: "empty_file",
            line_no: 1
          )
        ]

      # File has fewer than min_lines of non-empty content
      length(non_empty_lines) < min_lines ->
        has_defmodule =
          Enum.any?(lines, fn {_no, text} ->
            String.contains?(text, "defmodule ")
          end)

        if has_defmodule do
          []
        else
          [
            format_issue(
              issue_meta,
              message:
                "Source file has #{length(non_empty_lines)} non-empty lines and no module definition. Remove or implement.",
              trigger: "near_empty_file",
              line_no: 1
            )
          ]
        end

      # File exists but has no defmodule
      true ->
        has_defmodule =
          Enum.any?(lines, fn {_no, text} ->
            String.contains?(text, "defmodule ")
          end)

        if has_defmodule do
          []
        else
          # Only flag if the file is suspiciously small (< 10 non-empty lines)
          # Larger files without defmodule might be legitimate (e.g., protocol implementations, scripts)
          if length(non_empty_lines) < 10 do
            [
              format_issue(
                issue_meta,
                message:
                  "Source file has no `defmodule` definition. Every lib/ .ex file should define a module.",
                trigger: "no_defmodule",
                line_no: 1
              )
            ]
          else
            []
          end
        end
    end
  end
end
