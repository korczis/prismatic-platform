defmodule PrismaticWeb.Components.DD.ConfidenceLens.Brand do
  @moduledoc """
  Prismatic brand footer used at the bottom of ConfidenceLens
  infographic-style pages.

  One component:

    * `brand_footer/1` — small inverted-triangle mark + wordmark +
      optional tagline (default
      `"Reality-Enforced Decision Infrastructure"`)
  """

  use Phoenix.Component

  @doc """
  Brand footer with a downward-triangle glyph, the Prismatic wordmark,
  and a tagline.

  ## Attributes

    * `:wordmark` — text next to the glyph (default `"PRISMATIC"`)
    * `:tagline` — sub-line (default
      `"Reality-Enforced Decision Infrastructure"`)
    * `:class` — extra wrapper classes

  ## Example

      <.brand_footer />

      <.brand_footer tagline="Ground-Truth First" />
  """
  attr :wordmark, :string, default: "PRISMATIC"
  attr :tagline, :string, default: "Reality-Enforced Decision Infrastructure"
  attr :class, :string, default: ""

  @spec brand_footer(map()) :: Phoenix.LiveView.Rendered.t()
  def brand_footer(assigns) do
    ~H"""
    <footer class={[
      "flex flex-col items-center gap-3 text-center pt-8 pb-4",
      @class
    ]}>
      <svg
        width="48"
        height="48"
        viewBox="0 0 48 48"
        aria-hidden="true"
        class="text-indigo-400"
      >
        <defs>
          <linearGradient id="confidence-lens-brand-grad" x1="0" y1="0" x2="1" y2="1">
            <stop offset="0%" stop-color="#818cf8" />
            <stop offset="100%" stop-color="#06b6d4" />
          </linearGradient>
        </defs>
        <path
          d="M 24 40 L 8 12 L 40 12 Z"
          fill="none"
          stroke="url(#confidence-lens-brand-grad)"
          stroke-width="3"
          stroke-linejoin="round"
        />
        <path
          d="M 24 40 L 16 22 L 32 22 Z"
          fill="url(#confidence-lens-brand-grad)"
          opacity="0.35"
        />
      </svg>
      <p class="text-xl font-bold uppercase tracking-[0.3em] text-white">
        {@wordmark}
      </p>
      <p class="text-xs text-gray-500 uppercase tracking-[0.2em]">
        {@tagline}
      </p>
    </footer>
    """
  end
end
