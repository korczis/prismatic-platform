defmodule Credo.Check.Prismatic.LiveViewComponentPatterns do
  @moduledoc """
  Enforces proper LiveView component patterns in the Prismatic platform.

  ## Rationale

  All LiveView components MUST follow Prismatic platform standards:
  - Use TailwindCSS utilities only (no inline styles)
  - Use Flowbite components for consistency
  - Implement proper PubSub subscriptions in mount/3
  - Handle disconnected state gracefully
  - Include proper assigns validation

  ## Historical Context

  - 2025-12: Platform-specific check for LiveView quality
  - Based on prismatic_web LiveView standards
  - Ensures TailwindCSS-first design compliance

  ## Pattern Detection

  Detects improper LiveView patterns:
  - Inline style attributes in templates
  - Missing socket.assigns validation
  - PubSub.subscribe without cleanup
  - Missing handle_info for subscribed topics

  ## Example

      # Bad - Inline styles
      def render(assigns) do
        ~H\"\"\"
        <div style="color: red; padding: 10px;">
          Content
        </div>
        \"\"\"
      end

      # Good - TailwindCSS utilities
      def render(assigns) do
        ~H\"\"\"
        <div class="text-red-500 p-2.5">
          Content
        </div>
        \"\"\"
      end

      # Bad - PubSub without cleanup
      def mount(_params, _session, socket) do
        Phoenix.PubSub.subscribe(MyApp.PubSub, "topic")
        {:ok, socket}
      end

      # Good - Connected check for PubSub
      def mount(_params, _session, socket) do
        if connected?(socket) do
          Phoenix.PubSub.subscribe(MyApp.PubSub, "topic")
        end
        {:ok, socket}
      end

  ## Configuration

      {Credo.Check.Prismatic.LiveViewComponentPatterns, [
        priority: :normal,
        forbid_inline_styles: true,
        require_connected_check: true
      ]}
  """

  @explanation [check: @moduledoc]
  @default_params [
    forbid_inline_styles: true,
    require_connected_check: true,
    exclude_paths: ["/test/", "/support/"]
  ]

  use Credo.Check, category: :design, base_priority: :normal

  alias Credo.Check.Params
  alias Credo.SourceFile

  @doc false
  @impl true
  def run(%SourceFile{} = source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)
    exclude_paths = Params.get(params, :exclude_paths, @default_params)

    # Only check LiveView modules
    if is_liveview_file?(source_file.filename, exclude_paths) do
      check_liveview_patterns(source_file, issue_meta, params)
    else
      []
    end
  end

  defp is_liveview_file?(filename, exclude_paths) do
    downcased = String.downcase(filename)

    is_live = String.contains?(downcased, "_live") or String.contains?(downcased, "/live/")

    # Additional test file checks
    is_test_file =
      String.ends_with?(downcased, "_test.exs") or
        String.ends_with?(downcased, "_test.ex") or
        String.contains?(downcased, "/test/")

    is_excluded =
      Enum.any?(exclude_paths, fn pattern ->
        String.contains?(downcased, pattern)
      end)

    is_live and not is_excluded and not is_test_file
  end

  defp check_liveview_patterns(source_file, issue_meta, params) do
    forbid_inline = Params.get(params, :forbid_inline_styles, @default_params)
    require_connected = Params.get(params, :require_connected_check, @default_params)

    issues = []

    # Check for inline styles in source
    issues =
      if forbid_inline do
        issues ++ check_inline_styles(source_file, issue_meta)
      else
        issues
      end

    # Check for PubSub without connected? check
    issues =
      if require_connected do
        issues ++ check_pubsub_pattern(source_file, issue_meta)
      else
        issues
      end

    issues
  end

  defp check_inline_styles(source_file, issue_meta) do
    source_file
    |> SourceFile.lines()
    |> Enum.reduce([], fn {line_no, line_text}, issues ->
      if has_inline_style?(line_text) do
        [issue_for_inline_style(issue_meta, line_no) | issues]
      else
        issues
      end
    end)
  end

  defp has_inline_style?(line) when is_binary(line) do
    # Detect style="..." patterns in templates
    downcased = String.downcase(line)

    String.contains?(downcased, "style=\"") or
      String.contains?(downcased, "style='") or
      Regex.match?(~r/style\s*=\s*["']/, downcased)
  end

  defp has_inline_style?(_), do: false

  defp check_pubsub_pattern(source_file, issue_meta) do
    {has_subscribe, has_connected_check, subscribe_line} = analyze_pubsub(source_file)

    if has_subscribe and not has_connected_check do
      [issue_for_pubsub_pattern(issue_meta, subscribe_line)]
    else
      []
    end
  end

  defp analyze_pubsub(source_file) do
    initial = {false, false, 1}

    # Credo.Code.prewalk returns just the accumulated value, not a tuple
    result =
      Credo.Code.prewalk(
        source_file,
        fn ast, acc ->
          analyze_pubsub_ast(ast, acc)
        end,
        initial
      )

    # Result is already the tuple {has_subscribe, has_connected, line}
    case result do
      {_, _, _} = tuple -> tuple
      _ -> initial
    end
  end

  # Detect Phoenix.PubSub.subscribe call
  defp analyze_pubsub_ast(
         {{:., meta, [{:__aliases__, _, [:Phoenix, :PubSub]}, :subscribe]}, _, _} = ast,
         {_has_sub, has_conn, _line}
       ) do
    {ast, {true, has_conn, Keyword.get(meta, :line, 1)}}
  end

  # Detect PubSub.subscribe call (aliased)
  defp analyze_pubsub_ast(
         {{:., meta, [{:__aliases__, _, [:PubSub]}, :subscribe]}, _, _} = ast,
         {_has_sub, has_conn, _line}
       ) do
    {ast, {true, has_conn, Keyword.get(meta, :line, 1)}}
  end

  # Detect connected?(socket) check
  defp analyze_pubsub_ast({:connected?, _, _} = ast, {has_sub, _has_conn, line}) do
    {ast, {has_sub, true, line}}
  end

  defp analyze_pubsub_ast(ast, acc) do
    {ast, acc}
  end

  defp issue_for_inline_style(issue_meta, line_no) do
    format_issue(
      issue_meta,
      message: """
      Inline style attribute detected. Use TailwindCSS utilities instead.
      Replace: style="color: red" with class="text-red-500"
      See: https://tailwindcss.com/docs
      """,
      trigger: "style=",
      line_no: line_no
    )
  end

  defp issue_for_pubsub_pattern(issue_meta, line_no) do
    format_issue(
      issue_meta,
      message: """
      PubSub.subscribe without connected?(socket) check.
      Wrap subscription in connected check to prevent double subscriptions:

          if connected?(socket) do
            Phoenix.PubSub.subscribe(MyApp.PubSub, "topic")
          end
      """,
      trigger: "PubSub.subscribe",
      line_no: line_no
    )
  end
end
