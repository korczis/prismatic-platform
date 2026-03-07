defmodule PrismaticIsds.Soap.EnvelopeTest do
  use ExUnit.Case, async: true

  alias PrismaticIsds.Soap.Envelope

  describe "build/2" do
    test "wraps operation in SOAP envelope with ISDS namespace" do
      result = Envelope.build("DummyOperation", "")

      assert String.contains?(result, ~s(xmlns:soap="http://schemas.xmlsoap.org/soap/envelope/"))
      assert String.contains?(result, ~s(xmlns:isds="http://isds.czechpoint.cz/v20"))
      assert String.contains?(result, "<isds:DummyOperation>")
      assert String.contains?(result, "</isds:DummyOperation>")
      assert String.contains?(result, "<soap:Body>")
    end

    test "includes body XML inside operation element" do
      body = "<isds:dbID>abc1234</isds:dbID>"
      result = Envelope.build("CheckDataBox", body)

      assert String.contains?(result, "<isds:CheckDataBox><isds:dbID>abc1234</isds:dbID></isds:CheckDataBox>")
    end
  end

  describe "build_empty/1" do
    test "creates envelope with empty operation body" do
      result = Envelope.build_empty("DummyOperation")

      assert String.contains?(result, "<isds:DummyOperation></isds:DummyOperation>")
    end
  end

  describe "xml_escape/1" do
    test "escapes ampersand" do
      assert Envelope.xml_escape("a&b") == "a&amp;b"
    end

    test "escapes angle brackets" do
      assert Envelope.xml_escape("<test>") == "&lt;test&gt;"
    end

    test "escapes quotes" do
      assert Envelope.xml_escape(~s(a"b)) == "a&quot;b"
    end

    test "handles plain text unchanged" do
      assert Envelope.xml_escape("hello world") == "hello world"
    end
  end

  describe "element/2" do
    test "creates ISDS element with value" do
      assert Envelope.element("dbID", "abc1234") == "<isds:dbID>abc1234</isds:dbID>"
    end

    test "returns empty string for nil value" do
      assert Envelope.element("dbID", nil) == ""
    end

    test "escapes special characters in value" do
      assert Envelope.element("name", "A & B") == "<isds:name>A &amp; B</isds:name>"
    end

    test "converts integers to string" do
      assert Envelope.element("count", 42) == "<isds:count>42</isds:count>"
    end
  end
end
