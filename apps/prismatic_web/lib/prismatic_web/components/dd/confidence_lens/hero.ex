defmodule PrismaticWeb.Components.DD.ConfidenceLens.Hero do
  @moduledoc """
  Narrow centered hero for the "CONFIDENCE IS NOT TRUTH" diagnostic.

  Unlike the platform-wide `PrismaticWeb.Components.HeroSection`, this
  hero is narrow (`max-w-2xl`), hard-edged, and uses a thin red
  emphasis span on a hand-picked word in the subtitle — matching the
  infographic aesthetic where the core doctrine is the title.

  Two components:

    * `lens_hero/1` — centered title + subtitle + optional emphasis
    * `doctrine_caption/1` — small all-caps caption shown under the
      gauge (e.g. `"NO FEEDBACK LOOP"`)
  """

  use Phoenix.Component

  @doc """
  Centered hero with a bold uppercase title, a 1-2 line subtitle, and
  an optional `:emphasis` string that is rendered in red inside the
  subtitle (looks up the first occurrence of `emphasis_word` within
  `subtitle` and wraps it).

  ## Attributes

    * `:title` — big title (uppercase) — default tracking-widest treatment
    * `:subtitle` — narrow paragraph, max 2 lines by design
    * `:emphasis_word` — substring inside `subtitle` to highlight in red
    * `:class` — extra wrapper classes

  ## Example

      <.lens_hero
        title="CONFIDENCE IS NOT TRUTH"
        subtitle="Models don't fail when they're wrong. They fail when they're not corrected."
        emphasis_word="not corrected"
      />
  """
  attr :title, :string, required: true
  attr :subtitle, :string, default: nil
  attr :emphasis_word, :string, default: nil
  attr :class, :string, default: ""

  @spec lens_hero(map()) :: Phoenix.LiveView.Rendered.t()
  def lens_hero(assigns) do
    assigns = assign(assigns, :subtitle_parts, split_subtitle(assigns.subtitle, assigns.emphasis_word))

    ~H"""
    <header class={[
      "text-center max-w-2xl mx-auto mb-8",
      @class
    ]}>
      <h1 class="text-3xl md:text-4xl lg:text-5xl font-extrabold uppercase tracking-[0.12em] text-white leading-tight">
        {@title}
      </h1>
      <p :if={@subtitle} class="mt-4 text-base md:text-lg text-gray-300 leading-relaxed">
        <%= case @subtitle_parts do %>
          <% {:plain, text} -> %>
            {text}
          <% {:emphasized, before_text, emphasis, after_text} -> %>
            {before_text}<span class="text-red-400 font-semibold">{emphasis}</span>{after_text}
        <% end %>
      </p>
    </header>
    """
  end

  @doc """
  Small uppercase caption rendered below the confidence gauge.

  Designed for doctrine taglines like `"NO FEEDBACK LOOP"` or
  `"MODEL DRIFT DETECTED"`. Pulses when `emphasis?` is `true`.

  ## Example

      <.doctrine_caption text="NO FEEDBACK LOOP" emphasis? />
  """
  attr :text, :string, required: true
  attr :emphasis?, :boolean, default: false
  attr :class, :string, default: ""

  @spec doctrine_caption(map()) :: Phoenix.LiveView.Rendered.t()
  def doctrine_caption(assigns) do
    ~H"""
    <p class={[
      "text-xs font-bold uppercase tracking-[0.25em] text-center",
      if(@emphasis?, do: "text-red-400 animate-pulse", else: "text-gray-500"),
      @class
    ]}>
      {@text}
    </p>
    """
  end

  # ---------------------------------------------------------------------------
  # private
  # ---------------------------------------------------------------------------

  @spec split_subtitle(String.t() | nil, String.t() | nil) ::
          {:plain, String.t() | nil} | {:emphasized, String.t(), String.t(), String.t()}
  defp split_subtitle(nil, _), do: {:plain, nil}
  defp split_subtitle(subtitle, nil), do: {:plain, subtitle}
  defp split_subtitle(subtitle, ""), do: {:plain, subtitle}

  defp split_subtitle(subtitle, emphasis_word) do
    case :binary.split(subtitle, emphasis_word) do
      [^subtitle] -> {:plain, subtitle}
      [before_text, after_text] -> {:emphasized, before_text, emphasis_word, after_text}
      _ -> {:plain, subtitle}
    end
  end
end
