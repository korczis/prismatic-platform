defmodule PrismaticDd.Schemas.ReconciliationReportRecordTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Schemas.ReconciliationReportRecord

  describe "module structure" do
    test "module is loaded" do
      assert Code.ensure_loaded?(ReconciliationReportRecord)
    end

    test "uses Ecto.Schema" do
      assert function_exported?(ReconciliationReportRecord, :__schema__, 1)
    end

    test "has expected schema fields" do
      fields = ReconciliationReportRecord.__schema__(:fields)
      assert :id in fields
    end
  end
end
