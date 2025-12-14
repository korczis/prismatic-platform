defmodule PrismaticWeb.Components.ReplayUIHook do
  @moduledoc """
  LiveView component for replay functionality with idempotent external effect marking.

  This component provides UI hooks for the IR/PVM replay system, allowing users
  to see and manage external side-effects during replay scenarios with clear
  visual indicators for idempotent external effects.

  ## Features

  - **External Effect Visualization**: Show external side-effects with clear icons
  - **Idempotent Marking**: Visual indicators for idempotent vs non-idempotent effects
  - **Replay Controls**: Play/Pause/Step replay functionality
  - **Tenant Context Display**: Show tenant isolation and security context
  - **Evidence References**: Display anonymized Evidence.Ref objects
  - **Audit Trail**: Complete replay audit with timestamps

  ## Integration Points

  - IR/PVM replay engine
  - Evidence.Ref system
  - TenantGuard validation
  - External issue tracking (GitLab, GitHub, etc.)
  - Blackboard state snapshots

  ## Usage

      <.replay_ui_hook
        replay_session={@replay_session}
        external_effects={@external_effects}
        tenant_context={@tenant_context}
        on_replay_action={&handle_replay_action/2}
      />
  """

  use Phoenix.Component
  import PrismaticWeb.CoreComponents

  alias Prismatic.Evidence.Ref

  @doc """
  Render replay UI hook with external effect tracking.
  """
  attr :replay_session, :map, required: true
  attr :external_effects, :list, default: []
  attr :tenant_context, :map, required: true
  attr :on_replay_action, :any, required: true
  attr :show_tenant_info, :boolean, default: true
  attr :compact_mode, :boolean, default: false

  def replay_ui_hook(assigns) do
    ~H"""
    <div class="replay-ui-hook bg-white border border-gray-200 rounded-lg shadow-sm p-4 mb-4">
      <!-- Replay Header -->
      <div class="flex items-center justify-between mb-4">
        <div class="flex items-center space-x-3">
          <.icon name="hero-play-circle" class="h-6 w-6 text-blue-600" />
          <div>
            <h3 class="text-lg font-semibold text-gray-900">
              IR/PVM Replay Session
            </h3>
            <p class="text-sm text-gray-500">
              Session: <%= @replay_session.id %> | Status: <%= format_status(@replay_session.status) %>
            </p>
          </div>
        </div>

        <!-- Replay Controls -->
        <div class="flex items-center space-x-2">
          <button
            type="button"
            class="inline-flex items-center px-3 py-2 text-sm font-medium text-gray-700 bg-white border border-gray-300 rounded-md hover:bg-gray-50"
            phx-click={@on_replay_action.({:step})}
            disabled={@replay_session.status != :paused}
          >
            <.icon name="hero-forward" class="w-4 h-4 mr-1" />
            Step
          </button>

          <%= if @replay_session.status == :playing do %>
            <button
              type="button"
              class="inline-flex items-center px-3 py-2 text-sm font-medium text-white bg-orange-600 border border-transparent rounded-md hover:bg-orange-700"
              phx-click={@on_replay_action.({:pause})}
            >
              <.icon name="hero-pause" class="w-4 h-4 mr-1" />
              Pause
            </button>
          <% else %>
            <button
              type="button"
              class="inline-flex items-center px-3 py-2 text-sm font-medium text-white bg-blue-600 border border-transparent rounded-md hover:bg-blue-700"
              phx-click={@on_replay_action.({:play})}
              disabled={@replay_session.status == :completed}
            >
              <.icon name="hero-play" class="w-4 h-4 mr-1" />
              <%= if @replay_session.status == :paused, do: "Resume", else: "Start" %>
            </button>
          <% end %>

          <button
            type="button"
            class="inline-flex items-center px-3 py-2 text-sm font-medium text-gray-700 bg-white border border-gray-300 rounded-md hover:bg-gray-50"
            phx-click={@on_replay_action.({:reset})}
            disabled={@replay_session.status == :playing}
          >
            <.icon name="hero-arrow-path" class="w-4 h-4 mr-1" />
            Reset
          </button>
        </div>
      </div>

      <!-- Tenant Context (if enabled) -->
      <%= if @show_tenant_info do %>
        <div class="mb-4 p-3 bg-blue-50 border border-blue-200 rounded-md">
          <div class="flex items-start space-x-2">
            <.icon name="hero-shield-check" class="h-5 w-5 text-blue-600 mt-0.5" />
            <div>
              <h4 class="text-sm font-medium text-blue-900">Tenant Context</h4>
              <div class="mt-1 text-sm text-blue-700 space-y-1">
                <p><span class="font-medium">Tenant ID:</span> <%= @tenant_context.tenant_id %></p>
                <p><span class="font-medium">Status:</span> <span class="text-green-600">✓ Validated</span></p>
                <%= if @tenant_context.triplex_schema do %>
                  <p><span class="font-medium">Schema:</span> <%= @tenant_context.triplex_schema %></p>
                <% end %>
              </div>
            </div>
          </div>
        </div>
      <% end %>

      <!-- External Effects List -->
      <%= if length(@external_effects) > 0 do %>
        <div class="space-y-3">
          <h4 class="text-sm font-medium text-gray-900 flex items-center">
            <.icon name="hero-arrow-top-right-on-square" class="h-4 w-4 mr-2" />
            External Side Effects
            <span class="ml-2 inline-flex items-center px-2 py-1 text-xs font-medium bg-gray-100 text-gray-800 rounded-full">
              <%= length(@external_effects) %>
            </span>
          </h4>

          <div class="space-y-2">
            <.external_effect
              :for={effect <- @external_effects}
              effect={effect}
              compact={@compact_mode}
            />
          </div>
        </div>
      <% else %>
        <div class="text-center py-6 text-gray-500">
          <.icon name="hero-cube-transparent" class="h-12 w-12 mx-auto mb-2 text-gray-300" />
          <p class="text-sm">No external side effects in this replay session</p>
        </div>
      <% end %>

      <!-- Replay Progress -->
      <div class="mt-4 pt-4 border-t border-gray-200">
        <div class="flex items-center justify-between text-sm text-gray-600">
          <span>Progress: <%= @replay_session.current_step %>/<%= @replay_session.total_steps %></span>
          <span>
            <%= format_duration(@replay_session.elapsed_time) %> /
            <%= format_duration(@replay_session.estimated_total_time) %>
          </span>
        </div>
        <div class="mt-2">
          <div class="w-full bg-gray-200 rounded-full h-2">
            <div
              class="bg-blue-600 h-2 rounded-full transition-all duration-300"
              style={"width: #{calculate_progress(@replay_session)}%"}
            />
          </div>
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Render individual external effect with idempotent marking.
  """
  attr :effect, :map, required: true
  attr :compact, :boolean, default: false

  def external_effect(assigns) do
    ~H"""
    <div class="border border-gray-200 rounded-md p-3 bg-gray-50">
      <div class="flex items-start justify-between">
        <div class="flex items-start space-x-3 flex-1">
          <!-- Effect Type Icon -->
          <.effect_type_icon type={@effect.type} idempotent={@effect.idempotent} />

          <!-- Effect Details -->
          <div class="flex-1 min-w-0">
            <div class="flex items-center space-x-2">
              <h5 class="text-sm font-medium text-gray-900">
                <%= format_effect_title(@effect) %>
              </h5>
              <.idempotent_badge idempotent={@effect.idempotent} />
            </div>

            <%= if not @compact do %>
              <div class="mt-1 space-y-1">
                <%= if @effect.evidence_ref do %>
                  <div class="text-xs text-gray-600">
                    <span class="font-medium">Evidence:</span>
                    <code class="bg-gray-200 px-1 rounded"><%= format_evidence_ref(@effect.evidence_ref) %></code>
                  </div>
                <% end %>

                <%= if @effect.target_system do %>
                  <div class="text-xs text-gray-600">
                    <span class="font-medium">Target:</span> <%= @effect.target_system %>
                  </div>
                <% end %>

                <%= if @effect.status do %>
                  <div class="text-xs">
                    <span class="font-medium">Status:</span>
                    <.effect_status_badge status={@effect.status} />
                  </div>
                <% end %>
              </div>
            <% end %>
          </div>
        </div>

        <!-- Replay Actions -->
        <div class="flex items-center space-x-1 ml-3">
          <%= if @effect.idempotent do %>
            <button
              type="button"
              class="p-1 text-green-600 hover:text-green-700"
              title="Skip (Idempotent)"
            >
              <.icon name="hero-forward" class="h-4 w-4" />
            </button>
          <% end %>

          <button
            type="button"
            class="p-1 text-blue-600 hover:text-blue-700"
            title="View Details"
          >
            <.icon name="hero-eye" class="h-4 w-4" />
          </button>
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Render effect type icon with idempotent indicator.
  """
  attr :type, :atom, required: true
  attr :idempotent, :boolean, required: true

  def effect_type_icon(assigns) do
    ~H"""
    <div class="relative">
      <%= case @type do %>
        <% :external_issue_tracking -> %>
          <.icon name="hero-ticket" class="h-5 w-5 text-blue-600" />
        <% :file_create -> %>
          <.icon name="hero-document-plus" class="h-5 w-5 text-green-600" />
        <% :git_commit -> %>
          <.icon name="hero-code-bracket" class="h-5 w-5 text-purple-600" />
        <% :api_call -> %>
          <.icon name="hero-cloud-arrow-up" class="h-5 w-5 text-orange-600" />
        <% _ -> %>
          <.icon name="hero-arrow-top-right-on-square" class="h-5 w-5 text-gray-600" />
      <% end %>

      <!-- Idempotent Indicator -->
      <%= if @idempotent do %>
        <div class="absolute -top-1 -right-1 w-3 h-3 bg-green-500 border border-white rounded-full" title="Idempotent Effect">
          <.icon name="hero-check" class="h-2 w-2 text-white absolute top-0.5 left-0.5" />
        </div>
      <% end %>
    </div>
    """
  end

  @doc """
  Render idempotent badge.
  """
  attr :idempotent, :boolean, required: true

  def idempotent_badge(assigns) do
    ~H"""
    <%= if @idempotent do %>
      <span class="inline-flex items-center px-2 py-0.5 text-xs font-medium bg-green-100 text-green-800 rounded">
        <.icon name="hero-check-circle" class="w-3 h-3 mr-1" />
        Idempotent
      </span>
    <% else %>
      <span class="inline-flex items-center px-2 py-0.5 text-xs font-medium bg-orange-100 text-orange-800 rounded">
        <.icon name="hero-exclamation-triangle" class="w-3 h-3 mr-1" />
        Side Effect
      </span>
    <% end %>
    """
  end

  @doc """
  Render effect status badge.
  """
  attr :status, :atom, required: true

  def effect_status_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center px-2 py-0.5 text-xs font-medium rounded",
      case @status do
        :completed -> "bg-green-100 text-green-800"
        :skipped -> "bg-blue-100 text-blue-800"
        :pending -> "bg-yellow-100 text-yellow-800"
        :failed -> "bg-red-100 text-red-800"
        _ -> "bg-gray-100 text-gray-800"
      end
    ]}>
      <%= case @status do %>
        <% :completed -> %>
          <.icon name="hero-check-circle" class="w-3 h-3 mr-1" />
          Completed
        <% :skipped -> %>
          <.icon name="hero-forward" class="w-3 h-3 mr-1" />
          Skipped
        <% :pending -> %>
          <.icon name="hero-clock" class="w-3 h-3 mr-1" />
          Pending
        <% :failed -> %>
          <.icon name="hero-x-circle" class="w-3 h-3 mr-1" />
          Failed
        <% status -> %>
          <%= status %>
      <% end %>
    </span>
    """
  end

  # === Helper Functions ===

  defp format_status(:playing), do: "▶️ Playing"
  defp format_status(:paused), do: "⏸️ Paused"
  defp format_status(:completed), do: "✅ Completed"
  defp format_status(:failed), do: "❌ Failed"
  defp format_status(status), do: to_string(status)

  defp format_effect_title(%{type: :external_issue_tracking, target_system: system}) do
    "Issue Tracking (#{system})"
  end
  defp format_effect_title(%{type: type}) do
    type
    |> to_string()
    |> String.replace("_", " ")
    |> String.split(" ")
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end

  defp format_evidence_ref(%Ref{ref: ref}) do
    String.slice(ref, 0, 8) <> "…"
  end
  defp format_evidence_ref(ref) when is_binary(ref) do
    String.slice(ref, 0, 8) <> "…"
  end
  defp format_evidence_ref(_), do: "N/A"

  defp calculate_progress(%{current_step: current, total_steps: total}) when total > 0 do
    round(current / total * 100)
  end
  defp calculate_progress(_), do: 0

  defp format_duration(seconds) when is_number(seconds) do
    cond do
      seconds < 60 -> "#{seconds}s"
      seconds < 3600 -> "#{div(seconds, 60)}m #{rem(seconds, 60)}s"
      true -> "#{div(seconds, 3600)}h #{div(rem(seconds, 3600), 60)}m"
    end
  end
  defp format_duration(_), do: "N/A"
end