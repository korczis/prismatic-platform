defmodule PrismaticWeb.Components.LLM.ProviderSwitcherTest do
  use PrismaticWeb.ConnCase
  import Phoenix.LiveViewTest

  alias PrismaticWeb.Components.LLM.ProviderSwitcher

  @moduletag :llm_ui

  describe "render/1" do
    test "renders all 4 providers" do
      assigns = %{
        providers: [
          %{id: "openai", name: "OpenAI", icon: "cpu-chip"},
          %{id: "anthropic", name: "Anthropic", icon: "sparkles"},
          %{id: "google", name: "Google", icon: "cube"},
          %{id: "mistral", name: "Mistral", icon: "bolt"}
        ],
        selected: nil
      }

      html = render_component(&ProviderSwitcher.render/1, assigns)

      # All provider buttons
      assert html =~ "data-provider=\"openai\""
      assert html =~ "data-provider=\"anthropic\""
      assert html =~ "data-provider=\"google\""
      assert html =~ "data-provider=\"mistral\""
    end

    test "selected provider has aria-current", do
      assigns = %{
        providers: [
          %{id: "openai", name: "OpenAI", icon: "cpu-chip"},
          %{id: "anthropic", name: "Anthropic", icon: "sparkles"}
        ],
        selected: "openai"
      }

      html = render_component(&ProviderSwitcher.render/1, assigns)

      # Selected provider
      assert html =~ ~s|data-provider="openai".*aria-current="page"|s
      refute html =~ ~s|data-provider="anthropic".*aria-current="page"|s
    end

    test "click event triggers provider change" do
      assigns = %{
        providers: [%{id: "openai", name: "OpenAI", icon: "cpu-chip"}],
        selected: nil
      }

      html = render_component(&ProviderSwitcher.render/1, assigns)

      # phx-click event
      assert html =~ "phx-click=\"select_provider\""
      assert html =~ "phx-value-provider=\"openai\""
    end

    test "displays provider icons" do
      assigns = %{
        providers: [%{id: "openai", name: "OpenAI", icon: "cpu-chip"}],
        selected: nil
      }

      html = render_component(&ProviderSwitcher.render/1, assigns)

      # Heroicon present
      assert html =~ "hero-cpu-chip"
    end

    test "applies Flowbite button styling" do
      assigns = %{
        providers: [%{id: "openai", name: "OpenAI", icon: "cpu-chip"}],
        selected: nil
      }

      html = render_component(&ProviderSwitcher.render/1, assigns)

      # Flowbite classes
      assert html =~ "inline-flex"
      assert html =~ "items-center"
      assert html =~ "rounded-lg"
    end

    test "accessible labels present" do
      assigns = %{
        providers: [%{id: "openai", name: "OpenAI", icon: "cpu-chip"}],
        selected: nil
      }

      html = render_component(&ProviderSwitcher.render/1, assigns)

      # ARIA labels
      assert html =~ "aria-label=\"Select OpenAI provider\""
    end
  end

  describe "coverage targets" do
    # Target: ≥85%
    # - render/1: ✓
    # - provider iteration: ✓
    # - selected state: ✓
  end
end
