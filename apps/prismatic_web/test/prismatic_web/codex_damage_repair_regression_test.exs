defmodule PrismaticWeb.CodexDamageRepairRegressionTest do
  @moduledoc """
  Regression tests for `fix(web): tailwind + WS + dev.exs config — codex damage repair`.

  Codex (external tool) had wiped working-tree fixes and deleted 3 config blocks.
  Each test below pins a specific repair so a future revert (or re-occurrence) is
  caught at commit time, not in production.
  """

  use ExUnit.Case, async: true

  @project_root Path.expand("../../../..", __DIR__)
  @tailwind_config Path.join(@project_root, "apps/prismatic_web/assets/tailwind.config.js")
  @app_js Path.join(@project_root, "apps/prismatic_web/assets/js/app.js")
  @endpoint_ex Path.join(@project_root, "apps/prismatic_web/lib/prismatic_web/endpoint.ex")
  @dev_exs Path.join(@project_root, "config/dev.exs")

  describe "tailwind content paths (relative -> absolute repair)" do
    test "tailwind.config.js uses absolute paths via path.join(__dirname)" do
      content = File.read!(@tailwind_config)

      assert content =~ "path.join(__dirname",
             "Tailwind content paths must be absolute via __dirname. Relative paths " <>
               "(./js/**, ../lib/...) silently break when tailwind CLI is invoked " <>
               "from apps/prismatic_web cwd; content scan misses top-20, bg-gray-950, " <>
               "all lg: variants."

      assert content =~ "const here =",
             "Expected `here` helper for absolute path construction."

      refute content =~ "'./js/**/*.js'",
             "Relative content path './js/**/*.js' must not return — codex regression."
    end
  end

  describe "LiveSocket WS-only transport (longPollFallbackMs removal)" do
    test "app.js does NOT contain longPollFallbackMs" do
      content = File.read!(@app_js)

      refute content =~ "longPollFallbackMs",
             "longPollFallbackMs silently masks WebSocket failures (proxy/CSP/port " <>
               "issues) behind a 2.5s degraded UX. WS-only surfaces the disconnect " <>
               "flash so failures are visible and fixable."
    end

    test "app.js exposes diagnostic shim window.__PRISMATIC_LIVE_SOCKET__" do
      content = File.read!(@app_js)

      assert content =~ "window.__PRISMATIC_LIVE_SOCKET__",
             "Diagnostic shim required for tests + manual transport inspection."

      assert content =~ "transport: 'websocket-only'",
             "Shim must assert WS-only intent."
    end

    test "endpoint.ex has @longpoll_config disabling long-poll in :dev/:test" do
      content = File.read!(@endpoint_ex)

      assert content =~ "@longpoll_config",
             "Module attribute @longpoll_config required to gate longpoll per env."

      assert content =~ ~r/env\s+in\s+\[:dev,\s+:test\][^-]*->\s*\n\s*false/,
             "@longpoll_config must be `false` for :dev/:test (codex regression: " <>
               "transport-downgrade fallback masked WS failures)."
    end
  end

  describe "config/dev.exs restored config blocks (3 codex deletions)" do
    test "logger :console rich-metadata format is restored" do
      content = File.read!(@dev_exs)

      assert content =~ "config :logger, :console,",
             "Logger console backend configuration deleted by codex."

      assert content =~ "format: \"[$level] $message $metadata",
             "Logger console rich-metadata format required for dev ergonomics."
    end

    test "prismatic_customer_success Repo is configured" do
      content = File.read!(@dev_exs)

      assert content =~ "config :prismatic_customer_success, PrismaticCustomerSuccess.Repo",
             "Customer Success Repo config deleted by codex — app would be unstartable."
    end

    test "pdf_generator graceful-failure flag is configured" do
      content = File.read!(@dev_exs)

      assert content =~ "config :pdf_generator, raise_on_missing_wkhtmltopdf_binary: false",
             "pdf_generator config deleted by codex — PDF generation would raise " <>
               "instead of degrading gracefully."
    end
  end

  describe "live_reload iframe_attrs format (map -> keyword list repair)" do
    test "iframe_attrs uses keyword list (not map)" do
      content = File.read!(@dev_exs)

      assert content =~ ~r/iframe_attrs:\s*\[style:/,
             "iframe_attrs must be a keyword list. phoenix_live_reload 1.6.2 calls " <>
               "Keyword.merge/2 which crashes on a map."

      refute content =~ ~r/iframe_attrs:\s*%\{/,
             "iframe_attrs as map %{...} crashes phoenix_live_reload 1.6.2."
    end
  end
end
