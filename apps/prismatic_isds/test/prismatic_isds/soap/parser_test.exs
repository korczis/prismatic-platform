defmodule PrismaticIsds.Soap.ParserTest do
  use ExUnit.Case, async: true

  alias PrismaticIsds.Soap.{Fault, Parser}
  alias PrismaticIsds.Test.SoapFixtures

  describe "parse_response/1" do
    test "parses valid SOAP response" do
      xml = SoapFixtures.success_envelope("DummyOperation", "")
      assert {:ok, _doc} = Parser.parse_response(xml)
    end

    test "returns SOAP fault error" do
      xml = SoapFixtures.soap_fault("soap:Server", "Internal error")
      assert {:error, {:soap_fault, %Fault{fault_code: "soap:Server"}}} = Parser.parse_response(xml)
    end

    test "returns error on invalid XML" do
      assert {:error, {:xml_parse_error, _}} = Parser.parse_response("not xml at all")
    end
  end

  describe "extract_status/1" do
    test "extracts ISDS status code and message" do
      xml = SoapFixtures.success_envelope("Test", "")
      {:ok, doc} = Parser.parse_response(xml)

      {code, message} = Parser.extract_status(doc)

      assert code == "0000"
      assert message == "OK"
    end

    test "extracts error status" do
      xml = SoapFixtures.error_envelope("Test", "0001", "Unauthorized")
      {:ok, doc} = Parser.parse_response(xml)

      {code, message} = Parser.extract_status(doc)

      assert code == "0001"
      assert message == "Unauthorized"
    end
  end

  describe "success?/1" do
    test "0000 is success" do
      assert Parser.success?("0000")
    end

    test "0003 is success (partial)" do
      assert Parser.success?("0003")
    end

    test "0001 is not success" do
      refute Parser.success?("0001")
    end

    test "empty string is not success" do
      refute Parser.success?("")
    end
  end
end
