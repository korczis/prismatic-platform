defmodule PrismaticWeb.Components.DD.NbsReport.Helpers do
  @moduledoc """
  Shared styling helpers and sub-components for NBS report.

  Contains pure functions mapping domain values to Tailwind classes,
  plus reusable sub-components (section_header, score_badge) used
  across multiple NBS report modules.

  ## Styling Functions

  - `score_color_class/1` - Score value -> text color class
  - `score_bar_class/1` - Score value -> bar background class
  - `verdict_config/1` - Verdict atom -> border/bg/text/label config
  - `hypothesis_status_class/1` - Status -> text class
  - `hypothesis_bar_class/1` - Category -> bar color class
  - `hypothesis_badge_class/1` - Status -> badge classes

  ## Sub-Components

  - `section_header/1` - Centered divider with title
  - `score_badge/1` - Large number with label
  """

  use Phoenix.Component

  # ---------------------------------------------------------------------------
  # section_header - reusable centered divider
  # ---------------------------------------------------------------------------

  @doc """
  Section divider with centered title, used across all NBS report sections.

  ## Examples

      <.section_header title="KEY FINDINGS" />
  """
  attr :title, :string, required: true

  @spec section_header(map()) :: Phoenix.LiveView.Rendered.t()
  def section_header(assigns) do
    ~H"""
    <div class="mb-3 flex items-center gap-3">
      <div class="h-px flex-1 bg-gray-800"></div>
      <h3 class="text-xs font-bold uppercase tracking-widest text-red-600">
        {@title}
      </h3>
      <div class="h-px flex-1 bg-gray-800"></div>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # score_badge - large number display
  # ---------------------------------------------------------------------------

  @doc """
  Score display badge with large number and small label underneath.

  ## Examples

      <.score_badge value={82} label="SCORE" />
  """
  attr :value, :integer, required: true
  attr :label, :string, required: true

  @spec score_badge(map()) :: Phoenix.LiveView.Rendered.t()
  def score_badge(assigns) do
    ~H"""
    <div class="text-center">
      <p class={[
        "text-2xl font-black sm:text-3xl",
        score_color_class(@value)
      ]}>
        {@value}
      </p>
      <p class="text-xs font-semibold uppercase tracking-widest text-gray-600">{@label}</p>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # Styling functions (pure: value -> Tailwind class)
  # ---------------------------------------------------------------------------

  @doc """
  Map a risk score (0-100) to a text color class.

  Low scores (0-30) are green (low risk), high scores (71+) are red.

  ## Examples

      iex> PrismaticWeb.Components.DD.NbsReport.Helpers.score_color_class(20)
      "text-green-400"

      iex> PrismaticWeb.Components.DD.NbsReport.Helpers.score_color_class(50)
      "text-yellow-400"

      iex> PrismaticWeb.Components.DD.NbsReport.Helpers.score_color_class(65)
      "text-orange-400"

      iex> PrismaticWeb.Components.DD.NbsReport.Helpers.score_color_class(90)
      "text-red-400"
  """
  @spec score_color_class(integer()) :: String.t()
  def score_color_class(score) when score <= 30, do: "text-green-400"
  def score_color_class(score) when score <= 55, do: "text-yellow-400"
  def score_color_class(score) when score <= 70, do: "text-orange-400"
  def score_color_class(_score), do: "text-red-400"

  @doc """
  Map a risk score to a progress bar background class.
  """
  @spec score_bar_class(integer()) :: String.t()
  def score_bar_class(score) when score <= 30, do: "bg-green-500"
  def score_bar_class(score) when score <= 55, do: "bg-yellow-500"
  def score_bar_class(score) when score <= 70, do: "bg-orange-500"
  def score_bar_class(_score), do: "bg-red-500"

  @doc """
  Map a verdict atom to a configuration map with border, bg, text, and label.

  ## Examples

      iex> PrismaticWeb.Components.DD.NbsReport.Helpers.verdict_config(:proceed).label
      "PROCEED"

      iex> PrismaticWeb.Components.DD.NbsReport.Helpers.verdict_config(:halt).label
      "HALT"

      iex> PrismaticWeb.Components.DD.NbsReport.Helpers.verdict_config(:unknown).label
      "CAUTION"
  """
  @spec verdict_config(atom()) :: map()
  def verdict_config(:proceed) do
    %{label: "PROCEED", border: "border-green-600", bg: "bg-green-950/30", text: "text-green-400"}
  end

  def verdict_config(:proceed_with_conditions) do
    %{label: "PROCEED WITH CONDITIONS", border: "border-yellow-600", bg: "bg-yellow-950/30", text: "text-yellow-400"}
  end

  def verdict_config(:caution) do
    %{label: "CAUTION", border: "border-orange-600", bg: "bg-orange-950/30", text: "text-orange-400"}
  end

  def verdict_config(:halt) do
    %{label: "HALT", border: "border-red-600", bg: "bg-red-950/30", text: "text-red-500"}
  end

  def verdict_config(_), do: verdict_config(:caution)

  @doc """
  Default verdict tagline by verdict type.
  """
  @spec default_tagline(atom()) :: String.t()
  def default_tagline(:proceed), do: "NO SIGNIFICANT RISKS DETECTED"
  def default_tagline(:proceed_with_conditions), do: "MITIGABLE RISKS IDENTIFIED"
  def default_tagline(:caution), do: "SIGNIFICANT RISKS REQUIRE ATTENTION"
  def default_tagline(:halt), do: "CRITICAL RISKS - DO NOT PROCEED"
  def default_tagline(_), do: "ASSESSMENT INCOMPLETE"

  @doc """
  Map hypothesis status to text styling class.
  """
  @spec hypothesis_status_class(atom()) :: String.t()
  def hypothesis_status_class(:selected), do: "text-green-400"
  def hypothesis_status_class(:active), do: "text-white"
  def hypothesis_status_class(:rejected), do: "text-gray-500 line-through"
  def hypothesis_status_class(:superseded), do: "text-gray-600"
  def hypothesis_status_class(_), do: "text-gray-400"

  @doc """
  Map hypothesis category to progress bar color class.
  """
  @spec hypothesis_bar_class(atom()) :: String.t()
  def hypothesis_bar_class(:risk), do: "bg-red-500"
  def hypothesis_bar_class(:opportunity), do: "bg-green-500"
  def hypothesis_bar_class(:integrity), do: "bg-purple-500"
  def hypothesis_bar_class(:operational), do: "bg-blue-500"
  def hypothesis_bar_class(_), do: "bg-gray-500"

  @doc """
  Map hypothesis status to badge styling classes.
  """
  @spec hypothesis_badge_class(atom()) :: String.t()
  def hypothesis_badge_class(:selected), do: "bg-green-900/50 text-green-400"
  def hypothesis_badge_class(:active), do: "bg-blue-900/50 text-blue-400"
  def hypothesis_badge_class(:rejected), do: "bg-gray-800 text-gray-500"
  def hypothesis_badge_class(:superseded), do: "bg-gray-800 text-gray-600"
  def hypothesis_badge_class(_), do: "bg-gray-800 text-gray-500"

  @doc """
  Map subject type string to display label.

  ## Examples

      iex> PrismaticWeb.Components.DD.NbsReport.Helpers.subject_type_label("company")
      "Corporate Due Diligence"

      iex> PrismaticWeb.Components.DD.NbsReport.Helpers.subject_type_label("person")
      "Individual Due Diligence"

      iex> PrismaticWeb.Components.DD.NbsReport.Helpers.subject_type_label("custom")
      "custom Due Diligence"
  """
  @spec subject_type_label(String.t()) :: String.t()
  def subject_type_label("company"), do: "Corporate Due Diligence"
  def subject_type_label("person"), do: "Individual Due Diligence"
  def subject_type_label("asset"), do: "Asset Due Diligence"
  def subject_type_label("deal"), do: "Deal Due Diligence"
  def subject_type_label("domain"), do: "Domain Due Diligence"
  def subject_type_label(other), do: "#{other} Due Diligence"
end
