defmodule PrismaticWeb.DD.Cases.Components.EntitiesAddModal do
  @moduledoc """
  Conditional add-entity panel: when `@show_add_entity` is true, lists
  every available entity NOT already in `@case_entity_ids` as a clickable
  button that fires `phx-click="add_entity_to_case"`. The visibility
  gate moves into the component so the parent always renders a single
  `<.entities_add_modal …/>` tag.

  Extracted from `PrismaticWeb.DD.CasesLiveNew.entities_tab/1` (Phase 6).
  """

  use PrismaticWeb, :html

  import PrismaticWeb.DD.Cases.Helpers.Badges,
    only: [entity_icon_class: 1, entity_icon: 1]

  attr :show_add_entity, :boolean, required: true
  attr :available_entities, :list, required: true
  attr :case_entity_ids, :list, required: true

  def entities_add_modal(assigns) do
    ~H"""
    <%= if @show_add_entity do %>
      <div class="mb-4 p-4 bg-blue-500/10 rounded-lg border border-blue-500/20">
        <h4 class="text-sm font-medium text-white mb-3">Add Entity to Case</h4>
        <div class="grid grid-cols-1 lg:grid-cols-2 gap-3 max-h-60 overflow-y-auto">
          <%= for entity <- @available_entities, entity.id not in @case_entity_ids do %>
            <button
              phx-click="add_entity_to_case"
              phx-value-entity_id={entity.id}
              class="flex items-center gap-2 p-2 text-left rounded-lg border border-white/5 hover:bg-blue-900/40 transition-colors"
            >
              <span class={entity_icon_class(entity.type)}>{entity_icon(entity.type)}</span>
              <div>
                <div class="text-sm font-medium text-white">{entity.name}</div>
                <div class="text-xs text-gray-400">{entity.type}</div>
              </div>
            </button>
          <% end %>
        </div>
      </div>
    <% end %>
    """
  end
end
