defmodule PrismaticIrPvm.Repo do
  @moduledoc """
  Ecto repository for IR/PVM database operations.

  This repository provides database access for:
  - IR cases (workflow definitions)
  - PVM programs (compiled bytecode)
  - Execution history (runtime state and audit trails)
  - Workflow versions (version control)
  """

  use Ecto.Repo,
    otp_app: :prismatic_ir_pvm,
    adapter: Ecto.Adapters.Postgres
end
