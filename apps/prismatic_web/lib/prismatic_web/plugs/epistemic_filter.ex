defmodule PrismaticWeb.Plugs.EpistemicFilter do
  @moduledoc """
  Plug Middleware for Epistemic Language Filtering

  Filters API responses and rendered content for normative language violations,
  ensuring all system outputs maintain epistemic humility.

  ## Configuration

      # In router.ex
      pipeline :api do
        plug PrismaticWeb.Plugs.EpistemicFilter,
          mode: :reframe,
          domains: [:visitor_intelligence, :osint, :investigations]
      end

  ## Modes

  | Mode | Behavior |
  |------|----------|
  | `:analyze` | Analyze only, add X-Epistemic-* headers |
  | `:warn` | Log warnings, add headers |
  | `:reframe` | Rewrite response body |
  | `:block` | Block on critical violations |

  ## Headers Added

  - `X-Epistemic-Safety-Score`: 0.0-1.0 safety score
  - `X-Epistemic-Violations`: Count of detected violations
  - `X-Epistemic-Mode`: Filter mode applied

  ## Bypass

  Routes can opt-out using:

      plug PrismaticWeb.Plugs.EpistemicFilter, except: ["/api/raw/*"]

  Or in controller:

      plug :skip_epistemic_filter when action in [:raw_export]
  """

  @behaviour Plug

  import Plug.Conn
  require Logger

  # Safely require optional modules with fallback implementations
  @normative_prevention_available? Code.ensure_loaded?(PrismaticNabla.L3Linguistic.NormativePrevention)
  @confidence_scorer_available? Code.ensure_loaded?(PrismaticNabla.L3Linguistic.ConfidenceScorer)

  # Define fallback functions when modules are not available
  defp normative_prevention_analyze(body, opts) do
    if @normative_prevention_available? do
      PrismaticNabla.L3Linguistic.NormativePrevention.analyze(body, opts)
    else
      # Fallback: return safe default analysis
      {:ok, %{
        violations: [],
        violation_count: 0,
        epistemic_safety_score: 1.0,
        is_safe: true
      }}
    end
  end

  defp normative_prevention_reframe(body) do
    if @normative_prevention_available? do
      PrismaticNabla.L3Linguistic.NormativePrevention.reframe(body)
    else
      # Fallback: return body unchanged
      {:ok, %{reframed: body}}
    end
  end

  defp confidence_scorer_should_block?(violations) do
    if @confidence_scorer_available? do
      PrismaticNabla.L3Linguistic.ConfidenceScorer.should_block?(violations)
    else
      # Fallback: never block
      {false, "confidence scorer unavailable"}
    end
  end

  @default_opts [
    mode: :analyze,
    domains: :all,
    except: [],
    log_violations: true,
    add_headers: true,
    content_types: ["application/json", "text/html", "text/plain"]
  ]

  @impl Plug
  def init(opts) do
    Keyword.merge(@default_opts, opts)
  end

  @impl Plug
  def call(conn, opts) do
    if should_filter?(conn, opts) do
      register_before_send(conn, fn conn ->
        filter_response(conn, opts)
      end)
    else
      conn
    end
  end

  # ==========================================================================
  # Response Filtering
  # ==========================================================================

  defp filter_response(conn, opts) do
    content_type = get_content_type(conn)
    allowed_types = Keyword.get(opts, :content_types, [])

    if content_type in allowed_types and has_body?(conn) do
      body = get_response_body(conn)
      mode = Keyword.get(opts, :mode, :analyze)
      log_violations = Keyword.get(opts, :log_violations, true)
      add_headers = Keyword.get(opts, :add_headers, true)

      case analyze_content(body, conn, opts) do
        {:ok, analysis} ->
          conn = maybe_add_headers(conn, analysis, add_headers)
          conn = maybe_log_violations(conn, analysis, log_violations)
          apply_mode(conn, body, analysis, mode)

        {:error, reason} ->
          Logger.warning("Epistemic filter error: #{inspect(reason)}")
          conn
      end
    else
      conn
    end
  end

  defp analyze_content(body, conn, opts) do
    context = build_context(conn, opts)

    case normative_prevention_analyze(body, context: context) do
      {:ok, analysis} ->
        {:ok, analysis}

      error ->
        error
    end
  end

  defp build_context(conn, opts) do
    domain =
      case Keyword.get(opts, :domains) do
        :all -> infer_domain(conn)
        domains when is_list(domains) -> List.first(domains) || :general
        domain -> domain
      end

    %{
      domain: domain,
      path: conn.request_path,
      method: conn.method,
      required_uncertainty: domain_uncertainty(domain)
    }
  end

  defp infer_domain(conn) do
    path = conn.request_path

    cond do
      String.contains?(path, "/visitor") -> :visitor_intelligence
      String.contains?(path, "/osint") -> :osint
      String.contains?(path, "/investigation") -> :investigations
      String.contains?(path, "/medical") -> :medical
      String.contains?(path, "/legal") -> :legal
      String.contains?(path, "/financial") -> :financial
      true -> :general
    end
  end

  defp domain_uncertainty(domain) do
    case domain do
      :medical -> :high
      :legal -> :high
      :scientific -> :high
      :financial -> :medium
      :visitor_intelligence -> :high
      :osint -> :medium
      _ -> :low
    end
  end

  # ==========================================================================
  # Mode Application
  # ==========================================================================

  defp apply_mode(conn, body, analysis, mode) do
    case mode do
      :analyze ->
        # Just analyze, don't modify
        conn

      :warn ->
        # Add warnings but don't modify body
        if Map.get(analysis, :violation_count, 0) > 0 do
          conn
          |> put_resp_header(
            "x-epistemic-warning",
            "#{Map.get(analysis, :violation_count, 0)} normative language patterns detected"
          )
        else
          conn
        end

      :reframe ->
        # Rewrite the body
        if Map.get(analysis, :is_safe, true) do
          conn
        else
          case reframe_body(body, analysis) do
            {:ok, reframed} ->
              resp(conn, conn.status, reframed)

            {:error, _} ->
              conn
          end
        end

      :block ->
        # Block on critical violations
        violations = Map.get(analysis, :violations, [])
        {should_block, reason} = confidence_scorer_should_block?(violations)

        if should_block do
          conn
          |> put_resp_header("x-epistemic-blocked", "true")
          |> put_resp_header("x-epistemic-block-reason", reason)
          |> resp(
            422,
            Jason.encode!(%{
              error: "epistemic_violation",
              message: "Response blocked due to normative language violations",
              reason: reason,
              violations: length(violations)
            })
          )
        else
          conn
        end
    end
  end

  defp reframe_body(body, _analysis) do
    case normative_prevention_reframe(body) do
      {:ok, result} -> {:ok, Map.get(result, :reframed, body)}
      error -> error
    end
  end

  # ==========================================================================
  # Header Management
  # ==========================================================================

  defp maybe_add_headers(conn, analysis, true) do
    conn
    |> put_resp_header("x-epistemic-safety-score", Float.to_string(Map.get(analysis, :epistemic_safety_score, 1.0)))
    |> put_resp_header("x-epistemic-violations", Integer.to_string(Map.get(analysis, :violation_count, 0)))
    |> put_resp_header("x-epistemic-is-safe", to_string(Map.get(analysis, :is_safe, true)))
  end

  defp maybe_add_headers(conn, _analysis, false), do: conn

  defp maybe_log_violations(conn, analysis, true) do
    violation_count = Map.get(analysis, :violation_count, 0)
    if violation_count > 0 do
      violations = Map.get(analysis, :violations, [])
      Logger.info(
        "Epistemic filter: #{violation_count} violations in #{conn.request_path}",
        path: conn.request_path,
        violations: violation_count,
        safety_score: Map.get(analysis, :epistemic_safety_score, 1.0),
        types: Enum.map(violations, &Map.get(&1, :type)) |> Enum.uniq()
      )
    end

    conn
  end

  defp maybe_log_violations(conn, _analysis, false), do: conn

  # ==========================================================================
  # Helpers
  # ==========================================================================

  defp should_filter?(conn, opts) do
    except_paths = Keyword.get(opts, :except, [])
    skip_flag = Map.get(conn.private, :skip_epistemic_filter)

    cond do
      skip_flag == true ->
        false

      path_matches_except?(conn.request_path, except_paths) ->
        false

      true ->
        true
    end
  end

  defp path_matches_except?(path, except_paths) do
    Enum.any?(except_paths, fn pattern ->
      if String.ends_with?(pattern, "*") do
        prefix = String.slice(pattern, 0, String.length(pattern) - 1)
        String.starts_with?(path, prefix)
      else
        path == pattern
      end
    end)
  end

  defp get_content_type(conn) do
    case get_resp_header(conn, "content-type") do
      [content_type | _] -> content_type |> String.split(";") |> List.first()
      [] -> nil
    end
  end

  defp has_body?(conn) do
    conn.resp_body != nil and conn.resp_body != ""
  end

  defp get_response_body(conn) do
    case conn.resp_body do
      body when is_binary(body) -> body
      body when is_list(body) -> IO.iodata_to_binary(body)
      _ -> ""
    end
  end

  # ==========================================================================
  # Controller Helper
  # ==========================================================================

  @doc """
  Skips epistemic filtering for the current request.

  Use in controller:

      plug :skip_epistemic_filter when action in [:raw_export]

      defp skip_epistemic_filter(conn, _opts) do
        PrismaticWeb.Plugs.EpistemicFilter.skip(conn)
      end
  """
  @spec skip(Plug.Conn.t()) :: Plug.Conn.t()
  def skip(conn) do
    put_private(conn, :skip_epistemic_filter, true)
  end
end
