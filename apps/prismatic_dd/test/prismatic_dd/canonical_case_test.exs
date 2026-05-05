defmodule PrismaticDd.CanonicalCaseTest do
  @moduledoc """
  Test suite for `PrismaticDd.CanonicalCase` — the union schema that bridges
  the dynamic `PrismaticDd.Case` struct and the 6 static `cases/<slug>/manifest.json`.

  Integration test (`every static manifest validates`) is the load-bearing one:
  it iterates `cases/index.yaml` and round-trips each manifest through
  `from_manifest_path/1` + `validate/1`. Any change to the canonical schema or
  any new manifest must keep this green.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.{CanonicalCase, Case}

  @cases_root Path.expand("../../../../cases", __DIR__)

  describe "schema_version/0" do
    test "returns the current schema version string" do
      assert CanonicalCase.schema_version() == "1.0"
    end
  end

  describe "from_struct/1" do
    test "converts a minimal Case struct to canonical form" do
      case_struct = Case.new("Acme Investigation")
      canonical = CanonicalCase.from_struct(case_struct)

      assert canonical.case_id == case_struct.id
      assert canonical.title == "Acme Investigation"
      assert canonical.subject.name == "Acme Investigation"
      assert canonical.source_format == :dynamic_struct
      assert canonical.status == :draft
      assert canonical.risk_level == :unknown
      assert canonical.schema_version == "1.0"
    end

    test "preserves entity_ids and metadata in extras (no data loss)" do
      case_struct =
        Case.new("Probe", %{
          entity_ids: ["e-1", "e-2"],
          tags: ["compliance"],
          notes: "Initial scoping",
          metadata: %{owner: "team-alpha"}
        })

      canonical = CanonicalCase.from_struct(case_struct)

      assert canonical.extras.entity_ids == ["e-1", "e-2"]
      assert canonical.extras.notes == "Initial scoping"
      assert canonical.extras.metadata == %{owner: "team-alpha"}
      assert canonical.tags == ["compliance"]
      assert canonical.display.entity_count == 2
    end
  end

  describe "from_manifest/2" do
    test "rejects manifest whose case_id disagrees with the slug" do
      manifest = %{"case_id" => "wrong-slug", "title" => "x"}
      assert {:error, msg} = CanonicalCase.from_manifest(manifest, "right-slug")
      assert msg =~ "case_id mismatch"
    end

    test "marks empty-findings research_only manifest as :stub_manifest" do
      manifest = stub_manifest()
      assert {:ok, canonical} = CanonicalCase.from_manifest(manifest, "demo-slug")
      assert canonical.source_format == :stub_manifest
      assert canonical.status == :research_only
    end

    test "Czech subject keys (sidlo, kontakt, zakladatel) remap to English" do
      manifest = ak_REDACTED_subject_fixture()
      assert {:ok, canonical} = CanonicalCase.from_manifest(manifest, "ak-REDACTED")

      assert canonical.subject.address == "Kobližná 71/2, 602 00 Brno"
      assert canonical.subject.contact == %{"telefon" => "+420 545 242 081"}
      assert canonical.subject.founder["jmeno"] == "Mgr. Miloš REDACTED"
      assert canonical.subject.data_box_id == "s6r9vfn"
      assert canonical.subject.court_file == "C 121872 KS Brno"
      assert canonical.subject.established_date == "2021-02-26"
      assert canonical.subject.branch_office =~ "Žďár"
    end

    test "risk_level LOW_TO_MEDIUM normalizes to :low (lower bound wins)" do
      manifest = %{
        "case_id" => "x",
        "title" => "x",
        "subject" => %{"name" => "x"},
        "context" => "x",
        "status" => "active",
        "risk_level" => "LOW_TO_MEDIUM",
        "display" => %{"dashboard_path" => "index.html"},
        "key_findings" => %{"positive" => ["a"], "yellow_flags" => [], "red_flags_blocking" => []},
        "deliverables" => %{}
      }

      assert {:ok, canonical} = CanonicalCase.from_manifest(manifest, "x")
      assert canonical.risk_level == :low
    end

    test "merges key_corrections, key_corrections_v2, ***REMOVED*** into one list" do
      manifest =
        %{
          "case_id" => "merge-test",
          "title" => "x",
          "subject" => %{"name" => "x"},
          "context" => "x",
          "status" => "active",
          "display" => %{"dashboard_path" => "index.html"},
          "key_findings" => %{"positive" => [], "yellow_flags" => [], "red_flags_blocking" => []},
          "deliverables" => %{},
          "key_corrections_v2" => ["v2-fix-1"],
          "***REMOVED***" => ["v4-fix-1", "v4-fix-2"]
        }

      assert {:ok, canonical} = CanonicalCase.from_manifest(manifest, "merge-test")
      assert canonical.key_corrections == ["v2-fix-1", "v4-fix-1", "v4-fix-2"]
    end

    test "preserves unsupported legacy keys in migration_metadata" do
      manifest = %{
        "case_id" => "legacy",
        "title" => "x",
        "subject" => %{"name" => "x"},
        "context" => "x",
        "status" => "active",
        "display" => %{"dashboard_path" => "index.html"},
        "key_findings" => %{"positive" => [], "yellow_flags" => [], "red_flags_blocking" => []},
        "deliverables" => %{},
        "future_field_xyz" => "preserve me",
        "another_legacy_key" => 42
      }

      assert {:ok, canonical} = CanonicalCase.from_manifest(manifest, "legacy")
      unsupported = canonical.migration_metadata.unsupported_legacy_fields
      assert "future_field_xyz" in unsupported
      assert "another_legacy_key" in unsupported
      assert canonical.extras["future_field_xyz"] == "preserve me"
    end
  end

  describe "from_manifest_path/1" do
    @tag :integration
    test "reads kellner manifest from disk" do
      path = Path.join(@cases_root, "2026-04-28-kellner-cluster-amalar/manifest.json")
      assert {:ok, canonical} = CanonicalCase.from_manifest_path(path)
      assert canonical.case_id == "2026-04-28-kellner-cluster-amalar"
      assert canonical.subject.type == :cluster
      assert "uhnw" in canonical.tags
    end
  end

  describe "validate/1" do
    test "valid canonical map returns :ok" do
      manifest = stub_manifest()
      {:ok, canonical} = CanonicalCase.from_manifest(manifest, "demo-slug")
      assert :ok = CanonicalCase.validate(canonical)
    end

    test "missing required keys returns error list" do
      assert {:error, [reason | _]} = CanonicalCase.validate(%{schema_version: "1.0"})
      assert reason =~ "missing required keys"
    end

    test "non-map input returns :not_a_map error" do
      assert {:error, ["not_a_map"]} = CanonicalCase.validate(nil)
      assert {:error, ["not_a_map"]} = CanonicalCase.validate("not a map")
    end
  end

  describe "integration: every static manifest validates" do
    @tag :integration
    test "all 6 static cases canonicalize and pass validate/1" do
      slugs = read_index_yaml_slugs()
      assert length(slugs) >= 6, "expected at least 6 cases in cases/index.yaml, got #{length(slugs)}"

      results =
        Enum.map(slugs, fn slug ->
          path = Path.join([@cases_root, slug, "manifest.json"])
          {slug, CanonicalCase.from_manifest_path(path)}
        end)

      failures =
        Enum.reject(results, fn
          {_slug, {:ok, canonical}} -> CanonicalCase.validate(canonical) == :ok
          _ -> false
        end)

      assert failures == [], "manifests failed canonicalize+validate: #{inspect(failures)}"
    end
  end

  # ---------------------------------------------------------------------------
  # Fixtures
  # ---------------------------------------------------------------------------

  defp stub_manifest do
    %{
      "case_id" => "demo-slug",
      "title" => "Demo Subject",
      "subject" => %{"name" => "Demo Subject"},
      "context" => "stub",
      "doctrine" => "AIAD-DD",
      "language" => "cs-CZ",
      "created_at" => "2026-05-05",
      "updated_at" => "2026-05-05",
      "status" => "research_only",
      "display" => %{
        "headline" => "Demo Subject",
        "tagline" => "stub",
        "risk_grade" => "C",
        "color" => "amber",
        "entity_count" => 0,
        "graph_depth" => 1,
        "verification_status" => "research-only",
        "dashboard_path" => "index.html"
      },
      "key_findings" => %{"positive" => [], "yellow_flags" => [], "red_flags_blocking" => []},
      "deliverables" => %{"case_md" => "README.md"}
    }
  end

  defp ak_REDACTED_subject_fixture do
    %{
      "case_id" => "ak-REDACTED",
      "title" => "REDACTED & Co.",
      "subject" => %{
        "name" => "REDACTED & Co., advokátní kancelář, s.r.o.",
        "ico" => "09963430",
        "spis_zn" => "C 121872 KS Brno",
        "datum_vzniku" => "2021-02-26",
        "sidlo" => "Kobližná 71/2, 602 00 Brno",
        "pobocka" => "nám. Republiky 72/4, Žďár nad Sázavou (od 2024)",
        "datova_schranka" => "s6r9vfn",
        "kontakt" => %{"telefon" => "+420 545 242 081"},
        "zakladatel" => %{"jmeno" => "Mgr. Miloš REDACTED"}
      },
      "context" => "test",
      "status" => "ready_for_client_action",
      "display" => %{"dashboard_path" => "index.html"},
      "key_findings" => %{"positive" => ["a"], "yellow_flags" => [], "red_flags_blocking" => []},
      "deliverables" => %{}
    }
  end

  # Lightweight YAML reader: parses lines `  - <slug>` from cases/index.yaml.
  defp read_index_yaml_slugs do
    path = Path.join(@cases_root, "index.yaml")

    path
    |> File.read!()
    |> String.split("\n")
    |> Enum.map(&String.trim/1)
    |> Enum.filter(&String.starts_with?(&1, "- "))
    |> Enum.map(&String.trim_leading(&1, "- "))
  end
end
