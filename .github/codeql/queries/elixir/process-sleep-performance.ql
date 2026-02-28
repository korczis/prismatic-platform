/**
 * @name Performance: Process.sleep/1 usage in production code
 * @description Detects usage of Process.sleep/1 which blocks processes and degrades throughput
 * @kind problem
 * @problem.severity warning
 * @security-severity 6.0
 * @precision high
 * @id elixir/performance/process-sleep
 * @tags performance
 *       reliability
 *       maintainability
 *       external/cwe/cwe-400
 */

import elixir

/**
 * Represents a call to Process.sleep/1 or :timer.sleep/1
 */
class ProcessSleepCall extends Call {
  ProcessSleepCall() {
    (this.getTarget().hasQualifiedName("Process", "sleep") and
     this.getNumArgument() = 1) or
    (this.getTarget().hasQualifiedName(":timer", "sleep") and
     this.getNumArgument() = 1)
  }

  /**
   * Gets the sleep duration argument
   */
  Expr getSleepDuration() {
    result = this.getArgument(0)
  }

  /**
   * Gets the module name where sleep is called
   */
  string getCallerModule() {
    result = this.getEnclosingModule().getName()
  }
}

/**
 * Represents locations where Process.sleep/1 might be acceptable
 */
predicate isAcceptableLocation(ProcessSleepCall call) {
  // Allow in test files
  call.getLocation().getFile().getBaseName().matches("%_test.exs") or
  call.getLocation().getFile().getBaseName().matches("test_%") or
  call.getLocation().getFile().getAbsolutePath().matches("%/test/%") or

  // Allow in development-only modules
  call.getCallerModule().matches("%Dev%") or
  call.getCallerModule().matches("%Test%") or
  call.getCallerModule().matches("%Seed%") or
  call.getCallerModule().matches("%Mock%") or

  // Allow in migration files (one-time execution)
  call.getLocation().getFile().getAbsolutePath().matches("%/priv/repo/migrations/%") or

  // Allow in config files
  call.getLocation().getFile().getAbsolutePath().matches("%/config/%") or

  // Allow in scripts directory
  call.getLocation().getFile().getAbsolutePath().matches("%/scripts/%") or

  // Allow in development environment checks
  exists(Call envCheck |
    envCheck.getTarget().hasQualifiedName("Application", "get_env") and
    envCheck.getArgument(1).(AtomLiteral).getValue() = ":env" and
    // Check if it's in a conditional that checks for :dev environment
    exists(ConditionalExpr cond |
      cond.getCondition().getASubExpression*() = envCheck and
      cond.getThenBranch().getASubExpression*() = call
    )
  )
}

/**
 * Checks if the sleep call is in a retry mechanism with exponential backoff
 */
predicate isInRetryMechanism(ProcessSleepCall call) {
  exists(FunctionDef func |
    func.getBody().getASubExpression*() = call and
    (func.getName().matches("%retry%") or
     func.getName().matches("%backoff%") or
     func.getName().matches("%attempt%"))
  ) and

  // Check for exponential calculation in sleep duration
  exists(BinaryExpr exp |
    exp.getOperator() = "**" and
    DataFlow::localFlow(DataFlow::exprNode(exp), DataFlow::exprNode(call.getSleepDuration()))
  )
}

/**
 * Checks if there's a better alternative suggested in comments
 */
predicate hasAlternativeSuggestion(ProcessSleepCall call) {
  exists(Comment comment |
    comment.getLocation().getStartLine() >= call.getLocation().getStartLine() - 5 and
    comment.getLocation().getStartLine() <= call.getLocation().getStartLine() + 2 and
    (comment.getText().matches("%Process.send_after%") or
     comment.getText().matches("%GenServer.cast%") or
     comment.getText().matches("%Task.async%") or
     comment.getText().matches("%:timer.send_after%"))
  )
}

/**
 * Gets the severity level based on context
 */
string getSeverityLevel(ProcessSleepCall call) {
  if call.getLocation().getFile().getAbsolutePath().matches("%/lib/%") then
    result = "high"
  else if call.getLocation().getFile().getAbsolutePath().matches("%/apps/*/lib/%") then
    result = "high"
  else if call.getLocation().getFile().getAbsolutePath().matches("%/web/%") then
    result = "critical"
  else
    result = "medium"
}

/**
 * Gets recommended alternatives based on context
 */
string getRecommendedAlternative(ProcessSleepCall call) {
  if exists(GenServerDef genserver | genserver.getBody().getASubExpression*() = call) then
    result = "Use Process.send_after/3 or :timer.send_after/3 for delayed messages in GenServers"
  else if exists(TaskDef task | task.getBody().getASubExpression*() = call) then
    result = "Use Task.async/1 with proper timeout handling instead of blocking with sleep"
  else if call.getEnclosingFunction().getName().matches("%handle_%") then
    result = "Use GenServer.cast/2 or send/2 with delayed processing instead of blocking handlers"
  else if call.getSleepDuration().(IntegerLiteral).getValue().toInt() > 1000 then
    result = "Consider using a proper scheduler like Quantum or Oban for long delays"
  else
    result = "Use Process.send_after/3, :timer.send_after/3, or proper async patterns"
}

/**
 * Checks if the sleep duration is excessive
 */
predicate hasExcessiveDuration(ProcessSleepCall call) {
  exists(IntegerLiteral duration |
    duration = call.getSleepDuration() and
    duration.getValue().toInt() >= 5000 // 5 seconds or more
  )
}

from ProcessSleepCall call
where
  // Not in acceptable locations
  not isAcceptableLocation(call) and

  // Not part of a proper retry mechanism with exponential backoff
  not isInRetryMechanism(call) and

  // Not already documented with alternatives
  not hasAlternativeSuggestion(call)

select call,
  "Performance Issue: Process.sleep/1 blocks the calling process and reduces system throughput. " +
  getSeverityLevel(call).toUpperCase() + " severity in this location. " +
  "Recommendation: " + getRecommendedAlternative(call) + ". " +
  (if hasExcessiveDuration(call) then
    "WARNING: Excessive sleep duration (" + call.getSleepDuration().(IntegerLiteral).getValue() + "ms) - " +
    "consider using a job queue system like Oban for long-running delayed tasks."
  else "") +
  " For immediate fixes, wrap in Task.async/1 or use message passing patterns."
