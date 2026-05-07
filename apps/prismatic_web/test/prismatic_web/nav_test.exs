defmodule PrismaticWeb.NavTest do
  @moduledoc """
  Unit tests for the cross-`live_session` navigation helper.

  Covers:

    * `session_for/1` — exact-path lookup, prefix lookup, query/fragment stripping
    * `same_session?/2` — `nil` source, unknown target, matching session
    * `external?/1`, `anchor?/1` — URL classification
    * `smart_link/1` — render output (anchor / external / navigate / href / patch)
  """

  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias PrismaticWeb.Nav

  describe "session_for/1" do
    test "resolves exact-path keys" do
      assert Nav.session_for("/") == :landing
      assert Nav.session_for("/decisions") == :landing
      assert Nav.session_for("/blog") == :platform_pages
      assert Nav.session_for("/glossary") == :platform_pages
      assert Nav.session_for("/cer") == :cer_public
      assert Nav.session_for("/investigate") == :public_tools
      assert Nav.session_for("/osint/demo") == :osint_public
    end

    test "falls back to prefix matching" do
      assert Nav.session_for("/hub/dd/cases") == :hub
      assert Nav.session_for("/hub/osint/tools") == :hub
      assert Nav.session_for("/blog/some-article") == :platform_pages
      assert Nav.session_for("/labs/visitor-intelligence/demo") == :landing
      assert Nav.session_for("/cer/results/abc") == :cer_public
    end

    test "strips query and fragment before lookup" do
      assert Nav.session_for("/blog?tag=osint") == :platform_pages
      assert Nav.session_for("/hub/dd#summary") == :hub
      assert Nav.session_for("/?campaign=x") == :landing
    end

    test "returns nil for unknown / non-LiveView paths" do
      assert Nav.session_for("/swaggerui") == nil
      assert Nav.session_for("/api/v1/health") == nil
      assert Nav.session_for("/wat") == nil
    end

    test "returns nil for non-strings" do
      assert Nav.session_for(nil) == nil
      assert Nav.session_for(:not_a_path) == nil
    end
  end

  describe "same_session?/2" do
    test "true when target matches source" do
      assert Nav.same_session?(:landing, "/decisions")
      assert Nav.same_session?(:hub, "/hub/dd/cases")
    end

    test "false when target is in a different session" do
      refute Nav.same_session?(:landing, "/blog")
      refute Nav.same_session?(:landing, "/hub/dd/cases")
      refute Nav.same_session?(:hub, "/cer")
    end

    test "false when source is nil" do
      refute Nav.same_session?(nil, "/decisions")
    end

    test "false when target is unknown" do
      refute Nav.same_session?(:landing, "/swaggerui")
    end
  end

  describe "external?/1" do
    test "detects http(s), mailto, tel, protocol-relative" do
      assert Nav.external?("https://github.com/foo")
      assert Nav.external?("http://example.com")
      assert Nav.external?("mailto:foo@bar.com")
      assert Nav.external?("tel:+420123456")
      assert Nav.external?("//cdn.example.com/x.js")
    end

    test "rejects internal paths and anchors" do
      refute Nav.external?("/blog")
      refute Nav.external?("#section")
      refute Nav.external?("blog")
    end
  end

  describe "anchor?/1" do
    test "true only for paths starting with #" do
      assert Nav.anchor?("#hero")
      refute Nav.anchor?("/blog")
      refute Nav.anchor?("https://x.com")
    end
  end

  describe "smart_link/1 rendering" do
    test "external URL renders <a href> regardless of from" do
      html =
        render_component(&Nav.smart_link/1, %{
          navigate: "https://github.com/korczis",
          from: :landing,
          inner_block: inner("GitHub")
        })

      assert html =~ ~s|<a href="https://github.com/korczis"|
      refute html =~ "data-phx-link"
    end

    test "in-page anchor renders <a href>" do
      html =
        render_component(&Nav.smart_link/1, %{
          navigate: "#system",
          from: :landing,
          inner_block: inner("Jump")
        })

      assert html =~ ~s|<a href="#system"|
    end

    test "same-session navigate renders LiveView <.link navigate>" do
      html =
        render_component(&Nav.smart_link/1, %{
          navigate: "/corporate-dd",
          from: :landing,
          inner_block: inner("Corporate DD")
        })

      assert html =~ ~s|data-phx-link="redirect"|
      assert html =~ ~s|href="/corporate-dd"|
    end

    test "cross-session navigate downgrades to <.link href> (no warning)" do
      html =
        render_component(&Nav.smart_link/1, %{
          navigate: "/blog",
          from: :landing,
          inner_block: inner("Blog")
        })

      assert html =~ ~s|href="/blog"|
      refute html =~ ~s|data-phx-link="redirect"|
    end

    test "explicit href is always rendered as href" do
      html =
        render_component(&Nav.smart_link/1, %{
          href: "/blog",
          from: :landing,
          inner_block: inner("Blog")
        })

      assert html =~ ~s|href="/blog"|
      refute html =~ ~s|data-phx-link="redirect"|
    end

    test "patch is rendered as <.link patch>" do
      html =
        render_component(&Nav.smart_link/1, %{
          patch: "/decisions?tab=signal",
          from: :landing,
          inner_block: inner("Tab")
        })

      assert html =~ ~s|data-phx-link="patch"|
    end

    test "raises when no target attr is set" do
      assert_raise ArgumentError, ~r/requires one of/, fn ->
        render_component(&Nav.smart_link/1, %{from: :landing, inner_block: inner("X")})
      end
    end
  end

  describe "path_sessions/0 + prefix_sessions/0 (introspection)" do
    test "expose the static map for tooling" do
      assert is_map(Nav.path_sessions())
      assert is_list(Nav.prefix_sessions())
      assert {"/hub/", :hub} in Nav.prefix_sessions()
      assert Map.fetch!(Nav.path_sessions(), "/") == :landing
    end
  end

  # --- helpers --------------------------------------------------------------

  defp inner(text) do
    [%{inner_block: fn _, _ -> text end, __slot__: :inner_block}]
  end
end
