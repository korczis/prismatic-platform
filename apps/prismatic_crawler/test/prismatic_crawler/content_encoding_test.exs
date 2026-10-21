defmodule PrismaticCrawler.ContentEncodingTest do
  @moduledoc """
  Finch decodes nothing (GitLab #2095), so any content-encoding other than
  `identity` on a Finch response means the body is still compressed.
  `ensure_identity/1` names those codecs. The client paths that use it are
  tested in `http_client_test.exs` and `pipeline/fetch_test.exs`.
  """
  use ExUnit.Case, async: true

  alias PrismaticCrawler.ContentEncoding

  doctest ContentEncoding

  describe "ensure_identity/1" do
    test "no content-encoding and identity pass" do
      assert {:ok, _} = ContentEncoding.ensure_identity(%Finch.Response{status: 200, headers: []})

      assert {:ok, _} =
               ContentEncoding.ensure_identity(%Finch.Response{
                 status: 200,
                 headers: [{"Content-Encoding", "IDENTITY"}]
               })
    end

    test "every other codec is named, across repeated headers" do
      response = %Finch.Response{
        status: 200,
        headers: [{"content-encoding", "gzip"}, {"Content-Encoding", "identity, deflate"}]
      }

      assert ContentEncoding.ensure_identity(response) ==
               {:error, {:undecoded_content_encoding, ["gzip", "deflate"]}}
    end
  end
end
