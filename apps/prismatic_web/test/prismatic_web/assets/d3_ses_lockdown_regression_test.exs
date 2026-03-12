defmodule PrismaticWeb.Assets.D3SesLockdownRegressionTest do
  @moduledoc """
  Regression test for d3.js SES lockdown isolation.

  MetaMask browser extension's SES lockdown freezes Object prototypes,
  causing d3.js static initialization to throw:
    "Cannot set property format of #<Object> which has only a getter"

  A static `import * as d3 from 'd3'` would crash the entire esbuild
  IIFE bundle, preventing LiveSocket from connecting.

  Fix: Dynamic import('d3') with .catch() handler isolates d3 errors.
  All d3-consuming hooks use defensive `const d3 = window.d3; if (!d3) return;`
  pattern to gracefully degrade when d3 is unavailable.

  Also verifies fly.production.toml PHX_HOST matches the production domain
  to prevent check_origin from rejecting WebSocket/longpoll connections.
  """

  use ExUnit.Case, async: true

  @js_assets_path Path.expand("../../../assets/js", __DIR__)
  @fly_production_toml Path.expand("../../../../../fly.production.toml", __DIR__)

  describe "d3 dynamic import isolation" do
    test "app.js uses dynamic import('d3') instead of static import" do
      app_js = File.read!(Path.join(@js_assets_path, "app.js"))

      # REGRESSION: Must NOT have static d3 import (would crash bundle under SES lockdown)
      refute app_js =~ ~r/^import\s.*from\s+['"]d3['"]/m,
             "app.js must NOT use static import from 'd3' - SES lockdown would crash the bundle"

      # Must have dynamic import with catch handler
      assert app_js =~ "import('d3')",
             "app.js must use dynamic import('d3') for SES lockdown isolation"

      assert app_js =~ ".catch(",
             "Dynamic d3 import must have .catch() handler for error isolation"

      # Must set window.d3 for hooks to access
      assert app_js =~ "window.d3",
             "app.js must expose d3 via window.d3 for hook access"
    end

    test "term_analytics_hooks.js uses defensive window.d3 pattern" do
      content = File.read!(Path.join(@js_assets_path, "term_analytics_hooks.js"))

      refute content =~ ~r/^import\s.*from\s+['"]d3['"]/m,
             "term_analytics_hooks.js must NOT have static d3 import"

      assert content =~ "window.d3",
             "term_analytics_hooks.js must use window.d3 defensive pattern"
    end

    test "glossary_lab_hooks.js uses defensive window.d3 pattern" do
      content = File.read!(Path.join(@js_assets_path, "glossary_lab_hooks.js"))

      refute content =~ ~r/^import\s.*from\s+['"]d3['"]/m,
             "glossary_lab_hooks.js must NOT have static d3 import"

      assert content =~ "window.d3",
             "glossary_lab_hooks.js must use window.d3 defensive pattern"
    end

    test "cognitive-hooks.js uses defensive window.d3 pattern" do
      content = File.read!(Path.join(@js_assets_path, "cognitive-hooks.js"))

      refute content =~ ~r/^import\s.*from\s+['"]d3['"]/m,
             "cognitive-hooks.js must NOT have static d3 import"

      assert content =~ "window.d3",
             "cognitive-hooks.js must use window.d3 defensive pattern"
    end

    test "hooks.js uses defensive window.d3 pattern" do
      content = File.read!(Path.join(@js_assets_path, "hooks.js"))

      refute content =~ ~r/^import\s.*from\s+['"]d3['"]/m,
             "hooks.js must NOT have static d3 import"

      assert content =~ "window.d3",
             "hooks.js must use window.d3 defensive pattern"
    end

    test "agent-coordination-charts.js uses defensive window.d3 pattern" do
      content = File.read!(Path.join(@js_assets_path, "hooks/agent-coordination-charts.js"))

      refute content =~ ~r/^import\s.*from\s+['"]d3['"]/m,
             "agent-coordination-charts.js must NOT have static d3 import"

      assert content =~ "window.d3",
             "agent-coordination-charts.js must use window.d3 defensive pattern"
    end

    test "no JS files inject D3 via CDN script tags" do
      js_files =
        @js_assets_path
        |> Path.join("**/*.js")
        |> Path.wildcard()
        |> Enum.reject(&String.ends_with?(&1, ".clean"))

      cdn_injectors =
        Enum.filter(js_files, fn file ->
          content = File.read!(file)
          content =~ ~r/d3js\.org\/d3\.v[0-9]+/
        end)

      assert cdn_injectors == [],
             "Found D3 CDN fallback script injection in: #{Enum.join(cdn_injectors, ", ")}. " <>
               "D3 must only be loaded via npm bundle (dynamic import in app.js). " <>
               "CDN fallbacks bypass SES lockdown protection and create external dependencies."
    end

    test "no JS files in assets/js/ have static d3 imports" do
      js_files =
        @js_assets_path
        |> Path.join("**/*.js")
        |> Path.wildcard()

      static_d3_imports =
        Enum.filter(js_files, fn file ->
          content = File.read!(file)
          content =~ ~r/^import\s.*from\s+['"]d3['"]/m
        end)

      assert static_d3_imports == [],
             "Found static d3 imports in: #{Enum.join(static_d3_imports, ", ")}. " <>
               "All d3 imports must be dynamic to prevent SES lockdown crashes."
    end
  end

  describe "production PHX_HOST configuration" do
    test "fly.production.toml PHX_HOST is a custom domain, not .fly.dev" do
      content = File.read!(@fly_production_toml)

      # REGRESSION: PHX_HOST must be a custom domain (not .fly.dev).
      # Wrong PHX_HOST causes check_origin to reject WebSocket/longpoll connections.
      assert content =~ ~r/PHX_HOST\s*=\s*'/,
             "fly.production.toml must define PHX_HOST"

      # Must NOT point to the internal fly.dev domain
      refute content =~ ~r/PHX_HOST\s*=\s*'[^']*\.fly\.dev'/,
             "fly.production.toml PHX_HOST must NOT be a .fly.dev internal domain. " <>
               "This causes check_origin to reject connections from the custom domain."
    end
  end
end
