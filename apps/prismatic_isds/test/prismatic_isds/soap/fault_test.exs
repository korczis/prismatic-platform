defmodule PrismaticIsds.Soap.FaultTest do
  use ExUnit.Case, async: true

  alias PrismaticIsds.Soap.Fault

  test "fault struct has expected fields" do
    fault = %Fault{
      fault_code: "soap:Server",
      fault_string: "Internal error",
      detail: "Something went wrong"
    }

    assert fault.fault_code == "soap:Server"
    assert fault.fault_string == "Internal error"
    assert fault.detail == "Something went wrong"
  end
end
