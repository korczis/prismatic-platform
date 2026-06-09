defmodule PrismaticClaude.SessionContext.MetadataTest do
  @moduledoc """
  Tests for the `PrismaticClaude.SessionContext.Metadata` embedded schema
  placeholder. Asserts the referenced fields are present so query code that
  builds `from(s in Metadata)` resolves against a real `__schema__/1`.
  """
  use ExUnit.Case, async: true

  alias PrismaticClaude.SessionContext.Metadata

  test "exposes the referenced schema fields" do
    fields = Metadata.__schema__(:fields)

    for f <- [:agent, :status, :tags, :files_modified, :files_created, :created_at] do
      assert f in fields, "expected #{inspect(f)} in Metadata schema fields"
    end
  end

  test "builds a struct with array defaults" do
    meta = %Metadata{}
    assert meta.tags == []
    assert meta.files_modified == []
    assert meta.files_created == []
  end
end
