# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Pure function component
defmodule PrismaticWeb.Components.PrismaticUI.WidgetGrid do
  @moduledoc """
  Responsive grid that renders a list of widget contracts using
  `DynamicPanel.dynamic_panel/1`.

  Supports compact density and optional grouping by widget family
  (useful when filter is unset). All interactions bubble up to the
  parent LiveView untouched.
  """
  use Phoenix.Component

  alias Prismatic.PrismaticUI.WidgetContract
  alias PrismaticWeb.Components.PrismaticUI.DynamicPanel

  attr :widgets, :list, required: true
  attr :selected_widget_id, :any, default: nil
  attr :loading_widget_ids, :list, default: []
  attr :compact, :boolean, default: false
  attr :group_by_family, :boolean, default: false
  attr :columns, :integer, default: 3, doc: "Approximate target column count (responsive)."
  attr :class, :string, default: nil
  attr :rest, :global

  @doc "Renders a dashboard grid of dynamic widget panels."
  def widget_grid(assigns) do
    ~H"""
    <div
      data-prismatic-widget-grid
      data-compact={to_string(@compact)}
      class={["flex flex-col gap-6", @class]}
      {@rest}
    >
      <%= if @group_by_family do %>
        <.grouped
          widgets={@widgets}
          selected_widget_id={@selected_widget_id}
          loading_widget_ids={@loading_widget_ids}
          compact={@compact}
          columns={@columns}
        />
      <% else %>
        <.flat
          widgets={@widgets}
          selected_widget_id={@selected_widget_id}
          loading_widget_ids={@loading_widget_ids}
          compact={@compact}
          columns={@columns}
        />
      <% end %>
    </div>
    """
  end

  attr :widgets, :list, required: true
  attr :selected_widget_id, :any, required: true
  attr :loading_widget_ids, :list, required: true
  attr :compact, :boolean, required: true
  attr :columns, :integer, required: true

  defp flat(assigns) do
    ~H"""
    <div class={grid_class(@columns)}>
      <DynamicPanel.dynamic_panel
        :for={widget <- @widgets}
        widget={widget}
        selected={widget.id == @selected_widget_id}
        loading={widget.id in @loading_widget_ids}
        compact={@compact}
      />
    </div>
    <div
      :if={@widgets == []}
      class="rounded-xl border border-dashed border-slate-800/80 bg-slate-950/40 px-4 py-8 text-center"
    >
      <p class="text-[11px] font-mono uppercase tracking-[0.22em] text-slate-500">
        no widgets match current filters
      </p>
    </div>
    """
  end

  attr :widgets, :list, required: true
  attr :selected_widget_id, :any, required: true
  attr :loading_widget_ids, :list, required: true
  attr :compact, :boolean, required: true
  attr :columns, :integer, required: true

  defp grouped(assigns) do
    groups =
      assigns.widgets
      |> Enum.group_by(& &1.family)
      |> Enum.sort_by(fn {family, _} -> family_order(family) end)

    assigns = assign(assigns, :groups, groups)

    ~H"""
    <section :for={{family, group_widgets} <- @groups} class="flex flex-col gap-3">
      <header class="flex items-center justify-between border-b border-slate-800/60 pb-2">
        <span class="text-[10px] font-mono uppercase tracking-[0.22em] text-slate-400">
          family · {family}
        </span>
        <span class="text-[10px] font-mono uppercase tracking-[0.18em] text-slate-500">
          {length(group_widgets)} widgets
        </span>
      </header>
      <div class={grid_class(@columns)}>
        <DynamicPanel.dynamic_panel
          :for={widget <- group_widgets}
          widget={widget}
          selected={widget.id == @selected_widget_id}
          loading={widget.id in @loading_widget_ids}
          compact={@compact}
        />
      </div>
    </section>
    """
  end

  defp grid_class(columns) do
    case columns do
      1 -> "grid grid-cols-1 gap-4"
      2 -> "grid grid-cols-1 gap-4 md:grid-cols-2"
      3 -> "grid grid-cols-1 gap-4 md:grid-cols-2 xl:grid-cols-3"
      _ -> "grid grid-cols-1 gap-4 md:grid-cols-2 xl:grid-cols-3 2xl:grid-cols-4"
    end
  end

  defp family_order(family) do
    Enum.find_index(WidgetContract.families(), &(&1 == family)) || 999
  end
end
