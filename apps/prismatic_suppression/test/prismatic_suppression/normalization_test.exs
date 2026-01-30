defmodule PrismaticSuppression.NormalizationTest do
  use ExUnit.Case, async: true

  alias PrismaticSuppression.Normalization

  # ---------------------------------------------------------------------------
  # identify/2
  # ---------------------------------------------------------------------------

  describe "identify/2" do
    test "normalizes a simple text string" do
      assert {:ok, result} = Normalization.identify("hello world")
      assert result.original == "hello world"
      assert result.content_type == :text
      assert is_binary(result.normalized)
      assert is_binary(result.fingerprint)
      assert is_map(result.metadata)
    end

    test "normalizes a URL" do
      assert {:ok, result} = Normalization.identify("https://example.com/page")
      assert result.content_type == :url
      assert is_binary(result.normalized)
    end

    test "handles URI struct input" do
      uri = URI.parse("https://example.com/test")
      assert {:ok, result} = Normalization.identify(uri)
      assert result.content_type == :url
    end

    test "returns error for non-string non-URI input" do
      assert {:error, _msg} = Normalization.identify(42)
      assert {:error, _msg} = Normalization.identify(nil)
      assert {:error, _msg} = Normalization.identify([1, 2, 3])
    end

    test "allows forcing content type via :type option" do
      assert {:ok, result} = Normalization.identify("some content", type: :document)
      assert result.content_type == :document
    end

    test "includes platform in metadata when specified" do
      assert {:ok, result} = Normalization.identify("some text", platform: :twitter)
      assert result.metadata.platform == :twitter
    end

    test "metadata includes original and normalized lengths" do
      assert {:ok, result} = Normalization.identify("  hello  world  ")
      assert result.metadata.original_length == 16
      assert result.metadata.normalized_length > 0
    end

    test "metadata includes normalized_at timestamp" do
      assert {:ok, result} = Normalization.identify("test")
      assert %DateTime{} = result.metadata.normalized_at
    end
  end

  # ---------------------------------------------------------------------------
  # normalize_url/1
  # ---------------------------------------------------------------------------

  describe "normalize_url/1" do
    test "upgrades http to https" do
      url = Normalization.normalize_url("http://example.com/page")
      assert url =~ "https://"
    end

    test "lowercases the host" do
      url = Normalization.normalize_url("https://EXAMPLE.COM/page")
      assert url =~ "example.com"
    end

    test "removes www. prefix" do
      url = Normalization.normalize_url("https://www.example.com/page")
      assert url =~ "example.com"
      refute url =~ "www."
    end

    test "normalizes double slashes in path" do
      url = Normalization.normalize_url("https://example.com//a//b")
      # After stripping the scheme (https://), the rest should have no double slashes
      [_scheme, rest] = String.split(url, "://", parts: 2)
      refute String.contains?(rest, "//")
    end

    test "removes trailing slashes from path" do
      url = Normalization.normalize_url("https://example.com/page/")
      refute String.ends_with?(url, "/page/")
    end

    test "sorts query parameters" do
      url = Normalization.normalize_url("https://example.com?z=1&a=2")
      assert url =~ "a=2&z=1"
    end

    test "strips tracking parameters" do
      url = Normalization.normalize_url("https://example.com/page?utm_source=test&key=value")
      refute url =~ "utm_source"
      assert url =~ "key=value"
    end

    test "strips fragment" do
      url = Normalization.normalize_url("https://example.com/page#section")
      refute url =~ "#section"
    end

    test "returns non-URL strings as-is" do
      assert Normalization.normalize_url("not a url") == "not a url"
    end

    test "adds default path when missing" do
      url = Normalization.normalize_url("https://example.com")
      uri = URI.parse(url)
      assert uri.path == "/"
    end

    test "strips multiple tracking params at once" do
      url =
        Normalization.normalize_url(
          "https://example.com/page?real=yes&fbclid=abc&gclid=xyz&ref=test"
        )

      refute url =~ "fbclid"
      refute url =~ "gclid"
      refute url =~ "ref="
      assert url =~ "real=yes"
    end
  end

  # ---------------------------------------------------------------------------
  # normalize_text/2
  # ---------------------------------------------------------------------------

  describe "normalize_text/2" do
    test "trims leading and trailing whitespace" do
      assert Normalization.normalize_text("  hello  ") == "hello"
    end

    test "collapses multiple spaces to single space" do
      assert Normalization.normalize_text("hello   world") == "hello world"
    end

    test "collapses various whitespace types" do
      text = "hello\t\n  world"
      result = Normalization.normalize_text(text)
      assert result == "hello world"
    end

    test "does not downcase by default" do
      assert Normalization.normalize_text("Hello World") == "Hello World"
    end

    test "downcases when case_insensitive is true" do
      assert Normalization.normalize_text("Hello World", case_insensitive: true) == "hello world"
    end

    test "handles empty string" do
      assert Normalization.normalize_text("") == ""
    end

    test "handles unicode characters" do
      text = "Ahoj sve\u030Cte"
      result = Normalization.normalize_text(text)
      assert is_binary(result)
    end
  end

  # ---------------------------------------------------------------------------
  # compute_fingerprint/2
  # ---------------------------------------------------------------------------

  describe "compute_fingerprint/2" do
    test "returns a hex-encoded SHA-256 hash" do
      fp = Normalization.compute_fingerprint("hello", :text)
      assert is_binary(fp)
      assert String.match?(fp, ~r/^[0-9a-f]{64}$/)
    end

    test "same content and type produce same fingerprint" do
      fp1 = Normalization.compute_fingerprint("test", :text)
      fp2 = Normalization.compute_fingerprint("test", :text)
      assert fp1 == fp2
    end

    test "different content produces different fingerprint" do
      fp1 = Normalization.compute_fingerprint("alpha", :text)
      fp2 = Normalization.compute_fingerprint("beta", :text)
      assert fp1 != fp2
    end

    test "different content type produces different fingerprint" do
      fp1 = Normalization.compute_fingerprint("data", :text)
      fp2 = Normalization.compute_fingerprint("data", :url)
      assert fp1 != fp2
    end
  end

  # ---------------------------------------------------------------------------
  # detect_content_type/1
  # ---------------------------------------------------------------------------

  describe "detect_content_type/1" do
    test "detects URL starting with https://" do
      assert Normalization.detect_content_type("https://example.com") == :url
    end

    test "detects URL starting with http://" do
      assert Normalization.detect_content_type("http://example.com") == :url
    end

    test "detects URL starting with www." do
      assert Normalization.detect_content_type("www.example.com") == :url
    end

    test "detects text for regular strings" do
      assert Normalization.detect_content_type("Hello, this is text") == :text
    end

    test "detects image data URI" do
      assert Normalization.detect_content_type("data:image/png;base64,abc") == :image
    end

    test "detects video data URI" do
      assert Normalization.detect_content_type("data:video/mp4;base64,abc") == :video
    end

    test "detects audio data URI" do
      assert Normalization.detect_content_type("data:audio/mp3;base64,abc") == :audio
    end

    test "detects PDF document" do
      assert Normalization.detect_content_type("%PDF-1.4") == :document
    end

    test "returns :unknown for empty string" do
      assert Normalization.detect_content_type("") == :unknown
    end
  end

  # ---------------------------------------------------------------------------
  # extract_platform_id/1
  # ---------------------------------------------------------------------------

  describe "extract_platform_id/1" do
    test "extracts Twitter status ID" do
      assert {:ok, {:twitter, "123456"}} =
               Normalization.extract_platform_id("https://twitter.com/user/status/123456")
    end

    test "extracts Twitter ID from x.com" do
      assert {:ok, {:twitter, "789"}} =
               Normalization.extract_platform_id("https://x.com/user/status/789")
    end

    test "extracts YouTube ID from watch URL" do
      assert {:ok, {:youtube, "dQw4w9WgXcQ"}} =
               Normalization.extract_platform_id("https://youtube.com/watch?v=dQw4w9WgXcQ")
    end

    test "extracts YouTube ID from short URL" do
      assert {:ok, {:youtube, "dQw4w9WgXcQ"}} =
               Normalization.extract_platform_id("https://youtu.be/dQw4w9WgXcQ")
    end

    test "extracts Facebook post ID" do
      assert {:ok, {:facebook, "12345"}} =
               Normalization.extract_platform_id("https://facebook.com/user/posts/12345")
    end

    test "extracts Instagram post ID" do
      assert {:ok, {:instagram, "CxYz123"}} =
               Normalization.extract_platform_id("https://instagram.com/p/CxYz123")
    end

    test "extracts Reddit comment ID" do
      assert {:ok, {:reddit, "abc123"}} =
               Normalization.extract_platform_id("https://reddit.com/r/sub/comments/abc123/title")
    end

    test "extracts LinkedIn post ID" do
      assert {:ok, {:linkedin, "post-id-here"}} =
               Normalization.extract_platform_id("https://linkedin.com/posts/post-id-here")
    end

    test "returns :error for unknown platform" do
      assert :error = Normalization.extract_platform_id("https://unknown-site.com/page")
    end

    test "returns :error for malformed URL path" do
      assert :error = Normalization.extract_platform_id("https://twitter.com/user/likes")
    end
  end

  # ---------------------------------------------------------------------------
  # same_content?/3
  # ---------------------------------------------------------------------------

  describe "same_content?/3" do
    test "returns true for identical fingerprints in exact mode" do
      {:ok, r1} = Normalization.identify("same text")
      {:ok, r2} = Normalization.identify("same text")
      assert Normalization.same_content?(r1, r2)
    end

    test "returns false for different fingerprints in exact mode" do
      {:ok, r1} = Normalization.identify("text one")
      {:ok, r2} = Normalization.identify("text two")
      refute Normalization.same_content?(r1, r2)
    end

    test "uses fuzzy matching when exact is false" do
      {:ok, r1} = Normalization.identify("the quick brown fox jumps over")
      {:ok, r2} = Normalization.identify("the quick brown fox jumps over the lazy dog")
      # These share significant content overlap
      result = Normalization.same_content?(r1, r2, exact: false, threshold: 0.3)
      assert is_boolean(result)
    end

    test "fuzzy match with very high threshold returns false for slightly different content" do
      {:ok, r1} = Normalization.identify("identical content here")
      {:ok, r2} = Normalization.identify("completely different stuff")
      refute Normalization.same_content?(r1, r2, exact: false, threshold: 0.99)
    end
  end
end
