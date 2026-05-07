defmodule AppIdeWeb.MobileComponents do
  @moduledoc """
  Mobile-first responsive components for AppIde.

  All components follow a mobile-first approach (320px base) with
  progressive enhancement for tablet (sm: 640px) and desktop (lg: 1024px).

  ## Design Principles

  - Minimum 44px tap targets for touch interfaces
  - Swipe-friendly navigation patterns
  - Collapsible panels with smooth transitions
  - Adaptive typography and spacing
  - Hardware-accelerated animations via `transform` and `opacity`

  ## Components

  - `mobile_nav/1` - Bottom navigation bar with hamburger menu
  - `mobile_drawer/1` - Slide-out drawer panel for file explorer
  - `mobile_tab_bar/1` - Tab-based navigation for panel switching
  - `touch_file_tree/1` - Touch-optimized file explorer
  - `swipe_panel/1` - Swipeable panel container
  - `adaptive_shortcuts/1` - Device-aware keyboard shortcut display
  - `responsive_header/1` - Adaptive header with mobile menu
  """

  use Phoenix.Component

  # ---------------------------------------------------------------------------
  # Mobile Navigation
  # ---------------------------------------------------------------------------

  @doc """
  Renders a mobile bottom navigation bar.

  Provides quick access to IDE panels via large touch targets.
  Hidden on desktop viewports (lg: and above).
  """
  attr :active_tab, :atom, default: :explorer
  attr :claude_streaming, :boolean, default: false
  attr :active_jobs_count, :integer, default: 0
  attr :rest, :global

  def mobile_nav(assigns) do
    ~H"""
    <nav
      class="lg:hidden fixed bottom-0 left-0 right-0 z-40 bg-ide-bg/95 backdrop-blur-md border-t border-ide-border safe-area-bottom"
      role="navigation"
      aria-label="Main navigation"
      {@rest}
    >
      <div class="flex items-center justify-around h-14 px-2">
        <.nav_tab
          icon="folder"
          label="Files"
          active={@active_tab == :explorer}
          phx-click="mobile_set_tab"
          phx-value-tab="explorer"
        />
        <.nav_tab
          icon="code"
          label="Editor"
          active={@active_tab == :editor}
          phx-click="mobile_set_tab"
          phx-value-tab="editor"
        />
        <.nav_tab
          icon="terminal"
          label="Terminal"
          active={@active_tab == :terminal}
          badge={if @active_jobs_count > 0, do: to_string(@active_jobs_count)}
          phx-click="mobile_set_tab"
          phx-value-tab="terminal"
        />
        <.nav_tab
          icon="claude"
          label="Claude"
          active={@active_tab == :claude}
          streaming={@claude_streaming}
          phx-click="mobile_set_tab"
          phx-value-tab="claude"
        />
      </div>
    </nav>
    """
  end

  attr :icon, :string, required: true
  attr :label, :string, required: true
  attr :active, :boolean, default: false
  attr :badge, :string, default: nil
  attr :streaming, :boolean, default: false
  attr :rest, :global

  defp nav_tab(assigns) do
    ~H"""
    <button
      class={[
        "flex flex-col items-center justify-center w-16 h-12 rounded-lg transition-colors relative",
        "min-h-[44px] min-w-[44px]",
        "active:scale-95 active:bg-ide-surface/50",
        if(@active,
          do: "text-indigo-400",
          else: "text-ide-text-dim hover:text-ide-text-secondary"
        )
      ]}
      aria-label={@label}
      aria-current={if @active, do: "page"}
      {@rest}
    >
      <.nav_icon name={@icon} class="h-5 w-5" />
      <span class="text-[10px] mt-0.5 font-medium">{@label}</span>
      <span
        :if={@badge}
        class="absolute top-0.5 right-2 min-w-[16px] h-4 px-1 flex items-center justify-center rounded-full bg-indigo-500 text-[10px] font-bold text-white"
      >
        {@badge}
      </span>
      <span
        :if={@streaming}
        class="absolute top-1 right-3 w-2 h-2 bg-violet-400 rounded-full animate-pulse"
      >
      </span>
    </button>
    """
  end

  # ---------------------------------------------------------------------------
  # Mobile Drawer
  # ---------------------------------------------------------------------------

  @doc """
  Renders a slide-out drawer panel for mobile file navigation.

  Uses Alpine.js for smooth open/close transitions with touch support.
  Includes backdrop overlay and swipe-to-close gesture.
  """
  attr :open, :boolean, default: false
  attr :side, :atom, default: :left
  attr :title, :string, default: "Explorer"
  slot :inner_block, required: true

  def mobile_drawer(assigns) do
    translate =
      case assigns.side do
        :left -> "-translate-x-full"
        :right -> "translate-x-full"
      end

    position =
      case assigns.side do
        :left -> "left-0"
        :right -> "right-0"
      end

    assigns = assign(assigns, translate: translate, position: position)

    ~H"""
    <div
      x-data={"{ open: #{@open} }"}
      x-on:drawer-open.window="open = true"
      x-on:drawer-close.window="open = false"
      x-on:keydown.escape.window="open = false"
    >
      <%!-- Backdrop --%>
      <div
        x-show="open"
        x-transition:enter="transition-opacity duration-300"
        x-transition:enter-start="opacity-0"
        x-transition:enter-end="opacity-100"
        x-transition:leave="transition-opacity duration-200"
        x-transition:leave-start="opacity-100"
        x-transition:leave-end="opacity-0"
        class="fixed inset-0 z-40 bg-black/50 backdrop-blur-sm lg:hidden"
        x-on:click="open = false"
        aria-hidden="true"
      >
      </div>

      <%!-- Drawer panel --%>
      <aside
        x-show="open"
        x-transition:enter="transition-transform duration-300 ease-out"
        x-transition:enter-start={@translate}
        x-transition:enter-end="translate-x-0"
        x-transition:leave="transition-transform duration-200 ease-in"
        x-transition:leave-start="translate-x-0"
        x-transition:leave-end={@translate}
        class={"fixed top-0 #{@position} bottom-0 z-50 w-72 max-w-[85vw] bg-ide-bg border-r border-ide-border flex flex-col lg:hidden safe-area-top"}
        x-on:touchstart="touchStartX = $event.touches[0].clientX"
        x-on:touchend={"if ($event.changedTouches[0].clientX - touchStartX #{if @side == :left, do: "< -50", else: "> 50"}) open = false"}
        role="dialog"
        aria-modal="true"
        aria-label={@title}
      >
        <%!-- Drawer header --%>
        <div class="flex items-center justify-between px-4 h-12 border-b border-ide-border shrink-0">
          <span class="text-sm font-semibold text-ide-text">{@title}</span>
          <button
            x-on:click="open = false"
            class="p-2 rounded-lg text-ide-text-muted hover:text-ide-text hover:bg-ide-surface transition-colors min-h-[44px] min-w-[44px] flex items-center justify-center"
            aria-label="Close drawer"
          >
            <svg
              xmlns="http://www.w3.org/2000/svg"
              class="h-5 w-5"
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

        <%!-- Drawer content --%>
        <div class="flex-1 overflow-y-auto overscroll-contain">
          {render_slot(@inner_block)}
        </div>
      </aside>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # Mobile Tab Bar
  # ---------------------------------------------------------------------------

  @doc """
  Renders a horizontal scrollable tab bar for panel switching.

  Used in mobile layout to switch between editor, terminal, and Claude panels.
  """
  attr :tabs, :list, required: true
  attr :active, :atom, required: true
  attr :class, :string, default: ""

  def mobile_tab_bar(assigns) do
    ~H"""
    <div
      class={"flex items-center gap-1 overflow-x-auto px-2 py-1.5 bg-ide-bg border-b border-ide-border scrollbar-none #{@class}"}
      role="tablist"
    >
      <button
        :for={tab <- @tabs}
        phx-click="mobile_set_tab"
        phx-value-tab={tab.id}
        class={[
          "flex items-center gap-1.5 px-3 py-2 rounded-lg text-xs font-medium whitespace-nowrap transition-colors shrink-0",
          "min-h-[36px]",
          "active:scale-95",
          if(tab.id == @active,
            do: "bg-indigo-500/15 text-indigo-300 border border-indigo-500/30",
            else: "text-ide-text-muted hover:text-ide-text-secondary hover:bg-ide-surface"
          )
        ]}
        role="tab"
        aria-selected={tab.id == @active}
      >
        <span :if={Map.get(tab, :icon)} class="shrink-0">
          <.nav_icon name={tab.icon} class="h-3.5 w-3.5" />
        </span>
        {tab.label}
        <span
          :if={Map.get(tab, :badge)}
          class="ml-0.5 px-1 py-0.5 rounded-full bg-ide-surface text-[10px]"
        >
          {tab.badge}
        </span>
      </button>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # Touch-Optimized File Tree
  # ---------------------------------------------------------------------------

  @doc """
  Renders a touch-friendly file tree with 44px minimum tap targets.

  Each entry has sufficient spacing for finger navigation and
  supports long-press for context actions.
  """
  attr :entries, :list, required: true
  attr :selected_file, :string, default: nil
  attr :current_path, :string, default: ""
  attr :class, :string, default: ""

  def touch_file_tree(assigns) do
    ~H"""
    <div class={"py-1 #{@class}"} role="tree" aria-label="File tree">
      <%!-- Back navigation --%>
      <button
        :if={@current_path != ""}
        phx-click="navigate_up"
        class="flex items-center gap-3 w-full px-4 py-3 text-left text-sm text-ide-text-muted hover:bg-ide-surface transition-colors min-h-[44px] active:bg-ide-active"
        role="treeitem"
      >
        <svg
          xmlns="http://www.w3.org/2000/svg"
          class="h-4 w-4 shrink-0"
          viewBox="0 0 20 20"
          fill="currentColor"
        >
          <path
            fill-rule="evenodd"
            d="M9.707 14.707a1 1 0 01-1.414 0l-4-4a1 1 0 010-1.414l4-4a1 1 0 011.414 1.414L7.414 9H15a1 1 0 110 2H7.414l2.293 2.293a1 1 0 010 1.414z"
            clip-rule="evenodd"
          />
        </svg>
        <span class="truncate">.. (parent directory)</span>
      </button>

      <%!-- File entries --%>
      <div :for={entry <- @entries}>
        <button
          :if={entry.type == :directory}
          phx-click="navigate_directory"
          phx-value-path={entry.name}
          class="flex items-center gap-3 w-full px-4 py-3 text-left text-sm transition-colors min-h-[44px] active:bg-ide-active text-ide-text-secondary hover:bg-ide-surface"
          role="treeitem"
        >
          <span class="shrink-0 w-6 h-6 rounded bg-amber-500/10 flex items-center justify-center">
            <svg
              xmlns="http://www.w3.org/2000/svg"
              class="h-3.5 w-3.5 text-amber-400"
              viewBox="0 0 20 20"
              fill="currentColor"
            >
              <path d="M2 6a2 2 0 012-2h5l2 2h5a2 2 0 012 2v6a2 2 0 01-2 2H4a2 2 0 01-2-2V6z" />
            </svg>
          </span>
          <span class="truncate flex-1">{entry.name}</span>
          <svg
            xmlns="http://www.w3.org/2000/svg"
            class="h-4 w-4 text-ide-text-dim shrink-0"
            viewBox="0 0 20 20"
            fill="currentColor"
          >
            <path
              fill-rule="evenodd"
              d="M7.293 14.707a1 1 0 010-1.414L10.586 10 7.293 6.707a1 1 0 011.414-1.414l4 4a1 1 0 010 1.414l-4 4a1 1 0 01-1.414 0z"
              clip-rule="evenodd"
            />
          </svg>
        </button>

        <button
          :if={entry.type == :file}
          phx-click="select_file"
          phx-value-path={entry.name}
          class={[
            "flex items-center gap-3 w-full px-4 py-3 text-left text-sm transition-colors min-h-[44px] active:bg-ide-active",
            if(@selected_file == entry.name,
              do: "bg-indigo-500/10 text-indigo-200 border-l-2 border-indigo-400",
              else: "text-ide-text-secondary hover:bg-ide-surface border-l-2 border-transparent"
            )
          ]}
          role="treeitem"
          aria-selected={@selected_file == entry.name}
        >
          <span class="shrink-0 w-6 h-6 rounded bg-ide-surface flex items-center justify-center">
            <span class={"text-xs font-semibold #{file_icon_color(entry.name)}"}>
              {file_icon_char(entry.name)}
            </span>
          </span>
          <span class="truncate flex-1">{entry.name}</span>
          <span class="text-[10px] text-ide-text-dim shrink-0">{file_ext(entry.name)}</span>
        </button>
      </div>

      <%!-- Empty state --%>
      <div :if={@entries == []} class="px-4 py-8 text-center">
        <p class="text-sm text-ide-text-dim">Empty directory</p>
      </div>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # Swipe Panel
  # ---------------------------------------------------------------------------

  @doc """
  Renders a swipeable panel container with Alpine.js touch handling.

  Supports swipe left/right to navigate between panels.
  """
  attr :id, :string, required: true
  attr :class, :string, default: ""
  slot :inner_block, required: true

  def swipe_panel(assigns) do
    ~H"""
    <div
      id={@id}
      class={"relative overflow-hidden touch-pan-y #{@class}"}
      x-data="{ startX: 0, startY: 0, dragging: false }"
      x-on:touchstart="startX = $event.touches[0].clientX; startY = $event.touches[0].clientY; dragging = true"
      x-on:touchend="
        if (!dragging) return;
        dragging = false;
        const dx = $event.changedTouches[0].clientX - startX;
        const dy = $event.changedTouches[0].clientY - startY;
        if (Math.abs(dx) > Math.abs(dy) && Math.abs(dx) > 60) {
          if (dx > 0) { $dispatch('swipe-right') }
          else { $dispatch('swipe-left') }
        }
      "
    >
      {render_slot(@inner_block)}
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # Adaptive Shortcuts
  # ---------------------------------------------------------------------------

  @doc """
  Renders keyboard shortcuts conditionally based on device type.

  On touch devices, shortcuts are hidden. On desktop, they display
  with platform-appropriate modifier keys (Cmd on Mac, Ctrl on others).
  """
  attr :keys, :list, required: true
  attr :label, :string, default: nil
  attr :class, :string, default: ""

  def adaptive_shortcuts(assigns) do
    ~H"""
    <span
      class={"hidden lg:inline-flex items-center gap-0.5 #{@class}"}
      aria-label={"Keyboard shortcut: #{Enum.join(@keys, " + ")}"}
    >
      <span :if={@label} class="text-xs text-ide-text-dim mr-1">{@label}</span>
      <kbd
        :for={key <- @keys}
        class="inline-flex items-center justify-center min-w-[1.25rem] h-[1.125rem] px-1 rounded text-2xs font-mono font-medium bg-ide-surface border border-ide-border text-ide-text-muted"
      >
        {key}
      </kbd>
    </span>
    """
  end

  # ---------------------------------------------------------------------------
  # Responsive Header
  # ---------------------------------------------------------------------------

  @doc """
  Renders an adaptive header with mobile hamburger menu.

  Shows a compact header on mobile with essential actions,
  expanding to full header on larger screens.
  """
  attr :session_id, :string, default: nil
  attr :workspace, :string, default: nil
  attr :selected_file, :string, default: nil
  attr :claude_panel_open, :boolean, default: false
  attr :claude_streaming, :boolean, default: false

  def responsive_header(assigns) do
    ~H"""
    <header
      class="flex items-center justify-between px-2 sm:px-3 h-11 sm:h-10 bg-ide-bg border-b border-ide-border shrink-0 select-none"
      role="banner"
    >
      <div class="flex items-center gap-2 min-w-0">
        <%!-- Mobile menu button --%>
        <button
          class="lg:hidden p-2 rounded-lg text-ide-text-muted hover:text-ide-text hover:bg-ide-surface transition-colors min-h-[44px] min-w-[44px] flex items-center justify-center"
          x-on:click="$dispatch('drawer-open')"
          aria-label="Open file explorer"
        >
          <svg
            xmlns="http://www.w3.org/2000/svg"
            class="h-5 w-5"
            viewBox="0 0 20 20"
            fill="currentColor"
          >
            <path
              fill-rule="evenodd"
              d="M3 5a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1zM3 10a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1zM3 15a1 1 0 011-1h6a1 1 0 110 2H4a1 1 0 01-1-1z"
              clip-rule="evenodd"
            />
          </svg>
        </button>

        <%!-- Desktop sidebar toggle --%>
        <button
          phx-click="toggle_sidebar"
          class="hidden lg:flex p-1.5 rounded-md text-ide-text-muted hover:text-ide-text hover:bg-ide-surface transition-colors items-center justify-center"
          aria-label="Toggle sidebar"
        >
          <svg
            xmlns="http://www.w3.org/2000/svg"
            class="h-4 w-4"
            viewBox="0 0 20 20"
            fill="currentColor"
          >
            <path
              fill-rule="evenodd"
              d="M3 5a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1zM3 10a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1zM3 15a1 1 0 011-1h6a1 1 0 110 2H4a1 1 0 01-1-1z"
              clip-rule="evenodd"
            />
          </svg>
        </button>

        <%!-- File name (mobile) --%>
        <span
          :if={@selected_file}
          class="sm:hidden text-xs font-medium text-ide-text truncate max-w-[150px]"
        >
          {Path.basename(@selected_file)}
        </span>

        <%!-- Breadcrumbs (tablet+) --%>
        <div :if={@selected_file} class="hidden sm:flex items-center min-w-0 overflow-hidden">
          <AppIdeWeb.CoreComponents.breadcrumbs path={@selected_file} workspace={@workspace || ""} />
        </div>

        <%!-- App name fallback --%>
        <span
          :if={!@selected_file}
          class="text-xs font-semibold text-ide-text-secondary tracking-wide"
        >
          AppIde
        </span>
      </div>

      <div class="flex items-center gap-1 sm:gap-1.5">
        <%!-- Claude toggle (visible on all sizes) --%>
        <button
          phx-click="toggle_claude_panel"
          class={[
            "flex items-center gap-1 px-2 py-1.5 rounded-md text-xs font-medium transition-colors min-h-[36px]",
            "active:scale-95",
            if(@claude_panel_open,
              do: "bg-violet-600/20 text-violet-300 border border-violet-500/30",
              else: "text-ide-text-muted hover:text-ide-text-secondary hover:bg-ide-surface"
            )
          ]}
          aria-label="Toggle Claude panel"
        >
          <span class="font-semibold">Claude</span>
          <span :if={@claude_streaming} class="w-1.5 h-1.5 bg-violet-400 rounded-full animate-pulse">
          </span>
        </button>

        <%!-- Session info (desktop only) --%>
        <span :if={@session_id} class="text-[10px] text-ide-text-dim hidden md:inline font-mono px-1">
          {String.slice(@session_id, 0, 8)}
        </span>

        <%!-- End session --%>
        <button
          phx-click="end_session"
          class="px-2 py-1.5 rounded-md text-xs font-medium bg-red-600/10 hover:bg-red-600/20 text-red-400 hover:text-red-300 border border-red-500/20 transition-colors min-h-[36px] active:scale-95"
        >
          <span class="hidden sm:inline">End Session</span>
          <span class="sm:hidden">End</span>
        </button>
      </div>
    </header>
    """
  end

  # ---------------------------------------------------------------------------
  # Tunnel Status Indicator (Mobile-Friendly)
  # ---------------------------------------------------------------------------

  @doc """
  Renders a compact tunnel connection status indicator.

  Shows green/yellow/red dot with expandable details on tap.
  """
  attr :status, :atom, default: :unknown
  attr :latency_ms, :integer, default: nil
  attr :class, :string, default: ""

  def tunnel_status(assigns) do
    ~H"""
    <div
      class={"flex items-center gap-1.5 #{@class}"}
      x-data="{ expanded: false }"
      x-on:click="expanded = !expanded"
      role="status"
      aria-label={"Tunnel: #{@status}"}
    >
      <span class={[
        "w-2 h-2 rounded-full shrink-0",
        tunnel_status_color(@status)
      ]}>
      </span>
      <span class="text-[10px] text-ide-text-dim hidden sm:inline">
        {tunnel_status_label(@status)}
      </span>
      <span :if={@latency_ms} class="text-[10px] text-ide-text-dim hidden md:inline">
        ({@latency_ms}ms)
      </span>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # Private Helpers
  # ---------------------------------------------------------------------------

  defp nav_icon(%{name: "folder"} = assigns) do
    ~H"""
    <svg xmlns="http://www.w3.org/2000/svg" class={@class} viewBox="0 0 20 20" fill="currentColor">
      <path d="M2 6a2 2 0 012-2h5l2 2h5a2 2 0 012 2v6a2 2 0 01-2 2H4a2 2 0 01-2-2V6z" />
    </svg>
    """
  end

  defp nav_icon(%{name: "code"} = assigns) do
    ~H"""
    <svg xmlns="http://www.w3.org/2000/svg" class={@class} viewBox="0 0 20 20" fill="currentColor">
      <path
        fill-rule="evenodd"
        d="M12.316 3.051a1 1 0 01.633 1.265l-4 12a1 1 0 11-1.898-.632l4-12a1 1 0 011.265-.633zM5.707 6.293a1 1 0 010 1.414L3.414 10l2.293 2.293a1 1 0 11-1.414 1.414l-3-3a1 1 0 010-1.414l3-3a1 1 0 011.414 0zm8.586 0a1 1 0 011.414 0l3 3a1 1 0 010 1.414l-3 3a1 1 0 11-1.414-1.414L16.586 10l-2.293-2.293a1 1 0 010-1.414z"
        clip-rule="evenodd"
      />
    </svg>
    """
  end

  defp nav_icon(%{name: "terminal"} = assigns) do
    ~H"""
    <svg xmlns="http://www.w3.org/2000/svg" class={@class} viewBox="0 0 20 20" fill="currentColor">
      <path
        fill-rule="evenodd"
        d="M2 5a2 2 0 012-2h12a2 2 0 012 2v10a2 2 0 01-2 2H4a2 2 0 01-2-2V5zm3.293 1.293a1 1 0 011.414 0l3 3a1 1 0 010 1.414l-3 3a1 1 0 01-1.414-1.414L7.586 10 5.293 7.707a1 1 0 010-1.414zM11 12a1 1 0 100 2h3a1 1 0 100-2h-3z"
        clip-rule="evenodd"
      />
    </svg>
    """
  end

  defp nav_icon(%{name: "claude"} = assigns) do
    ~H"""
    <svg xmlns="http://www.w3.org/2000/svg" class={@class} viewBox="0 0 20 20" fill="currentColor">
      <path
        fill-rule="evenodd"
        d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-7-4a1 1 0 11-2 0 1 1 0 012 0zM9 9a1 1 0 000 2v3a1 1 0 001 1h1a1 1 0 100-2v-3a1 1 0 00-1-1H9z"
        clip-rule="evenodd"
      />
    </svg>
    """
  end

  defp nav_icon(assigns) do
    ~H"""
    <svg xmlns="http://www.w3.org/2000/svg" class={@class} viewBox="0 0 20 20" fill="currentColor">
      <path
        fill-rule="evenodd"
        d="M10 18a8 8 0 100-16 8 8 0 000 16zm1-11a1 1 0 10-2 0v3.586L7.707 9.293a1 1 0 00-1.414 1.414l3 3a1 1 0 001.414 0l3-3a1 1 0 00-1.414-1.414L11 10.586V7z"
        clip-rule="evenodd"
      />
    </svg>
    """
  end

  defp file_icon_color(name) do
    ext = Path.extname(name) |> String.downcase()
    icon_color_by_ext(ext)
  end

  defp icon_color_by_ext(".ex"), do: "text-purple-400"
  defp icon_color_by_ext(".exs"), do: "text-purple-300"
  defp icon_color_by_ext(".heex"), do: "text-orange-400"
  defp icon_color_by_ext(".js"), do: "text-yellow-400"
  defp icon_color_by_ext(".ts"), do: "text-blue-400"
  defp icon_color_by_ext(".json"), do: "text-yellow-300"
  defp icon_color_by_ext(".md"), do: "text-sky-400"
  defp icon_color_by_ext(".html"), do: "text-orange-500"
  defp icon_color_by_ext(".css"), do: "text-blue-500"
  defp icon_color_by_ext(_), do: "text-ide-text-dim"

  defp file_icon_char(name) do
    ext = Path.extname(name) |> String.downcase()

    case ext do
      ".ex" -> "E"
      ".exs" -> "E"
      ".heex" -> "H"
      ".js" -> "J"
      ".ts" -> "T"
      ".json" -> "{"
      ".md" -> "M"
      _ -> "F"
    end
  end

  defp file_ext(name) do
    case Path.extname(name) do
      "" -> ""
      ext -> ext
    end
  end

  defp tunnel_status_color(:healthy), do: "bg-emerald-400"
  defp tunnel_status_color(:degraded), do: "bg-amber-400 animate-pulse"
  defp tunnel_status_color(:unhealthy), do: "bg-red-400 animate-pulse"
  defp tunnel_status_color(_), do: "bg-slate-500"

  defp tunnel_status_label(:healthy), do: "Tunnel OK"
  defp tunnel_status_label(:degraded), do: "Degraded"
  defp tunnel_status_label(:unhealthy), do: "Tunnel Down"
  defp tunnel_status_label(_), do: "No Tunnel"
end
