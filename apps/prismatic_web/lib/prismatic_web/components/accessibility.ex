defmodule PrismaticWeb.Components.Accessibility do
  @moduledoc """
  Accessibility enhancement components for Phoenix LiveView.

  Provides WCAG 2.1 AA compliant components for:
  - Live regions for real-time updates
  - Skip navigation links
  - Focus management utilities
  - Screen reader announcements
  - Reduced motion support
  - Chart accessibility descriptions

  ## Usage

      # Add live region for real-time metrics
      <.live_region id="metrics-announcer" politeness="polite">
        Operations per second: <%= @ops_per_second %>
      </.live_region>

      # Skip link at top of page
      <.skip_link target="#main-content" />

      # Chart with accessible description
      <.accessible_chart id="ops-chart" label="Operations over time">
        <:description>
          Line chart showing operations per second over the last 24 hours.
          Current value: <%= @ops_per_second %> ops/s.
          Peak value: <%= @peak_ops %> ops/s at <%= @peak_time %>.
        </:description>
        <canvas id="ops-chart-canvas" />
      </.accessible_chart>

  ## WCAG Compliance

  This module implements:
  - WCAG 2.1 Level AA success criteria
  - WAI-ARIA 1.2 patterns
  - Focus management best practices
  - Screen reader compatibility
  """

  use Phoenix.Component

  alias Phoenix.LiveView.Rendered

  @doc """
  Renders a live region for real-time announcements to screen readers.

  Live regions allow dynamic content updates to be announced by assistive
  technologies without requiring the user to navigate to the updated content.

  ## Politeness Levels

  - `:polite` (default) - Announcement waits for current speech to complete
  - `:assertive` - Announcement interrupts current speech immediately
  - `:off` - Updates are not announced

  ## Examples

      <.live_region id="metrics">
        Current ops: <%= @ops_per_second %>
      </.live_region>

      <.live_region id="alerts" politeness="assertive">
        Critical alert: <%= @alert_message %>
      </.live_region>
  """
  attr :id, :string, required: true, doc: "Unique identifier for the live region"
  attr :politeness, :string, default: "polite", values: ~w(off polite assertive)
  attr :atomic, :boolean, default: true, doc: "Announce entire region or only changes"
  attr :relevant, :string, default: "additions text", doc: "Types of changes to announce"
  attr :visible, :boolean, default: false, doc: "Show region visually (for debugging)"
  attr :class, :string, default: "", doc: "Additional CSS classes"

  slot :inner_block, required: true

  @spec live_region(map()) :: Rendered.t()
  def live_region(assigns) do
    ~H"""
    <div
      id={@id}
      role="status"
      aria-live={@politeness}
      aria-atomic={to_string(@atomic)}
      aria-relevant={@relevant}
      class={[
        @class,
        !@visible && "sr-only"
      ]}
    >
      {render_slot(@inner_block)}
    </div>
    """
  end

  @doc """
  Renders a skip navigation link for keyboard users.

  Skip links allow keyboard users to bypass repetitive navigation
  and jump directly to main content.

  ## Examples

      # At top of layout
      <.skip_link target="#main-content" />

      # Custom label
      <.skip_link target="#search-results" label="Skip to search results" />
  """
  attr :target, :string, required: true, doc: "ID of the target element (with #)"
  attr :label, :string, default: "Skip to main content", doc: "Link text"
  attr :class, :string, default: "", doc: "Additional CSS classes"

  @spec skip_link(map()) :: Rendered.t()
  def skip_link(assigns) do
    ~H"""
    <a
      href={@target}
      class={[
        "sr-only focus:not-sr-only focus:absolute focus:top-4 focus:left-4",
        "focus:z-50 focus:px-4 focus:py-2 focus:bg-indigo-600 focus:text-white",
        "focus:rounded-md focus:shadow-lg focus:outline-none focus:ring-2",
        "focus:ring-indigo-500 focus:ring-offset-2",
        "transition-all duration-200",
        @class
      ]}
    >
      {@label}
    </a>
    """
  end

  @doc """
  Renders an accessible chart container with description support.

  Provides proper ARIA labeling and an optional detailed description
  for screen readers.

  ## Examples

      <.accessible_chart id="revenue-chart" label="Monthly Revenue">
        <:description>
          Bar chart showing monthly revenue from January to December.
        </:description>
        <canvas id="revenue-chart-canvas" />
      </.accessible_chart>
  """
  attr :id, :string, required: true, doc: "Unique chart identifier"
  attr :label, :string, required: true, doc: "Chart title for screen readers"
  attr :class, :string, default: "", doc: "Additional CSS classes"

  slot :inner_block, required: true, doc: "Chart content"
  slot :description, doc: "Detailed chart description for screen readers"

  @spec accessible_chart(map()) :: Rendered.t()
  def accessible_chart(assigns) do
    ~H"""
    <figure
      id={@id}
      role="img"
      aria-label={@label}
      aria-describedby={@description != [] && "#{@id}-description"}
      class={["relative", @class]}
    >
      {render_slot(@inner_block)}
      <figcaption
        :if={@description != []}
        id={"#{@id}-description"}
        class="sr-only"
      >
        {render_slot(@description)}
      </figcaption>
    </figure>
    """
  end

  @doc """
  Renders a visually hidden element that is accessible to screen readers.

  Use for additional context that sighted users can infer from visual cues.

  ## Examples

      <button>
        <.icon name="hero-trash" />
        <.visually_hidden>Delete item</.visually_hidden>
      </button>
  """
  attr :class, :string, default: "", doc: "Additional CSS classes"
  slot :inner_block, required: true

  @spec visually_hidden(map()) :: Rendered.t()
  def visually_hidden(assigns) do
    ~H"""
    <span class={["sr-only", @class]}>
      {render_slot(@inner_block)}
    </span>
    """
  end

  @doc """
  Renders a focus trap container for modals and dialogs.

  Traps keyboard focus within the container until closed.
  Uses Alpine.js x-trap directive when available.

  ## Examples

      <.focus_trap active={@modal_open}>
        <div class="modal">
          Modal content
          <button phx-click="close">Close</button>
        </div>
      </.focus_trap>
  """
  attr :active, :boolean, default: true, doc: "Whether focus trap is active"
  attr :class, :string, default: "", doc: "Additional CSS classes"
  slot :inner_block, required: true

  @spec focus_trap(map()) :: Rendered.t()
  def focus_trap(assigns) do
    ~H"""
    <div
      x-data="{ trapActive: false }"
      x-init={"trapActive = #{@active}"}
      x-trap="trapActive"
      class={@class}
    >
      {render_slot(@inner_block)}
    </div>
    """
  end

  @doc """
  Renders content that respects user's reduced motion preferences.

  Provides a fallback for users who have enabled "reduce motion"
  in their system preferences.

  ## Examples

      <.motion_safe>
        <div class="animate-pulse">Animated content</div>
        <:reduced>
          <div>Static fallback content</div>
        </:reduced>
      </.motion_safe>
  """
  attr :class, :string, default: "", doc: "Additional CSS classes"
  slot :inner_block, required: true, doc: "Animated content"
  slot :reduced, doc: "Fallback for reduced motion preference"

  @spec motion_safe(map()) :: Rendered.t()
  def motion_safe(assigns) do
    ~H"""
    <div class={@class}>
      <div class="motion-safe:block motion-reduce:hidden">
        {render_slot(@inner_block)}
      </div>
      <div :if={@reduced != []} class="motion-safe:hidden motion-reduce:block">
        {render_slot(@reduced)}
      </div>
    </div>
    """
  end

  @doc """
  Renders a keyboard navigation hint for complex widgets.

  Provides visual and screen reader hints for keyboard navigation.

  ## Examples

      <.keyboard_hint keys={["Arrow keys", "Enter", "Escape"]}>
        Use arrow keys to navigate, Enter to select, Escape to close
      </.keyboard_hint>
  """
  attr :keys, :list, required: true, doc: "List of keyboard keys"
  attr :class, :string, default: "", doc: "Additional CSS classes"
  slot :inner_block, required: true, doc: "Description of keyboard interaction"

  @spec keyboard_hint(map()) :: Rendered.t()
  def keyboard_hint(assigns) do
    ~H"""
    <div class={["text-sm text-gray-500 dark:text-gray-400", @class]}>
      <div class="flex flex-wrap gap-2 mb-1">
        <kbd
          :for={key <- @keys}
          class="px-2 py-1 text-xs font-semibold text-gray-800 bg-gray-100
                 border border-gray-200 rounded-lg dark:bg-gray-700
                 dark:text-gray-100 dark:border-gray-600"
        >
          {key}
        </kbd>
      </div>
      <p class="sr-only">
        {render_slot(@inner_block)}
      </p>
    </div>
    """
  end

  @doc """
  Renders an accessible loading indicator with proper announcements.

  ## Examples

      <.loading_indicator loading={@loading} label="Loading data">
        <:complete>
          Data loaded successfully
        </:complete>
      </.loading_indicator>
  """
  attr :loading, :boolean, required: true, doc: "Whether loading is in progress"
  attr :label, :string, default: "Loading", doc: "Loading label for screen readers"
  attr :class, :string, default: "", doc: "Additional CSS classes"
  slot :complete, doc: "Content to announce when loading completes"

  @spec loading_indicator(map()) :: Rendered.t()
  def loading_indicator(assigns) do
    ~H"""
    <div
      role="status"
      aria-busy={to_string(@loading)}
      aria-label={@label}
      class={@class}
    >
      <span :if={@loading} class="sr-only">{@label}...</span>
      <span :if={!@loading && @complete != []} class="sr-only">
        {render_slot(@complete)}
      </span>
      <svg
        :if={@loading}
        class="animate-spin h-5 w-5 text-indigo-600"
        xmlns="http://www.w3.org/2000/svg"
        fill="none"
        viewBox="0 0 24 24"
        aria-hidden="true"
      >
        <circle
          class="opacity-25"
          cx="12"
          cy="12"
          r="10"
          stroke="currentColor"
          stroke-width="4"
        >
        </circle>
        <path
          class="opacity-75"
          fill="currentColor"
          d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
        >
        </path>
      </svg>
    </div>
    """
  end

  @doc """
  Renders an accessible data table with proper ARIA markup.

  Enhances tables with proper semantics for screen readers.

  ## Examples

      <.accessible_table
        id="users-table"
        caption="User accounts"
        sortable={true}
      >
        Table content
      </.accessible_table>
  """
  attr :id, :string, required: true, doc: "Table identifier"
  attr :caption, :string, required: true, doc: "Table caption for screen readers"
  attr :sortable, :boolean, default: false, doc: "Whether table is sortable"
  attr :class, :string, default: "", doc: "Additional CSS classes"
  slot :inner_block, required: true

  @spec accessible_table(map()) :: Rendered.t()
  def accessible_table(assigns) do
    ~H"""
    <div
      id={@id}
      role="region"
      aria-label={@caption}
      tabindex="0"
      class={["overflow-x-auto focus:outline-none focus:ring-2 focus:ring-indigo-500 rounded-lg", @class]}
    >
      <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
        <caption class="sr-only">{@caption}</caption>
        {render_slot(@inner_block)}
      </table>
    </div>
    """
  end

  @doc """
  Announces a message to screen readers immediately.

  Use for important status updates that should be announced
  without visible UI changes.

  ## Examples

      <.announce message="Saved 5 items" />
  """
  attr :message, :string, required: true, doc: "Message to announce"
  attr :politeness, :string, default: "polite", values: ~w(polite assertive)

  @spec announce(map()) :: Rendered.t()
  def announce(assigns) do
    ~H"""
    <div
      role="status"
      aria-live={@politeness}
      aria-atomic="true"
      class="sr-only"
    >
      {@message}
    </div>
    """
  end
end
