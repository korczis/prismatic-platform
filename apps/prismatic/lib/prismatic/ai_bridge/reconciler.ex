defmodule Prismatic.AIBridge.Reconciler do
  @moduledoc """
  Classify and deduplicate review findings, and bound reconciliation rounds.

  Findings arrive from reviewer/challenger participants as string-keyed maps.
  Each is classified; only `:valid_blocking` and `:valid_non_blocking` drive
  further work. Identical findings (same fingerprint) are deduplicated so the
  loop cannot ping-pong on the same issue, and `max_rounds/0` bounds the loop.
  """

  @max_rounds 3

  @type finding :: %{optional(String.t()) => term()}
  @type classification ::
          :valid_blocking
          | :valid_non_blocking
          | :duplicate
          | :out_of_scope
          | :false_positive

  @doc "Maximum reconciliation rounds before escalation."
  @spec max_rounds() :: pos_integer()
  def max_rounds, do: @max_rounds

  @doc """
  Deterministic fingerprint for a finding (kind + detail).

  ## Examples

      iex> a = %{"kind" => "bug", "detail" => "nil guard"}
      iex> b = %{"kind" => "bug", "detail" => "nil guard", "severity" => "blocking"}
      iex> Prismatic.AIBridge.Reconciler.fingerprint(a) == Prismatic.AIBridge.Reconciler.fingerprint(b)
      true
  """
  @spec fingerprint(finding()) :: String.t()
  def fingerprint(finding) when is_map(finding) do
    raw = "#{Map.get(finding, "kind", "")}|#{Map.get(finding, "detail", "")}"
    :crypto.hash(:sha256, raw) |> Base.encode16(case: :lower)
  end

  @doc """
  Classify a single finding.

  ## Examples

      iex> Prismatic.AIBridge.Reconciler.classify(%{"kind" => "bug", "severity" => "blocking"})
      :valid_blocking

      iex> Prismatic.AIBridge.Reconciler.classify(%{"kind" => "nit"})
      :valid_non_blocking
  """
  @spec classify(finding()) :: classification()
  def classify(finding) when is_map(finding) do
    cond do
      Map.get(finding, "false_positive") == true -> :false_positive
      Map.get(finding, "out_of_scope") == true -> :out_of_scope
      Map.get(finding, "severity") == "blocking" -> :valid_blocking
      true -> :valid_non_blocking
    end
  end

  @doc """
  Deduplicate findings against a set of already-seen fingerprints.

  Returns `{fresh_findings, updated_seen}` where `fresh_findings` excludes any
  finding whose fingerprint is already in `seen`.
  """
  @spec dedupe([finding()], MapSet.t()) :: {[finding()], MapSet.t()}
  def dedupe(findings, %MapSet{} = seen) when is_list(findings) do
    Enum.reduce(findings, {[], seen}, fn finding, {fresh, acc_seen} ->
      fp = fingerprint(finding)

      if MapSet.member?(acc_seen, fp) do
        {fresh, acc_seen}
      else
        {fresh ++ [finding], MapSet.put(acc_seen, fp)}
      end
    end)
  end

  @doc """
  Partition classified findings, returning only the actionable ones and whether
  any are blocking.
  """
  @spec reconcile([finding()]) :: %{actionable: [finding()], blocking?: boolean()}
  def reconcile(findings) when is_list(findings) do
    actionable =
      Enum.filter(findings, fn f -> classify(f) in [:valid_blocking, :valid_non_blocking] end)

    blocking? = Enum.any?(actionable, fn f -> classify(f) == :valid_blocking end)
    %{actionable: actionable, blocking?: blocking?}
  end
end
