defmodule PrismaticDd.Schemas.DecisionEnvelopeRecordTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Schemas.DecisionEnvelopeRecord

  describe "module structure" do
    test "module is loaded" do
      assert Code.ensure_loaded?(DecisionEnvelopeRecord)
    end

    test "uses Ecto.Schema" do
      assert function_exported?(DecisionEnvelopeRecord, :__schema__, 1)
    end

    test "has expected schema fields" do
      fields = DecisionEnvelopeRecord.__schema__(:fields)
      assert :id in fields
    end
  end
end
