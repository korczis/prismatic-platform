defmodule PrismaticOsintSocialMedia.TargetRegistryTest do
  # Changes the :lab_fixture_domains application env.
  use ExUnit.Case, async: false
  alias PrismaticOsintSocialMedia.TargetRegistry

  test "resolves and classifies targets" do
    assert {:ok, %{class: :social_profile, identifier: "alice"}} =
             TargetRegistry.resolve("https://www.linkedin.com/in/alice/")

    assert {:ok, %{class: :lab_fixture}} =
             TargetRegistry.resolve("https://lab.internal.security/1")

    assert {:ok, %{class: :lab_fixture}} = TargetRegistry.resolve("lab.internal.security")
    assert {:ok, %{class: :pentest_target}} = TargetRegistry.resolve("10.0.0.0/8")
    assert {:ok, %{class: :public_source}} = TargetRegistry.resolve("https://example.com/a")
    assert {:ok, %{class: :unresolved}} = TargetRegistry.resolve("just words")
    assert {:error, :empty_target} = TargetRegistry.resolve("  ")
    assert {:error, :invalid_target_type} = TargetRegistry.resolve(42)
  end

  describe "classification cannot be spoofed by substrings" do
    test "an .internal marker outside the host is not a lab fixture" do
      assert {:ok, %{class: :public_source, host: "evil.com"}} =
               TargetRegistry.resolve("https://evil.com/?x=.internal")

      assert {:ok, %{class: :public_source}} =
               TargetRegistry.resolve("https://evil.com/lab.internal.security/x")

      assert {:ok, %{class: :public_source}} =
               TargetRegistry.resolve("https://lab.internal.security.evil.com/")

      assert {:ok, %{class: :public_source}} =
               TargetRegistry.resolve("https://notinternal/")
    end

    test "userinfo cannot borrow a trusted host" do
      assert {:ok, %{class: :unresolved}} =
               TargetRegistry.resolve("https://lab.internal.security@evil.com/")
    end

    test "a LinkedIn slug is exactly one segment after /in/" do
      assert {:ok, %{class: :public_source}} =
               TargetRegistry.resolve("https://www.linkedin.com/in/a/in/b")

      assert {:ok, %{class: :public_source}} =
               TargetRegistry.resolve("https://www.linkedin.com/in/")

      assert {:ok, %{class: :social_profile, identifier: "a", canonical: canonical}} =
               TargetRegistry.resolve("https://linkedin.com/in/a")

      assert canonical == "https://www.linkedin.com/in/a/"
    end

    test "a /in/ path on another host is not a LinkedIn profile" do
      assert {:ok, %{class: :public_source, host: "evil.com"}} =
               TargetRegistry.resolve("https://evil.com/in/alice/?https://www.linkedin.com/in/x")

      assert {:ok, %{class: :public_source}} =
               TargetRegistry.resolve("https://www.linkedin.com.evil.com/in/alice/")
    end
  end

  test "an IPv4 target must be in range to be a pentest target" do
    for ok <- ["0.0.0.0", "255.255.255.255", "10.0.0.0/0", "10.0.0.0/32"] do
      assert {:ok, %{class: :pentest_target}} = TargetRegistry.resolve(ok), ok
    end

    for bad <- ["256.0.0.1", "999.999.999.999", "10.0.0.0/33", "10.0.0.0/99"] do
      assert {:ok, %{class: :unresolved}} = TargetRegistry.resolve(bad), bad
    end
  end

  describe "lab fixtures are an explicit allow-list" do
    setup do
      original = Application.fetch_env(:prismatic_osint_social_media, :lab_fixture_domains)

      on_exit(fn ->
        case original do
          {:ok, v} -> Application.put_env(:prismatic_osint_social_media, :lab_fixture_domains, v)
          :error -> Application.delete_env(:prismatic_osint_social_media, :lab_fixture_domains)
        end
      end)
    end

    test "a name under .internal earns no trust" do
      for target <- ["evil.internal", "corp.internal", "https://evil.internal/x", "internal"] do
        assert {:ok, %{class: :unresolved}} = TargetRegistry.resolve(target), target
      end
    end

    test "configured domains match exactly or on a dot boundary, after normalization" do
      for target <- [
            "lab.internal.security.",
            "LAB.Internal.Security",
            "https://lab.internal.security./x",
            "https://api.lab.internal.security/x"
          ] do
        assert {:ok, %{class: :lab_fixture}} = TargetRegistry.resolve(target), target
      end

      for target <- [
            "xlab.internal.security",
            "https://xlab.internal.security/",
            "evil.internal."
          ] do
        refute match?({:ok, %{class: :lab_fixture}}, TargetRegistry.resolve(target)), target
      end
    end

    test "the allow-list comes from :lab_fixture_domains" do
      Application.put_env(:prismatic_osint_social_media, :lab_fixture_domains, ["Corp.Internal."])
      assert {:ok, %{class: :lab_fixture}} = TargetRegistry.resolve("https://app.corp.internal/")
      assert {:ok, %{class: :unresolved}} = TargetRegistry.resolve("lab.internal.security")

      for bad <- [[], "corp.internal", [42], [""], nil] do
        Application.put_env(:prismatic_osint_social_media, :lab_fixture_domains, bad)
        assert TargetRegistry.lab_fixture_domains() == [], inspect(bad)
        assert {:ok, %{class: :unresolved}} = TargetRegistry.resolve("lab.internal.security")
      end
    end

    test "IPv6 hosts are unresolved" do
      for target <- ["https://[::1]/", "http://[2001:db8::1]:8080/x", "::1", "2001:db8::1"] do
        assert {:ok, %{class: :unresolved}} = TargetRegistry.resolve(target), target
      end
    end
  end

  test "IPv4 is strict dotted decimal: no leading zeros, fully anchored" do
    for bad <- ["010.0.0.1", "1.02.3.4", "10.0.0.0/08", "10.0.0.1 x", "1.2.3", "1.2.3.4.5"] do
      refute match?({:ok, %{class: :pentest_target}}, TargetRegistry.resolve(bad)), inspect(bad)
    end

    assert {:ok, %{class: :pentest_target}} = TargetRegistry.resolve("10.0.0.0/0")
  end
end
