defmodule Credo.Check.Regression.HeexCssCustomProperties do
  @moduledoc """
  Detects CSS custom properties (CSS variables) in Phoenix.HTML.raw/1 heredocs that cause HEEX parser errors.

  ## Rationale

  HEEX parser cannot handle CSS custom properties like `--primary-color: #3b82f6;` inside
  Phoenix.HTML.raw/1 heredocs. This was encountered during release dashboard development
  where CSS examples caused compilation failures.

  ## Problem Pattern

  The HEEX parser tries to interpret `--variable` as HTML attributes, causing parser errors:

      Phoenix.HTML.raw(~s'''
      <style>
        :root {
          --primary-color: #3b82f6;  <!-- Parser error here -->
        }
      </style>
      ''')

  ## Safe Alternatives

      # Bad - CSS custom properties in Phoenix.HTML.raw
      def render_css_example do
        Phoenix.HTML.raw(~s'''
        <style>
          :root { --primary-color: #3b82f6; }
        </style>
        ''')
      end

      # Good - Move to assigns or external files
      def render(assigns) do
        ~H'''
        <style>
          :root { --primary-color: <%= @primary_color %>; }
        </style>
        '''
      end

      # Good - Use data attributes or CSS classes instead
      def render(assigns) do
        ~H'''
        <div class="bg-blue-500" style="background-color: #3b82f6;">
        </div>
        '''
      end

  ## Detection Strategy

  Scans for Phoenix.HTML.raw/1 calls containing CSS custom property patterns (--variable-name).

  ## Authority

  Based on session insights from 2026-02-22 release dashboard HEEX parser debugging.
  Prevents compilation failures in LiveView components.

  ## Configuration

      {Credo.Check.Regression.HeexCssCustomProperties, []}
  """

  @explanation [check: @moduledoc]
  @default_params [
    exclude_paths: ["test/", "config/", "garden/", "deps/", "_build/"]
  ]

  use Credo.Check,
    base_priority: :high,
    # This causes compilation errors
    category: :error,
    tags: [:regression, :prismatic, :heex, :css, :parser]

  alias Credo.Check.Params

  # CSS custom property pattern: --variable-name followed by :
  @css_custom_property_regex ~r/--[a-zA-Z][a-zA-Z0-9-]*\s*:/

  @doc false
  @impl true
  def run(%SourceFile{} = source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)
    exclude_paths = Params.get(params, :exclude_paths, @default_params)

    if should_check?(source_file.filename, exclude_paths) do
      Credo.Code.prewalk(source_file, &traverse(&1, &2, issue_meta))
    else
      []
    end
  end

  defp should_check?(filename, exclude_paths) do
    # Only check LiveView files and components
    is_liveview_file =
      String.ends_with?(filename, [".ex", ".exs"]) and
        (String.contains?(filename, "_live.ex") or
           String.contains?(filename, "_component.ex") or
           String.contains?(filename, "/live/") or
           String.contains?(filename, "/components/"))

    is_excluded = Enum.any?(exclude_paths, &String.contains?(filename, &1))
    is_credo_file = String.contains?(filename, "prismatic_credo/")

    is_liveview_file and not is_excluded and not is_credo_file
  end

  # Match Phoenix.HTML.raw/1 calls
  defp traverse(
         {{:., _meta1, [{:__aliases__, _meta2, [:Phoenix, :HTML]}, :raw]}, meta3, [content]} = ast,
         issues,
         issue_meta
       ) do
    css_violations = find_css_custom_properties(content)

    if css_violations != [] do
      {ast, [issue_for(issue_meta, Keyword.get(meta3, :line), css_violations) | issues]}
    else
      {ast, issues}
    end
  end

  # Match HTML.raw/1 calls (if imported)
  defp traverse(
         {{:., _meta1, [{:__aliases__, _meta2, [:HTML]}, :raw]}, meta3, [content]} = ast,
         issues,
         issue_meta
       ) do
    css_violations = find_css_custom_properties(content)

    if css_violations != [] do
      {ast, [issue_for(issue_meta, Keyword.get(meta3, :line), css_violations) | issues]}
    else
      {ast, issues}
    end
  end

  # Match raw/1 calls (if imported directly)
  defp traverse({:raw, meta, [content]} = ast, issues, issue_meta) do
    css_violations = find_css_custom_properties(content)

    if css_violations != [] do
      {ast, [issue_for(issue_meta, Keyword.get(meta, :line), css_violations) | issues]}
    else
      {ast, issues}
    end
  end

  defp traverse(ast, issues, _issue_meta) do
    {ast, issues}
  end

  defp find_css_custom_properties(content) when is_binary(content) do
    case Regex.scan(@css_custom_property_regex, content, capture: :all) do
      [] -> []
      matches -> matches |> List.flatten() |> Enum.uniq()
    end
  end

  defp find_css_custom_properties(_content) do
    # Handle non-binary content (interpolated strings, etc.)
    []
  end

  defp issue_for(issue_meta, line_no, css_violations) do
    css_vars = css_violations |> Enum.take(3) |> Enum.join(", ")

    message =
      "CSS custom properties detected in Phoenix.HTML.raw/1: #{css_vars}. " <>
        "HEEX parser cannot handle CSS variables in raw HTML. Move to assigns or use regular CSS properties."

    format_issue(
      issue_meta,
      message: message,
      trigger: "Phoenix.HTML.raw",
      line_no: line_no
    )
  end
end
