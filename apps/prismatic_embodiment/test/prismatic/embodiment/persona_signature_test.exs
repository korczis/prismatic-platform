defmodule PrismaticEmbodiment.PersonaSignatureTest do
  use ExUnit.Case

  alias PrismaticEmbodiment.PersonaSignature

  describe "changeset/2" do
    test "accepts valid persona with all tonal dimensions" do
      attrs = %{
        "formality" => 0.6,
        "warmth" => 0.7,
        "directness" => 0.8,
        "certainty_style" => 0.65,
        "version" => "0.1.0"
      }

      changeset = PersonaSignature.changeset(%PersonaSignature{}, attrs)
      assert changeset.valid?
    end

    test "rejects formality > 1.0" do
      attrs = %{
        "formality" => 1.5,
        "warmth" => 0.7,
        "directness" => 0.8,
        "certainty_style" => 0.65,
        "version" => "0.1.0"
      }

      changeset = PersonaSignature.changeset(%PersonaSignature{}, attrs)
      refute changeset.valid?
      assert "must be less than or equal to 1.0" in errors_on(changeset, :formality)
    end

    test "rejects certainty_style < 0.0" do
      attrs = %{
        "formality" => 0.6,
        "warmth" => 0.7,
        "directness" => 0.8,
        "certainty_style" => -0.1,
        "version" => "0.1.0"
      }

      changeset = PersonaSignature.changeset(%PersonaSignature{}, attrs)
      refute changeset.valid?
      assert "must be greater than or equal to 0.0" in errors_on(changeset, :certainty_style)
    end

    test "rejects invalid semver" do
      attrs = %{
        "formality" => 0.6,
        "warmth" => 0.7,
        "directness" => 0.8,
        "certainty_style" => 0.65,
        "version" => "not-a-version"
      }

      changeset = PersonaSignature.changeset(%PersonaSignature{}, attrs)
      refute changeset.valid?
    end

    test "requires version field" do
      attrs = %{
        "formality" => 0.6,
        "warmth" => 0.7,
        "directness" => 0.8,
        "certainty_style" => 0.65
      }

      changeset = PersonaSignature.changeset(%PersonaSignature{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset, :version)
    end
  end

  describe "default_czech/0" do
    test "returns baseline czech signature" do
      sig = PersonaSignature.default_czech()

      assert sig.formality == 0.6
      assert sig.warmth == 0.7
      assert sig.directness == 0.8
      assert sig.certainty_style == 0.65
      assert sig.status == :active
      assert sig.language_mode == :czech
      assert sig.version == "0.1.0"
      assert sig.hedge_threshold == 0.3
      assert sig.dissent_required_above == 0.8
    end
  end

  describe "tonal_vector/1" do
    test "projects persona to [f, w, d, c] vector" do
      sig = %PersonaSignature{
        formality: 0.1,
        warmth: 0.2,
        directness: 0.3,
        certainty_style: 0.4
      }

      vector = PersonaSignature.tonal_vector(sig)

      assert vector == [0.1, 0.2, 0.3, 0.4]
    end
  end

  defp errors_on(changeset, field) do
    Ecto.Changeset.get_change(changeset, field)

    changeset
    |> Ecto.Changeset.traverse_errors(&translate_error/1)
    |> Enum.reduce([], fn {key, errors}, acc ->
      if key == field, do: errors ++ acc, else: acc
    end)
  end

  defp translate_error({msg, opts}) do
    Enum.reduce(opts, msg, fn {key, value}, acc ->
      String.replace(acc, "%{#{key}}", to_string(value))
    end)
  end
end
