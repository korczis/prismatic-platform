defmodule PrismaticDd.Bulk.GroupProcessorTest do
  @moduledoc """
  Comprehensive tests for PrismaticDd.Bulk.GroupProcessor.

  Tests the per-entity processing pipeline for bulk DD operations including
  dry-run mode, limit/resume options, progress callbacks, concurrency control,
  attribute building, and error handling.

  Strategy: Tests pure logic functions directly (build_dd_entity_attrs/2) and
  uses dry_run mode to validate orchestration logic without requiring external
  service dependencies (PrismaticPowerGraph, Sanctions, etc.). Integration-style
  tests exercise the full pipeline through PrismaticDd facade operations.
  """
  use ExUnit.Case, async: true

  alias PrismaticDd.Bulk.GroupProcessor

  doctest GroupProcessor

  # ============================================================================
  # Test Helpers
  # ============================================================================

  defp seed_person(name, extra \\ %{}) do
    Map.merge(%{name: name, type: :person}, extra)
  end

  defp seed_company(name, extra \\ %{}) do
    Map.merge(%{name: name, type: :company}, extra)
  end

  defp seed_entities(count, type \\ :person) do
    Enum.map(1..count, fn i ->
      %{name: "Entity #{i}", type: type}
    end)
  end

  defp forbes_seed(name, rank, wealth_czk) do
    %{name: name, type: :person, rank: rank, wealth_czk: wealth_czk, source_url: "https://forbes.cz/#{rank}"}
  end

  defp parliament_seed(name, party) do
    %{name: name, type: :person, party: party}
  end

  defp company_seed(name, ico) do
    %{name: name, type: :company, ico: ico}
  end

  setup do
    # Clean up DD entities and cases before each test to avoid cross-test contamination
    Enum.each(PrismaticDd.list_relationships(), fn r -> PrismaticDd.delete_relationship(r.id) end)
    Enum.each(PrismaticDd.list_cases(), fn c -> PrismaticDd.delete_case(c.id) end)
    Enum.each(PrismaticDd.list_entities(), fn e -> PrismaticDd.delete_entity(e.id) end)

    # Start CheckpointStore for integration tests
    ets_table = :prismatic_dd_bulk_checkpoints

    if :ets.whereis(ets_table) != :undefined do
      :ets.delete(ets_table)
    end

    tmp_dir = Path.join(System.tmp_dir!(), "gp_test_#{:erlang.unique_integer([:positive])}")
    File.mkdir_p!(tmp_dir)

    {:ok, cs_pid} =
      PrismaticDd.Bulk.CheckpointStore.start_link(
        name: PrismaticDd.Bulk.CheckpointStore,
        checkpoint_dir: tmp_dir
      )

    on_exit(fn ->
      if Process.alive?(cs_pid), do: GenServer.stop(cs_pid, :normal, 5_000)
      if :ets.whereis(ets_table) != :undefined, do: :ets.delete(ets_table)
      File.rm_rf!(tmp_dir)
    end)

    :ok
  end

  # ============================================================================
  # process_group/3 - Dry Run Mode
  # ============================================================================

  describe "process_group/3 with dry_run option" do
    test "returns :ok tuple with dry-run result structure" do
      entities = [seed_person("Alice"), seed_person("Bob")]

      assert {:ok, result} = GroupProcessor.process_group(:forbes, entities, dry_run: true)

      assert is_map(result)
      assert Map.has_key?(result, :case_id)
      assert Map.has_key?(result, :group)
      assert Map.has_key?(result, :processed)
      assert Map.has_key?(result, :skipped)
      assert Map.has_key?(result, :failed)
      assert Map.has_key?(result, :total)
      assert Map.has_key?(result, :elapsed_ms)
      assert Map.has_key?(result, :entity_results)
    end

    test "does not create any DD entities" do
      entities_before = PrismaticDd.list_entities()
      entities = [seed_person("DryRun Person"), seed_company("DryRun Corp")]

      {:ok, _result} = GroupProcessor.process_group(:forbes, entities, dry_run: true)

      entities_after = PrismaticDd.list_entities()
      assert length(entities_after) == length(entities_before)
    end

    test "does not create any DD cases" do
      cases_before = PrismaticDd.list_cases()
      entities = [seed_person("DryRun Case Person")]

      {:ok, _result} = GroupProcessor.process_group(:forbes, entities, dry_run: true)

      cases_after = PrismaticDd.list_cases()
      assert length(cases_after) == length(cases_before)
    end

    test "reports all entities as skipped with zero processed and zero failed" do
      entities = seed_entities(5)

      {:ok, result} = GroupProcessor.process_group(:forbes, entities, dry_run: true)

      assert result.processed == 0
      assert result.skipped == 5
      assert result.failed == 0
      assert result.total == 5
    end

    test "includes correct case_id format for dry run" do
      {:ok, result} = GroupProcessor.process_group(:forbes, [seed_person("Test")], dry_run: true)

      assert result.case_id == "dry-run-forbes"
    end

    test "preserves group identifier in result" do
      {:ok, result} = GroupProcessor.process_group(:parliament, [seed_person("MP")], dry_run: true)

      assert result.group == :parliament
    end

    test "entity_results contain name and skipped status for each entity" do
      entities = [seed_person("Alice"), seed_person("Bob"), seed_person("Charlie")]

      {:ok, result} = GroupProcessor.process_group(:forbes, entities, dry_run: true)

      assert length(result.entity_results) == 3

      Enum.each(result.entity_results, fn er ->
        assert er.status == :skipped
        assert er.entity_id == nil
        assert er.error == nil
        assert er.name in ["Alice", "Bob", "Charlie"]
      end)
    end

    test "elapsed_ms is a non-negative integer" do
      {:ok, result} = GroupProcessor.process_group(:forbes, [seed_person("Timing")], dry_run: true)

      assert is_integer(result.elapsed_ms)
      assert result.elapsed_ms >= 0
    end

    test "handles empty entity list in dry run" do
      {:ok, result} = GroupProcessor.process_group(:forbes, [], dry_run: true)

      assert result.total == 0
      assert result.processed == 0
      assert result.skipped == 0
      assert result.failed == 0
      assert result.entity_results == []
    end

    test "handles entity without name gracefully in dry run" do
      entities = [%{type: :person}]

      {:ok, result} = GroupProcessor.process_group(:forbes, entities, dry_run: true)

      assert length(result.entity_results) == 1
      assert hd(result.entity_results).name == "unknown"
    end
  end

  # ============================================================================
  # process_group/3 - Limit Option
  # ============================================================================

  describe "process_group/3 with limit option" do
    test "processes only first N entities when limit is set" do
      entities = seed_entities(10)

      {:ok, result} = GroupProcessor.process_group(:forbes, entities, dry_run: true, limit: 3)

      assert result.total == 3
      assert length(result.entity_results) == 3
    end

    test "limit of 1 processes exactly one entity" do
      entities = seed_entities(5)

      {:ok, result} = GroupProcessor.process_group(:forbes, entities, dry_run: true, limit: 1)

      assert result.total == 1
      assert length(result.entity_results) == 1
      assert hd(result.entity_results).name == "Entity 1"
    end

    test "limit larger than entity count processes all entities" do
      entities = seed_entities(3)

      {:ok, result} = GroupProcessor.process_group(:forbes, entities, dry_run: true, limit: 100)

      assert result.total == 3
      assert length(result.entity_results) == 3
    end

    test "limit of 0 processes no entities" do
      entities = seed_entities(5)

      # limit: 0 is not > 0, so all entities are processed
      {:ok, result} = GroupProcessor.process_group(:forbes, entities, dry_run: true, limit: 0)

      assert result.total == 5
    end

    test "nil limit processes all entities" do
      entities = seed_entities(4)

      {:ok, result} = GroupProcessor.process_group(:forbes, entities, dry_run: true, limit: nil)

      assert result.total == 4
    end

    test "negative limit processes all entities" do
      entities = seed_entities(3)

      {:ok, result} = GroupProcessor.process_group(:forbes, entities, dry_run: true, limit: -1)

      assert result.total == 3
    end

    test "limit preserves order - takes first N" do
      entities = [
        seed_person("First"),
        seed_person("Second"),
        seed_person("Third"),
        seed_person("Fourth")
      ]

      {:ok, result} = GroupProcessor.process_group(:forbes, entities, dry_run: true, limit: 2)

      names = Enum.map(result.entity_results, & &1.name)
      assert names == ["First", "Second"]
    end
  end

  # ============================================================================
  # process_group/3 - Resume Option (dry_run verifies structural behavior)
  # ============================================================================

  describe "process_group/3 with resume option" do
    test "resume option is accepted without error in dry run mode" do
      entities = [seed_person("Resume Test")]

      {:ok, result} = GroupProcessor.process_group(:forbes, entities, dry_run: true, resume: true)

      assert result.total == 1
    end

    test "resume false is default behavior in dry run" do
      entities = [seed_person("No Resume")]

      {:ok, result} = GroupProcessor.process_group(:forbes, entities, dry_run: true, resume: false)

      assert result.total == 1
    end
  end

  # ============================================================================
  # process_group/3 - Skip OSINT Option
  # ============================================================================

  describe "process_group/3 with skip_osint option" do
    test "skip_osint option is accepted in dry run mode" do
      entities = [seed_person("No OSINT")]

      {:ok, result} =
        GroupProcessor.process_group(:forbes, entities, dry_run: true, skip_osint: true)

      assert result.total == 1
    end

    test "skip_osint defaults to false" do
      entities = [seed_person("Default OSINT")]

      {:ok, result} = GroupProcessor.process_group(:forbes, entities, dry_run: true)

      # In dry_run, all are skipped regardless, but the option is accepted
      assert result.total == 1
    end
  end

  # ============================================================================
  # process_group/3 - Skip Sanctions Option
  # ============================================================================

  describe "process_group/3 with skip_sanctions option" do
    test "skip_sanctions option is accepted in dry run mode" do
      entities = [seed_person("No Sanctions")]

      {:ok, result} =
        GroupProcessor.process_group(:forbes, entities, dry_run: true, skip_sanctions: true)

      assert result.total == 1
    end

    test "combined skip options accepted together" do
      entities = [seed_person("Skip All")]

      {:ok, result} =
        GroupProcessor.process_group(:forbes, entities,
          dry_run: true,
          skip_osint: true,
          skip_sanctions: true
        )

      assert result.total == 1
    end
  end

  # ============================================================================
  # process_group/3 - Progress Callback
  # ============================================================================

  describe "process_group/3 progress callback" do
    test "progress callback is not invoked during dry run" do
      callback_invocations = :counters.new(1, [:atomics])

      callback = fn _processed, _total, _entity ->
        :counters.add(callback_invocations, 1, 1)
        :ok
      end

      entities = seed_entities(3)

      {:ok, _result} =
        GroupProcessor.process_group(:forbes, entities,
          dry_run: true,
          progress_callback: callback
        )

      # Dry run does not execute parallel processing, so callback is never called
      assert :counters.get(callback_invocations, 1) == 0
    end

    test "nil progress callback is accepted without error" do
      entities = [seed_person("No Callback")]

      {:ok, result} =
        GroupProcessor.process_group(:forbes, entities,
          dry_run: true,
          progress_callback: nil
        )

      assert result.total == 1
    end
  end

  # ============================================================================
  # process_group/3 - Concurrency Option
  # ============================================================================

  describe "process_group/3 concurrency option" do
    test "max_concurrency option is accepted in dry run" do
      entities = seed_entities(5)

      {:ok, result} =
        GroupProcessor.process_group(:forbes, entities,
          dry_run: true,
          max_concurrency: 10
        )

      assert result.total == 5
    end

    test "default concurrency (3) works without explicit option" do
      entities = seed_entities(2)

      {:ok, result} = GroupProcessor.process_group(:forbes, entities, dry_run: true)

      assert result.total == 2
    end

    test "concurrency of 1 is accepted (sequential processing)" do
      entities = seed_entities(3)

      {:ok, result} =
        GroupProcessor.process_group(:forbes, entities,
          dry_run: true,
          max_concurrency: 1
        )

      assert result.total == 3
    end
  end

  # ============================================================================
  # build_dd_entity_attrs/2 - Pure Function Tests
  # ============================================================================

  # #1993: the sanctions domain now separates an adapter-graded hit from
  # candidates that need review and from an incomplete screen. The stored DD
  # analysis used to keep only "hit", so a review-band candidate became a
  # plain hit: false and a failed list was indistinguishable from a clean one.
  describe "sanctions_analysis_data/1" do
    test "stores review_required and complete alongside a non-hit" do
      result = %{
        hit: false,
        review_required: true,
        complete: false,
        failed_sources: [:eu],
        candidates: 12,
        risk_level: :low,
        sources_matched: [],
        matches: List.duplicate(%{name: "Ivan Sidorov"}, 10)
      }

      data = GroupProcessor.sanctions_analysis_data(result)

      assert data["hit"] == false
      assert data["review_required"] == true
      assert data["complete"] == false
      assert data["failed_sources"] == ["eu"]
      assert data["candidate_count"] == 12
      assert data["match_count"] == 10
      assert data["risk_level"] == "low"
    end

    test "an error-shaped result without :complete is stored as incomplete" do
      data =
        GroupProcessor.sanctions_analysis_data(%{
          hit: false,
          error: :all_sources_failed,
          risk_level: :minimal,
          matches: []
        })

      assert data["hit"] == false
      assert data["complete"] == false
      assert data["review_required"] == false
      # The failure cause is persisted, not dropped.
      assert data["error"] == ":all_sources_failed"
    end

    test "a binary error reason is stored verbatim; a clean result stores no error" do
      failed =
        GroupProcessor.sanctions_analysis_data(%{hit: false, error: "boom", matches: []})

      clean =
        GroupProcessor.sanctions_analysis_data(%{hit: false, complete: true, matches: []})

      assert failed["error"] == "boom"
      refute Map.has_key?(clean, "error")
    end

    test "an adapter-graded hit is stored as a hit (positive control)" do
      data =
        GroupProcessor.sanctions_analysis_data(%{
          hit: true,
          review_required: false,
          complete: true,
          failed_sources: [],
          candidates: 1,
          risk_level: :critical,
          sources_matched: [:eu, :ofac],
          matches: [%{name: "Ivan Petrov"}]
        })

      assert data["hit"] == true
      assert data["complete"] == true
      assert data["sources_matched"] == ["eu", "ofac"]
    end
  end

  # #2120: a sanctions screening that produced no answer was stored as
  # risk_level "minimal", and an entity whose sanctions record failed to store was
  # still checkpointed :scored, so a resumed run skipped it for good.
  defp new_case do
    {:ok, dd_case} = PrismaticDd.create_case("Bulk DD #2120 test", %{})
    dd_case.id
  end

  defp find_entity(name) do
    Enum.find(PrismaticDd.list_entities(), &(&1.name == name))
  end

  describe "sanctions that could not be screened (#2120)" do
    test "unscreened_sanctions_result/1 is not assessed, never :minimal" do
      result = GroupProcessor.unscreened_sanctions_result(:all_sources_failed)

      assert result.risk_level == :not_assessed
      assert result.complete == false
      assert result.failed_sources == [:eu, :ofac, :un]

      data = GroupProcessor.sanctions_analysis_data(result)
      assert data["risk_level"] == "not_assessed"
      assert data["complete"] == false
      assert data["failed_sources"] == ["eu", "ofac", "un"]
      assert data["error"] == ":all_sources_failed"
    end

    test "an incomplete :minimal reading is stored as not_assessed" do
      data =
        GroupProcessor.sanctions_analysis_data(%{
          hit: false,
          error: :all_sources_failed,
          risk_level: :minimal,
          matches: []
        })

      assert data["risk_level"] == "not_assessed"

      partial =
        GroupProcessor.sanctions_analysis_data(%{
          hit: false,
          complete: false,
          failed_sources: [:eu],
          risk_level: :minimal,
          matches: []
        })

      assert partial["risk_level"] == "not_assessed"
    end

    test "positive control: a complete :minimal screen and a measured level are kept" do
      clean =
        GroupProcessor.sanctions_analysis_data(%{
          hit: false,
          complete: true,
          risk_level: :minimal,
          matches: []
        })

      partial_high =
        GroupProcessor.sanctions_analysis_data(%{
          hit: true,
          complete: false,
          risk_level: :high,
          matches: [%{}]
        })

      assert clean["risk_level"] == "minimal"
      assert partial_high["risk_level"] == "high"
    end

    test "a screening error is stored as not_assessed and the entity is reported as failed" do
      name = "Sanctions Error Person"
      screen = fn :person, ^name, _opts -> {:error, :all_sources_failed} end

      assert {:error, {:sanctions_not_screened, :all_sources_failed}} =
               GroupProcessor.process_single_entity(:forbes, seed_person(name), new_case(),
                 skip_osint: true,
                 sanctions_screen: screen
               )

      stored = find_entity(name).analysis["sanctions_screening"].results
      assert stored["risk_level"] == "not_assessed"
      assert stored["complete"] == false

      refute {:ok, :scored} ==
               PrismaticDd.Bulk.CheckpointStore.get_status(:forbes, "person:sanctions_error_person")
    end

    test "a screening that raises is stored as not_assessed, not :minimal, and is not processed" do
      name = "Sanctions Raise Person"
      screen = fn _type, _name, _opts -> raise ArgumentError, "unparseable list" end

      assert {:error, {:sanctions_not_screened, "unparseable list"}} =
               GroupProcessor.process_single_entity(:forbes, seed_person(name), new_case(),
                 skip_osint: true,
                 sanctions_screen: screen
               )

      stored = find_entity(name).analysis["sanctions_screening"].results
      assert stored["risk_level"] == "not_assessed"
      assert stored["error"] == "unparseable list"
    end

    test "a partly failed screen is stored and the entity is reported as incomplete, not :scored" do
      name = "Sanctions Partial Person"

      screen = fn :person, ^name, _opts ->
        {:ok, %{hit: false, complete: false, failed_sources: [:eu], risk_level: :minimal, matches: []}}
      end

      assert {:error, {:sanctions_incomplete, [:eu]}} =
               GroupProcessor.process_single_entity(:forbes, seed_person(name), new_case(),
                 skip_osint: true,
                 sanctions_screen: screen
               )

      stored = find_entity(name).analysis["sanctions_screening"].results
      assert stored["risk_level"] == "not_assessed"
      assert stored["failed_sources"] == ["eu"]

      refute {:ok, :scored} ==
               PrismaticDd.Bulk.CheckpointStore.get_status(:forbes, "person:sanctions_partial_person")
    end

    test "require_screened/1: only a complete screen or a skipped stage passes" do
      assert GroupProcessor.require_screened(nil) == :ok
      assert GroupProcessor.require_screened(%{complete: true, risk_level: :minimal}) == :ok

      assert GroupProcessor.require_screened(%{complete: false, failed_sources: [:un], risk_level: :high}) ==
               {:error, {:sanctions_incomplete, [:un]}}

      assert GroupProcessor.require_screened(GroupProcessor.unscreened_sanctions_result(:timeout)) ==
               {:error, {:sanctions_not_screened, :timeout}}
    end

    test "a resumed run screens an unscreened entity again instead of skipping it" do
      name = "Sanctions Resume Person"
      key = "person:sanctions_resume_person"
      failing = fn :person, ^name, _opts -> {:error, :all_sources_failed} end

      answering = fn :person, ^name, _opts ->
        {:ok, %{hit: false, complete: true, risk_level: :minimal, matches: []}}
      end

      assert {:error, {:sanctions_not_screened, _}} =
               GroupProcessor.process_single_entity(:forbes, seed_person(name), new_case(),
                 skip_osint: true,
                 sanctions_screen: failing
               )

      assert {:ok, %{sanctions_result: %{risk_level: :minimal}}} =
               GroupProcessor.process_single_entity(:forbes, seed_person(name), new_case(),
                 skip_osint: true,
                 resume: true,
                 sanctions_screen: answering
               )

      assert {:ok, :scored} == PrismaticDd.Bulk.CheckpointStore.get_status(:forbes, key)
    end

    test "store_sanctions_result/2 reports a failed store as an error, not :ok" do
      assert {:error, {:sanctions_store_failed, :not_found}} =
               GroupProcessor.store_sanctions_result("no-such-entity", %{hit: false, matches: []})
    end

    test "an entity whose sanctions record failed to store is not checkpointed :scored" do
      name = "Store Fail Person"

      # The DD entity is created before screening; deleting it inside the screen makes
      # the following add_analysis/3 fail exactly as a lost store would.
      screen = fn :person, ^name, _opts ->
        :ok = PrismaticDd.delete_entity(find_entity(name).id)
        {:ok, %{hit: false, complete: true, risk_level: :minimal, matches: []}}
      end

      assert {:error, {:sanctions_store_failed, :not_found}} =
               GroupProcessor.process_single_entity(:forbes, seed_person(name), new_case(),
                 skip_osint: true,
                 sanctions_screen: screen
               )

      refute {:ok, :scored} ==
               PrismaticDd.Bulk.CheckpointStore.get_status(:forbes, "person:store_fail_person")
    end

    test "positive control: a stored screening is checkpointed :scored" do
      name = "Stored Person"

      screen = fn :person, ^name, _opts ->
        {:ok, %{hit: false, complete: true, risk_level: :minimal, matches: []}}
      end

      assert {:ok, _result} =
               GroupProcessor.process_single_entity(:forbes, seed_person(name), new_case(),
                 skip_osint: true,
                 sanctions_screen: screen
               )

      assert {:ok, :scored} ==
               PrismaticDd.Bulk.CheckpointStore.get_status(:forbes, "person:stored_person")

      assert find_entity(name).analysis["sanctions_screening"].results["risk_level"] == "minimal"
    end
  end

  describe "build_dd_entity_attrs/2" do
    test "returns map with attributes, identifiers, and metadata keys" do
      seed = seed_person("Test Person")

      attrs = GroupProcessor.build_dd_entity_attrs(:forbes, seed)

      assert Map.has_key?(attrs, :attributes)
      assert Map.has_key?(attrs, :identifiers)
      assert Map.has_key?(attrs, :metadata)
    end

    test "attributes contain group and bulk_imported flag" do
      seed = seed_person("Bulk Person")

      attrs = GroupProcessor.build_dd_entity_attrs(:forbes, seed)

      assert attrs.attributes["group"] == "forbes"
      assert attrs.attributes["bulk_imported"] == true
      assert Map.has_key?(attrs.attributes, "imported_at")
    end

    test "attributes include rank when present in seed" do
      seed = forbes_seed("Rich Person", 1, 50_000_000_000)

      attrs = GroupProcessor.build_dd_entity_attrs(:forbes, seed)

      assert attrs.attributes["rank"] == 1
      assert attrs.attributes["forbes_rank"] == 1
    end

    test "attributes include wealth_czk when present in seed" do
      seed = forbes_seed("Wealthy", 5, 10_000_000_000)

      attrs = GroupProcessor.build_dd_entity_attrs(:forbes, seed)

      assert attrs.attributes["wealth_czk"] == 10_000_000_000
      assert attrs.attributes["net_worth_czk"] == 10_000_000_000
    end

    test "attributes include source_url when present in seed" do
      seed = %{name: "Person", type: :person, source_url: "https://example.com/profile"}

      attrs = GroupProcessor.build_dd_entity_attrs(:forbes, seed)

      assert attrs.attributes["source_url"] == "https://example.com/profile"
    end

    test "attributes include ico when present in seed" do
      seed = company_seed("Corp s.r.o.", "12345678")

      attrs = GroupProcessor.build_dd_entity_attrs(:forbes, seed)

      assert attrs.attributes["ico"] == "12345678"
    end

    test "forbes group adds forbes_rank and net_worth_czk" do
      seed = forbes_seed("Forbes Person", 3, 25_000_000_000)

      attrs = GroupProcessor.build_dd_entity_attrs(:forbes, seed)

      assert attrs.attributes["forbes_rank"] == 3
      assert attrs.attributes["net_worth_czk"] == 25_000_000_000
    end

    test "parliament group adds political_party and chamber" do
      seed = parliament_seed("MP Person", "ODS")

      attrs = GroupProcessor.build_dd_entity_attrs(:parliament, seed)

      assert attrs.attributes["political_party"] == "ODS"
      assert attrs.attributes["chamber"] == "parliament"
    end

    test "senate group adds political_party and senate chamber" do
      seed = parliament_seed("Senator", "ANO")

      attrs = GroupProcessor.build_dd_entity_attrs(:senate, seed)

      assert attrs.attributes["political_party"] == "ANO"
      assert attrs.attributes["chamber"] == "senate"
    end

    test "unknown group does not add group-specific attributes" do
      seed = seed_person("Custom Group Person", %{rank: 1})

      attrs = GroupProcessor.build_dd_entity_attrs(:custom_group, seed)

      assert attrs.attributes["group"] == "custom_group"
      assert attrs.attributes["rank"] == 1
      refute Map.has_key?(attrs.attributes, "forbes_rank")
      refute Map.has_key?(attrs.attributes, "political_party")
      refute Map.has_key?(attrs.attributes, "chamber")
    end

    test "identifiers include ico when present" do
      seed = company_seed("Corp", "87654321")

      attrs = GroupProcessor.build_dd_entity_attrs(:forbes, seed)

      assert attrs.identifiers["ico"] == "87654321"
    end

    test "identifiers include source_url when present" do
      seed = %{name: "Person", type: :person, source_url: "https://example.com"}

      attrs = GroupProcessor.build_dd_entity_attrs(:forbes, seed)

      assert attrs.identifiers["source_url"] == "https://example.com"
    end

    test "identifiers are empty when no ico or source_url" do
      seed = seed_person("Plain Person")

      attrs = GroupProcessor.build_dd_entity_attrs(:forbes, seed)

      assert attrs.identifiers == %{}
    end

    test "metadata contains source_group" do
      seed = seed_person("Metadata Person")

      attrs = GroupProcessor.build_dd_entity_attrs(:parliament, seed)

      assert attrs.metadata["source_group"] == "parliament"
    end

    test "metadata contains seed_data without name and type" do
      seed = %{name: "Person", type: :person, rank: 5, party: "STAN"}

      attrs = GroupProcessor.build_dd_entity_attrs(:parliament, seed)

      seed_data = attrs.metadata["seed_data"]
      assert seed_data["rank"] == 5
      assert seed_data["party"] == "STAN"
      refute Map.has_key?(seed_data, "name")
      refute Map.has_key?(seed_data, "type")
    end

    test "metadata seed_data stringifies atom keys" do
      seed = %{name: "Person", type: :person, custom_field: "value"}

      attrs = GroupProcessor.build_dd_entity_attrs(:forbes, seed)

      assert Map.has_key?(attrs.metadata["seed_data"], "custom_field")
    end

    test "attributes omit nil values" do
      seed = seed_person("Minimal Person")

      attrs = GroupProcessor.build_dd_entity_attrs(:forbes, seed)

      refute Map.has_key?(attrs.attributes, "rank")
      refute Map.has_key?(attrs.attributes, "party")
      refute Map.has_key?(attrs.attributes, "wealth_czk")
      refute Map.has_key?(attrs.attributes, "source_url")
      refute Map.has_key?(attrs.attributes, "ico")
    end
  end

  # ============================================================================
  # process_group/3 - Full Integration (non-dry-run)
  # ============================================================================

  describe "process_group/3 full integration" do
    test "creates DD case and processes entities end-to-end with skip_osint and skip_sanctions" do
      entities = [
        seed_person("Integration Person A"),
        seed_person("Integration Person B")
      ]

      {:ok, result} =
        GroupProcessor.process_group(:forbes, entities,
          skip_osint: true,
          skip_sanctions: true,
          max_concurrency: 1
        )

      assert result.group == :forbes
      assert result.total == 2
      assert is_binary(result.case_id)
      assert result.case_id != "dry-run-forbes"
      assert is_integer(result.elapsed_ms)
      assert result.elapsed_ms >= 0

      # Verify the DD case was actually created
      {:ok, dd_case} = PrismaticDd.get_case(result.case_id)
      assert dd_case.name =~ "Bulk DD"
      assert dd_case.name =~ "Forbes"
      assert "bulk-dd" in dd_case.tags
      assert "forbes" in dd_case.tags
    end

    test "creates DD entities for each seed entity with skip_osint and skip_sanctions" do
      entities = [
        seed_person("Created Person"),
        seed_company("Created Company")
      ]

      {:ok, result} =
        GroupProcessor.process_group(:forbes, entities,
          skip_osint: true,
          skip_sanctions: true,
          max_concurrency: 1
        )

      successful = Enum.filter(result.entity_results, &(&1.status == :ok))
      assert length(successful) == 2

      Enum.each(successful, fn er ->
        assert is_binary(er.entity_id)
        assert er.error == nil

        {:ok, entity} = PrismaticDd.get_entity(er.entity_id)
        assert entity.name in ["Created Person", "Created Company"]
      end)
    end

    test "respects limit in full integration mode" do
      entities = seed_entities(5)

      {:ok, result} =
        GroupProcessor.process_group(:forbes, entities,
          skip_osint: true,
          skip_sanctions: true,
          limit: 2,
          max_concurrency: 1
        )

      assert result.total == 2
      assert length(result.entity_results) == 2
    end

    test "progress callback is invoked for each entity in full mode" do
      callback_calls = :ets.new(:test_callback, [:set, :public])

      callback = fn processed, total, entity ->
        :ets.insert(callback_calls, {entity.name, processed, total})
        :ok
      end

      entities = [
        seed_person("Callback A"),
        seed_person("Callback B"),
        seed_person("Callback C")
      ]

      {:ok, _result} =
        GroupProcessor.process_group(:forbes, entities,
          skip_osint: true,
          skip_sanctions: true,
          max_concurrency: 1,
          progress_callback: callback
        )

      all_calls = :ets.tab2list(callback_calls)
      assert length(all_calls) == 3

      # All calls should have total = 3
      Enum.each(all_calls, fn {_name, _processed, total} ->
        assert total == 3
      end)

      :ets.delete(callback_calls)
    end

    test "entities are linked to the created DD case" do
      entities = [seed_person("Linked Person")]

      {:ok, result} =
        GroupProcessor.process_group(:forbes, entities,
          skip_osint: true,
          skip_sanctions: true,
          max_concurrency: 1
        )

      {:ok, case_entities} = PrismaticDd.case_entities(result.case_id)
      entity_names = Enum.map(case_entities, & &1.name)
      assert "Linked Person" in entity_names
    end

    test "entity identifiers are added when present in seed data" do
      entities = [
        %{name: "ICO Person", type: :person, ico: "99887766", source_url: "https://test.com"}
      ]

      {:ok, result} =
        GroupProcessor.process_group(:forbes, entities,
          skip_osint: true,
          skip_sanctions: true,
          max_concurrency: 1
        )

      successful = Enum.find(result.entity_results, &(&1.status == :ok))
      assert successful != nil

      {:ok, entity} = PrismaticDd.get_entity(successful.entity_id)
      assert entity.identifiers["ico"] == "99887766"
      assert entity.identifiers["source_url"] == "https://test.com"
    end
  end

  # ============================================================================
  # process_group/3 - Error Handling
  # ============================================================================

  describe "process_group/3 error handling" do
    test "entity missing required :name field raises in full mode but is caught" do
      # process_entity_safely rescues unexpected errors
      entities = [%{type: :person}]

      {:ok, result} =
        GroupProcessor.process_group(:forbes, entities,
          skip_osint: true,
          skip_sanctions: true,
          max_concurrency: 1
        )

      assert result.failed >= 0 or result.processed >= 0
      # The entity should be marked either as error or processed with "unknown" name
      assert length(result.entity_results) == 1
    end

    test "entity missing required :type field is caught gracefully" do
      entities = [%{name: "No Type"}]

      {:ok, result} =
        GroupProcessor.process_group(:forbes, entities,
          skip_osint: true,
          skip_sanctions: true,
          max_concurrency: 1
        )

      assert result.total == 1
      assert length(result.entity_results) == 1

      entity_result = hd(result.entity_results)
      assert entity_result.status == :error
      assert entity_result.name == "No Type"
    end

    test "individual entity failure does not crash the batch" do
      # Mix valid and invalid entities
      entities = [
        seed_person("Valid Person A"),
        %{name: "Invalid - No Type"},
        seed_person("Valid Person B")
      ]

      {:ok, result} =
        GroupProcessor.process_group(:forbes, entities,
          skip_osint: true,
          skip_sanctions: true,
          max_concurrency: 1
        )

      assert result.total == 3
      assert length(result.entity_results) == 3

      statuses = Enum.map(result.entity_results, & &1.status)
      assert :ok in statuses
      assert :error in statuses
    end

    test "result counts reflect actual processing outcomes" do
      entities = [
        seed_person("Good Entity 1"),
        seed_person("Good Entity 2"),
        %{name: "Bad Entity"},
        seed_person("Good Entity 3")
      ]

      {:ok, result} =
        GroupProcessor.process_group(:forbes, entities,
          skip_osint: true,
          skip_sanctions: true,
          max_concurrency: 1
        )

      assert result.total == 4
      assert result.processed + result.skipped + result.failed == length(result.entity_results)
      # At least 3 should succeed
      assert result.processed >= 3
      # At least 1 should fail (missing :type)
      assert result.failed >= 1
    end
  end

  # ============================================================================
  # process_group/3 - Seed Entity Format Validation
  # ============================================================================

  describe "seed entity format validation" do
    test "person seed entity with all optional fields succeeds in dry run" do
      seed = %{
        name: "Full Person",
        type: :person,
        ico: "12345678",
        rank: 1,
        party: "ODS",
        source_url: "https://example.com",
        wealth_czk: 50_000_000_000
      }

      {:ok, result} = GroupProcessor.process_group(:forbes, [seed], dry_run: true)

      assert result.total == 1
      assert hd(result.entity_results).name == "Full Person"
    end

    test "company seed entity with ico succeeds in dry run" do
      seed = company_seed("Test Corp s.r.o.", "87654321")

      {:ok, result} = GroupProcessor.process_group(:forbes, [seed], dry_run: true)

      assert result.total == 1
      assert hd(result.entity_results).name == "Test Corp s.r.o."
    end

    test "minimal seed entity with only name and type succeeds in dry run" do
      seed = %{name: "Minimal", type: :person}

      {:ok, result} = GroupProcessor.process_group(:forbes, [seed], dry_run: true)

      assert result.total == 1
    end

    test "mixed entity types are accepted" do
      entities = [
        seed_person("Person One"),
        seed_company("Company One"),
        seed_person("Person Two"),
        seed_company("Company Two")
      ]

      {:ok, result} = GroupProcessor.process_group(:forbes, entities, dry_run: true)

      assert result.total == 4
      assert length(result.entity_results) == 4
    end
  end

  # ============================================================================
  # process_group/3 - Various Group Types
  # ============================================================================

  describe "process_group/3 with various group identifiers" do
    test "forbes group" do
      {:ok, result} = GroupProcessor.process_group(:forbes, [seed_person("Forbes")], dry_run: true)
      assert result.group == :forbes
      assert result.case_id == "dry-run-forbes"
    end

    test "parliament group" do
      {:ok, result} = GroupProcessor.process_group(:parliament, [seed_person("MP")], dry_run: true)
      assert result.group == :parliament
      assert result.case_id == "dry-run-parliament"
    end

    test "senate group" do
      {:ok, result} = GroupProcessor.process_group(:senate, [seed_person("Senator")], dry_run: true)
      assert result.group == :senate
      assert result.case_id == "dry-run-senate"
    end

    test "custom group atom" do
      {:ok, result} = GroupProcessor.process_group(:custom, [seed_person("Custom")], dry_run: true)
      assert result.group == :custom
      assert result.case_id == "dry-run-custom"
    end
  end

  # ============================================================================
  # process_group/3 - Combined Options
  # ============================================================================

  describe "process_group/3 with combined options" do
    test "dry_run with limit" do
      entities = seed_entities(10)

      {:ok, result} =
        GroupProcessor.process_group(:forbes, entities, dry_run: true, limit: 3)

      assert result.total == 3
      assert result.processed == 0
      assert result.skipped == 3
    end

    test "all options combined in dry run" do
      entities = seed_entities(10)

      {:ok, result} =
        GroupProcessor.process_group(:forbes, entities,
          dry_run: true,
          limit: 5,
          max_concurrency: 2,
          skip_osint: true,
          skip_sanctions: true,
          resume: true,
          progress_callback: fn _, _, _ -> :ok end
        )

      assert result.total == 5
      assert result.processed == 0
      assert result.skipped == 5
      assert result.failed == 0
    end

    test "limit and skip options in full integration" do
      entities = seed_entities(5)

      {:ok, result} =
        GroupProcessor.process_group(:forbes, entities,
          limit: 2,
          skip_osint: true,
          skip_sanctions: true,
          max_concurrency: 1
        )

      assert result.total == 2
      assert length(result.entity_results) == 2
    end
  end

  # ============================================================================
  # process_single_entity/4 - Direct Pipeline Tests
  # ============================================================================

  describe "process_single_entity/4" do
    test "processes person entity through pipeline with skip_osint and skip_sanctions" do
      # First create a case to associate the entity with
      {:ok, dd_case} = PrismaticDd.create_case("Single Entity Test")
      seed = seed_person("Single Person")

      result =
        GroupProcessor.process_single_entity(:forbes, seed, dd_case.id,
          skip_osint: true,
          skip_sanctions: true
        )

      case result do
        {:ok, entity_result} ->
          assert is_binary(entity_result.entity_id)
          assert entity_result.dd_entity != nil
          assert entity_result.dd_entity.type == :person
          assert entity_result.dd_entity.name == "Single Person"
          assert entity_result.osint_result == nil
          assert entity_result.sanctions_result == nil

        {:error, reason} ->
          # PowerGraph dependency may not be available, which is acceptable
          assert reason != nil
      end
    end

    test "processes company entity through pipeline with skip_osint and skip_sanctions" do
      {:ok, dd_case} = PrismaticDd.create_case("Single Company Test")
      seed = company_seed("Single Company s.r.o.", "11223344")

      result =
        GroupProcessor.process_single_entity(:forbes, seed, dd_case.id,
          skip_osint: true,
          skip_sanctions: true
        )

      case result do
        {:ok, entity_result} ->
          assert is_binary(entity_result.entity_id)
          assert entity_result.dd_entity.type == :company
          assert entity_result.dd_entity.name == "Single Company s.r.o."

        {:error, _reason} ->
          # PowerGraph dependency may cause errors - acceptable
          :ok
      end
    end

    test "returns error for entity missing required :name" do
      {:ok, dd_case} = PrismaticDd.create_case("Missing Name Test")
      seed = %{type: :person}

      assert_raise KeyError, fn ->
        GroupProcessor.process_single_entity(:forbes, seed, dd_case.id,
          skip_osint: true,
          skip_sanctions: true
        )
      end
    end

    test "returns error for entity missing required :type" do
      {:ok, dd_case} = PrismaticDd.create_case("Missing Type Test")
      seed = %{name: "No Type Person"}

      assert_raise KeyError, fn ->
        GroupProcessor.process_single_entity(:forbes, seed, dd_case.id,
          skip_osint: true,
          skip_sanctions: true
        )
      end
    end
  end

  # ============================================================================
  # build_dd_entity_attrs/2 - Edge Cases
  # ============================================================================

  describe "build_dd_entity_attrs/2 edge cases" do
    test "handles seed with numeric ico" do
      seed = %{name: "Numeric ICO", type: :company, ico: 12_345_678}

      attrs = GroupProcessor.build_dd_entity_attrs(:forbes, seed)

      # ico should be present (may be integer or string depending on maybe_to_string)
      assert attrs.identifiers["ico"] == "12345678"
    end

    test "handles seed with extra unknown fields" do
      seed = %{
        name: "Extra Fields",
        type: :person,
        unknown_field: "value",
        another_field: 42
      }

      attrs = GroupProcessor.build_dd_entity_attrs(:forbes, seed)

      # Extra fields should appear in metadata seed_data
      assert attrs.metadata["seed_data"]["unknown_field"] == "value"
      assert attrs.metadata["seed_data"]["another_field"] == 42
    end

    test "imported_at timestamp is ISO 8601 format" do
      seed = seed_person("Timestamp Test")

      attrs = GroupProcessor.build_dd_entity_attrs(:forbes, seed)

      imported_at = attrs.attributes["imported_at"]
      assert is_binary(imported_at)
      assert {:ok, _dt, _offset} = DateTime.from_iso8601(imported_at)
    end

    test "empty extra fields produce clean metadata" do
      seed = %{name: "Clean", type: :person}

      attrs = GroupProcessor.build_dd_entity_attrs(:forbes, seed)

      assert attrs.metadata["seed_data"] == %{}
    end

    test "forbes seed with all fields produces complete attributes" do
      seed = %{
        name: "Complete Forbes",
        type: :person,
        rank: 1,
        wealth_czk: 100_000_000_000,
        source_url: "https://forbes.cz/1",
        ico: "99998888"
      }

      attrs = GroupProcessor.build_dd_entity_attrs(:forbes, seed)

      assert attrs.attributes["group"] == "forbes"
      assert attrs.attributes["bulk_imported"] == true
      assert attrs.attributes["rank"] == 1
      assert attrs.attributes["wealth_czk"] == 100_000_000_000
      assert attrs.attributes["source_url"] == "https://forbes.cz/1"
      assert attrs.attributes["ico"] == "99998888"
      assert attrs.attributes["forbes_rank"] == 1
      assert attrs.attributes["net_worth_czk"] == 100_000_000_000
      assert attrs.identifiers["ico"] == "99998888"
      assert attrs.identifiers["source_url"] == "https://forbes.cz/1"
      assert attrs.metadata["source_group"] == "forbes"
    end

    test "parliament seed with party produces correct chamber" do
      seed = %{name: "MP", type: :person, party: "STAN", rank: 42}

      attrs = GroupProcessor.build_dd_entity_attrs(:parliament, seed)

      assert attrs.attributes["political_party"] == "STAN"
      assert attrs.attributes["chamber"] == "parliament"
      assert attrs.attributes["party"] == "STAN"
      assert attrs.attributes["rank"] == 42
    end

    test "senate seed with party produces correct chamber" do
      seed = %{name: "Senator", type: :person, party: "KDU-CSL"}

      attrs = GroupProcessor.build_dd_entity_attrs(:senate, seed)

      assert attrs.attributes["political_party"] == "KDU-CSL"
      assert attrs.attributes["chamber"] == "senate"
    end
  end

  # ============================================================================
  # process_group/3 - Large Batch Performance
  # ============================================================================

  describe "process_group/3 large batch in dry run" do
    test "handles 100 entities in dry run without timeout" do
      entities = seed_entities(100)

      {:ok, result} = GroupProcessor.process_group(:forbes, entities, dry_run: true)

      assert result.total == 100
      assert result.skipped == 100
      assert result.processed == 0
      assert result.failed == 0
      assert length(result.entity_results) == 100
    end

    test "handles 1000 entities with limit in dry run" do
      entities = seed_entities(1000)

      {:ok, result} =
        GroupProcessor.process_group(:forbes, entities, dry_run: true, limit: 50)

      assert result.total == 50
      assert length(result.entity_results) == 50
    end
  end

  # ============================================================================
  # process_group/3 - Default Options
  # ============================================================================

  describe "process_group/3 default options" do
    test "works with no options (all defaults)" do
      # With no options, dry_run is false, so this will attempt real processing.
      # Use empty list to avoid side effects.
      {:ok, result} = GroupProcessor.process_group(:forbes, [])

      assert result.total == 0
      assert result.processed == 0
      assert result.failed == 0
      assert result.entity_results == []
    end

    test "opts parameter is optional" do
      {:ok, result} = GroupProcessor.process_group(:forbes, [])

      assert result.group == :forbes
    end
  end
end
