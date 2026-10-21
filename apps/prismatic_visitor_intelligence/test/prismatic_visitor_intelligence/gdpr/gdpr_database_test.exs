defmodule PrismaticVisitorIntelligence.GDPR.DatabaseTest do
  @moduledoc """
  Database-backed regression tests for GDPR export (#1252) and erasure (#1144
  child 1) against the real visitor tables from
  `apps/prismatic/priv/repo/migrations/20251216195134_add_visitor_intelligence_tables.exs`.

  Before the fix, both services queried a `visitor_id` column that
  `visitor_events` and `visitor_inferences` do not have, plus four tables that
  no migration creates. Bare rescues turned the resulting Postgrex errors into
  `{:ok, []}` (export) and a deletion count of 0 (erasure), so a subject's rows
  were never exported or erased while both calls reported success.

  Every test runs inside an `Ecto.Adapters.SQL.Sandbox` transaction that is
  rolled back afterwards, including the DDL used to provoke database failures.
  The module is synchronous so that DDL never runs beside another test.
  """

  use ExUnit.Case, async: false

  import Ecto.Query

  alias Ecto.Adapters.SQL.Sandbox
  alias Prismatic.Repo
  alias PrismaticVisitorIntelligence.Cache
  alias PrismaticVisitorIntelligence.Compliance.ConsentManager
  alias PrismaticVisitorIntelligence.GDPR.DataDeletionService
  alias PrismaticVisitorIntelligence.GDPR.DataExportService
  alias PrismaticVisitorIntelligence.GDPR.SubjectSessions
  alias PrismaticVisitorIntelligence.GDPR.SuppressionList

  setup do
    :ok = Sandbox.checkout(Repo)

    # execute_erasure/2 adds the subject to SuppressionList, which this app's
    # supervision tree does not start (pre-existing gap, see
    # token_forgery_test.exs). Started per test so it never outlives the test.
    start_supervised!(SuppressionList)

    subject = "gdpr_db_subject_#{System.unique_integer([:positive])}"
    other = "gdpr_db_other_#{System.unique_integer([:positive])}"

    on_exit(fn ->
      Enum.each([subject, other], fn fingerprint ->
        Cache.delete(:visitor_sessions, fingerprint)
        Cache.delete(:visitor_rate_limits, fingerprint)
        Cache.delete(:visitor_enrichment_cache, fingerprint)
        Cache.delete(:visitor_company_profiles, fingerprint)
        Cache.delete(:visitor_consent, fingerprint)
        Cache.delete(:visitor_consent_revocations, fingerprint)
      end)
    end)

    {:ok, subject: subject, other: other}
  end

  describe "SubjectSessions.resolve_session_ids/2" do
    test "resolves a fingerprint to exactly its own sessions", %{subject: subject, other: other} do
      first = insert_session!(subject)
      second = insert_session!(subject)
      _foreign = insert_session!(other)

      assert {:ok, session_ids} = SubjectSessions.resolve_session_ids(subject)
      assert Enum.sort(session_ids) == Enum.sort([first, second])
    end

    test "resolves a canonical UUID through visitor_sessions.visitor_id" do
      visitor_id = Ecto.UUID.generate()
      fingerprint = "fp_#{System.unique_integer([:positive])}"
      session_id = insert_session!(fingerprint, visitor_id: visitor_id)

      assert {:ok, [^session_id]} = SubjectSessions.resolve_session_ids(visitor_id)
    end

    test "a 16-character fingerprint is not read as a raw 16-byte UUID" do
      # Ecto.UUID.cast/1 accepts any 16-byte binary as a raw UUID, and pipeline
      # fingerprints are 16 hex characters. The resolver must not match the
      # visitor_id whose bytes happen to equal the fingerprint's characters.
      fingerprint = 8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)
      assert byte_size(fingerprint) == 16
      same_bytes_uuid = Ecto.UUID.cast!(fingerprint)
      _unrelated = insert_session!("unrelated_fingerprint", visitor_id: same_bytes_uuid)

      assert {:ok, []} = SubjectSessions.resolve_session_ids(fingerprint)
    end

    test "never attributes a session by recomputing the fingerprint from ip and user agent" do
      # Everyone behind one NAT with the same browser build shares
      # sha256("ip:ua")[0, 16]. Matching on it would export and erase other
      # people's rows, so only the stored identifier counts.
      %{fingerprint: fingerprint, session_id: session_id} = insert_unattributed_session!()

      assert {:ok, []} = SubjectSessions.resolve_session_ids(fingerprint)
      assert {:error, :no_data_found} = DataExportService.export_all(fingerprint, :json)

      assert {:ok, summary} = DataDeletionService.execute_erasure(fingerprint)
      assert summary.deleted_records.sessions == 0
      assert count_rows("visitor_sessions", [session_id]) == 1
    end
  end

  describe "DataExportService.export_all/3 against the database (#1252)" do
    test "a subject with no sessions and no cached data is reported as no data", %{
      subject: subject
    } do
      assert {:error, :no_data_found} = DataExportService.export_all(subject, :json)
    end

    test "a subject with a session but no events or inferences exports empty lists", %{
      subject: subject
    } do
      session_id = insert_session!(subject)

      assert {:ok, package} = DataExportService.export_all(subject, :json)
      assert package.data.events == []
      assert package.data.inferences == []
      assert package.metadata.total_events == 0
      assert package.metadata.total_inferences == 0
      assert package.metadata.total_sessions == 1
      assert package.data.profile.found_in == "database"

      assert [session] = package.data.sessions
      assert session.session_id == session_id
      assert session.fingerprint == subject
      assert session.ip_address == "203.0.113.7"
      assert session.person_email == "subject@example.test"
    end

    test "exports the subject's events and inferences by session_id, not another subject's",
         %{subject: subject, other: other} do
      first = insert_session!(subject)
      second = insert_session!(subject)
      foreign = insert_session!(other)

      insert_events!(first, 3)
      insert_events!(second, 2)
      insert_events!(foreign, 4)

      insert_inference!(first,
        primary_role: "developer",
        decision_authority: "influencer",
        confidence: 0.82
      )

      insert_inference!(foreign, primary_role: "executive", confidence: 0.95)

      assert {:ok, package} = DataExportService.export_all(subject, :json)

      assert package.metadata.total_sessions == 2
      assert package.metadata.total_events == 5
      assert Enum.all?(package.data.events, &(&1.session_id in [first, second]))
      assert Enum.all?(package.data.events, &String.starts_with?(&1.page_url, "https://"))
      assert Enum.all?(package.data.events, &match?(%DateTime{}, &1.timestamp))
      assert %DateTime{} = package.metadata.data_collected_since

      assert [inference] = package.data.inferences
      assert inference.type == :behavioral_profile
      assert inference.value == "developer"
      assert inference.session_id == first
      assert inference.attributes.decision_authority == "influencer"
      assert inference.confidence == "High (82%)"
      assert inference.confidence_numeric == 0.82
      assert %DateTime{} = inference.inferred_at
    end

    test "filters events and inferences by an inclusive date range", %{subject: subject} do
      session_id = insert_session!(subject)
      now = NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second)
      days_ago = fn days -> NaiveDateTime.add(now, -days * 86_400, :second) end

      for days <- [10, 5, 1] do
        insert_events!(session_id, 1, fn _index -> days_ago.(days) end, "d#{days}")
        insert_inference!(session_id, inference_timestamp: days_ago.(days))
      end

      from = DateTime.from_naive!(days_ago.(6), "Etc/UTC")
      to = DateTime.from_naive!(days_ago.(2), "Etc/UTC")

      assert {:ok, package} = DataExportService.export_all(subject, :json, from: from, to: to)

      # Loaded timestamps carry microsecond precision, so compare values, not structs.
      assert [event] = package.data.events
      assert NaiveDateTime.compare(DateTime.to_naive(event.timestamp), days_ago.(5)) == :eq
      assert [inference] = package.data.inferences
      assert NaiveDateTime.compare(DateTime.to_naive(inference.inferred_at), days_ago.(5)) == :eq
      assert NaiveDateTime.compare(package.metadata.date_range.from, days_ago.(6)) == :eq
      assert NaiveDateTime.compare(package.metadata.date_range.to, days_ago.(2)) == :eq
    end

    test "rejects invalid options with a typed error", %{subject: subject} do
      later = DateTime.utc_now()
      earlier = DateTime.add(later, -3_600, :second)

      assert {:error, {:invalid_option, :date_range}} =
               DataExportService.export_all(subject, :json, from: later, to: earlier)

      assert {:error, {:invalid_option, :from}} =
               DataExportService.export_all(subject, :json, from: "yesterday")

      assert {:error, {:invalid_option, :timeout}} =
               DataExportService.export_all(subject, :json, timeout: 0)
    end

    test "exports more than 10_000 events without truncating them", %{subject: subject} do
      # The previous implementation capped every query at 10_000 rows.
      session_id = insert_session!(subject)
      insert_events!(session_id, 10_005)

      assert {:ok, package} = DataExportService.export_all(subject, :json)
      assert package.metadata.total_events == 10_005
      assert length(package.data.events) == 10_005
    end

    @tag :performance
    test "exports 10_000 events in under 5 seconds", %{subject: subject} do
      session_id = insert_session!(subject)
      insert_events!(session_id, 10_000)

      {microseconds, result} =
        :timer.tc(fn -> DataExportService.export_all(subject, :json) end)

      assert {:ok, package} = result
      assert package.metadata.total_events == 10_000
      assert microseconds < 5_000_000, "export took #{div(microseconds, 1_000)} ms"
    end

    test "CSV export renders JSONB maps and timestamps from database rows", %{subject: subject} do
      session_id = insert_session!(subject)
      insert_events!(session_id, 1, &default_timestamp/1, "csv", %{"label" => "a,b"})

      assert {:ok, package} = DataExportService.export_all(subject, :csv)
      assert is_binary(package.data)
      assert package.data =~ ~s("{""label"":""a,b""}")
      assert package.data =~ ~r/\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}/
    end

    test "CSV export neutralises visitor-controlled formulas", %{subject: subject} do
      insert_session!(subject, user_agent: "=HYPERLINK(\"http://evil.test\")", longitude: -14.42)

      assert {:ok, package} = DataExportService.export_all(subject, :csv)
      assert package.data =~ ~S|,"'=HYPERLINK(""http://evil.test"")"|
      refute package.data =~ ~S|,"=HYPERLINK|
      assert package.data =~ ",longitude,-14.42"
    end

    test "a database failure is a typed error, never empty data", %{subject: subject} do
      session_id = insert_session!(subject)
      insert_events!(session_id, 2)

      Repo.query!("ALTER TABLE visitor_events RENAME COLUMN page_url TO page_url_renamed_b37")

      assert {:error, {:database_error, %{operation: :export, exception: Postgrex.Error}}} =
               DataExportService.export_all(subject, :json)
    end
  end

  describe "session-keyed cache entries" do
    test "export and erasure cover the cache entries of an attributed session", %{subject: subject} do
      session_id = insert_session!(subject)
      insert_events!(session_id, 2)
      seed_session_cache!(session_id)

      assert {:ok, package} = DataExportService.export_all(subject, :json)
      cache_keys = Enum.map(package.data.cached_sessions, & &1.cache_key)
      assert Enum.sort(cache_keys) == Enum.sort([session_id, "session:#{session_id}"])
      assert Enum.all?(package.data.cached_sessions, &(&1.data.pages_visited == ["/pricing"]))
      assert package.metadata.unattributed_cached_sessions == 0

      assert {:ok, summary} = DataDeletionService.execute_erasure(subject)
      assert summary.deleted_records.sessions == 1
      assert summary.deleted_records.cache_entries == 2
      assert {:error, :not_found} = Cache.get(:visitor_sessions, session_id)
      assert {:error, :not_found} = Cache.get(:visitor_sessions, "session:#{session_id}")
    end

    test "a session the pipeline cached but never stored is purged, not disclosed" do
      # Cache.update_session/2 runs before the storage batch; on this schema
      # Pipeline.DatabaseStorage never reaches Postgres at all.
      ip = "203.0.113.9"
      ua = unique_user_agent()
      fingerprint = SubjectSessions.visitor_fingerprint(ip, ua)
      cached = seed_pipeline_cache!(ip, ua)
      neighbour = seed_pipeline_cache!(ip, ua <> " neighbour")
      on_exit(fn -> clear_consent(fingerprint) end)

      assert {:ok, package} = DataExportService.export_all(fingerprint, :json)
      assert package.data.cached_sessions == []
      assert package.metadata.unattributed_cached_sessions == 1
      assert package.data.profile.found_in == "cache_unattributed"

      assert {:ok, summary} = DataDeletionService.execute_erasure(fingerprint)
      assert summary.deleted_records.cache_entries == 1
      assert {:error, :not_found} = Cache.get(:visitor_sessions, cached)
      assert {:ok, _entry} = Cache.get(:visitor_sessions, neighbour)
      assert SuppressionList.suppressed?(fingerprint)
    end

    test "an IPv6 address is matched in the raw form the pipeline hashed" do
      ip = "2001:DB8:0:0::1"
      ua = unique_user_agent()
      fingerprint = SubjectSessions.visitor_fingerprint(ip, ua)
      cached = seed_pipeline_cache!(ip, ua)
      on_exit(fn -> clear_consent(fingerprint) end)

      assert SubjectSessions.cached_session_keys(fingerprint) == [cached]
      assert {:ok, summary} = DataDeletionService.execute_erasure(fingerprint)
      assert summary.deleted_records.cache_entries == 1
    end
  end

  describe "DataDeletionService.execute_erasure/1 against the database (#1144 child 1)" do
    test "deletes the subject's sessions, events, inferences and candidates, and nothing else",
         %{subject: subject, other: other} do
      first = insert_session!(subject)
      second = insert_session!(subject)
      foreign = insert_session!(other)

      insert_events!(first, 3)
      insert_events!(second, 2)
      insert_events!(foreign, 4)
      insert_inference!(first, primary_role: "developer")
      insert_inference!(foreign, primary_role: "executive")
      insert_candidate!(second)

      assert {:ok, summary} = DataDeletionService.execute_erasure(subject)

      assert summary.deleted_records.sessions == 2
      assert summary.deleted_records.events == 5
      assert summary.deleted_records.inferences == 1
      assert summary.deleted_records.candidates == 1

      erased = [first, second]
      assert count_rows("visitor_sessions", erased) == 0
      assert count_rows("visitor_events", erased) == 0
      assert count_rows("visitor_inferences", erased) == 0
      assert count_rows("visitor_candidates", erased) == 0

      assert count_rows("visitor_sessions", [foreign]) == 1
      assert count_rows("visitor_events", [foreign]) == 4
      assert count_rows("visitor_inferences", [foreign]) == 1

      assert SuppressionList.suppressed?(subject)
      assert {:error, :no_data_found} = DataExportService.export_all(subject, :json)
    end

    test "a subject with no data reports zero deletions, not invented counts", %{
      subject: subject
    } do
      assert {:ok, summary} = DataDeletionService.execute_erasure(subject)

      assert summary.deleted_records == %{
               consent_records: 0,
               cache_entries: 0,
               sessions: 0,
               events: 0,
               inferences: 0,
               candidates: 0,
               enrichments: 0
             }
    end

    test "counts the consent and cache entries that were present", %{subject: subject} do
      {:ok, _consent} =
        ConsentManager.record_consent(%{
          fingerprint: subject,
          consent_timestamp: DateTime.utc_now()
        })

      Cache.put(:visitor_sessions, subject, %{session_id: "cached"})
      Cache.put(:visitor_enrichment_cache, subject, %{enriched: true})
      Cache.put(:visitor_company_profiles, subject, %{company: "Example s.r.o."})

      assert {:ok, summary} = DataDeletionService.execute_erasure(subject)

      assert summary.deleted_records.consent_records == 1
      assert summary.deleted_records.cache_entries == 1
      assert summary.deleted_records.enrichments == 2
      assert {:error, :not_found} = Cache.get(:visitor_sessions, subject)
      assert {:error, :not_found} = Cache.get(:visitor_enrichment_cache, subject)
    end

    test "a database failure aborts the erasure atomically with a typed error", %{
      subject: subject
    } do
      session_id = insert_session!(subject)
      insert_events!(session_id, 3)
      insert_inference!(session_id, primary_role: "developer")

      # The events delete succeeds, then the inferences delete fails. The
      # transaction must roll the events delete back.
      Repo.query!("ALTER TABLE visitor_inferences RENAME COLUMN session_id TO session_id_renamed_b37")

      assert {:error, {:database_error, %{operation: :erase, exception: Postgrex.Error}}} =
               DataDeletionService.execute_erasure(subject)

      assert count_rows("visitor_events", [session_id]) == 3
      assert count_rows("visitor_sessions", [session_id]) == 1
      refute SuppressionList.suppressed?(subject)
    end

    test "erases and reports the missing suppression when the suppression list is not running",
         %{subject: subject} do
      session_id = insert_session!(subject)
      :ok = stop_supervised(SuppressionList)

      assert {:ok, summary} = DataDeletionService.execute_erasure(subject)
      assert summary.suppression_added == false
      assert summary.deleted_records.sessions == 1
      assert is_binary(summary.confirmation_token)
      assert count_rows("visitor_sessions", [session_id]) == 0
    end

    test "rejects an invalid timeout with a typed error", %{subject: subject} do
      assert {:error, {:invalid_option, :timeout}} =
               DataDeletionService.execute_erasure(subject, timeout: :infinity)
    end
  end

  # Helpers

  # A session whose stored fingerprint is not the subject's, although its
  # ip_address and user_agent hash to the subject's fingerprint.
  defp insert_unattributed_session! do
    ua = unique_user_agent()
    fingerprint = SubjectSessions.visitor_fingerprint("203.0.113.7", ua)
    session_id = insert_session!("stored_#{System.unique_integer([:positive])}", user_agent: ua)
    on_exit(fn -> clear_consent(fingerprint) end)
    %{fingerprint: fingerprint, session_id: session_id}
  end

  defp unique_user_agent, do: "Mozilla/5.0 (GDPR B37 #{System.unique_integer([:positive])})"

  # An entry as Cache.update_session/2 writes it: keyed by the session id,
  # holding the event's raw ip_address and user_agent.
  defp seed_pipeline_cache!(ip, ua) do
    session_id = Ecto.UUID.generate()
    entry = %{session_id: session_id, ip_address: ip, user_agent: ua, pages_visited: ["/pricing"]}
    :ok = Cache.put(:visitor_sessions, session_id, entry)
    on_exit(fn -> Cache.delete(:visitor_sessions, session_id) end)
    session_id
  end

  defp clear_consent(fingerprint) do
    Enum.each([:visitor_consent, :visitor_consent_revocations], &Cache.delete(&1, fingerprint))
  end

  # The two key shapes producers write into :visitor_sessions: the bare
  # session id (Cache.update_session/2) and "session:<id>" (Context).
  defp seed_session_cache!(session_id) do
    entry = %{session_id: session_id, ip_address: "203.0.113.7", pages_visited: ["/pricing"]}
    :ok = Cache.put(:visitor_sessions, session_id, entry)
    :ok = Cache.put(:visitor_sessions, "session:#{session_id}", entry)

    on_exit(fn ->
      Cache.delete(:visitor_sessions, session_id)
      Cache.delete(:visitor_sessions, "session:#{session_id}")
    end)
  end

  defp insert_session!(fingerprint, attrs \\ []) do
    session_id = Ecto.UUID.generate()
    now = default_timestamp(0)

    {visitor_id, attrs} = Keyword.pop(attrs, :visitor_id)

    row =
      Map.merge(
        %{
          session_id: Ecto.UUID.dump!(session_id),
          fingerprint: fingerprint,
          visitor_id: visitor_id && Ecto.UUID.dump!(visitor_id),
          ip_address: %Postgrex.INET{address: {203, 0, 113, 7}},
          user_agent: "ExUnit",
          person_email: "subject@example.test",
          first_seen_at: now,
          last_activity_at: now,
          inserted_at: now,
          updated_at: now
        },
        Map.new(attrs)
      )

    {1, _} = Repo.insert_all("visitor_sessions", [row])
    session_id
  end

  defp insert_events!(session_id, count, timestamp_fun \\ &default_timestamp/1, tag \\ "e", metadata \\ %{}) do
    raw_session_id = Ecto.UUID.dump!(session_id)

    1..count
    |> Enum.map(fn index ->
      %{
        id: Ecto.UUID.bingenerate(),
        session_id: raw_session_id,
        event_id: "#{session_id}-#{tag}-#{index}",
        event_type: "pageview",
        page_url: "https://example.test/page/#{index}",
        timestamp: timestamp_fun.(index),
        metadata: metadata
      }
    end)
    |> Enum.chunk_every(1_000)
    |> Enum.each(fn chunk -> Repo.insert_all("visitor_events", chunk) end)
  end

  defp insert_inference!(session_id, attrs) do
    now = default_timestamp(0)

    row =
      Map.merge(
        %{
          id: Ecto.UUID.bingenerate(),
          session_id: Ecto.UUID.dump!(session_id),
          primary_role: "developer",
          confidence: 0.7,
          inference_timestamp: now,
          inserted_at: now,
          updated_at: now
        },
        Map.new(attrs)
      )

    {1, _} = Repo.insert_all("visitor_inferences", [row])
    :ok
  end

  defp insert_candidate!(session_id) do
    row = %{
      id: Ecto.UUID.bingenerate(),
      session_id: Ecto.UUID.dump!(session_id),
      email: "candidate@example.test",
      confidence: 0.6,
      source_provider: "exunit"
    }

    {1, _} = Repo.insert_all("visitor_candidates", [row])
    :ok
  end

  defp count_rows(table, session_ids) do
    from(row in table,
      where: row.session_id in type(^session_ids, {:array, Ecto.UUID}),
      select: count()
    )
    |> Repo.one!()
  end

  defp default_timestamp(_index), do: NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second)
end
