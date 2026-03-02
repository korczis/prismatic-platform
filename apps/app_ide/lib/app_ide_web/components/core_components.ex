defmodule AppIdeWeb.CoreComponents do
  @moduledoc """
  Provides core UI components for the AppIde interface.

  Components follow TailwindCSS-first design with Flowbite 2.x patterns.
  All components are responsive, mobile-ready, and WCAG 2.1 AA accessible.

  ## Component Categories

  - **Layout**: `panel/1`, `breadcrumbs/1`
  - **File Explorer**: `file_tree_node/1`, `file_icon/1`
  - **Editor**: `code_viewer/1`, `editor_tab/1`
  - **Status**: `job_status_badge/1`, `connection_indicator/1`, `loading_spinner/1`
  - **Interactive**: `ide_button/1`, `ide_flash/1`, `keyboard_shortcut/1`
  - **Terminal**: `terminal_output/1`
  """

  use Phoenix.Component

  alias Phoenix.LiveView.JS

  # ---------------------------------------------------------------------------
  # Layout Components
  # ---------------------------------------------------------------------------

  @doc """
  Renders an IDE panel container with header and content areas.
  """
  attr :title, :string, required: true
  attr :class, :string, default: ""
  attr :id, :string, default: nil
  attr :collapsible, :boolean, default: false
  attr :icon, :string, default: nil
  slot :inner_block, required: true
  slot :actions

  def panel(assigns) do
    ~H"""
    <div
      id={@id}
      class={"bg-ide-surface rounded-lg border border-ide-border overflow-hidden #{@class}"}
      role="region"
      aria-label={@title}
    >
      <div class="flex items-center justify-between px-3 py-2 bg-ide-bg border-b border-ide-border">
        <div class="flex items-center gap-2">
          <span :if={@icon} class="text-ide-text-muted text-xs">{@icon}</span>
          <h3 class="text-xs font-semibold text-ide-text-secondary uppercase tracking-wider">
            {@title}
          </h3>
        </div>
        <div class="flex items-center gap-1.5">
          {render_slot(@actions)}
        </div>
      </div>
      <div class="p-0">
        {render_slot(@inner_block)}
      </div>
    </div>
    """
  end

  @doc """
  Renders a breadcrumb navigation for file paths.
  """
  attr :path, :string, required: true
  attr :workspace, :string, default: ""

  def breadcrumbs(assigns) do
    segments =
      assigns.path
      |> String.split("/")
      |> Enum.reject(&(&1 == ""))

    assigns = assign(assigns, :segments, segments)

    ~H"""
    <nav class="flex items-center gap-1 text-xs font-mono overflow-x-auto" aria-label="File path">
      <span class="text-ide-text-dim shrink-0">
        <svg
          xmlns="http://www.w3.org/2000/svg"
          class="h-3.5 w-3.5"
          viewBox="0 0 20 20"
          fill="currentColor"
        >
          <path d="M2 6a2 2 0 012-2h5l2 2h5a2 2 0 012 2v6a2 2 0 01-2 2H4a2 2 0 01-2-2V6z" />
        </svg>
      </span>
      <span
        :for={{segment, idx} <- Enum.with_index(@segments)}
        class="flex items-center gap-1 shrink-0"
      >
        <span :if={idx > 0} class="text-ide-text-dim">/</span>
        <span class={
          if idx == length(@segments) - 1,
            do: "text-ide-text font-medium",
            else: "text-ide-text-secondary hover:text-ide-text cursor-pointer"
        }>
          {segment}
        </span>
      </span>
    </nav>
    """
  end

  # ---------------------------------------------------------------------------
  # File Explorer Components
  # ---------------------------------------------------------------------------

  @doc """
  Renders a file tree node with icon, indent, and selection state.
  """
  attr :name, :string, required: true
  attr :type, :atom, default: :file
  attr :depth, :integer, default: 0
  attr :expanded, :boolean, default: false
  attr :selected, :boolean, default: false

  def file_tree_node(assigns) do
    ~H"""
    <div
      class={[
        "flex items-center py-0.5 px-2 cursor-pointer text-[13px] leading-6 transition-colors group",
        if(@selected,
          do: "bg-indigo-500/15 text-indigo-200 border-r-2 border-indigo-400",
          else:
            "text-ide-text-secondary hover:bg-ide-hover hover:text-ide-text border-r-2 border-transparent"
        )
      ]}
      style={"padding-left: #{@depth * 12 + 8}px"}
      role="treeitem"
      aria-selected={@selected}
      tabindex="0"
    >
      <%!-- Expand/collapse indicator for directories --%>
      <span
        :if={@type == :directory}
        class="mr-1 text-ide-text-dim w-3 text-center transition-transform"
      >
        <svg
          xmlns="http://www.w3.org/2000/svg"
          class={"h-3 w-3 transition-transform #{if @expanded, do: "rotate-90", else: ""}"}
          viewBox="0 0 20 20"
          fill="currentColor"
        >
          <path
            fill-rule="evenodd"
            d="M7.293 14.707a1 1 0 010-1.414L10.586 10 7.293 6.707a1 1 0 011.414-1.414l4 4a1 1 0 010 1.414l-4 4a1 1 0 01-1.414 0z"
            clip-rule="evenodd"
          />
        </svg>
      </span>

      <%!-- File/folder icon --%>
      <span class="mr-1.5 shrink-0">
        <.file_icon name={@name} type={@type} />
      </span>

      <%!-- Name --%>
      <span class="truncate">{@name}</span>
    </div>
    """
  end

  @doc """
  Renders a file type icon based on file extension or directory type.
  """
  attr :name, :string, required: true
  attr :type, :atom, default: :file

  def file_icon(assigns) do
    ext = Path.extname(assigns.name) |> String.downcase()
    color = file_icon_color(assigns.type, ext)
    icon_char = file_icon_char(assigns.type, ext)
    assigns = assign(assigns, color: color, icon_char: icon_char)

    ~H"""
    <span class={"text-xs font-semibold #{@color}"} aria-hidden="true">{@icon_char}</span>
    """
  end

  defp file_icon_color(:directory, _ext), do: "text-amber-400"
  defp file_icon_color(:file, ".ex"), do: "text-purple-400"
  defp file_icon_color(:file, ".exs"), do: "text-purple-300"
  defp file_icon_color(:file, ".heex"), do: "text-orange-400"
  defp file_icon_color(:file, ".eex"), do: "text-orange-400"
  defp file_icon_color(:file, ".js"), do: "text-yellow-400"
  defp file_icon_color(:file, ".ts"), do: "text-blue-400"
  defp file_icon_color(:file, ".json"), do: "text-yellow-300"
  defp file_icon_color(:file, ".md"), do: "text-sky-400"
  defp file_icon_color(:file, ".html"), do: "text-orange-500"
  defp file_icon_color(:file, ".css"), do: "text-blue-500"
  defp file_icon_color(:file, ".yaml"), do: "text-red-300"
  defp file_icon_color(:file, ".yml"), do: "text-red-300"
  defp file_icon_color(:file, ".toml"), do: "text-red-300"
  defp file_icon_color(:file, ".lock"), do: "text-ide-text-dim"
  defp file_icon_color(:file, ".lean"), do: "text-green-400"
  defp file_icon_color(:file, ".rs"), do: "text-orange-400"
  defp file_icon_color(:file, ".py"), do: "text-blue-400"
  defp file_icon_color(:file, ".rb"), do: "text-red-400"
  defp file_icon_color(:file, ".go"), do: "text-cyan-400"
  defp file_icon_color(:file, ".sh"), do: "text-green-300"
  defp file_icon_color(:file, _ext), do: "text-ide-text-dim"

  defp file_icon_char(:directory, _ext), do: "D"
  defp file_icon_char(:file, ".ex"), do: "E"
  defp file_icon_char(:file, ".exs"), do: "E"
  defp file_icon_char(:file, ".heex"), do: "H"
  defp file_icon_char(:file, ".eex"), do: "H"
  defp file_icon_char(:file, ".js"), do: "J"
  defp file_icon_char(:file, ".ts"), do: "T"
  defp file_icon_char(:file, ".json"), do: "{"
  defp file_icon_char(:file, ".md"), do: "M"
  defp file_icon_char(:file, ".html"), do: "<"
  defp file_icon_char(:file, ".css"), do: "#"
  defp file_icon_char(:file, ".yaml"), do: "Y"
  defp file_icon_char(:file, ".yml"), do: "Y"
  defp file_icon_char(:file, ".lean"), do: "L"
  defp file_icon_char(:file, ".rs"), do: "R"
  defp file_icon_char(:file, ".py"), do: "P"
  defp file_icon_char(:file, ".rb"), do: "R"
  defp file_icon_char(:file, ".go"), do: "G"
  defp file_icon_char(:file, ".sh"), do: "$"
  defp file_icon_char(:file, _ext), do: "F"

  # ---------------------------------------------------------------------------
  # Editor Components
  # ---------------------------------------------------------------------------

  @doc """
  Renders a code viewer with line numbers.
  """
  attr :content, :string, required: true
  attr :filename, :string, default: ""
  attr :class, :string, default: ""

  def code_viewer(assigns) do
    lines =
      assigns.content
      |> String.split("\n")

    assigns = assign(assigns, :lines, lines)
    assigns = assign(assigns, :line_count, length(lines))

    ~H"""
    <div
      class={"font-mono text-[13px] leading-6 #{@class}"}
      role="code"
      aria-label={"Code viewer: #{@filename}"}
    >
      <div class="line-numbers">
        <div :for={{line, _idx} <- Enum.with_index(@lines)} class="line flex">
          <span class="flex-1 whitespace-pre text-ide-text-secondary pr-4 overflow-x-auto">
            {line}
          </span>
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Renders an editor tab.
  """
  attr :filename, :string, required: true
  attr :active, :boolean, default: false
  attr :modified, :boolean, default: false
  attr :rest, :global

  def editor_tab(assigns) do
    ext = Path.extname(assigns.filename) |> String.downcase()
    color = file_icon_color(:file, ext)
    icon_char = file_icon_char(:file, ext)

    assigns =
      assigns
      |> assign(:color, color)
      |> assign(:icon_char, icon_char)

    ~H"""
    <button
      class={[
          "group flex items-center gap-1.5 px-3 py-1.5 text-xs border-b-2 transition-colors shrink-0",
          if(@active,
            do: "bg-ide-bg border-indigo-400 text-ide-text",
            else:
              "bg-transparent border-transparent text-ide-text-muted hover:text-ide-text-secondary hover:bg-ide-surface/50"
          )
        ]}
      role="tab"
      aria-selected={@active}
      {@rest}
    >
      <span class={"text-2xs font-semibold #{@color}"} aria-hidden="true">{@icon_char}</span>
      <span class="truncate max-w-[120px]">{@filename}</span>
      <span
        :if={@modified}
        class="w-1.5 h-1.5 rounded-full bg-amber-400 shrink-0"
        aria-label="Modified"
      >
      </span>
    </button>
    """
  end

  # ---------------------------------------------------------------------------
  # Status Components
  # ---------------------------------------------------------------------------

  @doc """
  Renders a status badge for job states.
  """
  attr :status, :atom, required: true

  def job_status_badge(assigns) do
    ~H"""
    <span
      class={[
        "inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-2xs font-medium tracking-wide",
        status_color(@status)
      ]}
      role="status"
    >
      <span class={[
        "w-1.5 h-1.5 rounded-full shrink-0",
        status_dot(@status)
      ]}>
      </span>
      {@status |> Atom.to_string() |> String.capitalize()}
    </span>
    """
  end

  defp status_color(:pending), do: "bg-amber-500/10 text-amber-300 border border-amber-500/20"
  defp status_color(:running), do: "bg-blue-500/10 text-blue-300 border border-blue-500/20"

  defp status_color(:completed),
    do: "bg-emerald-500/10 text-emerald-300 border border-emerald-500/20"

  defp status_color(:failed), do: "bg-red-500/10 text-red-300 border border-red-500/20"
  defp status_color(:cancelled), do: "bg-slate-500/10 text-slate-400 border border-slate-500/20"
  defp status_color(_), do: "bg-slate-500/10 text-slate-400 border border-slate-500/20"

  defp status_dot(:pending), do: "bg-amber-400"
  defp status_dot(:running), do: "bg-blue-400 animate-pulse-dot"
  defp status_dot(:completed), do: "bg-emerald-400"
  defp status_dot(:failed), do: "bg-red-400"
  defp status_dot(:cancelled), do: "bg-slate-500"
  defp status_dot(_), do: "bg-slate-500"

  @doc """
  Renders a connection status indicator.
  """
  attr :connected, :boolean, default: true

  def connection_indicator(assigns) do
    ~H"""
    <div
      class="flex items-center gap-1.5"
      role="status"
      aria-label={"Connection: #{if @connected, do: "connected", else: "disconnected"}"}
    >
      <span class={[
        "w-1.5 h-1.5 rounded-full transition-colors",
        if(@connected, do: "bg-emerald-400", else: "bg-red-400 animate-pulse-dot")
      ]}>
      </span>
      <span class={[
        "text-2xs font-medium",
        if(@connected, do: "text-ide-text-dim", else: "text-red-400")
      ]}>
        {if @connected, do: "Connected", else: "Reconnecting..."}
      </span>
    </div>
    """
  end

  @doc """
  Renders a loading spinner.
  """
  attr :size, :atom, default: :sm
  attr :class, :string, default: ""
  attr :label, :string, default: "Loading"

  def loading_spinner(assigns) do
    size_class =
      case assigns.size do
        :xs -> "h-3 w-3"
        :sm -> "h-4 w-4"
        :md -> "h-5 w-5"
        :lg -> "h-6 w-6"
      end

    assigns = assign(assigns, :size_class, size_class)

    ~H"""
    <svg
      class={"animate-spin text-indigo-400 #{@size_class} #{@class}"}
      xmlns="http://www.w3.org/2000/svg"
      fill="none"
      viewBox="0 0 24 24"
      aria-label={@label}
      role="status"
    >
      <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4">
      </circle>
      <path
        class="opacity-75"
        fill="currentColor"
        d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
      >
      </path>
    </svg>
    """
  end

  # ---------------------------------------------------------------------------
  # Interactive Components
  # ---------------------------------------------------------------------------

  @doc """
  Renders a terminal-style output area.
  """
  attr :lines, :list, default: []
  attr :class, :string, default: ""
  attr :id, :string, default: "terminal-output"

  def terminal_output(assigns) do
    ~H"""
    <div
      id={@id}
      class={"bg-ide-bg font-mono text-[13px] text-ide-text-secondary overflow-auto #{@class}"}
      role="log"
      aria-label="Terminal output"
      aria-live="polite"
    >
      <div
        :for={line <- @lines}
        class="whitespace-pre-wrap leading-6 px-3 hover:bg-ide-surface/30 transition-colors"
      >
        <span class="text-ide-text-dim select-none">$ </span>{line}
      </div>
      <div :if={@lines == []} class="px-3 py-4 text-ide-text-dim italic text-xs">
        Terminal ready.
      </div>
    </div>
    """
  end

  @doc """
  Renders a button with IDE styling.
  """
  attr :type, :string, default: "button"
  attr :variant, :atom, default: :secondary
  attr :size, :atom, default: :sm
  attr :disabled, :boolean, default: false
  attr :loading, :boolean, default: false
  attr :rest, :global
  slot :inner_block, required: true

  def ide_button(assigns) do
    ~H"""
    <button
      type={@type}
      disabled={@disabled || @loading}
      class={[
        "inline-flex items-center justify-center gap-1.5 rounded-md font-medium transition-all duration-150",
        "focus:outline-none focus-visible:ring-2 focus-visible:ring-indigo-500 focus-visible:ring-offset-1 focus-visible:ring-offset-ide-bg",
        "disabled:opacity-40 disabled:cursor-not-allowed",
        "active:scale-[0.97]",
        button_variant(@variant),
        button_size(@size)
      ]}
      {@rest}
    >
      <.loading_spinner :if={@loading} size={:xs} class="mr-0.5" />
      {render_slot(@inner_block)}
    </button>
    """
  end

  defp button_variant(:primary),
    do: "bg-indigo-600 hover:bg-indigo-500 text-white shadow-sm shadow-indigo-500/20"

  defp button_variant(:secondary),
    do:
      "bg-ide-surface hover:bg-ide-active text-ide-text-secondary hover:text-ide-text border border-ide-border"

  defp button_variant(:ghost),
    do: "bg-transparent hover:bg-ide-surface text-ide-text-muted hover:text-ide-text-secondary"

  defp button_variant(:danger),
    do:
      "bg-red-600/10 hover:bg-red-600/20 text-red-400 hover:text-red-300 border border-red-500/20"

  defp button_variant(:claude),
    do:
      "bg-violet-600/10 hover:bg-violet-600/20 text-violet-300 hover:text-violet-200 border border-violet-500/20"

  defp button_size(:xs), do: "px-1.5 py-0.5 text-2xs"
  defp button_size(:sm), do: "px-2.5 py-1 text-xs"
  defp button_size(:md), do: "px-3 py-1.5 text-sm"

  @doc """
  Renders a flash message container with auto-dismiss.
  """
  attr :flash, :map, required: true
  attr :kind, :atom, required: true

  def ide_flash(assigns) do
    ~H"""
    <div
      :if={msg = Phoenix.Flash.get(@flash, @kind)}
      id={"flash-#{@kind}"}
      class={[
        "pointer-events-auto rounded-lg px-4 py-3 text-sm shadow-xl backdrop-blur-sm animate-slide-in-right",
        "border flex items-start gap-3 max-w-sm",
        flash_color(@kind)
      ]}
      phx-click={
        JS.push("lv:clear-flash", value: %{key: @kind})
        |> JS.hide(transition: {"transition-opacity duration-200", "opacity-100", "opacity-0"})
      }
      phx-hook="FlashAutoDismiss"
      data-dismiss-after={if @kind == :error, do: "8000", else: "4000"}
      role="alert"
      aria-live="assertive"
    >
      <span class="shrink-0 mt-0.5">
        <svg
          :if={@kind == :info}
          xmlns="http://www.w3.org/2000/svg"
          class="h-4 w-4"
          viewBox="0 0 20 20"
          fill="currentColor"
        >
          <path
            fill-rule="evenodd"
            d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-7-4a1 1 0 11-2 0 1 1 0 012 0zM9 9a1 1 0 000 2v3a1 1 0 001 1h1a1 1 0 100-2v-3a1 1 0 00-1-1H9z"
            clip-rule="evenodd"
          />
        </svg>
        <svg
          :if={@kind == :error}
          xmlns="http://www.w3.org/2000/svg"
          class="h-4 w-4"
          viewBox="0 0 20 20"
          fill="currentColor"
        >
          <path
            fill-rule="evenodd"
            d="M10 18a8 8 0 100-16 8 8 0 000 16zM8.707 7.293a1 1 0 00-1.414 1.414L8.586 10l-1.293 1.293a1 1 0 101.414 1.414L10 11.414l1.293 1.293a1 1 0 001.414-1.414L11.414 10l1.293-1.293a1 1 0 00-1.414-1.414L10 8.586 8.707 7.293z"
            clip-rule="evenodd"
          />
        </svg>
      </span>
      <span class="flex-1">{msg}</span>
      <button class="shrink-0 opacity-50 hover:opacity-100 transition-opacity" aria-label="Dismiss">
        <svg
          xmlns="http://www.w3.org/2000/svg"
          class="h-3.5 w-3.5"
          viewBox="0 0 20 20"
          fill="currentColor"
        >
          <path
            fill-rule="evenodd"
            d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z"
            clip-rule="evenodd"
          />
        </svg>
      </button>
    </div>
    """
  end

  defp flash_color(:info), do: "bg-blue-950/80 text-blue-200 border-blue-700/50"
  defp flash_color(:error), do: "bg-red-950/80 text-red-200 border-red-700/50"

  @doc """
  Renders a keyboard shortcut indicator.
  """
  attr :keys, :list, required: true
  attr :class, :string, default: ""

  def keyboard_shortcut(assigns) do
    ~H"""
    <span
      class={"inline-flex items-center gap-0.5 #{@class}"}
      aria-label={"Keyboard shortcut: #{Enum.join(@keys, " + ")}"}
    >
      <kbd
        :for={key <- @keys}
        class="inline-flex items-center justify-center min-w-[1.25rem] h-[1.125rem] px-1 rounded text-2xs font-mono font-medium bg-ide-surface border border-ide-border text-ide-text-muted"
      >
        {key}
      </kbd>
    </span>
    """
  end

  @doc """
  Renders an empty state placeholder.
  """
  attr :title, :string, required: true
  attr :subtitle, :string, default: nil
  attr :icon, :string, default: nil
  slot :inner_block

  def empty_state(assigns) do
    ~H"""
    <div class="flex flex-col items-center justify-center py-12 px-4 text-center animate-fade-in">
      <div :if={@icon} class="mb-4 text-ide-text-dim text-3xl">{@icon}</div>
      <p class="text-sm font-medium text-ide-text-secondary">{@title}</p>
      <p :if={@subtitle} class="mt-1 text-xs text-ide-text-dim max-w-xs">{@subtitle}</p>
      <div :if={@inner_block != []} class="mt-4">
        {render_slot(@inner_block)}
      </div>
    </div>
    """
  end
end
