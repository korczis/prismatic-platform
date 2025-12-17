defmodule PrismaticWeb.Components.CandidateShortlistPanel do
  @moduledoc """
  LiveView component for displaying candidate shortlist with match scores.

  Shows top 3-10 candidates who might match the visitor's behavioral profile,
  with clear probabilistic disclaimers about the hypothetical nature of matches.

  ## Features
  - Top candidates sorted by match score
  - LinkedIn profile links (when available)
  - Job titles and current status
  - Match scores with visual indicators
  - Mobile-responsive card design
  - Probabilistic disclaimer prominently displayed
  """

  use Phoenix.Component

  @doc """
  Renders the candidate shortlist panel with match scores.

  ## Examples

      <.candidate_shortlist_panel
        candidates={@scored_candidates}
        session_id={@session_id}
        max_display={5}
      />
  """
  attr :candidates, :list, default: []
  attr :session_id, :string, required: true
  attr :max_display, :integer, default: 10
  attr :class, :string, default: ""

  def candidate_shortlist_panel(assigns) do
    # Sort and limit candidates
    sorted_candidates =
      assigns.candidates
      |> Enum.sort_by(&Map.get(&1, :match_score, 0), :desc)
      |> Enum.take(assigns.max_display)

    assigns = assign(assigns, :sorted_candidates, sorted_candidates)

    ~H"""
    <div class={[
      "bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700",
      @class
    ]}>
      <div class="p-4 border-b border-gray-200 dark:border-gray-700">
        <div class="flex items-center justify-between">
          <div>
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
              Candidate Shortlist
            </h3>
            <p class="text-sm text-gray-500 dark:text-gray-400 mt-1">
              Hypothetical matches based on behavioral similarity
            </p>
          </div>
          <div class="flex items-center gap-2">
            <span class="text-xs text-gray-500 dark:text-gray-400">
              Top {length(@sorted_candidates)} matches
            </span>
            <div class="relative group">
              <svg
                class="w-5 h-5 text-gray-400 hover:text-gray-600 dark:hover:text-gray-300 cursor-help"
                fill="currentColor"
                viewBox="0 0 20 20"
              >
                <path
                  fill-rule="evenodd"
                  d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-7-4a1 1 0 11-2 0 1 1 0 012 0zM9 9a1 1 0 000 2v3a1 1 0 001 1h1a1 1 0 100-2v-3a1 1 0 00-1-1H9z"
                  clip-rule="evenodd"
                />
              </svg>
              <div class="absolute right-0 top-6 w-96 p-3 bg-gray-900 dark:bg-gray-700 text-white text-xs rounded-lg shadow-lg opacity-0 invisible group-hover:opacity-100 group-hover:visible transition-all duration-200 z-50">
                <p class="font-semibold mb-2">⚠️ HYPOTHETICAL MATCHES</p>
                <p class="mb-2">
                  These are potential candidate profiles that might exhibit similar behavioral patterns. NOT confirmed visitor identifications.
                </p>
                <p>
                  Match scores indicate behavioral similarity, not actual visitor identity. Use for prioritization only.
                </p>
                <div class="absolute top-[-6px] right-2 border-4 border-transparent border-b-gray-900 dark:border-b-gray-700">
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Prominent Disclaimer -->
      <div class="px-4 pt-4">
        <div class="p-3 bg-amber-50 dark:bg-amber-900/20 border border-amber-300 dark:border-amber-700 rounded-lg">
          <div class="flex">
            <svg
              class="w-5 h-5 text-amber-600 dark:text-amber-400 mt-0.5 mr-2 flex-shrink-0"
              fill="currentColor"
              viewBox="0 0 20 20"
            >
              <path
                fill-rule="evenodd"
                d="M8.257 3.099c.765-1.36 2.722-1.36 3.486 0l5.58 9.92c.75 1.334-.213 2.98-1.742 2.98H4.42c-1.53 0-2.493-1.646-1.743-2.98l5.58-9.92zM11 13a1 1 0 11-2 0 1 1 0 012 0zm-1-8a1 1 0 00-1 1v3a1 1 0 002 0V6a1 1 0 00-1-1z"
                clip-rule="evenodd"
              />
            </svg>
            <div>
              <p class="text-sm font-semibold text-amber-800 dark:text-amber-200">
                ⚠️ PROBABILISTIC INFERENCE (not confirmed visitor)
              </p>
              <p class="text-xs text-amber-700 dark:text-amber-300 mt-1">
                These profiles represent hypothetical matches based on behavioral patterns.
                Cannot identify actual visitors. Use for outreach prioritization only.
              </p>
            </div>
          </div>
        </div>
      </div>

      <div class="p-4">
        <%= if Enum.empty?(@sorted_candidates) do %>
          <div class="text-center py-8">
            <svg
              class="w-12 h-12 mx-auto text-gray-300 dark:text-gray-600 mb-4"
              fill="none"
              viewBox="0 0 24 24"
              stroke="currentColor"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M17 20h5v-2a3 3 0 00-5.356-1.857M17 20H7m10 0v-2c0-.656-.126-1.283-.356-1.857M7 20H2v-2a3 3 0 015.356-1.857M7 20v-2c0-.656.126-1.283.356-1.857m0 0a5.002 5.002 0 019.288 0M15 7a3 3 0 11-6 0 3 3 0 016 0zm6 3a2 2 0 11-4 0 2 2 0 014 0zM7 10a2 2 0 11-4 0 2 2 0 014 0z"
              />
            </svg>
            <p class="text-gray-500 dark:text-gray-400">
              No candidate matches available
            </p>
            <p class="text-sm text-gray-400 dark:text-gray-500 mt-2">
              Insufficient data for behavioral matching
            </p>
          </div>
        <% else %>
          <div class="space-y-3">
            <%= for {candidate, index} <- Enum.with_index(@sorted_candidates) do %>
              <.candidate_card
                candidate={candidate}
                rank={index + 1}
              />
            <% end %>
          </div>
          
    <!-- Accuracy Notice -->
          <div class="mt-4 p-3 bg-gray-50 dark:bg-gray-700/50 rounded-lg">
            <div class="flex items-start">
              <svg
                class="w-4 h-4 text-gray-500 dark:text-gray-400 mt-0.5 mr-2 flex-shrink-0"
                fill="currentColor"
                viewBox="0 0 20 20"
              >
                <path
                  fill-rule="evenodd"
                  d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-7 4a1 1 0 11-2 0 1 1 0 012 0zm-1-8a1 1 0 00-1 1v3a1 1 0 002 0V6a1 1 0 00-1-1z"
                  clip-rule="evenodd"
                />
              </svg>
              <div>
                <p class="text-xs text-gray-600 dark:text-gray-300">
                  <span class="font-medium">Match Accuracy:</span> These scores represent behavioral similarity patterns,
                  not identity confirmation. Actual match rates vary 5-15% depending on data quality.
                </p>
              </div>
            </div>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  @doc false
  attr :candidate, :map, required: true
  attr :rank, :integer, required: true

  defp candidate_card(assigns) do
    match_score_val = Map.get(assigns.candidate, :match_score, 0)
    match_percentage = round(match_score_val * 100)
    score_color = get_score_color(match_score_val)

    assigns =
      assigns
      |> assign(:match_score, match_score_val)
      |> assign(:match_percentage, match_percentage)
      |> assign(:score_color, score_color)

    ~H"""
    <div class="p-4 bg-gray-50 dark:bg-gray-700/50 rounded-lg border border-gray-200 dark:border-gray-600 hover:shadow-md transition-shadow">
      <div class="flex items-start justify-between">
        <div class="flex items-start gap-3 flex-1">
          <!-- Rank Badge -->
          <div class={[
            "w-10 h-10 rounded-full flex items-center justify-center font-bold text-sm",
            rank_badge_color(@rank)
          ]}>
            #{@rank}
          </div>
          
    <!-- Candidate Info -->
          <div class="flex-1">
            <div class="flex items-start justify-between">
              <div>
                <h4 class="font-medium text-gray-900 dark:text-white">
                  {Map.get(@candidate, :name, "Anonymous Profile")}
                </h4>
                <p class="text-sm text-gray-600 dark:text-gray-300 mt-0.5">
                  {Map.get(@candidate, :title, "Role not specified")}
                </p>
                <%= if Map.get(@candidate, :company) do %>
                  <p class="text-xs text-gray-500 dark:text-gray-400 mt-0.5">
                    {Map.get(@candidate, :company)}
                  </p>
                <% end %>
              </div>
              
    <!-- Match Score -->
              <div class="text-right ml-4">
                <div class={[
                  "text-2xl font-bold",
                  @score_color.text
                ]}>
                  {@match_percentage}%
                </div>
                <p class="text-xs text-gray-500 dark:text-gray-400">
                  match score
                </p>
              </div>
            </div>
            
    <!-- Match Indicators -->
            <% match_reasons = Map.get(@candidate, :match_reasons, []) %>
            <%= if match_reasons != [] && not Enum.empty?(match_reasons) do %>
              <div class="mt-3">
                <p class="text-xs font-medium text-gray-600 dark:text-gray-400 mb-1">
                  Match indicators:
                </p>
                <div class="flex flex-wrap gap-1">
                  <%= for reason <- Enum.take(match_reasons, 3) do %>
                    <span class="inline-flex items-center px-2 py-0.5 rounded text-xs font-medium bg-blue-100 dark:bg-blue-900/30 text-blue-700 dark:text-blue-300">
                      {reason}
                    </span>
                  <% end %>
                </div>
              </div>
            <% end %>
            
    <!-- Actions -->
            <% linkedin_url = Map.get(@candidate, :linkedin_url) %>
            <div class="flex items-center gap-3 mt-3">
              <%= if linkedin_url do %>
                <a
                  href={linkedin_url}
                  target="_blank"
                  rel="noopener noreferrer"
                  class="inline-flex items-center gap-1.5 px-3 py-1.5 bg-blue-600 hover:bg-blue-700 text-white text-xs font-medium rounded-lg transition-colors"
                >
                  <svg class="w-3.5 h-3.5" fill="currentColor" viewBox="0 0 20 20">
                    <path d="M2.003 5.884L10 9.882l7.997-3.998A2 2 0 0016 4H4a2 2 0 00-1.997 1.884z" />
                    <path d="M18 8.118l-8 4-8-4V14a2 2 0 002 2h12a2 2 0 002-2V8.118z" />
                  </svg>
                  View LinkedIn
                </a>
              <% else %>
                <span class="inline-flex items-center gap-1.5 px-3 py-1.5 bg-gray-300 dark:bg-gray-600 text-gray-500 dark:text-gray-400 text-xs font-medium rounded-lg cursor-not-allowed">
                  <svg class="w-3.5 h-3.5" fill="currentColor" viewBox="0 0 20 20">
                    <path d="M2.003 5.884L10 9.882l7.997-3.998A2 2 0 0016 4H4a2 2 0 00-1.997 1.884z" />
                    <path d="M18 8.118l-8 4-8-4V14a2 2 0 002 2h12a2 2 0 002-2V8.118z" />
                  </svg>
                  LinkedIn Unavailable
                </span>
              <% end %>

              <% candidate_status = Map.get(@candidate, :status) %>
              <%= if candidate_status do %>
                <span class={[
                  "inline-flex items-center px-2 py-1 rounded-full text-xs font-medium",
                  status_badge_color(candidate_status)
                ]}>
                  {candidate_status}
                </span>
              <% end %>
            </div>
            
    <!-- Confidence Warning for Low Scores -->
            <%= if @match_score < 0.5 do %>
              <div class="mt-2 p-2 bg-yellow-50 dark:bg-yellow-900/20 rounded text-xs text-yellow-700 dark:text-yellow-300">
                ⚠️ Low confidence match - behavioral patterns weakly correlate
              </div>
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Helper functions

  defp get_score_color(score) when score >= 0.7 do
    %{
      text: "text-green-600 dark:text-green-400",
      badge: "bg-green-100 dark:bg-green-900/30 text-green-700 dark:text-green-300"
    }
  end

  defp get_score_color(score) when score >= 0.5 do
    %{
      text: "text-blue-600 dark:text-blue-400",
      badge: "bg-blue-100 dark:bg-blue-900/30 text-blue-700 dark:text-blue-300"
    }
  end

  defp get_score_color(_) do
    %{
      text: "text-orange-600 dark:text-orange-400",
      badge: "bg-orange-100 dark:bg-orange-900/30 text-orange-700 dark:text-orange-300"
    }
  end

  defp rank_badge_color(1), do: "bg-gradient-to-br from-yellow-400 to-yellow-600 text-white"
  defp rank_badge_color(2), do: "bg-gradient-to-br from-gray-300 to-gray-500 text-white"
  defp rank_badge_color(3), do: "bg-gradient-to-br from-orange-400 to-orange-600 text-white"
  defp rank_badge_color(_), do: "bg-gray-200 dark:bg-gray-600 text-gray-700 dark:text-gray-300"

  defp status_badge_color("active"), do: "bg-green-100 dark:bg-green-900/30 text-green-700 dark:text-green-300"
  defp status_badge_color("engaged"), do: "bg-blue-100 dark:bg-blue-900/30 text-blue-700 dark:text-blue-300"
  defp status_badge_color("qualified"), do: "bg-purple-100 dark:bg-purple-900/30 text-purple-700 dark:text-purple-300"
  defp status_badge_color("contacted"), do: "bg-yellow-100 dark:bg-yellow-900/30 text-yellow-700 dark:text-yellow-300"
  defp status_badge_color(_), do: "bg-gray-100 dark:bg-gray-700 text-gray-700 dark:text-gray-300"
end
