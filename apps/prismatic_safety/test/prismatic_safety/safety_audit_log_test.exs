defmodule Prismatic.Safety.SafetyAuditLogTest do
  use ExUnit.Case, async: true

  alias Prismatic.Safety.SafetyAuditLog

  describe "module structure" do
    test "module is loaded" do
      assert Code.ensure_loaded?(SafetyAuditLog)
    end

    test "exports log function" do
      assert function_exported?(SafetyAuditLog, :log, 5)
    end
  end
end
