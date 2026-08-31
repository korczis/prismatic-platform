defmodule Prismatic.Milestones.Execution.SpecificationTest do
  @moduledoc """
  Polyglot contract test: the execution specification that crosses the
  provider boundary carries no provider identity, is pinned by a fixture,
  and is accepted unchanged by two independent provider adapters.
  """

  use ExUnit.Case, async: true

  alias Prismatic.AIBridge.HandoffProtocol
  alias Prismatic.AIBridge.Provider.{MockClaude, MockOpenAI}
  alias Prismatic.Milestones
  alias Prismatic.Milestones.Execution
  alias Prismatic.Milestones.Execution.Specification

  doctest Specification

  @spec_fixture Path.expand(
                  "../../../fixtures/milestones/ares_rate_limiting.milestone.yaml",
                  __DIR__
                )
  @contract_fixture Path.expand(
                      "../../../fixtures/milestones/execution_specification.json",
                      __DIR__
                    )

  # Names of providers, models and vendor runtimes that must never appear in
  # the core contract (keys or values) — only under extensions.provider_specific.
  @vendor ~r/claude|anthropic|openai|codex|gpt|gemini|google|ollama|llama|qwen|mistral/i

  setup do
    {:ok, spec, _path} = Milestones.load(@spec_fixture)
    %{spec: spec, issue: Prismatic.Milestones.Spec.issue(spec, "token-bucket")}
  end

  test "the fixture pins the canonical shape (set MILESTONE_FIXTURES=update to regenerate)", %{
    spec: spec,
    issue: issue
  } do
    payload = Specification.to_payload(Specification.build(spec, issue))

    if System.get_env("MILESTONE_FIXTURES") == "update" do
      File.write!(@contract_fixture, Jason.encode!(payload, pretty: true) <> "\n")
    end

    expected = @contract_fixture |> File.read!() |> Jason.decode!()

    assert payload == expected,
           "execution specification shape changed; update the fixture deliberately " <>
             "(MILESTONE_FIXTURES=update mix test #{Path.relative_to_cwd(__ENV__.file)})"
  end

  test "the core contract names no provider, model or vendor runtime", %{
    spec: spec,
    issue: issue
  } do
    specification =
      Specification.build(spec, issue,
        provider_specific: %{"claude" => %{"subagents" => true}, "model" => "gpt-x"}
      )

    payload = Specification.to_payload(specification)
    assert vendor_mentions(Map.delete(payload, "extensions")) == []
    # the vendor scan itself is live: the extension block would trip it
    assert vendor_mentions(payload["extensions"]) != []

    # the fixture and the capability vocabulary are clean too
    assert vendor_mentions(@contract_fixture |> File.read!() |> Jason.decode!()) == []
    assert vendor_mentions(Enum.map(Execution.known_capabilities(), &Atom.to_string/1)) == []
  end

  test "extensions are optional and non-semantic to planning", %{spec: spec, issue: issue} do
    plain = Specification.build(spec, issue)
    extended = Specification.build(spec, issue, provider_specific: %{"anything" => 1})

    assert Map.delete(plain, :extensions) == Map.delete(extended, :extensions)

    {:ok, request} = Specification.to_handoff_request(extended, to: "executor")
    stripped = update_in(request, ["specification"], &Map.delete(&1, "extensions"))
    assert HandoffProtocol.validate_request(stripped) == :ok

    # the planning plane derives requirement and candidates without ever
    # reading the extension block
    requirement = Execution.requirement(spec, issue)
    assert requirement.capabilities == plain.capabilities
    assert requirement.capabilities == extended.capabilities
  end

  test "the same handoff request is accepted by two independent providers", %{
    spec: spec,
    issue: issue
  } do
    {:ok, request} =
      spec
      |> Specification.build(issue)
      |> Specification.to_handoff_request(handoff_id: "h-1", correlation_id: "c-1")

    assert HandoffProtocol.validate_request(request) == :ok
    assert request["intent"] == "implement"
    refute Map.has_key?(request["specification"]["extensions"]["provider_specific"], "claude")

    for provider <- [MockClaude, MockOpenAI] do
      assert {:ok, response} = provider.execute(request, [])
      assert HandoffProtocol.validate_response(response) == :ok
      assert response["handoff_id"] == "h-1"
    end
  end

  test "build/3 carries dependencies, decisions, doctrine and validation", %{
    spec: spec,
    issue: issue
  } do
    es = Specification.build(spec, issue)

    assert es.dependencies.requires == ["adr"]
    assert [%{id: "D-001", status: :accepted}] = es.dependencies.decisions
    assert es.doctrine.not_applicable[:fllm] == "No UI change"
    assert :zero in es.doctrine.universal
    assert "mix check.doctrines --pillar zero --changed" in es.validation
    assert "mix test apps/prismatic_osint_sources/test/rate_limiter_test.exs" in es.validation
    assert es.validation == Enum.uniq(es.validation)
    assert es.provenance.spec_source == "test fixture"
    assert es.provenance.spec_revision == 1
    assert es.autonomy == 1
    assert length(es.acceptance_criteria) == 2
  end

  test "an unknown decision reference is reported, not dropped", %{spec: spec, issue: issue} do
    es = Specification.build(spec, %{issue | decisions: ["D-404"]})
    assert [%{id: "D-404", status: :unknown, decision: nil}] = es.dependencies.decisions
  end

  test "a decision issue never becomes a handoff", %{spec: spec} do
    issue = %Prismatic.Milestones.IssueSpec{key: "d", title: "decide", kind: :decision}
    es = Specification.build(spec, issue)
    assert es.human_required
    assert Specification.to_handoff_request(es) == {:error, :human_required}
  end

  test "plan/3 exposes the specification per issue", %{spec: spec} do
    plan = Execution.plan(spec, ["token-bucket"], [MockClaude])
    assert %Specification{goal: goal} = plan["token-bucket"].specification
    assert goal == Prismatic.Milestones.Spec.issue(spec, "token-bucket").objective
  end

  # -- helpers ------------------------------------------------------------------

  defp vendor_mentions(term), do: term |> collect_strings([]) |> Enum.filter(&(&1 =~ @vendor))

  defp collect_strings(map, acc) when is_map(map) do
    Enum.reduce(map, acc, fn {key, value}, acc ->
      collect_strings(value, collect_strings(key, acc))
    end)
  end

  defp collect_strings(list, acc) when is_list(list),
    do: Enum.reduce(list, acc, &collect_strings/2)

  defp collect_strings(binary, acc) when is_binary(binary), do: [binary | acc]
  defp collect_strings(atom, acc) when is_atom(atom), do: [Atom.to_string(atom) | acc]
  defp collect_strings(_other, acc), do: acc
end
