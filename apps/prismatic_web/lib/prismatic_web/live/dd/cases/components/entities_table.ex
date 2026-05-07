defmodule PrismaticWeb.DD.Cases.Components.EntitiesTable do
  @moduledoc """
  Grid of entity cards — pure list renderer. Each card surfaces the
  entity name, type, risk badge (when `entity.analysis["risk_assessment"]`
  is populated), URL identifiers, non-URL identifiers, three optional
  analysis chips (identity_verification / digital_footprint /
  nabla_compliance), counter row (IDs / docs / analyses) and three action
  buttons (Details / Labs / Investigate).

  The component assumes `@filtered_entities` is non-empty — empty-state
  branches stay at the parent (`entities_tab/1`).

  Extracted from `PrismaticWeb.DD.CasesLiveNew.entities_tab/1` (Phase 6).
  """

  use PrismaticWeb, :html

  import PrismaticWeb.DD.Cases.Helpers.Badges,
    only: [
      entity_icon_class: 1,
      entity_icon: 1,
      entity_risk_class: 1,
      social_icon_class: 1,
      social_icon_letter: 1
    ]

  import PrismaticWeb.DD.Cases.Helpers.Formatting,
    only: [identifier_display_key: 1, identifier_is_url?: 1]

  attr :filtered_entities, :list, required: true

  def entities_table(assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-2 gap-3 sm:gap-4">
      <%= for entity <- @filtered_entities do %>
        <div class="border border-white/5 rounded-lg p-3 sm:p-4 hover:border-white/10 active:border-white/10 transition-all">
          <!-- Entity Header -->
          <div class="flex items-start justify-between mb-3">
            <div class="flex items-center gap-3">
              <span class={entity_icon_class(entity.type)}>{entity_icon(entity.type)}</span>
              <div>
                <.link
                  navigate={~p"/hub/dd/entities/#{entity.id}"}
                  class="font-medium text-white hover:text-blue-400"
                >
                  {entity.name}
                </.link>
                <div class="text-xs text-gray-500">{String.capitalize(to_string(entity.type))}</div>
              </div>
            </div>
            <div class="flex items-center gap-1.5">
              <%= if entity.analysis["risk_assessment"] do %>
                <% risk = get_in(entity.analysis, ["risk_assessment", "results", "overall_risk"]) %>
                <%= if risk do %>
                  <span class={[
                    "px-2 py-0.5 text-[10px] font-semibold rounded border",
                    entity_risk_class(risk)
                  ]}>
                    {risk}
                  </span>
                <% end %>
              <% end %>
              <button
                phx-click="remove_entity"
                phx-value-id={entity.id}
                class="p-1 text-gray-500 hover:text-indigo-400 rounded hover:bg-indigo-500/10"
                title="Remove from case"
              >
                <svg class="w-3.5 h-3.5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12" />
                </svg>
              </button>
            </div>
          </div>
          
    <!-- Key Identifiers -->
          <%= if map_size(entity.identifiers) > 0 do %>
            <div class="space-y-1.5 mb-3">
              <%= for {k, v} <- entity.identifiers, identifier_is_url?(v) do %>
                <a
                  href={v}
                  target="_blank"
                  rel="noopener"
                  class="flex items-center gap-2 text-xs text-gray-400 hover:text-blue-400 group"
                >
                  <span class={[
                    "flex items-center justify-center w-5 h-5 rounded text-[9px] font-bold flex-shrink-0",
                    social_icon_class(k)
                  ]}>
                    {social_icon_letter(k)}
                  </span>
                  <span class="truncate group-hover:text-blue-400">{identifier_display_key(k)}</span>
                  <svg
                    class="w-3 h-3 flex-shrink-0 opacity-0 group-hover:opacity-100"
                    fill="none"
                    stroke="currentColor"
                    viewBox="0 0 24 24"
                  >
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M10 6H6a2 2 0 00-2 2v10a2 2 0 002 2h10a2 2 0 002-2v-4M14 4h6m0 0v6m0-6L10 14"
                    />
                  </svg>
                </a>
              <% end %>
              <!-- Non-URL identifiers -->
              <div class="flex flex-wrap gap-1.5 mt-1">
                <%= for {k, v} <- Enum.take(Enum.reject(entity.identifiers, fn {_k, v} -> identifier_is_url?(v) end), 4) do %>
                  <span class="px-1.5 py-0.5 text-[10px] bg-white/5 rounded text-gray-400" title={"#{k}: #{v}"}>
                    {identifier_display_key(k)}: <span class="text-gray-300">{String.slice(to_string(v), 0, 30)}</span>
                  </span>
                <% end %>
              </div>
            </div>
          <% end %>
          
    <!-- Analysis Summary -->
          <%= if entity.analysis != %{} && map_size(entity.analysis) > 0 do %>
            <div class="flex flex-wrap gap-1.5 mb-3">
              <%= if entity.analysis["identity_verification"] do %>
                <% verification = get_in(entity.analysis, ["identity_verification", "results", "verification_status"]) %>
                <%= if verification do %>
                  <span class="px-1.5 py-0.5 text-[10px] rounded bg-green-500/10 text-green-400">
                    ID: {verification}
                  </span>
                <% end %>
              <% end %>
              <%= if entity.analysis["digital_footprint"] do %>
                <% score = get_in(entity.analysis, ["digital_footprint", "results", "footprint_score"]) %>
                <%= if score do %>
                  <span class="px-1.5 py-0.5 text-[10px] rounded bg-purple-500/10 text-purple-400">
                    Footprint: {score}/10
                  </span>
                <% end %>
              <% end %>
              <%= if entity.analysis["nabla_compliance"] do %>
                <% trinity = get_in(entity.analysis, ["nabla_compliance", "results", "trinity_gate"]) %>
                <%= if trinity do %>
                  <span class={[
                    "px-1.5 py-0.5 text-[10px] rounded",
                    if(trinity == "PASS",
                      do: "bg-emerald-500/10 text-emerald-400",
                      else: "bg-indigo-500/10 text-indigo-400"
                    )
                  ]}>
                    Trinity: {trinity}
                  </span>
                <% end %>
              <% end %>
            </div>
          <% end %>
          
    <!-- Stats & Actions Row -->
          <div class="flex items-center justify-between pt-2 border-t border-white/5">
            <div class="flex items-center gap-3 text-[10px] text-gray-500">
              <span>{map_size(entity.identifiers)} IDs</span>
              <span>{length(entity.documents)} docs</span>
              <span>{map_size(entity.analysis)} analyses</span>
            </div>
            <div class="flex items-center gap-1">
              <.link
                navigate={~p"/hub/dd/entities/#{entity.id}"}
                class="px-2 py-1 text-[10px] text-blue-400 hover:bg-blue-500/10 rounded"
              >
                Details
              </.link>
              <button
                phx-click="investigate_entity_labs"
                phx-value-entity_id={entity.id}
                class="px-2 py-1 text-[10px] text-purple-400 hover:bg-purple-500/10 rounded"
                title="Try in Labs"
              >
                Labs
              </button>
              <button
                phx-click="quick_investigate_entity"
                phx-value-entity_id={entity.id}
                class="px-2 py-1 text-[10px] text-indigo-400 hover:bg-indigo-500/10 rounded"
              >
                Investigate
              </button>
            </div>
          </div>
        </div>
      <% end %>
    </div>
    """
  end
end
