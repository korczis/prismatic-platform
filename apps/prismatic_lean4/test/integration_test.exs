defmodule PrismaticLean4.IntegrationTest do
  use ExUnit.Case

  alias PrismaticLean4.TheoremLoader

  describe "Lean 4 Prover Integration" do
    @tag :integration
    @tag :slow
    test "successfully verifies a real component" do
      # Force the theorem loader to pick up the newly created file.
      # This is needed because the GenServer might have started before the file existed.
      :ok = TheoremLoader.reload_theorems()
      Process.sleep(50) # Give the GenServer a moment to process the cast

      # This component is mapped to a real theorem file and will
      # invoke the external Lean 4 prover.
      # It might be slow and requires Lean 4 to be installed and configured.
      component_to_verify = "formal-reasoning-specialist"

      result = PrismaticLean4.verify_component(component_to_verify)

      # Assert that the verification was successful.
      assert match?({:ok, _details}, result), "Expected successful verification for #{component_to_verify}, but got: #{inspect(result)}"

      # Further assert the structure of the success response.
      {:ok, details} = result
      assert details.component == component_to_verify
      assert details.status == :verified
      assert details.proof_evidence.formal_proof == true
      refute details.proof_evidence.lean4_output == "Proof verified successfully" # Ensure it's not the old mock output
    end
  end
end
