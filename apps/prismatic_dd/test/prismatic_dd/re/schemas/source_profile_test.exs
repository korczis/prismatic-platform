defmodule PrismaticDd.RE.Schemas.SourceProfileTest do
  @moduledoc """
  Changeset + schema-shape tests for `PrismaticDd.RE.Schemas.SourceProfile`.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.RE.Schemas.SourceProfile

  describe "changeset/2 — validity" do
    test "valid with required source_id + in-range quality dims" do
      cs =
        SourceProfile.changeset(%SourceProfile{}, %{
          source_id: "sreality",
          reliability: 0.8,
          freshness: 0.9,
          coverage: 0.7,
          independence: 0.6,
          bias: 0.2,
          resolution: 0.85,
          consistency: 0.75
        })

      assert cs.valid?
    end

    test "missing source_id ⇒ invalid" do
      cs = SourceProfile.changeset(%SourceProfile{}, %{})
      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :source_id)
    end

    test "empty source_id ⇒ invalid" do
      cs = SourceProfile.changeset(%SourceProfile{}, %{source_id: ""})
      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :source_id)
    end

    test "quality dimension above 1.0 ⇒ invalid" do
      cs = SourceProfile.changeset(%SourceProfile{}, %{source_id: "x", reliability: 1.5})
      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :reliability)
    end

    test "quality dimension below 0.0 ⇒ invalid" do
      cs = SourceProfile.changeset(%SourceProfile{}, %{source_id: "x", bias: -0.1})
      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :bias)
    end
  end

  describe "introspection" do
    test "__schema__ source + seven quality fields" do
      assert SourceProfile.__schema__(:source) == "re_source_profiles"
      fields = SourceProfile.__schema__(:fields)

      for q <- [:reliability, :freshness, :coverage, :independence, :bias, :resolution, :consistency] do
        assert q in fields
      end
    end
  end
end
