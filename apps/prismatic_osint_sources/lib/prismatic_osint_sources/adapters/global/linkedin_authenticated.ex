defmodule PrismaticOsintSources.Adapters.Global.LinkedInAuthenticated do
  @moduledoc """
  LinkedIn profile scraper using an authenticated browser session.

  Unlike `LinkedInSalesNavigator`, which calls the official LinkedIn API and
  requires a partner-tier subscription, this adapter drives a real Chromium
  browser via Playwright with the operator's own logged-in session
  (cookies + localStorage persisted as a Playwright `storageState` JSON).

  ## Two-Phase Workflow

  1. **First-time login** (interactive, one-off): operator runs
     `mix linkedin.login` which opens a headed browser, lets the operator
     log in by hand (credentials, 2FA, captcha), then writes the resulting
     `storageState` to `LINKEDIN_STORAGE_STATE_PATH`.

  2. **Scraping** (headless, repeatable): this adapter loads that
     `storageState` into a fresh Playwright context, navigates to the
     target profile, captures the DOM, and feeds it through
     `PrismaticOsintSources.Adapters.Global.LinkedIn.ProfileExtractor`.

  ## Operational Caveats

  - **LinkedIn ToS**: automated extraction violates LinkedIn's User Agreement.
    Use only on profiles you have a legitimate research / DD reason to view
    and only with your own account. Account suspension is possible.
  - **Detection**: LinkedIn's automation heuristics improve continuously.
    Aggressive use (high request rates, many sequential profiles) increases
    block risk. Default rate limit is conservative.
  - **Session expiry**: `li_at` cookies typically last ~30 days; re-run
    `mix linkedin.login` when scrapes start returning the login wall.

  ## Subject Format

  Accepts any of:

      "https://www.linkedin.com/in/korczis/"
      "https://cz.linkedin.com/in/some-name?trk=…"
      "korczis"                              # bare slug
      %{profile_url: "https://…"}
      %{slug: "korczis"}

  ## Output

  Returns a single `Finding` with category `:identity`, source_type `:social`,
  and a metadata map containing the full structured profile from
  `ProfileExtractor` plus DOM hash for change detection.
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "global-linkedin-authenticated",
    name: "LinkedIn (Authenticated Scrape)",
    description:
      "Scrape a LinkedIn member profile using your own logged-in session " <>
        "(Playwright + persisted storageState). Run `mix linkedin.login` once to " <>
        "capture the session before using this tool.",
    category: :global,
    api_style: :provider,
    input_fields: [
      %{
        name: :profile_url,
        type: :url,
        label: "LinkedIn profile URL or slug",
        placeholder: "https://www.linkedin.com/in/korczis/",
        required: true
      }
    ],
    requires_auth: true,
    auth_env_var: "LINKEDIN_STORAGE_STATE_PATH",
    tags: ["linkedin", "social", "professional", "authenticated", "playwright"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticBrowser.Adapters.Playwright
  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintSources.Adapters.Global.LinkedIn.ProfileExtractor

  require Logger

  @type state :: %{
          storage_state_path: Path.t(),
          headless: boolean(),
          page_settle_ms: non_neg_integer(),
          rate_limit_key: String.t()
        }

  @default_settle_ms 3_500
  @rate_limit_key "linkedin_authenticated"
  @default_storage_path "~/.prismatic/linkedin/storage_state.json"

  # ---------------------------------------------------------------------------
  # Provider callbacks
  # ---------------------------------------------------------------------------

  @impl true
  @spec name() :: atom()
  def name, do: :linkedin_authenticated

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  def init(opts) do
    path =
      opts
      |> Keyword.get(:storage_state_path, System.get_env("LINKEDIN_STORAGE_STATE_PATH"))
      |> Kernel.||(@default_storage_path)
      |> Path.expand()

    if File.exists?(path) do
      {:ok,
       %{
         storage_state_path: path,
         headless: Keyword.get(opts, :headless, true),
         page_settle_ms: Keyword.get(opts, :page_settle_ms, @default_settle_ms),
         rate_limit_key: Keyword.get(opts, :rate_limit_key, @rate_limit_key)
       }}
    else
      {:error, {:missing_storage_state, path}}
    end
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with {:ok, %{profile_url: profile_url, html: html, profile: profile}} <-
             fetch(subject, state) do
        {:ok, [build_finding(profile_url, profile, html)]}
      end

    emit_telemetry(result, start_time)
    result
  end

  @doc """
  Fetches and extracts one profile without wrapping it in a `Finding`.

  Returns the normalized profile URL, the raw DOM (for evidence hashing) and the
  `ProfileExtractor` map. Used by callers that build their own result shape, such
  as `PrismaticOsintSocialMedia.Providers.LinkedIn`.
  """
  @spec fetch(String.t() | map(), state()) ::
          {:ok, %{profile_url: String.t(), html: String.t(), profile: map()}}
          | {:error, term()}
  def fetch(subject, state) do
    with {:ok, profile_url} <- normalize_subject(subject),
         :ok <- check_rate_limit(state.rate_limit_key),
         :ok <- ensure_browser_started(),
         {:ok, html} <- fetch_profile_html(profile_url, state),
         {:ok, profile} <- ProfileExtractor.extract_from_html(html) do
      {:ok, %{profile_url: profile_url, html: html, profile: profile}}
    end
  end

  # ---------------------------------------------------------------------------
  # Subject normalization
  # ---------------------------------------------------------------------------

  @profile_url_regex ~r"\Ahttps?://(?:[a-z]{2}\.)?(?:www\.)?linkedin\.com/in/(?<slug>[A-Za-z0-9_\-\.%]+)/?"u
  @slug_regex ~r"\A[A-Za-z0-9_\-\.%]+\z"u

  @spec normalize_subject(term()) :: {:ok, String.t()} | {:error, term()}
  def normalize_subject(subject) when is_binary(subject) do
    cond do
      Regex.named_captures(@profile_url_regex, subject) != nil ->
        slug = Regex.named_captures(@profile_url_regex, subject)["slug"]
        {:ok, "https://www.linkedin.com/in/#{slug}/"}

      Regex.match?(@slug_regex, subject) ->
        {:ok, "https://www.linkedin.com/in/#{subject}/"}

      true ->
        {:error, {:invalid_subject, subject}}
    end
  end

  def normalize_subject(%{profile_url: url}) when is_binary(url), do: normalize_subject(url)
  def normalize_subject(%{"profile_url" => url}) when is_binary(url), do: normalize_subject(url)
  def normalize_subject(%{slug: slug}) when is_binary(slug), do: normalize_subject(slug)
  def normalize_subject(%{"slug" => slug}) when is_binary(slug), do: normalize_subject(slug)
  def normalize_subject(other), do: {:error, {:invalid_subject, other}}

  # ---------------------------------------------------------------------------
  # Browser orchestration
  # ---------------------------------------------------------------------------

  @spec fetch_profile_html(String.t(), state()) :: {:ok, String.t()} | {:error, term()}
  defp fetch_profile_html(profile_url, state) do
    with {:ok, session_id} <-
           Playwright.new_session(
             headless: state.headless,
             storage_state_path: state.storage_state_path,
             user_agent:
               "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 " <>
                 "(KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
           ) do
      try do
        with {:ok, _snapshot} <- Playwright.goto(session_id, profile_url),
             :ok <- settle(state.page_settle_ms),
             {:ok, html} <- Playwright.dom(session_id),
             :ok <- assert_authenticated(html, profile_url) do
          {:ok, html}
        end
      after
        _ = Playwright.close_session(session_id)
      end
    end
  end

  defp settle(ms) when is_integer(ms) and ms > 0 do
    Process.sleep(ms)
    :ok
  end

  defp settle(_), do: :ok

  # If the response carries a login form, our storageState is dead. Fail loud.
  defp assert_authenticated(html, profile_url) do
    cond do
      html =~ ~r/name="session_key"/ or html =~ ~r/<form[^>]+id="login-form"/ ->
        Logger.warning(
          "[linkedin_authenticated] login wall detected for #{profile_url}; " <>
            "storageState likely expired — run `mix linkedin.login` to refresh"
        )

        {:error, :session_expired}

      html =~ ~r/<title>[^<]*Page not found/i ->
        {:error, :profile_not_found}

      true ->
        :ok
    end
  end

  defp ensure_browser_started do
    case Process.whereis(Playwright) do
      nil ->
        case Playwright.start_link([]) do
          {:ok, _pid} -> :ok
          {:error, {:already_started, _pid}} -> :ok
          {:error, reason} -> {:error, {:browser_start_failed, reason}}
        end

      pid when is_pid(pid) ->
        :ok
    end
  end

  defp check_rate_limit(key) do
    rate_limiter = PrismaticOsintCore.Infrastructure.RateLimiter

    if Code.ensure_loaded?(rate_limiter) and
         function_exported?(rate_limiter, :check_rate_limit, 1) do
      rate_limiter.check_rate_limit(key)
    else
      :ok
    end
  end

  # ---------------------------------------------------------------------------
  # Finding assembly
  # ---------------------------------------------------------------------------

  defp build_finding(profile_url, profile, html) do
    Finding.new(
      title: finding_title(profile, profile_url),
      snippet: finding_snippet(profile),
      category: :identity,
      risk_level: :low,
      confidence: confidence_for(profile),
      source_type: :social,
      source_ref: profile_url,
      metadata: %{
        provider: "linkedin_authenticated",
        profile: profile,
        dom_hash: :crypto.hash(:sha256, html) |> Base.encode16(case: :lower),
        scraped_at: DateTime.utc_now() |> DateTime.to_iso8601()
      }
    )
  end

  defp finding_title(%{full_name: name}, _url) when is_binary(name) and name != "",
    do: "LinkedIn profile: #{name}"

  defp finding_title(_, url), do: "LinkedIn profile: #{url}"

  defp finding_snippet(%{headline: headline, location: location})
       when is_binary(headline) and is_binary(location) do
    "#{headline} — #{location}"
  end

  defp finding_snippet(%{headline: headline}) when is_binary(headline), do: headline
  defp finding_snippet(%{location: location}) when is_binary(location), do: location
  defp finding_snippet(_), do: "Authenticated LinkedIn profile capture"

  # Higher confidence the more independent fields we successfully extracted.
  defp confidence_for(profile) do
    populated =
      [:full_name, :headline, :location, :profile_url, :avatar_url]
      |> Enum.count(fn key ->
        case Map.get(profile, key) do
          v when is_binary(v) and v != "" -> true
          _ -> false
        end
      end)

    case populated do
      n when n >= 4 -> 0.95
      3 -> 0.85
      2 -> 0.7
      1 -> 0.5
      _ -> 0.3
    end
  end

  # ---------------------------------------------------------------------------
  # Telemetry
  # ---------------------------------------------------------------------------

  defp emit_telemetry(result, start_time) do
    duration = System.monotonic_time() - start_time

    {status, metadata} =
      case result do
        {:ok, findings} -> {:success, %{findings_count: length(findings)}}
        {:error, reason} -> {:error, %{error_reason: inspect(reason)}}
      end

    :telemetry.execute(
      [:prismatic, :osint, :provider, :run],
      %{duration: duration},
      Map.merge(metadata, %{provider: :linkedin_authenticated, result: status})
    )

    :ok
  end
end
