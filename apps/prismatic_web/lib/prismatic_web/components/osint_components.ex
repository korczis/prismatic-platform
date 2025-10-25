defmodule PrismaticWeb.OSINTComponents do
  @moduledoc """
  OSINT-specific UI components with Flowbite styling and accessibility support.

  All components follow WCAG 2.1 AA standards and use only TailwindCSS/Flowbite classes.
  """

  use Phoenix.Component

  @doc """
  Format numbers with proper thousand separators.

  ## Examples

      iex> format_number(1234)
      "1,234"

      iex> format_number(1234567)
      "1,234,567"
  """
  def format_number(number) when is_integer(number) do
    number
    |> to_string()
    |> String.graphemes()
    |> Enum.reverse()
    |> Enum.chunk_every(3)
    |> Enum.map(&Enum.reverse/1)
    |> Enum.reverse()
    |> Enum.map_join(",", &Enum.join/1)
  end

  def format_number(number), do: to_string(number)

  @doc """
  Get CSS classes for health score colors based on score value.

  ## Examples

      iex> health_score_color(95)
      "text-green-400"

      iex> health_score_color(75)
      "text-yellow-400"

      iex> health_score_color(45)
      "text-red-400"
  """
  def health_score_color(score) when score >= 90, do: "text-green-400"
  def health_score_color(score) when score >= 70, do: "text-yellow-400"
  def health_score_color(score) when score >= 50, do: "text-orange-400"
  def health_score_color(_score), do: "text-red-400"

  @doc """
  Get CSS classes for health status indicators.

  ## Examples

      iex> health_status_classes(:healthy)
      "bg-green-900 text-green-200"

      iex> health_status_classes(:degraded)
      "bg-yellow-900 text-yellow-200"
  """
  def health_status_classes(:healthy), do: "bg-green-900 text-green-200"
  def health_status_classes(:degraded), do: "bg-yellow-900 text-yellow-200"
  def health_status_classes(:unhealthy), do: "bg-red-900 text-red-200"
  def health_status_classes(:critical), do: "bg-red-900 text-red-100"
  def health_status_classes(_), do: "bg-gray-900 text-gray-200"

  @doc """
  Get CSS classes for health status dot colors.
  """
  def health_dot_color(:healthy), do: "bg-green-400"
  def health_dot_color(:degraded), do: "bg-yellow-400"
  def health_dot_color(:unhealthy), do: "bg-red-400"
  def health_dot_color(:critical), do: "bg-red-500"
  def health_dot_color(_), do: "bg-gray-400"

  @doc """
  Get CSS classes for verification rate progress bar.

  ## Examples

      iex> verification_rate_color(0.85)
      "bg-green-500"

      iex> verification_rate_color(0.65)
      "bg-yellow-500"
  """
  def verification_rate_color(rate) when rate >= 0.8, do: "bg-green-500"
  def verification_rate_color(rate) when rate >= 0.6, do: "bg-yellow-500"
  def verification_rate_color(rate) when rate >= 0.4, do: "bg-orange-500"
  def verification_rate_color(_rate), do: "bg-red-500"

  @doc """
  Get CSS classes for success rate badges.

  ## Examples

      iex> success_rate_classes(0.95)
      "bg-green-900 text-green-200"

      iex> success_rate_classes(0.75)
      "bg-yellow-900 text-yellow-200"
  """
  def success_rate_classes(rate) when rate >= 0.9, do: "bg-green-900 text-green-200"
  def success_rate_classes(rate) when rate >= 0.7, do: "bg-yellow-900 text-yellow-200"
  def success_rate_classes(rate) when rate >= 0.5, do: "bg-orange-900 text-orange-200"
  def success_rate_classes(_rate), do: "bg-red-900 text-red-200"

  @doc """
  Get background CSS classes for entity type indicators.

  ## Examples

      iex> entity_type_bg("company")
      "bg-blue-900"

      iex> entity_type_bg("person")
      "bg-green-900"
  """
  def entity_type_bg("company"), do: "bg-blue-900"
  def entity_type_bg("person"), do: "bg-green-900"
  def entity_type_bg("email"), do: "bg-yellow-900"
  def entity_type_bg("phone"), do: "bg-red-900"
  def entity_type_bg("address"), do: "bg-purple-900"
  def entity_type_bg(_), do: "bg-gray-900"

  @doc """
  Get SVG icon for entity types.

  ## Examples

      iex> entity_type_icon("company")
      # Returns Phoenix.HTML.raw() with company icon SVG
  """
  def entity_type_icon("company") do
    Phoenix.HTML.raw("""
    <svg class="w-4 h-4 text-blue-400" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 21V5a2 2 0 00-2-2H7a2 2 0 00-2 2v16m14 0h2m-2 0h-5m-9 0H3m2 0h5M9 7h1m-1 4h1m4-4h1m-1 4h1m-5 10v-5a1 1 0 011-1h2a1 1 0 011 1v5m-4 0h4" />
    </svg>
    """)
  end

  def entity_type_icon("person") do
    Phoenix.HTML.raw("""
    <svg class="w-4 h-4 text-green-400" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M16 7a4 4 0 11-8 0 4 4 0 018 0zM12 14a7 7 0 00-7 7h14a7 7 0 00-7-7z" />
    </svg>
    """)
  end

  def entity_type_icon("email") do
    Phoenix.HTML.raw("""
    <svg class="w-4 h-4 text-yellow-400" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M3 8l7.89 4.26a2 2 0 002.22 0L21 8M5 19h14a2 2 0 002-2V7a2 2 0 00-2-2H5a2 2 0 00-2 2v10a2 2 0 002 2z" />
    </svg>
    """)
  end

  def entity_type_icon("phone") do
    Phoenix.HTML.raw("""
    <svg class="w-4 h-4 text-red-400" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M3 5a2 2 0 012-2h3.28a1 1 0 01.948.684l1.498 4.493a1 1 0 01-.502 1.21l-2.257 1.13a11.042 11.042 0 005.516 5.516l1.13-2.257a1 1 0 011.21-.502l4.493 1.498a1 1 0 01.684.949V19a2 2 0 01-2 2h-1C9.716 21 3 14.284 3 6V5z" />
    </svg>
    """)
  end

  def entity_type_icon("address") do
    Phoenix.HTML.raw("""
    <svg class="w-4 h-4 text-purple-400" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M17.657 16.657L13.414 20.9a1.998 1.998 0 01-2.827 0l-4.244-4.243a8 8 0 1111.314 0z" />
      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M15 11a3 3 0 11-6 0 3 3 0 016 0z" />
    </svg>
    """)
  end

  def entity_type_icon(_) do
    Phoenix.HTML.raw("""
    <svg class="w-4 h-4 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M7 7h.01M7 3h5c.512 0 1.024.195 1.414.586l7 7a2 2 0 010 2.828l-7 7a2 2 0 01-2.828 0l-7-7A1.994 1.994 0 013 12V7a4 4 0 014-4z" />
    </svg>
    """)
  end

  @doc """
  Format relative time from DateTime.

  ## Examples

      iex> relative_time(DateTime.add(DateTime.utc_now(), -300))
      "5 minutes ago"

      iex> relative_time(DateTime.add(DateTime.utc_now(), -3600))
      "1 hour ago"
  """
  def relative_time(datetime) do
    diff = DateTime.diff(DateTime.utc_now(), datetime, :second)

    cond do
      diff < 60 ->
        "just now"

      diff < 3600 ->
        minutes = div(diff, 60)
        "#{minutes} #{if minutes == 1, do: "minute", else: "minutes"} ago"

      diff < 86_400 ->
        hours = div(diff, 3600)
        "#{hours} #{if hours == 1, do: "hour", else: "hours"} ago"

      diff < 604_800 ->
        days = div(diff, 86_400)
        "#{days} #{if days == 1, do: "day", else: "days"} ago"

      true ->
        Calendar.strftime(datetime, "%b %d, %Y")
    end
  end

  @doc """
  Render a tier badge for OSINT sources.

  ## Examples

      <.tier_badge tier="premium" />
      <.tier_badge tier="free" />
  """
  def tier_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
      case @tier do
        "premium" -> "bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-300"
        "free" -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
        "enterprise" -> "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
        _ -> "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
      end
    ]}>
      {String.capitalize(@tier)}
    </span>
    """
  end

  @doc """
  Render a health indicator for system status.

  ## Examples

      <.health_indicator status="healthy" />
      <.health_indicator status="warning" />
  """
  def health_indicator(assigns) do
    ~H"""
    <div class="flex items-center space-x-2">
      <div class={[
        "w-2 h-2 rounded-full",
        case @status do
          "healthy" -> "bg-green-500"
          "warning" -> "bg-yellow-500"
          "error" -> "bg-red-500"
          _ -> "bg-gray-500"
        end
      ]}>
      </div>
      <span class="text-sm text-gray-600 dark:text-gray-400">
        {String.capitalize(@status)}
      </span>
    </div>
    """
  end

  @doc """
  Render a category chip for OSINT categories.

  ## Examples

      <.category_chip category="legal" />
      <.category_chip category="social" />
  """
  def category_chip(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center px-2 py-1 rounded-md text-xs font-medium",
      case @category do
        "legal" -> "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
        "social" -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
        "financial" -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
        "technical" -> "bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-300"
        _ -> "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
      end
    ]}>
      {String.capitalize(@category)}
    </span>
    """
  end

  @doc """
  Render a test panel for OSINT source testing.

  ## Examples

      <.test_panel source="justice_cz" />
  """
  def test_panel(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg border border-gray-200 dark:border-gray-700 p-4">
      <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
        Test {@source}
      </h3>

      <div class="space-y-4">
        <div>
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
            Test Query
          </label>
          <input
            type="text"
            class="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:text-white"
            placeholder="Enter test query..."
          />
        </div>

        <button
          type="button"
          class="w-full bg-blue-600 hover:bg-blue-700 text-white font-medium py-2 px-4 rounded-md transition-colors duration-200"
        >
          Run Test
        </button>
      </div>
    </div>
    """
  end
end
