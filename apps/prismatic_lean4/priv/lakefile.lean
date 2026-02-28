import Lake
open Lake DSL

package «PrismaticLean4» where
  -- PrismaticLean4 formal verification package
  version := v!"4.0.0"
  keywords := #["verification", "formal", "mathematics"]
  leanOptions := #[
    ⟨`pp.unicode.fun, true⟩, -- pretty-print `fun a ↦ b`
    ⟨`autoImplicit, false⟩,
    ⟨`relaxedAutoImplicit, false⟩
  ]

require mathlib from git
  "https://github.com/leanprover-community/mathlib4.git"

@[default_target]
lean_lib «PrismaticDeduction» where
  -- Main library for deduction verification
  roots := #[`PrismaticDeduction]

lean_lib «TrinityBridge» where
  -- Trinity Bridge verification components
  roots := #[`TrinityBridge]

lean_exe verification_runner where
  root := `Main