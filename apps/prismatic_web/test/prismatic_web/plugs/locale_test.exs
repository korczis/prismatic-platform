defmodule PrismaticWeb.Plugs.LocaleTest do
  @moduledoc false
  use PrismaticWeb.ConnCase, async: true

  alias PrismaticWeb.Plugs.Locale, as: LocalePlug

  describe "call/2" do
    test "sets default locale when no preference exists", %{conn: conn} do
      conn =
        conn
        |> init_test_session(%{})
        |> LocalePlug.call([])

      assert conn.assigns.locale == "en"
      assert get_session(conn, "locale") == "en"
    end

    test "restores locale from session", %{conn: conn} do
      conn =
        conn
        |> init_test_session(%{"locale" => "cs"})
        |> LocalePlug.call([])

      assert conn.assigns.locale == "cs"
      assert get_session(conn, "locale") == "cs"
    end

    test "prefers locale param over session", %{conn: conn} do
      conn =
        conn
        |> init_test_session(%{"locale" => "en"})
        |> Map.put(:params, %{"locale" => "cs"})
        |> LocalePlug.call([])

      assert conn.assigns.locale == "cs"
      assert get_session(conn, "locale") == "cs"
    end

    test "rejects invalid locale and falls back to default", %{conn: conn} do
      conn =
        conn
        |> init_test_session(%{"locale" => "invalid"})
        |> LocalePlug.call([])

      assert conn.assigns.locale == "en"
    end

    test "parses Accept-Language header as fallback", %{conn: conn} do
      conn =
        conn
        |> init_test_session(%{})
        |> put_req_header("accept-language", "cs-CZ,cs;q=0.9,en;q=0.8")
        |> LocalePlug.call([])

      assert conn.assigns.locale == "cs"
    end

    test "sets Gettext locale for current process", %{conn: conn} do
      conn
      |> init_test_session(%{"locale" => "cs"})
      |> LocalePlug.call([])

      assert Gettext.get_locale(PrismaticWeb.Gettext) == "cs"
    end
  end
end
