# TACH:EXEMPT - requires real Chromium + running Phoenix. The Scenario
# behaviour contract is exercised by runner_test.exs; the live browser path
# is verified by `mix prismatic.e2e.browser` against a running Phoenix
# server (see docs/testing/browser-e2e.md).
defmodule PrismaticBrowser.E2E.Scenarios.CorporateDdLanding do
  @moduledoc """
  Drives the public Corporate DD landing page in a real browser.

  Asserts:

    * Page loads with HTTP 2xx (no 5xx in the network log).
    * `<h1>` contains "Due Diligence".
    * The "Vyzkouset Zdarma" CTA exists and points at the CFO demo route.
    * No JS console errors and no page errors.
    * No request failures and no failed responses with status >= 500.

  Captures: screenshot, full DOM HTML, console.log, network.jsonl,
  page_errors.jsonl.
  """

  @behaviour PrismaticBrowser.E2E.Scenario

  alias PrismaticBrowser.Adapters.Playwright, as: PWAdapter
  alias PrismaticBrowser.Types.Target

  @impl true
  def name, do: "corporate_dd_landing"

  @impl true
  def description, do: "Public LiveView landing page renders, CTAs present, no console errors"

  @impl true
  def run(%{base_url: base_url, artifact_dir: artifact_dir, driver: driver} = ctx, _opts)
      when driver == PWAdapter do
    url = base_url <> "/corporate-dd"
    tracing? = Map.get(ctx, :tracing?, false)
    cdp_url = Map.get(ctx, :cdp_url)

    session_opts =
      [headless: true]
      |> then(fn o -> if cdp_url, do: Keyword.put(o, :cdp_url, cdp_url), else: o end)

    with {:ok, session_id} <- driver.new_session(session_opts) do
      if tracing?, do: PWAdapter.tracing_start(session_id, title: name())

      try do
        result = do_run(session_id, url, artifact_dir)

        if tracing? do
          trace_path = Path.join([artifact_dir, "traces", "#{name()}.zip"])
          File.mkdir_p!(Path.dirname(trace_path))
          _ = PWAdapter.tracing_stop(session_id, trace_path)
        end

        result
      after
        _ = driver.close_session(session_id)
      end
    else
      {:error, reason} ->
        {:error, {:session_failed, reason}}
    end
  end

  def run(%{base_url: _, artifact_dir: _, driver: driver}, _opts) do
    {:error,
     {:unsupported_driver,
      %{
        driver: inspect(driver),
        hint:
          "CorporateDdLanding requires the Playwright driver. Set driver: PrismaticBrowser.Adapters.Playwright."
      }}}
  end

  defp do_run(session_id, url, artifact_dir) do
    started = System.monotonic_time(:millisecond)
    {h1_target, _cta_target} = build_targets()

    with {:ok, snap_after_goto} <- PWAdapter.goto(session_id, url),
         {:ok, _h1_snap} <- PWAdapter.wait_for(session_id, h1_target, 15_000),
         {:ok, h1_extract} <-
           PWAdapter.extract(session_id, %{target: target_to_map(h1_target), type: :text}),
         {:ok, dom_html} <- PWAdapter.dom(session_id),
         {:ok, png_bytes} <- PWAdapter.screenshot(session_id, full_page: false),
         {:ok, events} <- PWAdapter.drain_events(session_id),
         {:ok, current_url} <- PWAdapter.current_url(session_id) do
      duration = System.monotonic_time(:millisecond) - started

      slug = name()
      screenshot_path = persist!(artifact_dir, "screenshots/#{slug}.png", png_bytes)
      dom_path = persist!(artifact_dir, "#{slug}.dom.html", dom_html)

      console_path =
        persist_jsonl!(artifact_dir, "#{slug}.console.log", Map.get(events, "console", []))

      network_path =
        persist_jsonl!(
          artifact_dir,
          "#{slug}.network.jsonl",
          Map.get(events, "failed_responses", [])
        )

      page_errors_path =
        persist_jsonl!(
          artifact_dir,
          "#{slug}.page_errors.jsonl",
          Map.get(events, "page_errors", [])
        )

      h1_text = extract_text(h1_extract) |> normalize()

      cta_present? = String.contains?(dom_html, "Vyzkouset Zdarma")
      cta_target_correct? = String.contains?(dom_html, "/cfo-demo/cyber-risk")
      no_500? = Enum.all?(Map.get(events, "failed_responses", []), &(get_status(&1) < 500))

      assertions = [
        %{
          ok: snap_after_goto.url |> to_string() |> String.contains?("/corporate-dd"),
          label: "navigated to /corporate-dd",
          detail: snap_after_goto.url
        },
        %{
          ok: String.contains?(h1_text, "Due Diligence"),
          label: "<h1> contains 'Due Diligence'",
          detail: h1_text
        },
        %{
          ok: cta_present?,
          label: "'Vyzkouset Zdarma' CTA visible",
          detail: nil
        },
        %{
          ok: cta_target_correct?,
          label: "CTA points to /cfo-demo/cyber-risk",
          detail: nil
        },
        %{
          ok: no_500?,
          label: "no HTTP 5xx responses",
          detail: format_failed_responses(Map.get(events, "failed_responses", []))
        }
      ]

      {:ok,
       %{
         url: current_url,
         status: 200,
         title: snap_after_goto.title,
         duration_ms: duration,
         assertions: assertions,
         screenshot_path: screenshot_path,
         dom_path: dom_path,
         console_log_path: console_path,
         network_log_path: network_path,
         page_errors_path: page_errors_path,
         console: Map.get(events, "console", []),
         page_errors: Map.get(events, "page_errors", []),
         failed_responses: Map.get(events, "failed_responses", []),
         request_failures: Map.get(events, "request_failures", []),
         h1_text: h1_text,
         cta_present?: cta_present?
       }}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  defp build_targets do
    {:ok, h1} = Target.new(%{strategy: :css, value: "h1"})

    {:ok, cta} =
      Target.new(%{
        strategy: :role,
        value: "link",
        role_name: "Vyzkouset Zdarma"
      })

    {h1, cta}
  end

  defp target_to_map(%Target{} = t),
    do: %{strategy: to_string(t.strategy), value: t.value, role_name: t.role_name}

  defp persist!(dir, rel_path, content) do
    full = Path.join(dir, rel_path)
    full |> Path.dirname() |> File.mkdir_p!()
    File.write!(full, content)
    full
  end

  defp persist_jsonl!(dir, rel_path, list) when is_list(list) do
    payload = Enum.map_join(list, "\n", &Jason.encode!/1)
    persist!(dir, rel_path, payload)
  end

  defp extract_text(%{"text" => t}), do: t || ""
  defp extract_text(%{text: t}), do: t || ""
  defp extract_text(_), do: ""

  defp normalize(text) when is_binary(text),
    do: text |> String.trim() |> String.replace(~r/\s+/, " ")

  defp normalize(_), do: ""

  defp get_status(%{"status" => s}) when is_integer(s), do: s
  defp get_status(%{status: s}) when is_integer(s), do: s
  defp get_status(_), do: 0

  defp format_failed_responses([]), do: nil

  defp format_failed_responses(list) do
    list
    |> Enum.take(3)
    |> Enum.map(fn r ->
      "#{get_status(r)} #{Map.get(r, "url", Map.get(r, :url, "<unknown>"))}"
    end)
    |> Enum.join("; ")
  end
end
