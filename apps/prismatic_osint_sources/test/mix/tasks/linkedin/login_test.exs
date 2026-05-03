defmodule Mix.Tasks.Linkedin.LoginTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Linkedin.Login

  describe "task module" do
    test "is a Mix.Task" do
      assert function_exported?(Login, :run, 1)

      attrs = Login.module_info(:attributes)
      behaviours = Keyword.get_values(attrs, :behaviour) |> List.flatten()
      assert Mix.Task in behaviours
    end

    test "exposes a non-empty shortdoc" do
      assert is_binary(Login.__info__(:attributes)[:shortdoc] |> List.first())
    end

    test "documents the storageState target path policy in @moduledoc" do
      {:docs_v1, _, _, _, %{"en" => moduledoc}, _, _} = Code.fetch_docs(Login)
      assert moduledoc =~ "LINKEDIN_STORAGE_STATE_PATH"
      assert moduledoc =~ "mix linkedin.login"
    end
  end
end
