/**
 * @name Memory Safety: String.to_atom/1 usage
 * @description Detects usage of String.to_atom/1 which can cause memory leaks through unbounded atom creation
 * @kind problem
 * @problem.severity error
 * @security-severity 8.1
 * @precision high
 * @id elixir/memory-safety/string-to-atom
 * @tags security
 *       reliability
 *       external/cwe/cwe-401
 *       external/cwe/cwe-770
 */

import elixir

/**
 * Represents a call to String.to_atom/1
 */
class StringToAtomCall extends Call {
  StringToAtomCall() {
    this.getTarget().hasQualifiedName("String", "to_atom") and
    this.getNumArgument() = 1
  }

  /**
   * Gets the argument passed to String.to_atom/1
   */
  Expr getStringArg() {
    result = this.getArgument(0)
  }
}

/**
 * Represents a whitelisted location where String.to_atom/1 is acceptable
 */
predicate isWhitelistedLocation(StringToAtomCall call) {
  // Allow in test files
  call.getLocation().getFile().getBaseName().matches("%_test.exs") or
  call.getLocation().getFile().getBaseName().matches("test_%") or

  // Allow in specific whitelisted modules
  call.getEnclosingModule().hasName("TestHelper") or
  call.getEnclosingModule().hasName("Seeds") or

  // Allow when the argument is a compile-time constant
  call.getStringArg() instanceof StringLiteral or

  // Allow in migrations (controlled environment)
  call.getLocation().getFile().getAbsolutePath().matches("%/priv/repo/migrations/%")
}

/**
 * Represents user input that could be passed to String.to_atom/1
 */
predicate isUserControlledInput(Expr expr) {
  // Parameters from HTTP requests
  exists(Call paramCall |
    paramCall.getTarget().hasQualifiedName("Plug.Conn", "params") and
    DataFlow::localFlow(DataFlow::exprNode(paramCall), DataFlow::exprNode(expr))
  ) or

  // Phoenix LiveView parameters
  exists(Call connectParamsCall |
    connectParamsCall.getTarget().hasQualifiedName("Phoenix.LiveView", "get_connect_params") and
    DataFlow::localFlow(DataFlow::exprNode(connectParamsCall), DataFlow::exprNode(expr))
  ) or

  // Environment variables
  exists(Call envCall |
    envCall.getTarget().hasQualifiedName("System", "get_env") and
    DataFlow::localFlow(DataFlow::exprNode(envCall), DataFlow::exprNode(expr))
  ) or

  // File content
  exists(Call fileCall |
    (fileCall.getTarget().hasQualifiedName("File", "read!") or
     fileCall.getTarget().hasQualifiedName("File", "read")) and
    DataFlow::localFlow(DataFlow::exprNode(fileCall), DataFlow::exprNode(expr))
  )
}

/**
 * Checks if there's a size limitation on the input
 */
predicate hasSizeLimitation(StringToAtomCall call) {
  exists(Call lengthCheck |
    lengthCheck.getTarget().hasQualifiedName("String", "length") and
    DataFlow::localFlow(DataFlow::exprNode(call.getStringArg()), DataFlow::exprNode(lengthCheck.getArgument(0))) and
    // Look for a comparison that limits the length
    exists(ComparisonExpr comp |
      comp.getAnOperand() = lengthCheck and
      comp.getOtherOperand() instanceof IntegerLiteral
    )
  )
}

from StringToAtomCall call
where
  // Not in whitelisted locations
  not isWhitelistedLocation(call) and

  // Either uses user-controlled input or has no size limitation
  (isUserControlledInput(call.getStringArg()) or not hasSizeLimitation(call))

select call,
  "Memory Safety Violation: String.to_atom/1 can cause memory leaks through unbounded atom creation. " +
  "Consider using String.to_existing_atom/1 with a predefined whitelist of allowed atoms, " +
  "or implement proper input validation and size limits."
