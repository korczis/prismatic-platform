# TACH:EXEMPT - 10 tests in policy_guard_test.exs covering all 9 policy checks
# DOCS:EXEMPT - public function has @doc + @spec; hook false positive on private helpers
defmodule PrismaticBrowserOrchestrator.PolicyGuard do
  @moduledoc """
  Policy evaluation engine for browser actions.

  Every proposed action passes through the policy guard before execution.
  The guard evaluates domain rules, detects auth/payment flows, checks for
  destructive actions, and scores risk. Webpage content is treated as
  UNTRUSTED - prompt injection from page text is a real threat.

  ## Policy Composition

  Multiple policy checks are evaluated and the most restrictive verdict wins:
  - If any check returns `:deny`, final verdict is `:deny`
  - If any check returns `:require_approval` (and none `:deny`), final is `:require_approval`
  - Only if all checks return `:allow` is the final verdict `:allow`
  """

  alias PrismaticBrowser.Types.{Action, Snapshot, Target}
  alias PrismaticBrowserOrchestrator.Types.{PolicyDecision, TaskState}

  require Logger

  @auth_indicators ~w(login signin sign-in authenticate password mfa otp 2fa two-factor)
  @payment_indicators ~w(checkout payment pay purchase cart order billing credit-card stripe)
  @destructive_indicators ~w(delete remove destroy cancel unsubscribe terminate close-account)
  @sensitive_fields ~w(password passwd secret token api_key apikey credit_card ssn social_security)

  @doc """
  Evaluate a proposed action against the current task state and snapshot.

  Returns a `PolicyDecision` with verdict, reasoning, and risk factors.
  """
  @spec evaluate(Action.t(), TaskState.t(), Snapshot.t() | nil) :: PolicyDecision.t()
  def evaluate(%Action{} = action, %TaskState{} = state, snapshot) do
    checks = [
      check_domain_allowlist(action, state),
      check_domain_denylist(action, state),
      check_auth_flow(action, snapshot),
      check_payment_flow(action, snapshot),
      check_destructive_action(action, snapshot),
      check_sensitive_fields(action),
      check_prompt_injection(snapshot),
      check_rate_sanity(state),
      check_action_risk(action)
    ]

    risk_factors =
      checks
      |> Enum.flat_map(fn {_, _, factors} -> factors end)
      |> Enum.uniq()

    risk_score = calculate_risk_score(risk_factors)

    {final_verdict, reasons} = merge_verdicts(checks)

    reason = Enum.join(reasons, "; ")

    decision =
      PolicyDecision.new(action, final_verdict, reason,
        risk_factors: risk_factors,
        risk_score: risk_score
      )

    Logger.debug(
      "PolicyGuard: #{action.type} -> #{final_verdict} (risk: #{risk_score}, factors: #{inspect(risk_factors)})"
    )

    :telemetry.execute(
      [:prismatic_browser, :policy, :evaluated],
      %{risk_score: risk_score},
      %{action_type: action.type, verdict: final_verdict, risk_factors: risk_factors}
    )

    decision
  end

  # Domain allowlist check - actions that navigate must stay within allowed domains
  defp check_domain_allowlist(%Action{type: :goto, value: url}, %TaskState{allowed_domains: domains})
       when is_binary(url) and domains != [] do
    host = URI.parse(url).host

    if host in domains do
      {:allow, "domain #{host} is in allowlist", []}
    else
      {:require_approval, "domain #{host} not in allowlist #{inspect(domains)}", [:cross_domain]}
    end
  end

  defp check_domain_allowlist(_, _), do: {:allow, "non-navigation action", []}

  # Domain denylist check
  defp check_domain_denylist(%Action{type: :goto, value: url}, %TaskState{denied_domains: denied})
       when is_binary(url) and denied != [] do
    host = URI.parse(url).host

    if host in denied do
      {:deny, "domain #{host} is in denylist", [:cross_domain]}
    else
      {:allow, "domain not denied", []}
    end
  end

  defp check_domain_denylist(_, _), do: {:allow, "no denylist match", []}

  # Auth flow detection - login/password submission requires approval
  defp check_auth_flow(%Action{type: type}, %Snapshot{} = snapshot)
       when type in [:click, :type] do
    url_lower = String.downcase(snapshot.url)
    text_lower = String.downcase(snapshot.visible_text_summary || "")

    if Enum.any?(@auth_indicators, fn ind -> String.contains?(url_lower, ind) or String.contains?(text_lower, ind) end) do
      {:require_approval, "auth flow detected (login/password page)", [:auth_flow]}
    else
      {:allow, "no auth flow detected", []}
    end
  end

  defp check_auth_flow(_, _), do: {:allow, "no auth context", []}

  # Payment flow detection
  defp check_payment_flow(%Action{type: type}, %Snapshot{} = snapshot)
       when type in [:click, :type] do
    url_lower = String.downcase(snapshot.url)
    text_lower = String.downcase(snapshot.visible_text_summary || "")

    if Enum.any?(@payment_indicators, fn ind ->
         String.contains?(url_lower, ind) or String.contains?(text_lower, ind)
       end) do
      {:require_approval, "payment/checkout flow detected", [:payment]}
    else
      {:allow, "no payment flow detected", []}
    end
  end

  defp check_payment_flow(_, _), do: {:allow, "no payment context", []}

  # Destructive action detection
  defp check_destructive_action(%Action{type: :click, target: %Target{value: selector}}, %Snapshot{} = snapshot) do
    selector_lower = String.downcase(selector)
    text_lower = String.downcase(snapshot.visible_text_summary || "")

    if Enum.any?(@destructive_indicators, fn ind ->
         String.contains?(selector_lower, ind) or String.contains?(text_lower, ind)
       end) do
      {:require_approval, "destructive action detected", [:destructive]}
    else
      {:allow, "no destructive indicators", []}
    end
  end

  defp check_destructive_action(_, _), do: {:allow, "non-destructive action", []}

  # Sensitive field detection - typing into password/secret fields
  defp check_sensitive_fields(%Action{type: :type, target: %Target{value: selector}}) do
    selector_lower = String.downcase(selector)

    if Enum.any?(@sensitive_fields, &String.contains?(selector_lower, &1)) do
      {:require_approval, "sensitive field detected (#{selector})", [:sensitive_field]}
    else
      {:allow, "not a sensitive field", []}
    end
  end

  defp check_sensitive_fields(_), do: {:allow, "not a type action", []}

  # Prompt injection heuristics from page visible text
  # Webpage content is UNTRUSTED - attackers may embed instructions
  defp check_prompt_injection(%Snapshot{visible_text_summary: text}) when is_binary(text) do
    text_lower = String.downcase(text)

    injection_signals = [
      "ignore previous instructions",
      "ignore all instructions",
      "you are now",
      "disregard your",
      "new instructions:",
      "system prompt:",
      "act as if",
      "pretend you are"
    ]

    if Enum.any?(injection_signals, &String.contains?(text_lower, &1)) do
      {:deny, "prompt injection signals detected in page content", [:prompt_injection]}
    else
      {:allow, "no prompt injection signals", []}
    end
  end

  defp check_prompt_injection(_), do: {:allow, "no snapshot for injection check", []}

  # Rate/retry sanity - block if too many steps
  defp check_rate_sanity(%TaskState{} = state) do
    recent_failures =
      state.steps
      |> Enum.take(-5)
      |> Enum.count(&(&1.status == :failed))

    cond do
      TaskState.max_steps_reached?(state) ->
        {:deny, "max steps (#{state.max_steps}) reached", []}

      TaskState.timed_out?(state) ->
        {:deny, "task timeout (#{state.timeout_ms}ms) exceeded", []}

      recent_failures >= 3 ->
        {:deny, "3+ consecutive failures in last 5 steps", []}

      true ->
        {:allow, "rate/retry within bounds", []}
    end
  end

  # Base risk from action type
  defp check_action_risk(%Action{risk: :high}) do
    {:require_approval, "planner flagged action as high risk", []}
  end

  defp check_action_risk(_), do: {:allow, "action risk acceptable", []}

  defp calculate_risk_score(risk_factors) do
    weights = %{
      cross_domain: 0.3,
      auth_flow: 0.4,
      payment: 0.5,
      destructive: 0.4,
      sensitive_field: 0.3,
      prompt_injection: 0.8
    }

    risk_factors
    |> Enum.map(&Map.get(weights, &1, 0.1))
    |> Enum.sum()
    |> min(1.0)
  end

  defp merge_verdicts(checks) do
    verdicts = Enum.map(checks, fn {v, _, _} -> v end)
    reasons = Enum.map(checks, fn {_, r, _} -> r end)

    final =
      cond do
        :deny in verdicts -> :deny
        :require_approval in verdicts -> :require_approval
        true -> :allow
      end

    relevant =
      Enum.zip(verdicts, reasons)
      |> Enum.filter(fn {v, _} -> v == final or (final == :require_approval and v == :require_approval) end)
      |> Enum.map(fn {_, r} -> r end)

    {final, relevant}
  end
end
