defmodule PrismaticOsintCore.ProvenanceAssertionsTest do
  # async: false - mutates the :prismatic_osint_core, :repo application env.
  use ExUnit.Case, async: false

  alias PrismaticOsintCore.ProvenanceArtifacts
  alias PrismaticOsintCore.ProvenanceAssertions
  alias PrismaticOsintCore.Schemas.ProvenanceArtifact
  alias PrismaticOsintCore.Schemas.ProvenanceAssertion
  alias PrismaticOsintCore.Testing.ProvenanceStubRepo

  @artifact_hash String.duplicate("ab", 32)
  @other_hash String.duplicate("cd", 32)

  setup do
    original_repo = Application.get_env(:prismatic_osint_core, :repo)

    case ProvenanceStubRepo.start_link() do
      {:ok, _pid} -> :ok
      {:error, {:already_started, _pid}} -> :ok
    end

    ProvenanceStubRepo.reset()
    Application.put_env(:prismatic_osint_core, :repo, ProvenanceStubRepo)

    on_exit(fn ->
      Application.put_env(:prismatic_osint_core, :repo, original_repo)
    end)

    :ok
  end

  defp valid_attrs(overrides \\ %{}) do
    Map.merge(
      %{
        artifact_hash: @artifact_hash,
        subject_entity_ref: "company:12345678",
        predicate: "company_name",
        object: %{"value" => "ACME s.r.o."},
        confidence: 0.9,
        extractor: "PrismaticOsintCore.ProvenanceAssertionsTest/1.0.0",
        extracted_at: DateTime.utc_now()
      },
      overrides
    )
  end

  defp attach_telemetry(event) do
    handler_id = "assertions-#{System.unique_integer([:positive])}"

    :ok =
      :telemetry.attach(
        handler_id,
        event,
        fn ev, measurements, metadata, test_pid ->
          send(test_pid, {:telemetry, ev, measurements, metadata})
        end,
        self()
      )

    on_exit(fn -> :telemetry.detach(handler_id) end)
  end

  describe "ProvenanceAssertion.changeset/2 (contract conformance)" do
    test "accepts a fully valid assertion" do
      changeset = ProvenanceAssertion.changeset(%ProvenanceAssertion{}, valid_attrs())
      assert changeset.valid?
    end

    test "requires the contract's mandatory fields" do
      changeset = ProvenanceAssertion.changeset(%ProvenanceAssertion{}, %{})

      refute changeset.valid?

      missing = Keyword.keys(changeset.errors)

      for field <- [
            :artifact_hash,
            :subject_entity_ref,
            :predicate,
            :object,
            :confidence,
            :extractor,
            :extracted_at
          ] do
        assert field in missing
      end
    end

    test "rejects a non-64-hex artifact hash" do
      for bad_hash <- ["short", String.duplicate("G", 64), String.upcase(@artifact_hash)] do
        changeset =
          ProvenanceAssertion.changeset(
            %ProvenanceAssertion{},
            valid_attrs(%{artifact_hash: bad_hash})
          )

        refute changeset.valid?
        assert {:artifact_hash, _error} = List.keyfind(changeset.errors, :artifact_hash, 0)
      end
    end

    test "enforces contract confidence bounds 0.0..1.0" do
      for bad <- [-0.1, 1.01, 5.0] do
        changeset =
          ProvenanceAssertion.changeset(%ProvenanceAssertion{}, valid_attrs(%{confidence: bad}))

        refute changeset.valid?
        assert {:confidence, _error} = List.keyfind(changeset.errors, :confidence, 0)
      end

      for good <- [0.0, 0.5, 1.0] do
        changeset =
          ProvenanceAssertion.changeset(%ProvenanceAssertion{}, valid_attrs(%{confidence: good}))

        assert changeset.valid?
      end
    end

    test "rejects blank subject and predicate" do
      for {field, value} <- [{:subject_entity_ref, ""}, {:predicate, ""}, {:extractor, ""}] do
        changeset =
          ProvenanceAssertion.changeset(%ProvenanceAssertion{}, valid_attrs(%{field => value}))

        refute changeset.valid?
        assert {^field, _error} = List.keyfind(changeset.errors, field, 0)
      end
    end
  end

  describe "create/1" do
    test "creates an assertion with normalized object" do
      assert {:ok, %ProvenanceAssertion{} = assertion} =
               ProvenanceAssertions.create(valid_attrs(%{object: %{value: "ACME"}}))

      assert is_binary(assertion.id)
      assert assertion.artifact_hash == @artifact_hash
      # Atom keys are normalized to string keys via the JSON round-trip.
      assert assertion.object == %{"value" => "ACME"}
      assert [_stored] = ProvenanceStubRepo.assertions()
    end

    test "wraps non-map objects as value maps" do
      assert {:ok, assertion} = ProvenanceAssertions.create(valid_attrs(%{object: "192.168.1.1"}))
      assert assertion.object == %{"value" => "192.168.1.1"}

      assert {:ok, list_assertion} =
               ProvenanceAssertions.create(valid_attrs(%{object: [1, 2, 3]}))

      assert list_assertion.object == %{"value" => [1, 2, 3]}
    end

    test "rejects nil and unencodable objects" do
      assert {:error, :invalid_object} = ProvenanceAssertions.create(valid_attrs(%{object: nil}))

      assert {:error, :unencodable_object} =
               ProvenanceAssertions.create(valid_attrs(%{object: %{"pair" => {:a, 1}}}))

      assert ProvenanceStubRepo.assertions() == []
    end

    test "returns the invalid changeset on validation failure" do
      assert {:error, %Ecto.Changeset{} = changeset} =
               ProvenanceAssertions.create(valid_attrs(%{confidence: 2.0}))

      assert {:confidence, _error} = List.keyfind(changeset.errors, :confidence, 0)
      assert ProvenanceStubRepo.assertions() == []
    end

    test "defaults extracted_at to now when omitted" do
      attrs = Map.delete(valid_attrs(), :extracted_at)

      assert {:ok, assertion} = ProvenanceAssertions.create(attrs)
      assert %DateTime{} = assertion.extracted_at
    end

    test "returns repo_unavailable when no repo is configured" do
      Application.put_env(:prismatic_osint_core, :repo, nil)

      assert {:error, :repo_unavailable} = ProvenanceAssertions.create(valid_attrs())
    end
  end

  describe "create_many/1" do
    test "inserts a valid batch atomically and preserves order" do
      batch = [
        valid_attrs(%{predicate: "company_name", object: %{"value" => "ACME"}}),
        valid_attrs(%{predicate: "company_has_legal_form", object: %{"value" => "s.r.o."}}),
        valid_attrs(%{predicate: "domain_has_web_presence", object: %{"value" => true}})
      ]

      assert {:ok, assertions} = ProvenanceAssertions.create_many(batch)
      assert length(assertions) == 3

      assert Enum.map(assertions, & &1.predicate) == [
               "company_name",
               "company_has_legal_form",
               "domain_has_web_presence"
             ]

      assert length(ProvenanceStubRepo.assertions()) == 3
    end

    test "empty batch is a no-op" do
      assert {:ok, []} = ProvenanceAssertions.create_many([])
      assert ProvenanceStubRepo.assertions() == []
    end

    test "rejects the whole batch when one element fails validation (nothing written)" do
      batch = [
        valid_attrs(),
        valid_attrs(%{confidence: 7.5}),
        valid_attrs(%{predicate: "other"})
      ]

      assert {:error, {:invalid_assertion, 1, %Ecto.Changeset{} = changeset}} =
               ProvenanceAssertions.create_many(batch)

      assert {:confidence, _error} = List.keyfind(changeset.errors, :confidence, 0)
      assert ProvenanceStubRepo.assertions() == []
    end

    test "rejects the whole batch when one element has an unencodable object" do
      batch = [valid_attrs(), valid_attrs(%{object: %{"pair" => {:a, 1}}})]

      assert {:error, {:invalid_assertion, 1, :unencodable_object}} =
               ProvenanceAssertions.create_many(batch)

      assert ProvenanceStubRepo.assertions() == []
    end

    test "rolls back the whole batch when a mid-batch insert fails (all-or-nothing)" do
      # First assertion insert proceeds, second fails inside the transaction.
      ProvenanceStubRepo.set_fail_assertion_inserts(1, 1)

      batch = [valid_attrs(), valid_attrs(%{predicate: "other"})]

      assert {:error, {:batch_insert_failed, {:assertion, 1}, %Ecto.Changeset{}}} =
               ProvenanceAssertions.create_many(batch)

      # Transactional atomicity: the first insert was rolled back.
      assert ProvenanceStubRepo.assertions() == []
    end

    test "returns repo_unavailable when no repo is configured" do
      Application.put_env(:prismatic_osint_core, :repo, nil)

      assert {:error, :repo_unavailable} = ProvenanceAssertions.create_many([valid_attrs()])
    end
  end

  describe "list_by_artifact_hash/1" do
    test "returns only assertions for the given hash, in insertion order" do
      {:ok, _} = ProvenanceAssertions.create(valid_attrs(%{predicate: "first"}))
      {:ok, _} = ProvenanceAssertions.create(valid_attrs(%{predicate: "second"}))

      {:ok, _} =
        ProvenanceAssertions.create(valid_attrs(%{artifact_hash: @other_hash, predicate: "off"}))

      assert {:ok, listed} = ProvenanceAssertions.list_by_artifact_hash(@artifact_hash)
      assert Enum.map(listed, & &1.predicate) == ["first", "second"]
      assert Enum.all?(listed, &(&1.artifact_hash == @artifact_hash))
    end

    test "returns an empty list for an unknown hash" do
      assert {:ok, []} = ProvenanceAssertions.list_by_artifact_hash(@other_hash)
    end

    test "rejects malformed hashes" do
      assert {:error, :invalid_hash} = ProvenanceAssertions.list_by_artifact_hash("not-a-hash")
      assert {:error, :invalid_hash} = ProvenanceAssertions.list_by_artifact_hash(nil)

      assert {:error, :invalid_hash} =
               ProvenanceAssertions.list_by_artifact_hash(String.upcase(@artifact_hash))
    end

    test "returns repo_unavailable when no repo is configured" do
      Application.put_env(:prismatic_osint_core, :repo, nil)

      assert {:error, :repo_unavailable} =
               ProvenanceAssertions.list_by_artifact_hash(@artifact_hash)
    end
  end

  describe "list_by_subject/1" do
    test "returns only assertions about the given subject" do
      {:ok, _} = ProvenanceAssertions.create(valid_attrs(%{subject_entity_ref: "company:1"}))
      {:ok, _} = ProvenanceAssertions.create(valid_attrs(%{subject_entity_ref: "company:2"}))
      {:ok, _} = ProvenanceAssertions.create(valid_attrs(%{subject_entity_ref: "company:1"}))

      assert {:ok, listed} = ProvenanceAssertions.list_by_subject("company:1")
      assert length(listed) == 2
      assert Enum.all?(listed, &(&1.subject_entity_ref == "company:1"))
    end

    test "rejects blank or non-binary subjects" do
      assert {:error, :invalid_subject} = ProvenanceAssertions.list_by_subject("")
      assert {:error, :invalid_subject} = ProvenanceAssertions.list_by_subject(nil)
    end

    test "returns repo_unavailable when no repo is configured" do
      Application.put_env(:prismatic_osint_core, :repo, nil)

      assert {:error, :repo_unavailable} = ProvenanceAssertions.list_by_subject("company:1")
    end
  end

  describe "emit_from_tool_run/2" do
    defp finding(overrides \\ %{}) do
      Map.merge(
        %{
          source: :linkedin,
          source_id: "profile_1",
          title: "John Doe - Engineer",
          url: "https://linkedin.com/in/johndoe",
          data: %{"headline" => "Engineer"},
          confidence: 0.95,
          timestamp: ~U[2026-07-20 12:00:00Z],
          metadata: %{}
        },
        overrides
      )
    end

    defp tool_run(result, overrides \\ %{}) do
      Map.merge(
        %{
          id: Ecto.UUID.generate(),
          tool_slug: "linkedin-search",
          entity_id: nil,
          query: "John Doe",
          params: %{},
          status: :completed,
          result: result
        },
        overrides
      )
    end

    defp artifact do
      %ProvenanceArtifact{
        id: Ecto.UUID.generate(),
        content_hash: @artifact_hash,
        raw_data: %{"raw" => "payload"},
        request_fingerprint: String.duplicate("f", 32),
        source_id: "linkedin-search",
        fetched_at: DateTime.utc_now()
      }
    end

    test "emits one assertion per finding with the artifact's content hash" do
      findings = [
        finding(),
        finding(%{source_id: "profile_2", title: "Jane Roe", confidence: 0.4})
      ]

      assert {:ok, assertions} =
               ProvenanceAssertions.emit_from_tool_run(tool_run(findings), artifact())

      assert length(assertions) == 2
      assert Enum.all?(assertions, &(&1.artifact_hash == @artifact_hash))
      assert Enum.all?(assertions, &(&1.predicate == "osint.search_result"))
      assert Enum.map(assertions, & &1.confidence) == [0.95, 0.4]

      [first, second] = assertions
      assert first.object["title"] == "John Doe - Engineer"
      assert second.object["title"] == "Jane Roe"
      assert first.subject_entity_ref == "query:John Doe"

      assert length(ProvenanceStubRepo.assertions()) == 2
    end

    test "uses the run's entity_id as subject when present" do
      run = tool_run([finding()], %{entity_id: "entity-42"})

      assert {:ok, [assertion]} = ProvenanceAssertions.emit_from_tool_run(run, artifact())
      assert assertion.subject_entity_ref == "entity-42"
    end

    test "recognizes findings nested under a results key" do
      wrapped = %{"results" => [finding()], "meta" => %{"count" => 1}}

      assert {:ok, [assertion]} =
               ProvenanceAssertions.emit_from_tool_run(tool_run(wrapped), artifact())

      assert assertion.object["source_id"] == "profile_1"
    end

    test "clamps out-of-range confidences and defaults missing ones" do
      findings = [
        finding(%{confidence: 1.7}),
        finding(%{source_id: "p2"}) |> Map.delete(:confidence)
      ]

      assert {:ok, [clamped, defaulted]} =
               ProvenanceAssertions.emit_from_tool_run(tool_run(findings), artifact())

      assert clamped.confidence == 1.0
      assert defaulted.confidence == 0.5
    end

    test "returns {:ok, []} for results without recognizable findings" do
      for result <- [%{"company" => "ACME"}, "plain text", nil, [%{"no" => "finding"}], 42] do
        assert {:ok, []} = ProvenanceAssertions.emit_from_tool_run(tool_run(result), artifact())
      end

      assert ProvenanceStubRepo.assertions() == []
    end

    test "emits emission telemetry on success" do
      attach_telemetry([:prismatic_osint_core, :provenance, :assertions_emitted])

      run = tool_run([finding()])
      assert {:ok, [_assertion]} = ProvenanceAssertions.emit_from_tool_run(run, artifact())

      run_id = run.id

      assert_receive {:telemetry, [:prismatic_osint_core, :provenance, :assertions_emitted],
                      %{count: 1},
                      %{
                        run_id: ^run_id,
                        tool_slug: "linkedin-search",
                        artifact_hash: @artifact_hash
                      }}
    end

    test "repo down: degraded telemetry + error tuple, no crash" do
      attach_telemetry([:prismatic_osint_core, :provenance, :assertion_emission_failed])

      Application.put_env(:prismatic_osint_core, :repo, nil)

      run = tool_run([finding()])

      assert {:error, :repo_unavailable} =
               ProvenanceAssertions.emit_from_tool_run(run, artifact())

      run_id = run.id

      assert_receive {:telemetry,
                      [:prismatic_osint_core, :provenance, :assertion_emission_failed],
                      %{count: 1}, %{run_id: ^run_id, reason: :repo_unavailable}}
    end

    test "invalid finding payload: failure telemetry + error tuple, nothing written" do
      attach_telemetry([:prismatic_osint_core, :provenance, :assertion_emission_failed])

      bad_finding = finding(%{data: %{"pair" => {:a, 1}}})

      assert {:error, {:invalid_assertion, 0, :unencodable_object}} =
               ProvenanceAssertions.emit_from_tool_run(tool_run([bad_finding]), artifact())

      assert_receive {:telemetry,
                      [:prismatic_osint_core, :provenance, :assertion_emission_failed],
                      %{count: 1}, %{reason: :invalid_assertion}}

      assert ProvenanceStubRepo.assertions() == []
    end
  end

  describe "ToolRunStore completion wiring (W2 producer)" do
    alias PrismaticOsintCore.ToolRunStore

    setup do
      if GenServer.whereis(ToolRunStore), do: GenServer.stop(ToolRunStore)

      if !Process.whereis(PrismaticOsintCore.TaskSupervisor) do
        start_supervised!({Task.Supervisor, name: PrismaticOsintCore.TaskSupervisor})
      end

      pid =
        case ToolRunStore.start_link([]) do
          {:ok, pid} -> pid
          {:error, {:already_started, pid}} -> pid
        end

      if :ets.info(:osint_runs) != :undefined do
        :ets.delete_all_objects(:osint_runs)
      end

      on_exit(fn ->
        if Process.alive?(pid), do: GenServer.stop(pid)
      end)

      :ok
    end

    test "completing a run with findings emits linked assertions" do
      {:ok, run} =
        ToolRunStore.create_run("linkedin-search", __MODULE__, "John Doe", %{}, user_id: "u1")

      # ToolRun.result is a :map column, so tool results arrive map-wrapped.
      result = %{"results" => [finding()]}

      assert {:ok, completed} =
               ToolRunStore.update_run(run.id, %{status: :completed, result: result})

      assert completed.persistence == :persisted

      assert {:ok, [assertion]} =
               ProvenanceAssertions.list_by_artifact_hash(completed.content_hash)

      assert assertion.predicate == "osint.search_result"
      assert assertion.object["title"] == "John Doe - Engineer"
    end

    test "completing a run without findings persists the artifact but no assertions" do
      {:ok, run} = ToolRunStore.create_run("czech-ares", __MODULE__, "ACME", %{}, [])

      assert {:ok, completed} =
               ToolRunStore.update_run(run.id, %{
                 status: :completed,
                 result: %{"company" => "ACME"}
               })

      assert completed.persistence == :persisted
      assert [_artifact] = ProvenanceStubRepo.artifacts()
      assert ProvenanceStubRepo.assertions() == []
    end

    test "assertion emission failure does not fail the persisted run" do
      # The completion transaction succeeds; the follow-up assertion batch
      # insert fails - the run must still report success (:persisted).
      ProvenanceStubRepo.set_fail_assertion_inserts(1, 0)

      {:ok, run} = ToolRunStore.create_run("linkedin-search", __MODULE__, "John Doe", %{}, [])

      assert {:ok, completed} =
               ToolRunStore.update_run(run.id, %{
                 status: :completed,
                 result: %{"results" => [finding()]}
               })

      assert completed.persistence == :persisted
      assert [_artifact] = ProvenanceStubRepo.artifacts()
      assert ProvenanceStubRepo.assertions() == []
    end
  end
end
