defmodule PrismaticWeb.DD.Cases.Helpers.Badges do
  @moduledoc """
  Pure CSS-class / icon / SVG-path helpers for the DD Cases LiveView.

  Every function returns a constant TailwindCSS class string, an emoji,
  or an SVG path. No socket access, no LiveView coupling. Function
  names exactly mirror the previous local `defp` names in
  `PrismaticWeb.DD.CasesLiveNew` so call sites can be untouched and the
  LiveView only needs to `import` this module.

  Grouping (just for navigation — all functions share the same module):

    * Status / risk / tab badges    — case_status_badge, case_risk_badge,
      entity_risk_class, tab_class, investigation_status_class,
      finding_risk_class
    * Entity icons                  — entity_icon, entity_icon_class
    * Confidence colors             — confidence_color_class,
      confidence_bar_class, confidence_label
    * Footprint colors              — footprint_score_label,
      footprint_score_badge_class, footprint_gauge_stroke_class,
      footprint_gauge_text_class, footprint_bar_class,
      footprint_gauge_dasharray
    * Platform / OSINT colors       — osint_source_class, osint_source_dot,
      platform_category_dot_class, platform_category_class
    * Identifier / social icons     — identifier_icon_class,
      identifier_icon_letter, social_icon_class, social_icon_letter
    * Metadata visuals              — metadata_subject_icon,
      metadata_subject_bg, metadata_subject_label,
      metadata_investigation_depth_label
    * Timeline visuals              — timeline_dot_class, timeline_icon_path
  """

  alias PrismaticWeb.DD.Cases.Helpers.Calculations

  # -- Status / risk / tab badges --------------------------------------------

  @spec tab_class(atom(), atom()) :: String.t()
  def tab_class(active, tab) do
    base =
      "inline-flex items-center gap-1.5 sm:gap-2 px-2.5 sm:px-4 py-2.5 sm:py-3 border-b-2 text-xs sm:text-sm font-medium whitespace-nowrap transition-all duration-200"

    if active == tab do
      "#{base} border-blue-500 text-blue-400 bg-blue-500/5"
    else
      "#{base} border-transparent text-gray-400 hover:text-gray-200 hover:border-gray-500 hover:bg-white/5"
    end
  end

  @spec case_status_badge(atom()) :: String.t()
  def case_status_badge(status) do
    base = "px-2.5 py-1 text-xs font-semibold rounded-full"

    case status do
      :active -> "#{base} bg-green-500/10 text-green-400 border border-green-500/20"
      :draft -> "#{base} bg-white/5 text-gray-400 border border-white/10"
      :review -> "#{base} bg-yellow-500/10 text-yellow-400 border border-yellow-500/20"
      :closed -> "#{base} bg-blue-500/10 text-blue-400 border border-blue-500/20"
      _ -> "#{base} bg-white/5 text-gray-400 border border-white/10"
    end
  end

  @spec case_risk_badge(atom()) :: String.t()
  def case_risk_badge(risk) do
    base = "px-2.5 py-1 text-xs font-semibold rounded-full"

    case risk do
      :low -> "#{base} bg-green-500/10 text-green-400 border border-green-500/20"
      :medium -> "#{base} bg-yellow-500/10 text-yellow-400 border border-yellow-500/20"
      :high -> "#{base} bg-orange-500/10 text-orange-400 border border-orange-500/20"
      :critical -> "#{base} bg-indigo-500/10 text-indigo-400 border border-indigo-500/20"
      _ -> "#{base} bg-white/5 text-gray-400 border border-white/10"
    end
  end

  @spec entity_risk_class(any()) :: String.t()
  def entity_risk_class(risk) do
    case to_string(risk) do
      "LOW" -> "bg-green-500/10 text-green-400 border-green-500/20"
      "MEDIUM" -> "bg-yellow-500/10 text-yellow-400 border-yellow-500/20"
      "HIGH" -> "bg-orange-500/10 text-orange-400 border-orange-500/20"
      "CRITICAL" -> "bg-indigo-500/10 text-indigo-400 border-indigo-500/20"
      "NEGLIGIBLE" -> "bg-emerald-500/10 text-emerald-400 border-emerald-500/20"
      "INFORMATIONAL" -> "bg-blue-500/10 text-blue-400 border-blue-500/20"
      _ -> "bg-gray-500/10 text-gray-400 border-gray-500/20"
    end
  end

  @spec investigation_status_class(String.t()) :: String.t()
  def investigation_status_class("completed"), do: "bg-green-500/20 text-green-400"
  def investigation_status_class("running"), do: "bg-blue-500/20 text-blue-400"
  def investigation_status_class("failed"), do: "bg-indigo-500/20 text-indigo-400"
  def investigation_status_class(_), do: "bg-gray-500/20 text-gray-400"

  @spec finding_risk_class(String.t()) :: String.t()
  def finding_risk_class("critical"), do: "bg-indigo-600 text-white"
  def finding_risk_class("high"), do: "bg-orange-500/20 text-orange-400"
  def finding_risk_class("medium"), do: "bg-yellow-500/20 text-yellow-400"
  def finding_risk_class("low"), do: "bg-green-500/20 text-green-400"
  def finding_risk_class(_), do: "bg-gray-500/20 text-gray-400"

  # -- Entity icons ----------------------------------------------------------

  @spec entity_icon_class(atom()) :: String.t()
  def entity_icon_class(type) do
    base = "p-2 rounded-lg text-lg"

    case type do
      :person -> "#{base} bg-purple-500/10"
      :company -> "#{base} bg-blue-500/10"
      :domain -> "#{base} bg-green-500/10"
      _ -> "#{base} bg-white/5"
    end
  end

  @spec entity_icon(atom()) :: String.t()
  def entity_icon(:person), do: "👤"
  def entity_icon(:company), do: "🏢"
  def entity_icon(:domain), do: "🌐"
  def entity_icon(:asset), do: "💰"
  def entity_icon(_), do: "📄"

  # -- Confidence colors -----------------------------------------------------

  @spec confidence_color_class(number()) :: String.t()
  def confidence_color_class(pct) when pct >= 90, do: "text-emerald-400"
  def confidence_color_class(pct) when pct >= 70, do: "text-blue-400"
  def confidence_color_class(pct) when pct >= 50, do: "text-yellow-400"
  def confidence_color_class(pct) when pct >= 30, do: "text-orange-400"
  def confidence_color_class(_), do: "text-indigo-400"

  @spec confidence_bar_class(number()) :: String.t()
  def confidence_bar_class(pct) when pct >= 90, do: "bg-emerald-500"
  def confidence_bar_class(pct) when pct >= 70, do: "bg-blue-500"
  def confidence_bar_class(pct) when pct >= 50, do: "bg-yellow-500"
  def confidence_bar_class(pct) when pct >= 30, do: "bg-orange-500"
  def confidence_bar_class(_), do: "bg-indigo-500"

  @spec confidence_label(number()) :: String.t()
  def confidence_label(pct) when pct >= 90, do: "Verified"
  def confidence_label(pct) when pct >= 70, do: "Strong"
  def confidence_label(pct) when pct >= 50, do: "Moderate"
  def confidence_label(pct) when pct >= 30, do: "Limited"
  def confidence_label(_), do: "Uncertain"

  # -- Footprint colors -----------------------------------------------------

  @spec footprint_score_label(number()) :: String.t()
  def footprint_score_label(score) when score >= 8, do: "Excellent"
  def footprint_score_label(score) when score >= 6, do: "Strong"
  def footprint_score_label(score) when score >= 4, do: "Moderate"
  def footprint_score_label(score) when score >= 2, do: "Minimal"
  def footprint_score_label(_), do: "Low"

  @spec footprint_score_badge_class(number()) :: String.t()
  def footprint_score_badge_class(score) when score >= 8, do: "bg-emerald-500/10 text-emerald-400"
  def footprint_score_badge_class(score) when score >= 6, do: "bg-blue-500/10 text-blue-400"
  def footprint_score_badge_class(score) when score >= 4, do: "bg-yellow-500/10 text-yellow-400"
  def footprint_score_badge_class(score) when score >= 2, do: "bg-orange-500/10 text-orange-400"
  def footprint_score_badge_class(_), do: "bg-indigo-500/10 text-indigo-400"

  @spec footprint_gauge_stroke_class(number()) :: String.t()
  def footprint_gauge_stroke_class(score) when score >= 8, do: "text-emerald-500"
  def footprint_gauge_stroke_class(score) when score >= 6, do: "text-blue-500"
  def footprint_gauge_stroke_class(score) when score >= 4, do: "text-yellow-500"
  def footprint_gauge_stroke_class(score) when score >= 2, do: "text-orange-500"
  def footprint_gauge_stroke_class(_), do: "text-indigo-500"

  @spec footprint_gauge_text_class(number()) :: String.t()
  def footprint_gauge_text_class(score) when score >= 8, do: "text-emerald-400"
  def footprint_gauge_text_class(score) when score >= 6, do: "text-blue-400"
  def footprint_gauge_text_class(score) when score >= 4, do: "text-yellow-400"
  def footprint_gauge_text_class(score) when score >= 2, do: "text-orange-400"
  def footprint_gauge_text_class(_), do: "text-indigo-400"

  @spec footprint_bar_class(number()) :: String.t()
  def footprint_bar_class(score) when score >= 8, do: "bg-emerald-500"
  def footprint_bar_class(score) when score >= 6, do: "bg-blue-500"
  def footprint_bar_class(score) when score >= 4, do: "bg-yellow-500"
  def footprint_bar_class(score) when score >= 2, do: "bg-orange-500"
  def footprint_bar_class(_), do: "bg-indigo-500"

  @spec footprint_gauge_dasharray(number(), number()) :: String.t()
  def footprint_gauge_dasharray(score, max_score) do
    circumference = 2 * :math.pi() * 24
    filled = circumference * min(score / max_score, 1)
    "#{Float.round(filled, 1)} #{Float.round(circumference, 1)}"
  end

  # -- Platform / OSINT colors ----------------------------------------------

  @spec osint_source_class(any()) :: String.t()
  def osint_source_class(source) do
    case Calculations.classify_osint_source(source) do
      :code -> "bg-emerald-500/5 text-emerald-400 border-emerald-500/10"
      :social -> "bg-blue-500/5 text-blue-400 border-blue-500/10"
      :professional -> "bg-indigo-500/5 text-indigo-400 border-indigo-500/10"
      :registry -> "bg-yellow-500/5 text-yellow-400 border-yellow-500/10"
      :web -> "bg-purple-500/5 text-purple-400 border-purple-500/10"
      _ -> "bg-white/5 text-gray-400 border-white/10"
    end
  end

  @spec osint_source_dot(any()) :: String.t()
  def osint_source_dot(source) do
    case Calculations.classify_osint_source(source) do
      :code -> "bg-emerald-400"
      :social -> "bg-blue-400"
      :professional -> "bg-indigo-400"
      :registry -> "bg-yellow-400"
      :web -> "bg-purple-400"
      _ -> "bg-gray-400"
    end
  end

  @spec platform_category_dot_class(any()) :: String.t()
  def platform_category_dot_class(category) do
    case to_string(category) do
      "social" -> "bg-blue-400"
      "professional" -> "bg-indigo-400"
      "code" -> "bg-green-400"
      "content" -> "bg-purple-400"
      "communication" -> "bg-yellow-400"
      _ -> "bg-gray-400"
    end
  end

  @spec platform_category_class(any()) :: String.t()
  def platform_category_class(category) do
    case to_string(category) do
      "social" -> "bg-blue-500 text-white"
      "professional" -> "bg-indigo-500 text-white"
      "code" -> "bg-gray-600 text-white"
      "content" -> "bg-purple-500 text-white"
      "communication" -> "bg-green-500 text-white"
      _ -> "bg-gray-500 text-white"
    end
  end

  # -- Identifier / social icons --------------------------------------------

  @spec identifier_icon_class(any()) :: String.t()
  def identifier_icon_class(key) do
    case String.downcase(to_string(key)) do
      k when k in ["linkedin", "linkedin_url"] -> "bg-blue-600/20 text-blue-400"
      k when k in ["github", "github_url"] -> "bg-gray-700 text-white"
      k when k in ["twitter", "twitter_url", "x"] -> "bg-sky-500/20 text-sky-400"
      k when k in ["email", "email_address"] -> "bg-emerald-500/20 text-emerald-400"
      k when k in ["phone", "phone_number", "tel"] -> "bg-green-500/20 text-green-400"
      k when k in ["ico", "company_id", "registration"] -> "bg-yellow-500/20 text-yellow-400"
      k when k in ["website", "web", "url", "homepage"] -> "bg-purple-500/20 text-purple-400"
      k when k in ["medium", "blog"] -> "bg-teal-500/20 text-teal-400"
      _ -> "bg-white/10 text-gray-400"
    end
  end

  @spec identifier_icon_letter(any()) :: String.t()
  def identifier_icon_letter(key) do
    case String.downcase(to_string(key)) do
      k when k in ["linkedin", "linkedin_url"] -> "LI"
      k when k in ["github", "github_url"] -> "GH"
      k when k in ["twitter", "twitter_url", "x"] -> "X"
      k when k in ["email", "email_address"] -> "@"
      k when k in ["phone", "phone_number", "tel"] -> "T"
      k when k in ["ico", "company_id", "registration"] -> "ID"
      k when k in ["website", "web", "url", "homepage"] -> "W"
      k when k in ["medium", "blog"] -> "M"
      other -> String.upcase(String.slice(to_string(other), 0, 2))
    end
  end

  @spec social_icon_class(any()) :: String.t()
  def social_icon_class(platform) do
    case String.downcase(to_string(platform)) do
      "github" -> "bg-gray-700 text-white"
      "gitlab" -> "bg-orange-500/20 text-orange-400"
      "linkedin" -> "bg-blue-600/20 text-blue-400"
      "medium" -> "bg-green-600/20 text-green-400"
      "twitter" -> "bg-sky-500/20 text-sky-400"
      "keybase" -> "bg-orange-400/20 text-orange-300"
      "kaggle" -> "bg-cyan-500/20 text-cyan-400"
      "npm" -> "bg-indigo-500/20 text-indigo-400"
      _ -> "bg-white/10 text-gray-400"
    end
  end

  @spec social_icon_letter(any()) :: String.t()
  def social_icon_letter(platform) do
    case String.downcase(to_string(platform)) do
      "github" -> "GH"
      "gitlab" -> "GL"
      "linkedin" -> "LI"
      "medium" -> "M"
      "twitter" -> "X"
      "keybase" -> "KB"
      "kaggle" -> "KG"
      "npm" -> "npm"
      other -> String.upcase(String.slice(other, 0, 2))
    end
  end

  # -- Metadata visuals ------------------------------------------------------

  @spec metadata_subject_icon(any()) :: String.t()
  def metadata_subject_icon(type) do
    case to_string(type) do
      "person" -> "👤"
      "company" -> "🏢"
      "domain" -> "🌐"
      "network" -> "🕸️"
      _ -> "🔍"
    end
  end

  @spec metadata_subject_bg(any()) :: String.t()
  def metadata_subject_bg(type) do
    case to_string(type) do
      "person" -> "bg-purple-500/10"
      "company" -> "bg-blue-500/10"
      "domain" -> "bg-emerald-500/10"
      "network" -> "bg-yellow-500/10"
      _ -> "bg-white/10"
    end
  end

  @spec metadata_subject_label(any()) :: String.t()
  def metadata_subject_label(nil), do: "General"
  def metadata_subject_label(type), do: type |> to_string() |> String.capitalize()

  @spec metadata_investigation_depth_label(any()) :: String.t()
  def metadata_investigation_depth_label(level) when is_number(level) and level >= 8, do: "Deep"
  def metadata_investigation_depth_label(level) when is_number(level) and level >= 5, do: "Standard"
  def metadata_investigation_depth_label(level) when is_number(level) and level >= 3, do: "Surface"
  def metadata_investigation_depth_label(_), do: "Initial"

  # -- Timeline visuals -----------------------------------------------------

  @spec timeline_dot_class(atom()) :: String.t()
  def timeline_dot_class(:created), do: "bg-green-500"
  def timeline_dot_class(:entity_added), do: "bg-blue-500"
  def timeline_dot_class(:note), do: "bg-yellow-500"
  def timeline_dot_class(:status), do: "bg-purple-500"
  def timeline_dot_class(_), do: "bg-gray-500"

  @spec timeline_icon_path(atom()) :: String.t()
  def timeline_icon_path(:created),
    do:
      "M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"

  def timeline_icon_path(:entity_added), do: "M10 9a3 3 0 100-6 3 3 0 000 6zm-7 9a7 7 0 1114 0H3z"

  def timeline_icon_path(:note), do: "M18 5v8a2 2 0 01-2 2h-5l-5 4v-4H4a2 2 0 01-2-2V5a2 2 0 012-2h12a2 2 0 012 2z"

  def timeline_icon_path(:status), do: "M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z"

  def timeline_icon_path(_), do: "M10 18a8 8 0 100-16 8 8 0 000 16z"
end
