defmodule PrismaticWeb.Academy.LabLive do
  @moduledoc """
  Interactive Lab LiveView for Academy exercises.

  Provides a combined workspace where users:
  - View exercise instructions and initial data
  - Submit answers through structured forms
  - Receive real-time validation feedback
  - Track progress through exercise sequences
  - Earn badges upon completion

  Route: /academy/cases/:slug/lab
  """

  use PrismaticWeb, :live_view

  alias PrismaticAcademy.Badges
  alias PrismaticAcademy.Exercises.Catalog
  alias PrismaticAcademy.LabsBridge
  alias PrismaticWeb.Content.MarkdownRenderer

  @impl true
  def mount(%{"slug" => case_slug}, _session, socket) do
    exercises = Catalog.list_for_case(case_slug)
    case_data = load_case_data(case_slug)

    user_id = get_user_id(socket)

    socket =
      socket
      |> assign(:page_title, "Lab: #{case_title(case_data)}")
      |> assign(:case_slug, case_slug)
      |> assign(:case_data, case_data)
      |> assign(:exercises, exercises)
      |> assign(:current_exercise_index, 0)
      |> assign(:current_exercise, List.first(exercises))
      |> assign(:user_id, user_id)
      |> assign(:submission, %{})
      |> assign(:result, nil)
      |> assign(:exercise_results, %{})
      |> assign(:total_earned, 0)
      |> assign(:submitting, false)
      |> assign(:show_hints, false)
      |> assign(:newly_awarded_badges, [])

    {:ok, socket}
  end

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> put_flash(:error, "Invalid lab URL")
      |> push_navigate(to: ~p"/hub/academy")

    {:ok, socket}
  end

  @impl true
  def handle_event("select_exercise", %{"index" => index_str}, socket) do
    index = String.to_integer(index_str)
    exercise = Enum.at(socket.assigns.exercises, index)

    if exercise do
      socket =
        socket
        |> assign(:current_exercise_index, index)
        |> assign(:current_exercise, exercise)
        |> assign(:submission, %{})
        |> assign(:result, nil)
        |> assign(:show_hints, false)

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_event("update_field", %{"field" => field, "value" => value}, socket) do
    submission = Map.put(socket.assigns.submission, field, value)
    {:noreply, assign(socket, :submission, submission)}
  end

  @impl true
  def handle_event("toggle_hints", _params, socket) do
    {:noreply, assign(socket, :show_hints, not socket.assigns.show_hints)}
  end

  @impl true
  def handle_event("submit_exercise", _params, socket) do
    exercise = socket.assigns.current_exercise
    submission = socket.assigns.submission
    user_id = socket.assigns.user_id
    case_slug = socket.assigns.case_slug

    socket = assign(socket, :submitting, true)

    # Execute through LabsBridge
    {:ok, result} = LabsBridge.execute_exercise("mock_session", exercise, submission)

    # Record result as evidence
    LabsBridge.record_result(user_id, case_slug, result)

    # Update exercise results
    validation = result.validation
    exercise_results = Map.put(socket.assigns.exercise_results, exercise.id, validation)

    total_earned =
      exercise_results
      |> Enum.map(fn {_id, v} -> Map.get(v, :earned_points, 0) end)
      |> Enum.sum()

    # Check for badge eligibility
    exercise_scores =
      Map.new(exercise_results, fn {id, v} -> {id, Map.get(v, :earned_points, 0)} end)

    progress = %{
      completed_cases: if(all_exercises_passed?(exercise_results, socket.assigns.exercises), do: [case_slug], else: []),
      exercise_scores: exercise_scores,
      total_points: total_earned
    }

    newly_awarded = Badges.auto_award(user_id, progress)

    socket =
      socket
      |> assign(:result, validation)
      |> assign(:exercise_results, exercise_results)
      |> assign(:total_earned, total_earned)
      |> assign(:submitting, false)
      |> assign(:newly_awarded_badges, newly_awarded)

    {:noreply, socket}
  end

  @impl true
  def handle_event("next_exercise", _params, socket) do
    next_index = socket.assigns.current_exercise_index + 1

    if next_index < length(socket.assigns.exercises) do
      exercise = Enum.at(socket.assigns.exercises, next_index)

      socket =
        socket
        |> assign(:current_exercise_index, next_index)
        |> assign(:current_exercise, exercise)
        |> assign(:submission, %{})
        |> assign(:result, nil)
        |> assign(:show_hints, false)
        |> assign(:newly_awarded_badges, [])

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_event("dismiss_badges", _params, socket) do
    {:noreply, assign(socket, :newly_awarded_badges, [])}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <.page_chrome
      title="Interactive Lab"
      subtitle={"Case: #{case_title(@case_data)}"}
      breadcrumbs={[
        %{label: "Dashboard", href: "/hub/dashboard"},
        %{label: "Academy", href: "/hub/academy"},
        %{label: "Lab"}
      ]}
    >
      <div class="min-h-screen bg-gray-950 text-gray-100">
        <div class="max-w-7xl mx-auto px-6 py-6">
          <!-- Badge Award Notification -->
          <%= if @newly_awarded_badges != [] do %>
            <div class="mb-6 p-4 bg-yellow-500/10 border border-yellow-500/30 rounded-lg">
              <div class="flex items-center justify-between">
                <div class="flex items-center gap-3">
                  <svg class="w-8 h-8 text-yellow-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M5 3v4M3 5h4M6 17v4m-2-2h4m5-16l2.286 6.857L21 12l-5.714 2.143L13 21l-2.286-6.857L5 12l5.714-2.143L13 3z"
                    />
                  </svg>
                  <div>
                    <h3 class="text-lg font-semibold text-yellow-300">Badge Earned!</h3>
                    <p class="text-sm text-yellow-400/80">
                      <%= for award <- @newly_awarded_badges do %>
                        <span class="font-medium">{award.badge_id}</span>
                      <% end %>
                    </p>
                  </div>
                </div>
                <button phx-click="dismiss_badges" class="text-yellow-400 hover:text-yellow-200">
                  <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12" />
                  </svg>
                </button>
              </div>
            </div>
          <% end %>
          
    <!-- Progress Header -->
          <div class="flex items-center justify-between mb-6">
            <div>
              <h1 class="text-2xl font-bold text-white">Interactive Lab</h1>
              <p class="text-sm text-gray-400 mt-1">
                Exercise {@current_exercise_index + 1} of {length(@exercises)} | Points: {@total_earned} / {Catalog.total_points(
                  @case_slug
                )}
              </p>
            </div>
            <div class="flex items-center gap-2">
              <.link
                navigate={~p"/hub/academy/cases/#{@case_slug}"}
                class="px-4 py-2 text-sm font-medium text-gray-300 bg-gray-800 border border-gray-700 rounded-lg hover:bg-gray-700"
              >
                Back to Case
              </.link>
            </div>
          </div>
          
    <!-- Progress Bar -->
          <div class="mb-6">
            <div class="flex items-center gap-2 mb-2">
              <%= for {exercise, idx} <- Enum.with_index(@exercises) do %>
                <button
                  phx-click="select_exercise"
                  phx-value-index={idx}
                  class={exercise_step_class(exercise.id, idx, @current_exercise_index, @exercise_results)}
                >
                  <span class="text-xs">{idx + 1}</span>
                </button>
                <%= if idx < length(@exercises) - 1 do %>
                  <div class={step_connector_class(exercise.id, @exercise_results)}></div>
                <% end %>
              <% end %>
            </div>
          </div>

          <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
            <!-- Exercise Instructions (2 cols) -->
            <div class="lg:col-span-2 space-y-6">
              <%= if @current_exercise do %>
                <!-- Exercise Card -->
                <div class="bg-gray-900 rounded-lg border border-gray-800 p-6">
                  <div class="flex items-center justify-between mb-4">
                    <div>
                      <div class="flex items-center gap-2 mb-1">
                        <h2 class="text-lg font-semibold text-white">{@current_exercise.title}</h2>
                        <span class={difficulty_class(@current_exercise.difficulty)}>
                          {@current_exercise.difficulty}
                        </span>
                      </div>
                      <p class="text-sm text-gray-400">{@current_exercise.description}</p>
                    </div>
                    <div class="text-right">
                      <div class="text-2xl font-bold text-blue-400">{@current_exercise.points}</div>
                      <div class="text-xs text-gray-500">points</div>
                    </div>
                  </div>
                  
    <!-- Instructions -->
                  <div class="bg-gray-950 rounded-lg p-4 mb-4">
                    <h3 class="text-sm font-semibold text-gray-300 mb-2">Instructions</h3>
                    <.prose_content size={:sm}>
                      {MarkdownRenderer.render(@current_exercise.instructions || "", theme: :dark)}
                    </.prose_content>
                  </div>
                  
    <!-- Initial Data -->
                  <%= if @current_exercise.initial_data != %{} do %>
                    <div class="bg-gray-950 rounded-lg p-4 mb-4">
                      <h3 class="text-sm font-semibold text-gray-300 mb-2">Initial Data</h3>
                      <pre class="text-xs text-green-400 font-mono overflow-x-auto"><%= Jason.encode!(@current_exercise.initial_data, pretty: true) %></pre>
                    </div>
                  <% end %>
                  
    <!-- Hints -->
                  <div class="mb-4">
                    <button
                      phx-click="toggle_hints"
                      class="text-sm text-blue-400 hover:text-blue-300 flex items-center gap-1"
                    >
                      <svg
                        class={"w-4 h-4 transition-transform " <> if(@show_hints, do: "rotate-90", else: "")}
                        fill="none"
                        stroke="currentColor"
                        viewBox="0 0 24 24"
                      >
                        <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7" />
                      </svg>
                      {if @show_hints, do: "Hide Hints", else: "Show Hints"} ({length(@current_exercise.hints)})
                    </button>
                    <%= if @show_hints do %>
                      <div class="mt-2 space-y-2">
                        <%= for {hint, idx} <- Enum.with_index(@current_exercise.hints) do %>
                          <div class="flex items-start gap-2 p-2 bg-blue-500/5 rounded border border-blue-500/20">
                            <span class="text-xs font-bold text-blue-400 mt-0.5">{idx + 1}.</span>
                            <span class="text-sm text-blue-300/80">{hint}</span>
                          </div>
                        <% end %>
                      </div>
                    <% end %>
                  </div>
                  
    <!-- Submission Form -->
                  <div class="border-t border-gray-800 pt-4">
                    <h3 class="text-sm font-semibold text-gray-300 mb-3">Your Submission</h3>
                    <.exercise_form
                      exercise={@current_exercise}
                      submission={@submission}
                      submitting={@submitting}
                      result={@result}
                    />
                  </div>
                </div>
                
    <!-- Result -->
                <%= if @result do %>
                  <div class={result_card_class(@result)}>
                    <div class="flex items-center justify-between mb-3">
                      <h3 class="text-lg font-semibold">
                        {if @result.passed, do: "Passed!", else: "Not Yet"}
                      </h3>
                      <div class="text-lg font-bold">
                        {@result.earned_points}/{@result.max_points} points
                      </div>
                    </div>
                    <p class="text-sm mb-3">{@result.feedback}</p>
                    
    <!-- Validation checks -->
                    <div class="space-y-1">
                      <%= for {check_name, passed} <- @result.checks do %>
                        <div class="flex items-center gap-2 text-sm">
                          <%= if passed do %>
                            <svg class="w-4 h-4 text-green-400" fill="currentColor" viewBox="0 0 20 20">
                              <path
                                fill-rule="evenodd"
                                d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                                clip-rule="evenodd"
                              />
                            </svg>
                          <% else %>
                            <svg class="w-4 h-4 text-red-400" fill="currentColor" viewBox="0 0 20 20">
                              <path
                                fill-rule="evenodd"
                                d="M10 18a8 8 0 100-16 8 8 0 000 16zM8.707 7.293a1 1 0 00-1.414 1.414L8.586 10l-1.293 1.293a1 1 0 101.414 1.414L10 11.414l1.293 1.293a1 1 0 001.414-1.414L11.414 10l1.293-1.293a1 1 0 00-1.414-1.414L10 8.586 8.707 7.293z"
                                clip-rule="evenodd"
                              />
                            </svg>
                          <% end %>
                          <span class={if passed, do: "text-green-300", else: "text-red-300"}>
                            {format_check_name(check_name)}
                          </span>
                        </div>
                      <% end %>
                    </div>
                    
    <!-- Next button -->
                    <%= if @result.passed && @current_exercise_index < length(@exercises) - 1 do %>
                      <button
                        phx-click="next_exercise"
                        class="mt-4 px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 text-sm font-medium"
                      >
                        Next Exercise
                      </button>
                    <% end %>
                  </div>
                <% end %>
              <% else %>
                <div class="bg-gray-900 rounded-lg border border-gray-800 p-12 text-center">
                  <p class="text-gray-400">No exercises available for this case.</p>
                </div>
              <% end %>
            </div>
            
    <!-- Sidebar -->
            <div class="space-y-6">
              <!-- Exercise List -->
              <div class="bg-gray-900 rounded-lg border border-gray-800 p-5">
                <h3 class="text-sm font-semibold text-white uppercase tracking-wider mb-3">
                  Exercises
                </h3>
                <div class="space-y-2">
                  <%= for {exercise, idx} <- Enum.with_index(@exercises) do %>
                    <button
                      phx-click="select_exercise"
                      phx-value-index={idx}
                      class={exercise_list_item_class(idx, @current_exercise_index, exercise.id, @exercise_results)}
                    >
                      <div class="flex items-center justify-between">
                        <div class="flex items-center gap-2 min-w-0">
                          <span class="flex-shrink-0 w-5 h-5 flex items-center justify-center rounded-full text-xs bg-gray-700 text-gray-300">
                            {idx + 1}
                          </span>
                          <span class="text-sm truncate">{exercise.title}</span>
                        </div>
                        <div class="flex items-center gap-1 flex-shrink-0">
                          {exercise_status_icon(exercise.id, @exercise_results)}
                          <span class="text-xs text-gray-500">{exercise.points}pt</span>
                        </div>
                      </div>
                    </button>
                  <% end %>
                </div>
              </div>
              
    <!-- Tools Available -->
              <%= if @current_exercise && @current_exercise.tools != [] do %>
                <div class="bg-gray-900 rounded-lg border border-gray-800 p-5">
                  <h3 class="text-sm font-semibold text-white uppercase tracking-wider mb-3">
                    Available Tools
                  </h3>
                  <div class="space-y-2">
                    <%= for tool <- @current_exercise.tools do %>
                      <div class="flex items-center gap-2 p-2 bg-gray-800 rounded text-sm">
                        <svg class="w-4 h-4 text-green-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                          <path
                            stroke-linecap="round"
                            stroke-linejoin="round"
                            stroke-width="2"
                            d="M10.325 4.317c.426-1.756 2.924-1.756 3.35 0a1.724 1.724 0 002.573 1.066c1.543-.94 3.31.826 2.37 2.37a1.724 1.724 0 001.066 2.573c1.756.426 1.756 2.924 0 3.35a1.724 1.724 0 00-1.066 2.573c.94 1.543-.826 3.31-2.37 2.37a1.724 1.724 0 00-2.573 1.066c-.426 1.756-2.924 1.756-3.35 0a1.724 1.724 0 00-2.573-1.066c-1.543.94-3.31-.826-2.37-2.37a1.724 1.724 0 00-1.066-2.573c-1.756-.426-1.756-2.924 0-3.35a1.724 1.724 0 001.066-2.573c-.94-1.543.826-3.31 2.37-2.37.996.608 2.296.07 2.572-1.065z"
                          />
                          <path
                            stroke-linecap="round"
                            stroke-linejoin="round"
                            stroke-width="2"
                            d="M15 12a3 3 0 11-6 0 3 3 0 016 0z"
                          />
                        </svg>
                        <span class="text-gray-300">{format_tool_name(tool)}</span>
                      </div>
                    <% end %>
                  </div>
                </div>
              <% end %>
              
    <!-- Scoring Summary -->
              <div class="bg-gray-900 rounded-lg border border-gray-800 p-5">
                <h3 class="text-sm font-semibold text-white uppercase tracking-wider mb-3">
                  Score
                </h3>
                <div class="text-center py-4">
                  <div class="text-4xl font-bold text-white">{@total_earned}</div>
                  <div class="text-sm text-gray-400 mt-1">
                    of {Catalog.total_points(@case_slug)} points
                  </div>
                  <div class="mt-3 w-full bg-gray-800 rounded-full h-2">
                    <div
                      class="bg-blue-500 h-2 rounded-full transition-all duration-500"
                      style={"width: #{completion_pct(@total_earned, Catalog.total_points(@case_slug))}%"}
                    >
                    </div>
                  </div>
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>
    </.page_chrome>
    """
  end

  # -- Exercise Form Component --

  defp exercise_form(assigns) do
    required_fields = get_in(assigns.exercise.validation_criteria, [:required_fields]) || []

    assigns = assign(assigns, :required_fields, required_fields)

    ~H"""
    <div class="space-y-4">
      <%= for field <- @required_fields do %>
        <div>
          <label class="block text-sm font-medium text-gray-400 mb-1">
            {format_field_name(field)}
          </label>
          <%= if field in ["conclusion", "reasoning", "formal_argument", "methodology"] do %>
            <textarea
              phx-blur="update_field"
              phx-value-field={field}
              value={Map.get(@submission, field, "")}
              rows="4"
              class="w-full bg-gray-800 border border-gray-700 text-gray-200 text-sm rounded-lg px-3 py-2 focus:ring-blue-500 focus:border-blue-500"
              placeholder={"Enter your #{format_field_name(field)}..."}
            ><%= Map.get(@submission, field, "") %></textarea>
          <% else %>
            <input
              type="text"
              phx-blur="update_field"
              phx-value-field={field}
              value={Map.get(@submission, field, "")}
              class="w-full bg-gray-800 border border-gray-700 text-gray-200 text-sm rounded-lg px-3 py-2 focus:ring-blue-500 focus:border-blue-500"
              placeholder={"Enter #{format_field_name(field)}..."}
            />
          <% end %>
        </div>
      <% end %>

      <button
        phx-click="submit_exercise"
        disabled={@submitting || (@result != nil && @result.passed)}
        class="w-full px-4 py-2.5 bg-blue-600 text-white rounded-lg hover:bg-blue-700 disabled:opacity-50 disabled:cursor-not-allowed font-medium text-sm"
      >
        <%= if @submitting do %>
          Evaluating...
        <% else %>
          Submit Answer
        <% end %>
      </button>
    </div>
    """
  end

  # -- Private Helpers --

  defp load_case_data(case_slug) do
    case PrismaticAcademy.get_case(case_slug) do
      {:ok, data} -> data
      {:error, _reason} -> nil
    end
  end

  defp case_title(nil), do: "Lab"
  defp case_title(case_data), do: Map.get(case_data, :title, "Lab")

  defp get_user_id(socket) do
    case Map.get(socket.assigns, :current_user) do
      nil -> "anonymous-#{4 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"
      user -> user |> Map.get(:id, "unknown") |> to_string()
    end
  end

  defp exercise_step_class(exercise_id, idx, current_idx, results) do
    base = "w-8 h-8 rounded-full flex items-center justify-center text-sm font-medium transition-colors"

    cond do
      idx == current_idx ->
        "#{base} bg-blue-600 text-white ring-2 ring-blue-400"

      Map.has_key?(results, exercise_id) and results[exercise_id].passed ->
        "#{base} bg-green-600 text-white"

      Map.has_key?(results, exercise_id) ->
        "#{base} bg-red-600/50 text-red-200"

      true ->
        "#{base} bg-gray-700 text-gray-400 hover:bg-gray-600"
    end
  end

  defp step_connector_class(exercise_id, results) do
    base = "flex-1 h-0.5"

    if Map.has_key?(results, exercise_id) and results[exercise_id].passed do
      "#{base} bg-green-600"
    else
      "#{base} bg-gray-700"
    end
  end

  defp exercise_list_item_class(idx, current_idx, exercise_id, results) do
    base = "w-full p-2 rounded-lg text-left transition-colors"

    cond do
      idx == current_idx ->
        "#{base} bg-blue-600/20 border border-blue-500/30"

      Map.has_key?(results, exercise_id) and results[exercise_id].passed ->
        "#{base} bg-green-500/10 hover:bg-green-500/20"

      Map.has_key?(results, exercise_id) ->
        "#{base} bg-red-500/10 hover:bg-red-500/20"

      true ->
        "#{base} hover:bg-gray-800"
    end
  end

  defp exercise_status_icon(exercise_id, results) do
    assigns = %{exercise_id: exercise_id, results: results}

    ~H"""
    <%= if Map.has_key?(@results, @exercise_id) do %>
      <%= if @results[@exercise_id].passed do %>
        <svg class="w-4 h-4 text-green-400" fill="currentColor" viewBox="0 0 20 20">
          <path
            fill-rule="evenodd"
            d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
            clip-rule="evenodd"
          />
        </svg>
      <% else %>
        <svg class="w-4 h-4 text-red-400" fill="currentColor" viewBox="0 0 20 20">
          <path
            fill-rule="evenodd"
            d="M10 18a8 8 0 100-16 8 8 0 000 16zM8.707 7.293a1 1 0 00-1.414 1.414L8.586 10l-1.293 1.293a1 1 0 101.414 1.414L10 11.414l1.293 1.293a1 1 0 001.414-1.414L11.414 10l1.293-1.293a1 1 0 00-1.414-1.414L10 8.586 8.707 7.293z"
            clip-rule="evenodd"
          />
        </svg>
      <% end %>
    <% end %>
    """
  end

  defp difficulty_class(difficulty) do
    base = "px-2 py-0.5 text-xs font-medium rounded"

    case difficulty do
      :beginner -> "#{base} bg-green-500/10 text-green-300"
      :intermediate -> "#{base} bg-yellow-500/10 text-yellow-300"
      :advanced -> "#{base} bg-red-500/10 text-red-300"
      _ -> "#{base} bg-gray-500/10 text-gray-300"
    end
  end

  defp result_card_class(result) do
    base = "rounded-lg border p-6"

    if result.passed do
      "#{base} bg-green-500/10 border-green-500/30 text-green-300"
    else
      "#{base} bg-red-500/10 border-red-500/30 text-red-300"
    end
  end

  defp format_field_name(field) do
    field
    |> String.replace("_", " ")
    |> String.split(" ")
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp format_check_name(name) do
    name
    |> String.replace("_", " ")
    |> String.split(" ")
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp format_tool_name(tool) do
    tool
    |> String.replace("_", " ")
    |> String.split(" ")
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp completion_pct(earned, total) when total > 0, do: round(earned / total * 100)
  defp completion_pct(_earned, _total), do: 0

  defp all_exercises_passed?(results, exercises) do
    exercise_ids = MapSet.new(exercises, & &1.id)

    passed_ids =
      results
      |> Enum.filter(fn {_id, v} -> v.passed end)
      |> MapSet.new(fn {id, _v} -> id end)

    MapSet.subset?(exercise_ids, passed_ids)
  end
end
