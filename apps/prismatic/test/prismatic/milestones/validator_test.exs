defmodule Prismatic.Milestones.ValidatorTest do
  use ExUnit.Case, async: true

  alias Prismatic.AIBridge.Decision
  alias Prismatic.Milestones.{Finding, Spec, Validation, Validator}

  doctest Prismatic.Milestones.Validator

  @fixture Path.expand("../../fixtures/milestones/ares_rate_limiting.milestone.yaml", __DIR__)

  defp fixture_spec do
    {:ok, map} = YamlElixir.read_from_file(@fixture)
    {:ok, spec} = Spec.new(map)
    spec
  end

  defp codes(%Validation{findings: findings}), do: findings |> Enum.map(& &1.code) |> Enum.sort()

  defp with_decision_accepted(spec, id) do
    decisions =
      Enum.map(spec.decisions, fn
        %Decision{id: ^id} = d -> %{d | status: :accepted}
        d -> d
      end)

    %{spec | decisions: decisions}
  end

  describe "the fixture" do
    test "is valid but not autonomously executable because D-002 is still proposed" do
      validation = Validator.validate(fixture_spec())

      assert Validation.valid?(validation)
      assert :unresolved_decision in codes(validation)
      assert validation.autonomy.verdict == :blocked

      assert Enum.any?(
               validation.autonomy.reasons,
               &String.starts_with?(&1, "UNRESOLVED_DECISION decisions.D-002")
             )

      assert validation.ready == ["adr"]

      assert validation.blocked["telemetry"]
             |> Enum.any?(&match?({:blocked, {:needs_decision, ["D-002"]}}, &1))

      assert validation.blocked["token-bucket"] == [{:requires_open, "adr"}]

      assert validation.graph.levels == [
               ["adr"],
               ["token-bucket"],
               ["adapter-integration"],
               ["telemetry", "docs"],
               ["e2e"]
             ]
    end

    test "becomes autonomously executable once the decision is accepted" do
      validation = fixture_spec() |> with_decision_accepted("D-002") |> Validator.validate()

      assert Finding.errors(validation.findings) == []
      assert validation.autonomy == %{verdict: :allowed, level: 1, reasons: []}
      assert validation.blocked["telemetry"] == [{:requires_open, "adapter-integration"}]
    end

    test "done and externally blocked issues from GitLab change readiness" do
      spec = with_decision_accepted(fixture_spec(), "D-002")
      done = MapSet.new(["adr", "token-bucket", "adapter-integration"])
      validation = Validator.validate(spec, done: done, blocked: %{"docs" => :label_blocked})

      assert validation.ready == ["telemetry"]
      assert validation.blocked["docs"] == [{:blocked, :label_blocked}]
      assert validation.done == ["adr", "token-bucket", "adapter-integration"]
    end

    test "resolves doctrine applicability per issue against the live registry" do
      validation = Validator.validate(fixture_spec())
      assert validation.milestone_applicability[:zero] == :universal
      assert validation.milestone_applicability[:fllm] == {:not_applicable, "No UI change"}
      assert validation.applicability["token-bucket"][:docs] == :applicable
      refute :unclassified_pillar in codes(validation)
    end
  end

  describe "defects the compiler must catch" do
    test "empty spec" do
      {:ok, spec} = Spec.new(%{})
      validation = Validator.validate(spec)
      refute Validation.valid?(validation)

      for code <- [
            :missing_key,
            :missing_title,
            :missing_intent,
            :no_issues,
            :missing_final_validation
          ] do
        assert code in codes(validation), "expected #{code}"
      end

      assert validation.autonomy.verdict == :blocked
    end

    test "cycle, unknown dependency, self dependency and duplicate key" do
      {:ok, spec} =
        Spec.new(%{
          key: "k",
          title: "t",
          intent: %{problem: "p", outcome: "o"},
          scope: %{included: ["x"]},
          acceptance: [%{description: "done", verification: "mix test"}],
          issues: [
            %{key: "a", title: "A", objective: "o", requires: ["b"], acceptance: ["x"]},
            %{key: "b", title: "B", objective: "o", requires: ["a", "ghost"], acceptance: ["x"]},
            %{key: "c", title: "C", objective: "o", requires: ["c"], acceptance: ["x"]},
            %{key: "c", title: "C2", objective: "o", acceptance: ["x"]}
          ]
        })

      validation = Validator.validate(spec)
      found = codes(validation)
      assert :dag_cycle in found
      assert :unknown_dependency in found
      assert :self_dependency in found
      assert :duplicate_issue_key in found

      cycle = Enum.find(validation.findings, &(&1.code == :dag_cycle))
      assert cycle.data.cycle == ["a", "b"]
      assert cycle.message =~ "a -> b -> a"
    end

    test "issue contract defects" do
      {:ok, spec} =
        Spec.new(%{
          key: "k",
          title: "t",
          intent: %{problem: "p", outcome: "o"},
          scope: %{included: ["x"]},
          doctrine: %{universal: [:zero]},
          execution: %{autonomy: 1},
          issues: [
            %{
              key: "impl",
              title: String.duplicate("very long title ", 8),
              kind: "implementation",
              acceptance: ["works"],
              decisions: ["D-404"],
              execution: %{autonomy: 3, capabilities: ["telepathy"]}
            },
            %{
              key: "val",
              title: "validate",
              kind: "validation",
              objective: "o",
              acceptance: [%{description: "x", verification: "mix test"}]
            }
          ]
        })

      validation = Validator.validate(spec)
      found = codes(validation)

      for code <- [
            :issue_title_too_long,
            :issue_missing_objective,
            :unverifiable_acceptance_criterion,
            :missing_validation_command,
            :missing_scope_label,
            :unknown_decision_reference,
            :unclassified_pillar,
            :autonomy_exceeds_policy,
            :unknown_capability
          ] do
        assert code in found, "expected #{code} in #{inspect(found)}"
      end

      refute :missing_final_validation in found, "a validation issue counts as a convergence path"
      assert validation.autonomy.verdict == :blocked
    end

    test "doctrine claims without substance" do
      base = %{
        key: "k",
        title: "t",
        intent: %{problem: "p", outcome: "o"},
        scope: %{included: ["x"]},
        acceptance: [%{description: "done", verification: "mix test"}],
        doctrine: %{
          universal: [:zero],
          applicable: ["seal", "perf", "nonsense"],
          not_applicable: %{tach: ""}
        }
      }

      {:ok, spec} =
        Spec.new(
          Map.put(base, :issues, [
            %{
              key: "impl",
              title: "feat: x",
              kind: "implementation",
              objective: "o",
              scope_label: "core",
              acceptance: [%{description: "faster", verification: "mix test"}],
              validation: ["mix test apps/x"]
            }
          ])
        )

      found = codes(Validator.validate(spec))
      assert :unknown_pillar in found
      assert :not_applicable_without_rationale in found
      assert :security_without_validation in found
      assert :perf_without_measurable_criterion in found
    end

    test "measurable performance criteria and security validation satisfy the checks" do
      {:ok, spec} =
        Spec.new(%{
          key: "k",
          title: "t",
          intent: %{problem: "p", outcome: "o"},
          scope: %{included: ["x"]},
          acceptance: [%{description: "done", verification: "mix test"}],
          doctrine: %{universal: [:zero], applicable: ["seal", "perf"]},
          issues: [
            %{
              key: "impl",
              title: "feat: x",
              kind: "implementation",
              objective: "o",
              scope_label: "core",
              acceptance: [
                %{description: "p95 under 150 ms for 1000 requests", verification: "mix bench"}
              ],
              validation: ["mix test apps/x", "mix security.audit --changed"]
            }
          ]
        })

      found = codes(Validator.validate(spec))
      refute :security_without_validation in found
      refute :perf_without_measurable_criterion in found
    end

    test "measurability and security heuristics match thresholds and whole words only" do
      build = fn acceptance, validation ->
        Spec.new(%{
          key: "k",
          title: "t",
          intent: %{problem: "p", outcome: "o"},
          scope: %{included: ["x"]},
          acceptance: [%{description: "done", verification: "mix test"}],
          doctrine: %{universal: [:zero], applicable: ["seal", "perf"]},
          issues: [
            %{
              key: "impl",
              title: "feat: x",
              kind: "implementation",
              objective: "o",
              scope_label: "core",
              acceptance: [%{description: acceptance, verification: "mix bench"}],
              validation: validation
            }
          ]
        })
      end

      {:ok, good} = build.("99.9% of requests succeed", ["mix sobelow --exit"])
      found = codes(Validator.validate(good))
      refute :perf_without_measurable_criterion in found
      refute :security_without_validation in found

      # a bare count is not a threshold; `author` is not `auth`
      {:ok, bad} = build.("All 3 tests pass", ["mix docs.author --changed"])
      found = codes(Validator.validate(bad))
      assert :perf_without_measurable_criterion in found
      assert :security_without_validation in found
    end

    test "structural problems surface as INVALID_FIELD with the field path" do
      {:ok, spec} = Spec.new(%{key: "k", due_date: "never", issues: [%{key: "a", kind: "party"}]})
      findings = Validator.validate(spec).findings

      paths =
        findings
        |> Enum.filter(&(&1.code == :invalid_field))
        |> Enum.map(& &1.path)
        |> Enum.sort()

      assert paths == ["due_date", "issues[0].kind"]
    end

    test "unsupported schema version is an error" do
      {:ok, spec} = Spec.new(%{schema_version: 2})
      assert :unsupported_schema_version in codes(Validator.validate(spec))
    end
  end

  test "autonomy_blocking_codes/0 are warnings, never errors (errors block on their own)" do
    for code <- Validator.autonomy_blocking_codes() do
      assert {:warning, _} = Finding.codes()[code], "#{code} should be a warning"
    end
  end

  test "validation emits telemetry" do
    parent = self()
    handler = "milestones-validate-#{System.unique_integer([:positive])}"

    :telemetry.attach(
      handler,
      [:prismatic, :milestones, :validate, :stop],
      fn _e, _m, meta, _c -> send(parent, {:stop, meta}) end,
      nil
    )

    on_exit(fn -> :telemetry.detach(handler) end)

    Validator.validate(fixture_spec())
    assert_receive {:stop, %{key: "ares-rate-limiting", findings: _}}
  end
end
