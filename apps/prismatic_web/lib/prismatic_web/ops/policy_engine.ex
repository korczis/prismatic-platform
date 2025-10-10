defmodule PrismaticWeb.Ops.PolicyEngine do
  @moduledoc """
  Policy Engine for command validation and compliance checks.

  This module implements mandatory preflight checks for all commands:
  - PII detection and pseudonymization requirements
  - Consent verification for data processing
  - Rate limiting and quota checks
  - TTL validation
  - Audit completeness verification

  All policy violations must be resolved before command execution.
  """

  require Logger

  @doc """
  Runs all policy checks against a command.

  Returns {:ok, policy_result} with any warnings or requirements,
  or {:error, violations} if critical policies are violated.
  """
  def check_policies(command) do
    checks = [
      &pii_check/1,
      &consent_check/1,
      &quota_check/1,
      &ttl_check/1,
      &audit_complete_check/1,
      &classification_check/1
    ]

    results = Enum.map(checks, fn check -> check.(command) end)

    violations = Enum.filter(results, &match?({:violation, _}, &1))
    warnings = Enum.filter(results, &match?({:warning, _}, &1))
    requirements = Enum.filter(results, &match?({:requirement, _}, &1))

    if Enum.empty?(violations) do
      {:ok,
       %{
         warnings: Enum.map(warnings, &elem(&1, 1)),
         requirements: Enum.map(requirements, &elem(&1, 1)),
         passed: true
       }}
    else
      {:error, Enum.map(violations, &elem(&1, 1))}
    end
  end

  @doc """
  Validates that PII in payload is properly handled.
  """
  def pii_check(command) do
    payload = command["payload"] || %{}
    policy_tags = command["policy_tags"] || []

    cond do
      "no-pii" in policy_tags ->
        if contains_potential_pii?(payload) do
          {:violation, "Command tagged 'no-pii' but payload contains potential PII"}
        else
          {:ok, "No PII detected"}
        end

      "pii-check" in policy_tags ->
        if contains_potential_pii?(payload) do
          {:requirement, "PII detected - ensure pseudonymization and consent"}
        else
          {:ok, "PII check passed"}
        end

      true ->
        if contains_potential_pii?(payload) do
          {:warning, "Potential PII detected - consider adding 'pii-check' policy tag"}
        else
          {:ok, "No PII concerns"}
        end
    end
  end

  @doc """
  Validates consent requirements for data processing.
  """
  def consent_check(command) do
    policy_tags = command["policy_tags"] || []
    payload = command["payload"] || %{}

    if "consent-check" in policy_tags do
      case get_consent_evidence(payload) do
        {:ok, _evidence} ->
          {:ok, "Consent evidence verified"}

        {:error, :missing} ->
          {:violation, "Consent required but no evidence provided"}

        {:error, :invalid} ->
          {:violation, "Invalid consent evidence"}
      end
    else
      {:ok, "No consent check required"}
    end
  end

  @doc """
  Validates rate limits and quotas.
  """
  def quota_check(command) do
    created_by = command["created_by"]
    intent = command["intent"]

    # Check global rate limits
    case check_rate_limit(intent, :global) do
      :ok ->
        # Check per-user rate limits
        case check_rate_limit(intent, {:user, created_by}) do
          :ok ->
            {:ok, "Quota check passed"}

          {:error, :rate_limited} ->
            {:violation, "User rate limit exceeded for #{intent}"}
        end

      {:error, :rate_limited} ->
        {:violation, "Global rate limit exceeded for #{intent}"}
    end
  end

  @doc """
  Validates command TTL hasn't expired.
  """
  def ttl_check(command) do
    audit_meta = command["audit_meta"] || %{}
    created_at = command["created_at"]
    ttl_seconds = audit_meta["ttl_seconds"] || 3600

    case DateTime.from_iso8601(created_at) do
      {:ok, created_datetime, _} ->
        expiry_time = DateTime.add(created_datetime, ttl_seconds, :second)

        if DateTime.before?(DateTime.utc_now(), expiry_time) do
          {:ok, "TTL check passed"}
        else
          {:violation, "Command has expired (TTL: #{ttl_seconds}s)"}
        end

      {:error, _} ->
        {:violation, "Invalid created_at timestamp"}
    end
  end

  @doc """
  Validates audit completeness for dry run commands.
  """
  def audit_complete_check(command) do
    dry_run = command["dry_run"]

    if dry_run do
      # For dry run commands, we just need to ensure audit metadata is complete
      audit_meta = command["audit_meta"] || %{}
      required_fields = ["correlation_id", "ttl_seconds", "replay_seed"]

      missing_fields = Enum.filter(required_fields, &is_nil(audit_meta[&1]))

      if Enum.empty?(missing_fields) do
        {:ok, "Audit metadata complete"}
      else
        {:violation, "Missing audit metadata: #{Enum.join(missing_fields, ", ")}"}
      end
    else
      {:requirement, "Execution requires completed dry run audit"}
    end
  end

  @doc """
  Validates classification level access.
  """
  def classification_check(command) do
    policy_tags = command["policy_tags"] || []
    created_by = command["created_by"]

    # Determine required classification level from policy tags
    classification_level = determine_classification_level(policy_tags)

    case check_classification_access(created_by, classification_level) do
      :ok ->
        {:ok, "Classification access verified"}

      {:error, :insufficient_clearance} ->
        {:violation, "Insufficient clearance for #{classification_level} classification"}

      {:error, :user_not_found} ->
        {:violation, "User not found for classification check"}
    end
  end

  # Private helper functions

  defp contains_potential_pii?(payload) when is_map(payload) do
    pii_patterns = [
      # SSN pattern
      ~r/\b\d{3}-\d{2}-\d{4}\b/,
      # Email
      ~r/\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Z|a-z]{2,}\b/,
      # Credit card
      ~r/\b\d{4}[\s-]?\d{4}[\s-]?\d{4}[\s-]?\d{4}\b/,
      # Phone
      ~r/\b\+?1?[-.\s]?\(?[0-9]{3}\)?[-.\s]?[0-9]{3}[-.\s]?[0-9]{4}\b/
    ]

    payload_string = Jason.encode!(payload)
    Enum.any?(pii_patterns, &Regex.match?(&1, payload_string))
  end

  defp contains_potential_pii?(_), do: false

  defp get_consent_evidence(payload) do
    case payload["consent_evidence"] do
      nil ->
        {:error, :missing}

      evidence when is_map(evidence) ->
        if valid_consent_evidence?(evidence) do
          {:ok, evidence}
        else
          {:error, :invalid}
        end

      _ ->
        {:error, :invalid}
    end
  end

  defp valid_consent_evidence?(evidence) do
    required_fields = ["subject_id", "consent_type", "granted_at", "signature"]
    Enum.all?(required_fields, &Map.has_key?(evidence, &1))
  end

  defp check_rate_limit(intent, scope) do
    # TODO: Implement actual rate limiting with Redis or ETS
    # For now, simulate rate limit check
    case get_rate_limit_config(intent, scope) do
      {:ok, limit, window} ->
        current_count = get_current_usage(intent, scope, window)

        if current_count < limit do
          :ok
        else
          {:error, :rate_limited}
        end

      {:error, :not_configured} ->
        # No rate limit configured
        :ok
    end
  end

  defp get_rate_limit_config(intent, scope) do
    # Default rate limits - in production, load from config
    defaults = %{
      "rve.generate_report" => %{
        global: {100, :hour},
        user: {10, :hour}
      }
    }

    case defaults[intent] do
      nil ->
        {:error, :not_configured}

      limits ->
        case scope do
          :global -> {:ok, elem(limits.global, 0), elem(limits.global, 1)}
          {:user, _} -> {:ok, elem(limits.user, 0), elem(limits.user, 1)}
        end
    end
  end

  defp get_current_usage(_intent, _scope, _window) do
    # TODO: Implement actual usage tracking
    # For now, return a low number to simulate under limit
    5
  end

  defp determine_classification_level(policy_tags) do
    cond do
      "legal-review" in policy_tags -> :confidential
      "compliance-required" in policy_tags -> :internal
      "public-records" in policy_tags -> :public
      true -> :internal
    end
  end

  # TODO: Implement actual classification access check
  # For now, simulate access check
  # This would normally check user's security clearance
  defp check_classification_access(_user_id, classification_level) do
    case classification_level do
      :public -> :ok
      # Most users have internal access
      :internal -> :ok
      # Simulate approval for now
      :confidential -> :ok
      :secret -> {:error, :insufficient_clearance}
      :top_secret -> {:error, :insufficient_clearance}
    end
  rescue
    _ -> {:error, :user_not_found}
  end
end
