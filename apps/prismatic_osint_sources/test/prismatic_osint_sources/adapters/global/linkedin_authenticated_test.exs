defmodule PrismaticOsintSources.Adapters.Global.LinkedInAuthenticatedTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.LinkedInAuthenticated

  describe "tool registration" do
    test "exposes correct slug, category, and api_style" do
      config = LinkedInAuthenticated.get_tool_config()

      assert config.slug == "global-linkedin-authenticated"
      assert config.category == :global
      assert config.api_style == :provider
      assert config.requires_auth == true
      assert config.auth_env_var == "LINKEDIN_STORAGE_STATE_PATH"
    end

    test "declares profile_url input field as required url" do
      config = LinkedInAuthenticated.get_tool_config()
      [field] = config.input_fields

      assert field.name == :profile_url
      assert field.type == :url
      assert field.required == true
    end

    test "advertises authenticated + playwright tags" do
      tags = LinkedInAuthenticated.get_tool_config().tags
      assert "authenticated" in tags
      assert "playwright" in tags
      assert "linkedin" in tags
    end
  end

  describe "name/0" do
    test "returns canonical provider atom" do
      assert LinkedInAuthenticated.name() == :linkedin_authenticated
    end
  end

  describe "normalize_subject/1" do
    test "accepts canonical https URL" do
      assert {:ok, "https://www.linkedin.com/in/korczis/"} =
               LinkedInAuthenticated.normalize_subject("https://www.linkedin.com/in/korczis/")
    end

    test "accepts country-prefixed host (cz.linkedin.com)" do
      assert {:ok, "https://www.linkedin.com/in/korczis/"} =
               LinkedInAuthenticated.normalize_subject("https://cz.linkedin.com/in/korczis/")
    end

    test "strips trailing query parameters" do
      assert {:ok, "https://www.linkedin.com/in/korczis/"} =
               LinkedInAuthenticated.normalize_subject(
                 "https://www.linkedin.com/in/korczis/?trk=public_profile_browsemap"
               )
    end

    test "expands bare slug into full URL" do
      assert {:ok, "https://www.linkedin.com/in/korczis/"} =
               LinkedInAuthenticated.normalize_subject("korczis")
    end

    test "accepts profile_url map (atom and string keys)" do
      assert {:ok, "https://www.linkedin.com/in/korczis/"} =
               LinkedInAuthenticated.normalize_subject(%{
                 profile_url: "https://www.linkedin.com/in/korczis/"
               })

      assert {:ok, "https://www.linkedin.com/in/korczis/"} =
               LinkedInAuthenticated.normalize_subject(%{
                 "profile_url" => "https://www.linkedin.com/in/korczis/"
               })
    end

    test "accepts slug map" do
      assert {:ok, "https://www.linkedin.com/in/jane-doe/"} =
               LinkedInAuthenticated.normalize_subject(%{slug: "jane-doe"})
    end

    test "rejects non-LinkedIn URLs" do
      assert {:error, {:invalid_subject, _}} =
               LinkedInAuthenticated.normalize_subject("https://twitter.com/jack")
    end

    test "rejects whitespace-only string" do
      assert {:error, {:invalid_subject, _}} = LinkedInAuthenticated.normalize_subject("  ")
    end

    test "rejects unsupported subject types" do
      assert {:error, {:invalid_subject, _}} = LinkedInAuthenticated.normalize_subject(:atom)
      assert {:error, {:invalid_subject, _}} = LinkedInAuthenticated.normalize_subject(123)
    end
  end

  describe "init/1" do
    test "fails with :missing_storage_state when path does not exist" do
      missing =
        Path.join(System.tmp_dir!(), "definitely-not-here-#{:rand.uniform(1_000_000)}.json")

      refute File.exists?(missing)

      assert {:error, {:missing_storage_state, ^missing}} =
               LinkedInAuthenticated.init(storage_state_path: missing)
    end

    test "succeeds when storage state file exists" do
      tmp = Path.join(System.tmp_dir!(), "li-state-#{:rand.uniform(1_000_000)}.json")
      File.write!(tmp, ~s|{"cookies":[],"origins":[]}|)

      try do
        assert {:ok, state} = LinkedInAuthenticated.init(storage_state_path: tmp)
        assert state.storage_state_path == tmp
        assert state.headless == true
        assert is_integer(state.page_settle_ms)
        assert state.rate_limit_key == "linkedin_authenticated"
      after
        File.rm(tmp)
      end
    end

    test "honors :headless override" do
      tmp = Path.join(System.tmp_dir!(), "li-state-#{:rand.uniform(1_000_000)}.json")
      File.write!(tmp, "{}")

      try do
        assert {:ok, state} =
                 LinkedInAuthenticated.init(storage_state_path: tmp, headless: false)

        assert state.headless == false
      after
        File.rm(tmp)
      end
    end
  end
end
