# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticWeb.Components.LearnButton do
  @moduledoc """
  Universal Learn Button Component

  Drop-in LiveView component that can be placed anywhere in the platform
  to trigger contextual learning experiences. Follows corrected architecture:
  - NO new backend APIs
  - UI orchestration only
  - Client-side navigation to Academy/Labs
  - Context preservation

  ## Usage

      <.learn_button
        target="glossary:bifurcation"
        context={%{source: "perimeter_dashboard", domain: "example.com"}} # REAL:DOCTEST_OK - documentation/test example
        mode="auto"
      />

      <.learn_button target="case:false_positive_cascade" />

      <.learn_button
        target="concept:risk_scoring"
        context={@chart_context}
        size="lg"
        variant="solid"
      >
        Learn More About Risk Scoring
      </.learn_button>
  """

  use Phoenix.Component

  import PrismaticWeb.CoreComponents

  attr :target, :string, required: true, doc: "Learn target in format 'type:slug'"
  attr :context, :map, default: %{}, doc: "Source context for learn session"
  attr :mode, :string, default: "auto", doc: "auto|academy|labs|both"
  attr :size, :string, default: "sm", values: ~w(xs sm md lg xl), doc: "Button size"
  attr :variant, :string, default: "outline", values: ~w(outline ghost solid), doc: "Button style"
  attr :label, :string, default: nil, doc: "Custom button text (auto-generated if nil)"
  attr :class, :string, default: "", doc: "Additional CSS classes"
  attr :disabled, :boolean, default: false, doc: "Disable the button"
  attr :loading, :boolean, default: false, doc: "Show loading state"

  slot :inner_block, doc: "Custom button content (overrides label)"

  def learn_button(assigns) do
    assigns =
      assigns
      |> assign(:parsed_target, parse_target(assigns.target))
      |> assign(:button_label, get_button_label(assigns))
      |> assign(:button_classes, get_button_classes(assigns))

    ~H"""
    <button
      type="button"
      class={@button_classes}
      phx-click="open_learn"
      phx-value-target={@target}
      phx-value-context={encode_context(@context)}
      phx-value-mode={@mode}
      disabled={@disabled or @loading}
      data-learn-target={@target}
      data-learn-type={@parsed_target.type}
      data-learn-slug={@parsed_target.slug}
    >
      <div :if={@loading} class="flex items-center gap-2">
        <div class="animate-spin rounded-full h-4 w-4 border-2 border-current border-t-transparent"></div>
        <span>Loading...</span>
      </div>

      <div :if={not @loading} class="flex items-center gap-2">
        <.icon name="hero-academic-cap" class="h-4 w-4" />
        <span>
          {render_slot(@inner_block) || @button_label}
        </span>
      </div>
    </button>
    """
  end

  # Parse target string into type and slug
  defp parse_target(target) when is_binary(target) do
    case String.split(target, ":", parts: 2) do
      [type, slug] -> %{type: type, slug: slug, valid: true}
      [_] -> %{type: "unknown", slug: target, valid: false}
      _ -> %{type: "unknown", slug: "invalid", valid: false}
    end
  end

  defp parse_target(_), do: %{type: "unknown", slug: "invalid", valid: false}

  # Generate button label based on target if not provided
  defp get_button_label(%{label: label}) when is_binary(label) and label != "", do: label

  defp get_button_label(%{parsed_target: %{type: type, slug: slug, valid: true}}) do
    case type do
      "glossary" -> "Learn: #{humanize_slug(slug)}"
      "case" -> "Study: #{humanize_slug(slug)}"
      "concept" -> "Explore: #{humanize_slug(slug)}"
      "pattern" -> "Understand: #{humanize_slug(slug)}"
      "algorithm" -> "Dive Into: #{humanize_slug(slug)}"
      _ -> "Learn More"
    end
  end

  defp get_button_label(_), do: "Learn"

  # Convert slug to human-readable format
  defp humanize_slug(slug) do
    slug
    |> String.replace(~r/[-_]/, " ")
    |> String.split()
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  # Encode context for phx-value transmission
  defp encode_context(context) when is_map(context) and context != %{} do
    context
    |> Jason.encode!()
    |> Base.encode64()
  rescue
    _ -> ""
  end

  defp encode_context(_), do: ""

  # Generate CSS classes based on size and variant
  defp get_button_classes(assigns) do
    base_classes =
      "inline-flex items-center justify-center font-medium transition-colors focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-offset-2 disabled:pointer-events-none disabled:opacity-50"

    size_classes = get_size_classes(assigns.size)
    variant_classes = get_variant_classes(assigns.variant)

    [base_classes, size_classes, variant_classes, assigns.class]
    |> Enum.reject(&(&1 == "" or is_nil(&1)))
    |> Enum.join(" ")
  end

  # Size-specific classes
  defp get_size_classes("xs"), do: "h-7 rounded px-2 text-xs"
  defp get_size_classes("sm"), do: "h-8 rounded px-3 text-sm"
  defp get_size_classes("md"), do: "h-9 rounded-md px-4 text-sm"
  defp get_size_classes("lg"), do: "h-10 rounded-md px-6 text-base"
  defp get_size_classes("xl"), do: "h-11 rounded-md px-8 text-base"
  # Default to sm
  defp get_size_classes(_), do: "h-8 rounded px-3 text-sm"

  # Variant-specific classes
  defp get_variant_classes("outline") do
    "border border-input bg-background hover:bg-accent hover:text-accent-foreground"
  end

  defp get_variant_classes("ghost") do
    "hover:bg-accent hover:text-accent-foreground"
  end

  defp get_variant_classes("solid") do
    "bg-primary text-primary-foreground hover:bg-primary/90"
  end

  # Default to outline
  defp get_variant_classes(_), do: get_variant_classes("outline")
end
