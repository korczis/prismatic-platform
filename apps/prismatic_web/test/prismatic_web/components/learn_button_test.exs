defmodule PrismaticWeb.Components.LearnButtonTest do
  @moduledoc """
  Comprehensive tests for Learn Button component.

  Tests ALL functionality including:
  - Rendering with different configurations
  - Target parsing and validation
  - Context encoding/decoding
  - Button styling and sizing
  - Event handling integration
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.Component
  import PrismaticWeb.Components.LearnButton

  describe "learn_button/1 rendering" do
    test "renders basic button with default attributes" do
      assigns = %{target: "glossary:bifurcation"}

      html =
        ~H"""
        <.learn_button target={@target} />
        """
        |> rendered_to_string()

      assert html =~ ~r/phx-click="open_learn"/
      assert html =~ ~r/data-learn-target="glossary:bifurcation"/
      assert html =~ ~r/data-learn-type="glossary"/
      assert html =~ ~r/data-learn-slug="bifurcation"/
      assert html =~ "Learn: Bifurcation"
      assert html =~ "hero-academic-cap"
    end

    test "renders with custom label" do
      assigns = %{target: "concept:risk_scoring", label: "Custom Learn Text"}

      html =
        ~H"""
        <.learn_button target={@target} label={@label} />
        """
        |> rendered_to_string()

      assert html =~ "Custom Learn Text"
      refute html =~ "Learn: Risk Scoring"
    end

    test "renders with inner block content" do
      assigns = %{target: "case:false_positive"}

      html =
        ~H"""
        <.learn_button target={@target}>
          <span>Custom Inner Content</span>
        </.learn_button>
        """
        |> rendered_to_string()

      assert html =~ "Custom Inner Content"
      refute html =~ "Study: False Positive"
    end

    test "renders different sizes correctly" do
      assigns = %{target: "glossary:test"}

      for size <- ~w(xs sm md lg xl) do
        html =
          ~H"""
          <.learn_button target={@target} size={size} />
          """
          |> rendered_to_string()

        case size do
          "xs" -> assert html =~ "h-7 rounded px-2 text-xs"
          "sm" -> assert html =~ "h-8 rounded px-3 text-sm"
          "md" -> assert html =~ "h-9 rounded-md px-4 text-sm"
          "lg" -> assert html =~ "h-10 rounded-md px-6 text-base"
          "xl" -> assert html =~ "h-11 rounded-md px-8 text-base"
        end
      end
    end

    test "renders different variants correctly" do
      assigns = %{target: "glossary:test"}

      # Test outline variant (default)
      html =
        ~H"""
        <.learn_button target={@target} variant="outline" />
        """
        |> rendered_to_string()

      assert html =~ "border border-input bg-background"

      # Test ghost variant
      html =
        ~H"""
        <.learn_button target={@target} variant="ghost" />
        """
        |> rendered_to_string()

      assert html =~ "hover:bg-accent hover:text-accent-foreground"
      refute html =~ "border border-input"

      # Test solid variant
      html =
        ~H"""
        <.learn_button target={@target} variant="solid" />
        """
        |> rendered_to_string()

      assert html =~ "bg-primary text-primary-foreground"
    end

    test "renders disabled state correctly" do
      assigns = %{target: "glossary:test", disabled: true}

      html =
        ~H"""
        <.learn_button target={@target} disabled={@disabled} />
        """
        |> rendered_to_string()

      assert html =~ ~r/disabled/
      assert html =~ "disabled:pointer-events-none disabled:opacity-50"
    end

    test "renders loading state correctly" do
      assigns = %{target: "glossary:test", loading: true}

      html =
        ~H"""
        <.learn_button target={@target} loading={@loading} />
        """
        |> rendered_to_string()

      assert html =~ "Loading..."
      assert html =~ "animate-spin"
      assert html =~ ~r/disabled/
    end
  end

  describe "target parsing" do
    test "parses valid targets correctly" do
      targets_and_labels = [
        {"glossary:bifurcation", "Learn: Bifurcation"},
        {"case:false_positive_cascade", "Study: False Positive Cascade"},
        {"concept:risk_scoring", "Explore: Risk Scoring"},
        {"pattern:detection_tuning", "Understand: Detection Tuning"},
        {"algorithm:neural_network", "Dive Into: Neural Network"}
      ]

      for {target, expected_label} <- targets_and_labels do
        assigns = %{target: target}

        html =
          ~H"""
          <.learn_button target={@target} />
          """
          |> rendered_to_string()

        assert html =~ expected_label
        [type, slug] = String.split(target, ":")
        assert html =~ ~r/data-learn-type="#{type}"/
        assert html =~ ~r/data-learn-slug="#{slug}"/
      end
    end

    test "handles invalid targets gracefully" do
      invalid_targets = [
        "invalid",
        "no_colon_here",
        "too:many:colons:here",
        "",
        nil
      ]

      for target <- invalid_targets do
        assigns = %{target: target || ""}

        html =
          ~H"""
          <.learn_button target={@target} />
          """
          |> rendered_to_string()

        # Should still render but with fallback values
        assert html =~ ~r/phx-click="open_learn"/
      end
    end

    test "humanizes slugs correctly" do
      slug_transformations = [
        {"bifurcation", "Bifurcation"},
        {"false_positive", "False Positive"},
        {"risk-scoring-algorithm", "Risk Scoring Algorithm"},
        {"complex_multi_word_concept", "Complex Multi Word Concept"}
      ]

      for {slug, expected_human} <- slug_transformations do
        assigns = %{target: "glossary:#{slug}"}

        html =
          ~H"""
          <.learn_button target={@target} />
          """
          |> rendered_to_string()

        assert html =~ expected_human
      end
    end
  end

  describe "context encoding" do
    test "encodes context properly when provided" do
      context = %{
        source_page: "/perimeter/dashboard",
        domain: "example.com",
        risk_score: 742
      }

      assigns = %{target: "glossary:bifurcation", context: context}

      html =
        ~H"""
        <.learn_button target={@target} context={@context} />
        """
        |> rendered_to_string()

      # Extract encoded context from HTML
      [_, encoded] = Regex.run(~r/phx-value-context="([^"]*)"/, html)

      # Decode and verify
      decoded_context =
        encoded
        |> Base.decode64!()
        |> Jason.decode!(keys: :atoms)

      assert decoded_context.source_page == "/perimeter/dashboard"
      assert decoded_context.domain == "example.com"
      assert decoded_context.risk_score == 742
    end

    test "handles empty context gracefully" do
      assigns = %{target: "glossary:bifurcation", context: %{}}

      html =
        ~H"""
        <.learn_button target={@target} context={@context} />
        """
        |> rendered_to_string()

      assert html =~ ~r/phx-value-context=""/
    end

    test "handles invalid context gracefully" do
      # Test with various invalid context values
      invalid_contexts = [nil, "string", 123, [1, 2, 3]]

      for invalid_context <- invalid_contexts do
        assigns = %{target: "glossary:bifurcation", context: invalid_context}

        html =
          ~H"""
          <.learn_button target={@target} context={@context} />
          """
          |> rendered_to_string()

        # Should still render without crashing
        assert html =~ ~r/phx-click="open_learn"/
        assert html =~ ~r/phx-value-context=""/
      end
    end
  end

  describe "mode handling" do
    test "includes mode in phx-value attributes" do
      modes = ~w(auto academy labs both)

      for mode <- modes do
        assigns = %{target: "glossary:bifurcation", mode: mode}

        html =
          ~H"""
          <.learn_button target={@target} mode={@mode} />
          """
          |> rendered_to_string()

        assert html =~ ~r/phx-value-mode="#{mode}"/
      end
    end

    test "defaults to auto mode when not specified" do
      assigns = %{target: "glossary:bifurcation"}

      html =
        ~H"""
        <.learn_button target={@target} />
        """
        |> rendered_to_string()

      assert html =~ ~r/phx-value-mode="auto"/
    end
  end

  describe "CSS classes" do
    test "applies custom classes correctly" do
      assigns = %{target: "glossary:bifurcation", class: "custom-class another-class"}

      html =
        ~H"""
        <.learn_button target={@target} class={@class} />
        """
        |> rendered_to_string()

      assert html =~ "custom-class"
      assert html =~ "another-class"
    end

    test "combines base classes with custom classes" do
      assigns = %{target: "glossary:bifurcation", class: "custom"}

      html =
        ~H"""
        <.learn_button target={@target} class={@class} />
        """
        |> rendered_to_string()

      # Should contain both base classes and custom class
      assert html =~ "inline-flex"
      assert html =~ "items-center"
      assert html =~ "custom"
    end

    test "handles empty class attribute" do
      assigns = %{target: "glossary:bifurcation", class: ""}

      html =
        ~H"""
        <.learn_button target={@target} class={@class} />
        """
        |> rendered_to_string()

      # Should still render with base classes
      assert html =~ "inline-flex"
      refute html =~ ~r/class="[^"]*  /  # No double spaces
    end
  end

  describe "data attributes" do
    test "includes all required data attributes" do
      assigns = %{target: "concept:risk_scoring"}

      html =
        ~H"""
        <.learn_button target={@target} />
        """
        |> rendered_to_string()

      assert html =~ ~r/data-learn-target="concept:risk_scoring"/
      assert html =~ ~r/data-learn-type="concept"/
      assert html =~ ~r/data-learn-slug="risk_scoring"/
    end

    test "data attributes are properly escaped" do
      # Test with potentially problematic characters
      assigns = %{target: "glossary:test-with-special_chars"}

      html =
        ~H"""
        <.learn_button target={@target} />
        """
        |> rendered_to_string()

      assert html =~ ~r/data-learn-slug="test-with-special_chars"/
    end
  end

  describe "accessibility" do
    test "includes proper button semantics" do
      assigns = %{target: "glossary:bifurcation"}

      html =
        ~H"""
        <.learn_button target={@target} />
        """
        |> rendered_to_string()

      assert html =~ ~r/<button[^>]*type="button"/
      assert html =~ "focus-visible:outline-none"
      assert html =~ "focus-visible:ring-2"
    end

    test "disabled buttons are properly marked" do
      assigns = %{target: "glossary:bifurcation", disabled: true}

      html =
        ~H"""
        <.learn_button target={@target} disabled={@disabled} />
        """
        |> rendered_to_string()

      assert html =~ ~r/disabled/
    end
  end
end