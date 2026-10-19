defmodule PrismaticOsintSources.Http.ContentEncodingTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Http.ContentEncoding

  @moduletag :unit

  doctest ContentEncoding

  defp response_with(encodings) do
    Enum.reduce(encodings, Req.Response.new(status: 200, body: "body"), fn value, acc ->
      Req.Response.put_header(acc, "content-encoding", value)
    end)
  end

  describe "ensure_decoded/1 (#2095)" do
    test "a response without content-encoding is decoded" do
      response = response_with([])
      assert {:ok, ^response} = ContentEncoding.ensure_decoded(response)
    end

    test "an identity content-encoding is decoded, whatever its case" do
      assert {:ok, _} = ContentEncoding.ensure_decoded(response_with(["Identity"]))
    end

    test "a codec Req left in the header is an error naming the codec" do
      assert {:error, {:undecoded_content_encoding, ["x-unsupported"]}} =
               ContentEncoding.ensure_decoded(response_with(["x-unsupported"]))
    end

    test "a gzip header that survived means Req never decompressed the body" do
      # The request was sent without `compressed: true`, so Req left gzip bytes.
      assert {:error, {:undecoded_content_encoding, ["gzip"]}} =
               ContentEncoding.ensure_decoded(response_with(["gzip"]))
    end

    test "a comma-separated list is split, normalised and stripped of identity" do
      assert ContentEncoding.undecoded_codecs(response_with(["identity, BR ,x-unsupported"])) ==
               ["br", "x-unsupported"]
    end
  end
end
