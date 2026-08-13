defmodule Prismatic.AIBridge.Provider.MockClaude do
  @moduledoc """
  Deterministic mock of the Claude Code participant for the vertical slice and
  tests. Produces schema-valid handoff responses for `implement`, `reconcile`,
  and `continue` intents, including a fake patch artifact reference and an
  implementation claim. No subprocess, no repository mutation.

  The production adapter replacing this mock runs Claude Code in an isolated,
  claimed worktree and returns a structured result built from process output and
  repository state; see `docs/development/ai-collaboration-provider-adapters.md`.
  """

  @behaviour Prismatic.AIBridge.Provider

  @impl true
  def provider_name, do: :claude_code

  @impl true
  def capabilities, do: [:implement, :reconcile, :execute_tools, :modify_repository, :summarize]

  @impl true
  def health(_opts), do: {:ok, %{status: :ok, provider: provider_name(), mock: true}}

  @impl true
  def execute(%{"intent" => "implement"} = request, opts) do
    fail_first = Keyword.get(opts, :fail_first_attempt, false)
    attempt = Map.get(request, "attempt", 1)

    response =
      base(request, "Implementation complete: changes applied in worktree.")
      |> Map.put("artifacts", [
        %{"kind" => "patch", "name" => "changes.diff", "sha256" => "deadbeef"}
      ])
      |> Map.put("claims", [
        %{"statement" => "Feature implemented with tests", "confidence" => 0.7}
      ])

    if fail_first and attempt == 1 do
      {:ok,
       Map.merge(response, %{"status" => "failed", "summary" => "Tests failed on first attempt."})}
    else
      {:ok, response}
    end
  end

  def execute(%{"intent" => intent} = request, _opts) when intent in ["reconcile", "continue"] do
    {:ok, base(request, "Reconciliation complete: valid findings addressed.")}
  end

  def execute(%{"intent" => _} = request, _opts) do
    {:ok, base(request, "Acknowledged.")}
  end

  def execute(_request, _opts), do: {:error, :missing_intent}

  defp base(request, summary) do
    %{
      "schema_version" => "1.0.0",
      "handoff_id" => Map.get(request, "handoff_id"),
      "mission_id" => Map.get(request, "mission_id"),
      "status" => "completed",
      "summary" => summary,
      "artifacts" => [],
      "usage" => %{"input_tokens" => 1200, "output_tokens" => 900, "cost" => 0.05}
    }
  end
end
