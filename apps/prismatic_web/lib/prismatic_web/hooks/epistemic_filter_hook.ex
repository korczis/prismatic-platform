defmodule PrismaticWeb.Hooks.EpistemicFilterHook do
  @moduledoc """
  LiveView Hook for Real-Time Normative Language Prevention

  Provides LiveView integration for the L3 Linguistic Layer, enabling:
  1. Real-time output filtering in LiveView renders
  2. Form input validation with epistemic checking
  3. Streaming response filtering (LLM chat, etc.)
  4. Client-side warning displays

  ## Usage

  ### In LiveView Module

      defmodule MyAppWeb.ChatLive do
        use MyAppWeb, :live_view

        on_mount PrismaticWeb.Hooks.EpistemicFilterHook

        def mount(_params, _session, socket) do
          {:ok, socket}
        end

        def handle_event("send_message", %{"text" => text}, socket) do
          # Text is automatically checked
          case NormativePrevention.analyze(text) do
            {:ok, %{is_safe: true}} ->
              # Process message
              {:noreply, socket}

            {:ok, analysis} ->
              # Show warning to user
              {:noreply,
                socket
                |> put_flash(:warning, "Message contains authoritative language")
                |> assign(:epistemic_suggestions, analysis.suggestions)}
          end
        end
      end

  ### In Template

      <div id="chat-output"
           phx-hook="EpistemicFilter"
           data-mode="reframe"
           data-show-warnings="true">
        <%= @messages %>
      </div>

  ## Client-Side Hook

  The hook requires the following JavaScript to be included:

      // assets/js/hooks/epistemic_filter.js
      export const EpistemicFilter = {
        mounted() {
          this.mode = this.el.dataset.mode || "warn"
          this.showWarnings = this.el.dataset.showWarnings === "true"

          this.handleEvent("epistemic_violation", (payload) => {
            if (this.showWarnings) {
              this.showViolationWarning(payload)
            }
          })
        },

        showViolationWarning(payload) {
          // Display warning UI
        }
      }
  """

  use Phoenix.Component

  import Phoenix.LiveView

  require Logger

  # ==========================================================================
  # Module Availability Guards
  # ==========================================================================

  @normative_prevention_available Code.ensure_loaded?(PrismaticNabla.L3Linguistic.NormativePrevention)
  @stream_filter_available Code.ensure_loaded?(PrismaticNabla.L3Linguistic.StreamFilter)

  defp normative_prevention_available?, do: @normative_prevention_available
  defp stream_filter_available?, do: @stream_filter_available

  # ==========================================================================
  # Safe Module Wrappers
  # ==========================================================================

  defp safe_normative_prevention_analyze(text, opts \\ []) do
    if @normative_prevention_available do
      PrismaticNabla.L3Linguistic.NormativePrevention.analyze(text, opts)
    else
      {:ok, %{is_safe: true, violation_count: 0, violations: [], epistemic_safety_score: 1.0}}
    end
  end

  defp safe_normative_prevention_reframe(text) do
    if @normative_prevention_available do
      PrismaticNabla.L3Linguistic.NormativePrevention.reframe(text)
    else
      {:ok, %{reframed: text}}
    end
  end

  defp safe_stream_filter_init_state(mode) do
    if @stream_filter_available do
      PrismaticNabla.L3Linguistic.StreamFilter.init_state(mode)
    else
      %{mode: mode, buffer: "", violations: []}
    end
  end

  defp safe_stream_filter_process_chunk(chunk, state, callback) do
    if @stream_filter_available do
      PrismaticNabla.L3Linguistic.StreamFilter.process_chunk(chunk, state, callback)
    else
      {chunk, state}
    end
  end

  defp safe_stream_filter_flush_state(state) do
    if @stream_filter_available do
      PrismaticNabla.L3Linguistic.StreamFilter.flush_state(state)
    else
      {"", state}
    end
  end

  # ==========================================================================
  # on_mount Callback
  # ==========================================================================

  @doc """
  LiveView on_mount callback for epistemic filtering.

  Initializes filter state and attaches event handlers.
  """
  def on_mount(:default, _params, _session, socket) do
    socket =
      if stream_filter_available?() do
        socket
        |> assign(:epistemic_filter_state, safe_stream_filter_init_state(:reframe))
        |> assign(:epistemic_violations, [])
        |> assign(:epistemic_safety_score, 1.0)
        |> attach_hook(:epistemic_before_render, :before_render, &before_render/1)
      else
        socket
        |> assign(:epistemic_filter_state, nil)
        |> assign(:epistemic_violations, [])
        |> assign(:epistemic_safety_score, 1.0)
      end

    {:cont, socket}
  end

  def on_mount(:warn_only, _params, _session, socket) do
    socket =
      if stream_filter_available?() do
        socket
        |> assign(:epistemic_filter_state, safe_stream_filter_init_state(:warn))
        |> assign(:epistemic_violations, [])
        |> assign(:epistemic_safety_score, 1.0)
      else
        socket
        |> assign(:epistemic_filter_state, nil)
        |> assign(:epistemic_violations, [])
        |> assign(:epistemic_safety_score, 1.0)
      end

    {:cont, socket}
  end

  def on_mount(:strict, _params, _session, socket) do
    socket =
      if stream_filter_available?() do
        socket
        |> assign(:epistemic_filter_state, safe_stream_filter_init_state(:reframe))
        |> assign(:epistemic_violations, [])
        |> assign(:epistemic_safety_score, 1.0)
        |> assign(:epistemic_strict_mode, true)
        |> attach_hook(:epistemic_before_render, :before_render, &before_render/1)
      else
        socket
        |> assign(:epistemic_filter_state, nil)
        |> assign(:epistemic_violations, [])
        |> assign(:epistemic_safety_score, 1.0)
        |> assign(:epistemic_strict_mode, true)
      end

    {:cont, socket}
  end

  # ==========================================================================
  # Render Hook
  # ==========================================================================

  defp before_render(socket) do
    if normative_prevention_available?() do
      # Check for any text assigns that need filtering
      filtered_assigns =
        socket.assigns
        |> Enum.filter(fn {key, value} ->
          is_binary(value) and String.length(value) > 10 and should_filter_key?(key)
        end)
        |> Enum.map(fn {key, value} ->
          case safe_normative_prevention_analyze(value, include_suggestions: false) do
            {:ok, %{is_safe: false} = analysis} ->
              case safe_normative_prevention_reframe(value) do
                {:ok, result} ->
                  {key, result.reframed, analysis}

                _ ->
                  {key, value, analysis}
              end

            {:ok, analysis} ->
              {key, value, analysis}

            _ ->
              nil
          end
        end)
        |> Enum.reject(&is_nil/1)

      # Apply filtered values
      Enum.reduce(filtered_assigns, socket, fn {key, value, analysis}, acc ->
        acc
        |> assign(key, value)
        |> update_violations(analysis)
      end)
    else
      socket
    end
  end

  defp should_filter_key?(key) do
    key_str = Atom.to_string(key)

    filterable_patterns = [
      "message",
      "response",
      "output",
      "text",
      "content",
      "description",
      "summary",
      "analysis",
      "result",
      "recommendation"
    ]

    Enum.any?(filterable_patterns, &String.contains?(key_str, &1))
  end

  defp update_violations(socket, analysis) do
    if analysis.violation_count > 0 do
      current = socket.assigns[:epistemic_violations] || []
      new_violations = Enum.take(analysis.violations, 5)

      socket
      |> assign(:epistemic_violations, Enum.take(current ++ new_violations, 10))
      |> assign(:epistemic_safety_score, min(socket.assigns[:epistemic_safety_score] || 1.0, analysis.epistemic_safety_score))
    else
      socket
    end
  end

  # ==========================================================================
  # Component Functions
  # ==========================================================================

  @doc """
  Renders an epistemic safety indicator component.

  ## Example

      <.epistemic_indicator score={@epistemic_safety_score} />
  """
  attr :score, :float, required: true
  attr :show_details, :boolean, default: false
  attr :class, :string, default: ""

  def epistemic_indicator(assigns) do
    level =
      cond do
        assigns.score >= 0.95 -> :excellent
        assigns.score >= 0.85 -> :good
        assigns.score >= 0.70 -> :moderate
        assigns.score >= 0.50 -> :low
        true -> :critical
      end

    color =
      case level do
        :excellent -> "text-green-600"
        :good -> "text-green-500"
        :moderate -> "text-yellow-500"
        :low -> "text-orange-500"
        :critical -> "text-red-500"
      end

    assigns =
      assigns
      |> assign(:level, level)
      |> assign(:color, color)
      |> assign(:percentage, round(assigns.score * 100))

    ~H"""
    <div class={"inline-flex items-center space-x-2 #{@class}"}>
      <span class={"text-sm font-medium #{@color}"}>
        Epistemic Safety: <%= @percentage %>%
      </span>
      <%= if @show_details do %>
        <span class="text-xs text-gray-500">
          (<%= @level %>)
        </span>
      <% end %>
    </div>
    """
  end

  @doc """
  Renders a violation warning component.

  ## Example

      <.epistemic_warning violations={@epistemic_violations} />
  """
  attr :violations, :list, required: true
  attr :dismissable, :boolean, default: true
  attr :class, :string, default: ""

  def epistemic_warning(assigns) do
    ~H"""
    <%= if length(@violations) > 0 do %>
      <div class={"bg-amber-50 border-l-4 border-amber-400 p-4 #{@class}"} role="alert">
        <div class="flex">
          <div class="flex-shrink-0">
            <svg class="h-5 w-5 text-amber-400" viewBox="0 0 20 20" fill="currentColor">
              <path fill-rule="evenodd" d="M8.257 3.099c.765-1.36 2.722-1.36 3.486 0l5.58 9.92c.75 1.334-.213 2.98-1.742 2.98H4.42c-1.53 0-2.493-1.646-1.743-2.98l5.58-9.92zM11 13a1 1 0 11-2 0 1 1 0 012 0zm-1-8a1 1 0 00-1 1v3a1 1 0 002 0V6a1 1 0 00-1-1z" clip-rule="evenodd" />
            </svg>
          </div>
          <div class="ml-3">
            <p class="text-sm text-amber-700 font-medium">
              Epistemic Notice
            </p>
            <p class="text-sm text-amber-600 mt-1">
              Some content has been adjusted for epistemic accuracy.
              <%= length(@violations) %> normative language pattern(s) were detected and reframed.
            </p>
            <ul class="mt-2 text-xs text-amber-600 list-disc list-inside">
              <%= for v <- Enum.take(@violations, 3) do %>
                <li><%= format_violation(v) %></li>
              <% end %>
            </ul>
          </div>
          <%= if @dismissable do %>
            <div class="ml-auto pl-3">
              <button
                type="button"
                class="inline-flex text-amber-400 hover:text-amber-500"
                phx-click="dismiss_epistemic_warning"
              >
                <svg class="h-5 w-5" viewBox="0 0 20 20" fill="currentColor">
                  <path fill-rule="evenodd" d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z" clip-rule="evenodd" />
                </svg>
              </button>
            </div>
          <% end %>
        </div>
      </div>
    <% end %>
    """
  end

  defp format_violation(violation) do
    type_label =
      case violation.type do
        :absolute_claim -> "Absolute claim"
        :imperative_command -> "Imperative command"
        :false_certainty -> "Unqualified certainty"
        :attribution_error -> "Attribution error"
        :overgeneralization -> "Overgeneralization"
        :modal_authority -> "Modal authority"
        _ -> "Pattern"
      end

    "'#{String.slice(violation.matched_text, 0, 30)}...' - #{type_label}"
  end

  # ==========================================================================
  # Helper Functions for LiveView
  # ==========================================================================

  @doc """
  Filters text and updates socket with analysis results.

  Use in handle_event for user-submitted content:

      def handle_event("submit", %{"text" => text}, socket) do
        {safe_text, socket} = filter_and_update(text, socket)
        # Use safe_text...
      end
  """
  @spec filter_and_update(String.t(), Phoenix.LiveView.Socket.t()) ::
          {String.t(), Phoenix.LiveView.Socket.t()}
  def filter_and_update(text, socket) do
    if normative_prevention_available?() do
      case safe_normative_prevention_analyze(text) do
        {:ok, %{is_safe: true}} ->
          {text, socket}

        {:ok, analysis} ->
          case safe_normative_prevention_reframe(text) do
            {:ok, result} ->
              socket =
                socket
                |> update(:epistemic_violations, fn existing ->
                  Enum.take((existing || []) ++ analysis.violations, 10)
                end)
                |> assign(:epistemic_safety_score, analysis.epistemic_safety_score)
                |> push_event("epistemic_violation", %{
                  count: analysis.violation_count,
                  types: Enum.map(analysis.violations, & &1.type) |> Enum.uniq()
                })

              {result.reframed, socket}

            _ ->
              {text, socket}
          end

        _ ->
          {text, socket}
      end
    else
      {text, socket}
    end
  end

  @doc """
  Processes streaming LLM response chunks with epistemic filtering.

  Use in handle_info for streaming responses:

      def handle_info({:llm_chunk, chunk}, socket) do
        {safe_chunk, socket} = process_stream_chunk(chunk, socket)
        {:noreply, update(socket, :response, &(&1 <> safe_chunk))}
      end
  """
  @spec process_stream_chunk(String.t(), Phoenix.LiveView.Socket.t()) ::
          {String.t(), Phoenix.LiveView.Socket.t()}
  def process_stream_chunk(chunk, socket) do
    if stream_filter_available?() do
      state = socket.assigns[:epistemic_filter_state] || safe_stream_filter_init_state(:reframe)

      {safe_chunk, new_state} =
        safe_stream_filter_process_chunk(chunk, state, fn violation ->
          # Handle violation (e.g., log, notify)
          Logger.debug("Stream violation: #{violation.type}")
        end)

      socket = assign(socket, :epistemic_filter_state, new_state)
      {safe_chunk, socket}
    else
      {chunk, socket}
    end
  end

  @doc """
  Flushes the stream filter buffer at end of stream.
  """
  @spec flush_stream(Phoenix.LiveView.Socket.t()) :: {String.t(), Phoenix.LiveView.Socket.t()}
  def flush_stream(socket) do
    if stream_filter_available?() do
      state = socket.assigns[:epistemic_filter_state] || safe_stream_filter_init_state(:reframe)
      {final_chunk, new_state} = safe_stream_filter_flush_state(state)
      socket = assign(socket, :epistemic_filter_state, new_state)
      {final_chunk, socket}
    else
      {"", socket}
    end
  end

  @doc """
  Clears violation history (e.g., on navigation or user action).
  """
  @spec clear_violations(Phoenix.LiveView.Socket.t()) :: Phoenix.LiveView.Socket.t()
  def clear_violations(socket) do
    socket
    |> assign(:epistemic_violations, [])
    |> assign(:epistemic_safety_score, 1.0)
  end
end
