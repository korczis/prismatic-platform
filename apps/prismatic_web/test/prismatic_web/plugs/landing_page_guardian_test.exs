defmodule PrismaticWeb.Plugs.LandingPageGuardianTest do
  use PrismaticWeb.ConnCase, async: true

  alias PrismaticWeb.Plugs.LandingPageGuardian

  describe "guardian protection" do
    test "allows non-protected routes", %{conn: conn} do
      opts = LandingPageGuardian.init(protected_routes: ["/", "/home"])

      conn =
        conn
        |> Map.put(:request_path, "/some-other-route")
        |> LandingPageGuardian.call(opts)

      refute conn.halted
      assert conn.status == nil
    end

    test "validates protected route controllers", %{conn: conn} do
      opts =
        LandingPageGuardian.init(
          protected_routes: ["/"],
          level: :moderate,
          enabled: true
        )

      conn =
        conn
        |> Map.put(:request_path, "/")
        |> Map.put(:private, %{phoenix_controller: PrismaticWeb.HawkeyeLandingController})
        |> LandingPageGuardian.call(opts)

      refute conn.halted
    end

    test "detects wrong controller in strict mode", %{conn: conn} do
      opts =
        LandingPageGuardian.init(
          protected_routes: ["/"],
          level: :strict,
          enabled: true,
          # Force enable in test
          force_enabled: true
        )

      conn =
        conn
        |> Map.put(:request_path, "/")
        |> Map.put(:private, %{phoenix_controller: SomeOtherController})
        |> LandingPageGuardian.call(opts)

      assert conn.halted
      assert conn.status == 503
      assert conn.resp_body =~ "Landing Page Guardian Active"
    end

    test "allows violations in moderate mode with warning", %{conn: conn} do
      opts =
        LandingPageGuardian.init(
          protected_routes: ["/"],
          level: :moderate,
          enabled: true
        )

      conn =
        conn
        |> Map.put(:request_path, "/")
        |> Map.put(:private, %{phoenix_controller: SomeOtherController})
        |> LandingPageGuardian.call(opts)

      refute conn.halted
    end

    test "disabled guardian allows everything", %{conn: conn} do
      opts =
        LandingPageGuardian.init(
          protected_routes: ["/"],
          level: :strict,
          enabled: false
        )

      conn =
        conn
        |> Map.put(:request_path, "/")
        |> Map.put(:private, %{phoenix_controller: SomeOtherController})
        |> LandingPageGuardian.call(opts)

      refute conn.halted
    end
  end

  describe "checksum validation" do
    test "validates template file exists when enabled", %{conn: conn} do
      opts =
        LandingPageGuardian.init(
          protected_routes: ["/"],
          checksum_validation: true,
          level: :moderate,
          enabled: true
        )

      conn =
        conn
        |> Map.put(:request_path, "/")
        |> Map.put(:private, %{phoenix_controller: PrismaticWeb.HawkeyeLandingController})
        |> LandingPageGuardian.call(opts)

      # Should pass if template exists
      refute conn.halted
    end

    test "skips checksum when disabled", %{conn: conn} do
      opts =
        LandingPageGuardian.init(
          protected_routes: ["/"],
          checksum_validation: false,
          level: :strict,
          enabled: true
        )

      conn =
        conn
        |> Map.put(:request_path, "/")
        |> Map.put(:private, %{phoenix_controller: PrismaticWeb.HawkeyeLandingController})
        |> LandingPageGuardian.call(opts)

      refute conn.halted
    end
  end

  describe "error page rendering" do
    test "renders user-friendly error for multiple servers", %{conn: conn} do
      opts =
        LandingPageGuardian.init(
          protected_routes: ["/"],
          level: :strict,
          enabled: true,
          # Force enable in test
          force_enabled: true
        )

      # Mock a wrong controller scenario
      conn =
        conn
        |> Map.put(:request_path, "/")
        |> Map.put(:private, %{phoenix_controller: WrongController})
        |> LandingPageGuardian.call(opts)

      assert conn.status == 503
      assert conn.resp_body =~ "Landing Page Guardian Active"
      assert conn.resp_body =~ "Wrong controller"
    end
  end
end
