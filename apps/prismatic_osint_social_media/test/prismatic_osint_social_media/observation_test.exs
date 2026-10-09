defmodule PrismaticOsintSocialMedia.ObservationTest do
  use ExUnit.Case, async: true
  alias PrismaticOsintSocialMedia.{Evidence, Observation}

  @attrs %{
    platform: "twitter",
    provider: "mock",
    acquisition_transport: :http,
    object_type: :post,
    canonical_url: "https://x.com/1",
    actor: %{username: "u"},
    content: "hello"
  }

  test "creates observation struct" do
    {:ok, obs} = Observation.new(@attrs)

    assert obs.platform == "twitter"
    assert obs.visibility == :public
  end

  test "defaults apply only to absent keys" do
    {:ok, obs} = Observation.new(Map.drop(@attrs, [:acquisition_transport, :object_type]))

    assert obs.acquisition_transport == :public_web
    assert obs.object_type == :post

    assert {:error, errors} = Observation.new(Map.put(@attrs, :object_type, nil))
    assert Enum.any?(errors, &(&1 =~ "object_type"))
  end

  test "string-keyed attributes and enum strings are accepted" do
    attrs =
      Map.new(@attrs, fn {k, v} -> {Atom.to_string(k), v} end)
      |> Map.merge(%{
        "object_type" => "profile",
        "visibility" => "authenticated",
        "acquisition_transport" => "cdp"
      })

    assert {:ok, obs} = Observation.new(attrs)
    assert obs.object_type == :profile
    assert obs.visibility == :authenticated
    assert obs.acquisition_transport == :cdp
  end

  describe "enums" do
    for {field, bad} <- [
          object_type: :tweet,
          object_type: "tweet",
          visibility: :secret,
          visibility: "secret",
          acquisition_transport: :carrier_pigeon,
          acquisition_transport: "carrier_pigeon"
        ] do
      test "#{field} #{inspect(bad)} is refused" do
        assert {:error, errors} =
                 Observation.new(Map.put(@attrs, unquote(field), unquote(bad)))

        assert Enum.any?(errors, &(&1 =~ Atom.to_string(unquote(field))))
      end
    end
  end

  describe "malformed values are errors, not crashes" do
    for {field, bad} <- [
          platform: %{a: 1},
          provider: {:x},
          canonical_url: %{},
          content: {:tuple},
          actor: {:tuple},
          object_type: %{},
          visibility: {:x},
          acquisition_transport: [:list],
          # explicit nil or garbage where a typed value is declared
          observed_at: nil,
          observed_at: "yesterday",
          published_at: "yesterday",
          metrics: nil,
          metrics: [views: 1],
          provenance: "x",
          external_id: "",
          conversation_id: 42,
          parent_id: %{}
        ] do
      test "#{field} #{inspect(bad)}" do
        assert {:error, errors} =
                 Observation.new(Map.put(@attrs, unquote(field), unquote(Macro.escape(bad))))

        assert Enum.any?(errors, &(&1 =~ Atom.to_string(unquote(field))))
      end
    end

    test "absent optional keys still take their defaults" do
      {:ok, obs} = Observation.new(@attrs)
      assert %DateTime{} = obs.observed_at
      assert obs.metrics == %{} and obs.provenance == %{}
      assert obs.published_at == nil and obs.external_id == nil
    end

    test "non-map attributes" do
      assert {:error, [_]} = Observation.new(platform: "x")
    end
  end

  describe "evidence" do
    test "an evidence map is built and verified" do
      assert {:ok, obs} =
               Observation.new(
                 Map.put(@attrs, :evidence, %{canonical_url: "https://x.com/1", raw_content: "r"})
               )

      assert %Evidence{} = obs.evidence
      assert :ok = Evidence.verify_chain(obs.evidence)
    end

    test "an evidence map that cannot be built is an error" do
      assert {:error, errors} =
               Observation.new(Map.put(@attrs, :evidence, %{canonical_url: "https://x.com/1"}))

      assert Enum.any?(errors, &(&1 =~ "raw_content"))
    end

    test "a non-map evidence value is an error, not silently dropped" do
      assert {:error, errors} = Observation.new(Map.put(@attrs, :evidence, "sha"))
      assert Enum.any?(errors, &(&1 =~ "evidence"))
    end
  end
end
