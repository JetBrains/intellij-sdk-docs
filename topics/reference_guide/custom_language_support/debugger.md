<!-- Copyright 2000-2026 JetBrains s.r.o. and contributors. Use of this source code is governed by the Apache 2.0 license. -->

# Debugger

<web-summary>
Integrate a custom debugger into IntelliJ Platform plugins with the XDebugger API: start debug sessions, control the debugged program, support breakpoints, and show stack frames, variables, and evaluation results.
</web-summary>

<link-summary>Implementing debugger support with the XDebugger API: debug sessions, breakpoints, stack frames, values, and expression evaluation.</link-summary>

<tldr>

**Product Help**: [Debug code](https://www.jetbrains.com/help/idea/debugging-code.html)

**Reference**: [](execution.md), [](run_configurations.md)

</tldr>

The IntelliJ Platform provides a language-independent debugger UI:
the <control>Debug</control> tool window with the <control>Frames</control> and <control>Variables</control> views,
the stepping actions, breakpoints in the editor gutter, and the <control>Evaluate Expression</control> dialog.
A plugin connects this UI to the debugging engine of a language or runtime, for example, a debug protocol or a native debugger, using the XDebugger API.
The plugin implements the communication with the engine, and the IntelliJ Platform takes care of the UI and of persisting the breakpoints.

To extend the debugger of the Java plugin for a JVM language or framework instead of implementing a new debugger, see [](java_debugger_extensions.md).

The API is part of the `com.intellij.modules.xdebugger` module.
Declare a [dependency](plugin_dependencies.md) on it in the <path>plugin.xml</path> file as described in [](plugin_compatibility.md#modules-available-in-all-products).

## Architecture Overview

A debugger integration consists of the following parts:

* [Starting a debug session](#starting-a-debug-session) for a run configuration or another target.
* [Controlling the debugged program](#implementing-the-debug-process), for example, stepping or resuming it.
* [Breakpoints](#breakpoints) that the user sets in the editor.
* [Frames and values](#frames-and-values) shown when the program is suspended.
* [Expression evaluation](#expression-evaluation) in the context of a stack frame.

The following diagram shows the relations between the key classes:

```plantuml
@startuml

skinparam DefaultFontName JetBrains Sans
skinparam DefaultFontSize 14
hide empty members
hide circle

abstract class XDebuggerManager
interface XDebugSession
abstract class XDebugProcessStarter
abstract class XDebugProcess
abstract class XBreakpointHandler
abstract class XBreakpointType
abstract class XDebuggerEditorsProvider
abstract class XSuspendContext
abstract class XExecutionStack
abstract class XStackFrame
abstract class XValue
abstract class XDebuggerEvaluator

XDebuggerManager --> XDebugSession: starts
XDebugProcessStarter --> XDebugProcess: creates
XDebugSession o-- "1" XDebugProcess
XDebugProcess o-- "*" XBreakpointHandler
XBreakpointHandler --> XBreakpointType: handles breakpoints of
XDebugProcess --> XDebuggerEditorsProvider
XDebugProcess --> XSuspendContext: creates on suspension
XSuspendContext o-- "*" XExecutionStack
XExecutionStack o-- "*" XStackFrame
XStackFrame o-- "*" XValue
XStackFrame --> XDebuggerEvaluator
XDebuggerEvaluator --> XValue: evaluates to

@enduml
```

[`XDebuggerManager`](%gh-ic%/platform/xdebugger-api/src/com/intellij/xdebugger/XDebuggerManager.java) is a project service that starts debug sessions and provides access to the running sessions and the breakpoints of the project.

[`XDebugSession`](%gh-ic%/platform/xdebugger-api/src/com/intellij/xdebugger/XDebugSession.java) represents a running debug session.
The IntelliJ Platform implements it, and the UI and the plugin use it to control the session and report its state.

[`XDebugProcess`](%gh-ic%/platform/xdebugger-api/src/com/intellij/xdebugger/XDebugProcess.java) is the main class implemented by the plugin.
It communicates with the debugging engine and performs the commands requested by the session.
[`XDebugProcessStarter`](%gh-ic%/platform/xdebugger-api/src/com/intellij/xdebugger/XDebugProcessStarter.java) creates the `XDebugProcess` instance for a new session.

When the program is suspended, the debug process passes an [`XSuspendContext`](%gh-ic%/platform/xdebugger-api/src/com/intellij/xdebugger/frame/XSuspendContext.java) to the session.
It provides the execution stacks (usually threads), their stack frames, and the values shown in the <control>Variables</control> view.

## Starting a Debug Session

Debugging starts when the user runs a [run configuration](run_configurations.md) with the <control>Debug</control> executor.
To handle it, implement a [`ProgramRunner`](%gh-ic%/platform/execution/src/com/intellij/execution/runners/ProgramRunner.java)
and register it in the <include from="snippets.topic" element-id="ep"><var name="ep" value="com.intellij.programRunner"/></include>.
See [](execution.md#execution-workflow) for how the IntelliJ Platform selects a program runner.

The runner returns `true` from `canRun()` for the [`DefaultDebugExecutor`](%gh-ic%/platform/xdebugger-api/src/com/intellij/execution/executors/DefaultDebugExecutor.java) ID and the plugin's run profiles.
In `execute()`, it starts the program, creates an `XDebugProcessStarter`, and starts the session with `XDebuggerManager.newSessionBuilder()`:

```kotlin
class MyDebugRunner : GenericProgramRunner<RunnerSettings>() {
  override fun getRunnerId(): String = "MyDebugRunner"

  override fun canRun(executorId: String, profile: RunProfile) =
    executorId == DefaultDebugExecutor.EXECUTOR_ID &&
    profile is MyRunConfiguration

  override fun doExecute(
    state: RunProfileState,
    environment: ExecutionEnvironment,
  ): RunContentDescriptor? {
    val executor = environment.executor
    val result = state.execute(executor, this) ?: return null
    val starter = object : XDebugProcessStarter() {
      override fun start(session: XDebugSession): XDebugProcess =
        MyDebugProcess(session, result)
    }
    return XDebuggerManager.getInstance(environment.project)
      .newSessionBuilder(starter)
      .environment(environment)
      .startSession()
      .runContentDescriptor
  }
}
```

`newSessionBuilder()` must be called on the EDT.
The session isn't fully initialized when `XDebugProcessStarter.start()` is called, so perform the code that depends on the session in `XDebugProcess.sessionInitialized()`.
If starting the program is slow, extend [`AsyncProgramRunner`](%gh-ic%/platform/execution/src/com/intellij/execution/runners/GenericProgramRunner.kt) instead to prepare the execution in a background thread.

To start a session outside the execution subsystem, for example, when attaching to a running process,
call `showTab(true)` and `sessionName()` on the builder instead of passing an `ExecutionEnvironment`.

`XDebuggerManager.newSessionBuilder()` is available since 2026.1.
Earlier versions use `XDebuggerManager.startSession()` and `startSessionAndShowTab()`, which are deprecated now.

**Examples**:
- [`PyDebugRunner`](%gh-ic%/python/src/com/jetbrains/python/debugger/PyDebugRunner.kt) starting the Python debugger
- [`GenericDebuggerRunner`](%gh-ic%/java/debugger/impl/src/com/intellij/debugger/impl/GenericDebuggerRunner.java) starting the Java debugger

## Implementing the Debug Process

The `XDebugProcess` implementation translates the session commands into requests to the debugging engine.
The IntelliJ Platform calls the following methods when the user invokes the corresponding action:

* `startStepOver()`, `startStepInto()`, and `startStepOut()` for stepping.
* `resume()`, `startPausing()`, and `runToPosition()` for resuming, pausing, and running the program to the caret position.
* `stop()` for stopping the session.

Do not call these methods from the plugin code; use the corresponding methods of `XDebugSession`, such as `XDebugSession.stepOver()`, instead.
The commands are asynchronous: the method sends a request to the engine and returns.
When the engine reports that the program is suspended, call `XDebugSession.positionReached()` with an `XSuspendContext` describing the [suspended state](#frames-and-values).

The debug process also provides the objects used by other parts of the debugger:

* `getEditorsProvider()` returns the [editors provider](#expression-editors) for expressions.
  It is the only abstract method.
* `getBreakpointHandlers()` returns the [breakpoint handlers](#breakpoint-handlers).
* `doGetProcessHandler()` returns the `ProcessHandler` of the debugged program, so that the <control>Stop</control> action terminates it.
  Otherwise, the IntelliJ Platform uses a process handler that only ends the session.
* `createConsole()` returns the console shown in the <control>Debug</control> tool window,
  for example, the `ExecutionConsole` of the `ExecutionResult` that the program runner created.

Optional features are enabled by overriding further methods, for example, `getSmartStepIntoHandler()` for <control>Smart Step Into</control>
or `createValueMarkerProvider()` for <control>Mark Object</control>.
To add actions to the toolbars of the <control>Debug</control> tool window, override `registerAdditionalActions()`.
To add tabs to it, override `createTabLayouter()` and return an
[`XDebugTabLayouter`](%gh-ic%/platform/xdebugger-api/src/com/intellij/xdebugger/ui/XDebugTabLayouter.java).
Do not configure the tool window using `XDebugSession.getUI()`, which is obsolete.

**Examples**:
- [`PyDebugProcess`](%gh-ic%/python/src/com/jetbrains/python/debugger/PyDebugProcess.java)
- [`JavaDebugProcess`](%gh-ic%/java/debugger/impl/src/com/intellij/debugger/engine/JavaDebugProcess.java)

## Breakpoints

The IntelliJ Platform manages breakpoints independently of debug sessions:
the user sets breakpoints in the editor or in the <control>Breakpoints</control> dialog, and the IntelliJ Platform persists them in the project.
A plugin defines which breakpoints exist with [breakpoint types](#breakpoint-types),
and sets them in the debugging engine during a session with [breakpoint handlers](#breakpoint-handlers).

### Breakpoint Types

To support breakpoints on lines of a file, extend [`XLineBreakpointType`](%gh-ic%/platform/xdebugger-api/src/com/intellij/xdebugger/breakpoints/XLineBreakpointType.java)
and register it in the <include from="snippets.topic" element-id="ep"><var name="ep" value="com.intellij.xdebugger.breakpointType"/></include>.
Override `canPutAt()` to allow breakpoints only on lines where the debugging engine can stop, for example, only in files of the plugin's language.
If the breakpoints don't need custom properties, extend [`XLineBreakpointTypeBase`](%gh-ic%/platform/xdebugger-api/src/com/intellij/xdebugger/breakpoints/XLineBreakpointTypeBase.java),
which also takes the [editors provider](#expression-editors) for the breakpoint condition and log expression.

For breakpoints not related to a line, such as exception breakpoints, extend [`XBreakpointType`](%gh-ic%/platform/xdebugger-api/src/com/intellij/xdebugger/breakpoints/XBreakpointType.java) and register it in the same extension point.

Breakpoint types store custom settings of a breakpoint in an [`XBreakpointProperties`](%gh-ic%/platform/xdebugger-api/src/com/intellij/xdebugger/breakpoints/XBreakpointProperties.java) object,
which the IntelliJ Platform persists together with the breakpoint.
To edit the settings in the UI, override `createCustomPropertiesPanel()`.

**Examples**:
- [`JavaLineBreakpointType`](%gh-ic%/java/debugger/impl/src/com/intellij/debugger/ui/breakpoints/JavaLineBreakpointType.java)
- [`PyExceptionBreakpointType`](%gh-ic%/python/src/com/jetbrains/python/debugger/PyExceptionBreakpointType.java)

### Breakpoint Handlers

[`XBreakpointHandler`](%gh-ic%/platform/xdebugger-api/src/com/intellij/xdebugger/breakpoints/XBreakpointHandler.java) sets and removes the breakpoints of one type in the debugging engine.
Return the handlers from `XDebugProcess.getBreakpointHandlers()`.

The IntelliJ Platform calls `registerBreakpoint()` for every enabled breakpoint when the session starts,
and calls `registerBreakpoint()` or `unregisterBreakpoint()` when the user adds, removes, enables, or disables a breakpoint during the session.
Muting breakpoints unregisters them with `temporary` set to `true`, so the handler can disable them in the engine instead of removing them.
If the engine can't accept breakpoints when the session starts, for example, before the IDE connects to it,
return `false` from `XDebugProcess.checkCanInitBreakpoints()` and call `XDebugSession.initBreakpoints()` once the engine is ready.

After the engine has processed a line breakpoint, call `XDebugSession.setBreakpointVerified()`,
or `XDebugSession.setBreakpointInvalid()` with an error message, so that the editor gutter shows the state of the breakpoint.

**Examples**:
- [`AbstractLineBreakpointHandler`](%gh-ic%/python/src/com/jetbrains/python/debugger/AbstractLineBreakpointHandler.java) for Python line breakpoints
- [`JavaBreakpointHandler`](%gh-ic%/java/debugger/impl/src/com/intellij/debugger/engine/JavaBreakpointHandler.java)

### Breakpoint Hits

When the engine reports that the program stopped at a breakpoint,
the debug process first checks the breakpoint condition returned by `XBreakpoint.getConditionExpression()`, for example, by passing it to the engine.
If the condition is met, it calls `XDebugSession.breakpointReached()` with the breakpoint, the evaluated log expression, and the suspend context.
The session logs the messages configured for the breakpoint, and returns `false` if the breakpoint is configured not to suspend the program.
In this case, the debug process resumes the program.

## Frames and Values

The suspend context describes the state of the suspended program in a hierarchy of objects shown in the <control>Debug</control> tool window:

1. [`XSuspendContext`](%gh-ic%/platform/xdebugger-api/src/com/intellij/xdebugger/frame/XSuspendContext.java) provides the execution stacks.
   `getActiveExecutionStack()` returns the stack selected by default, usually the thread that stopped.
   Override `computeExecutionStacks()` to provide all threads of the program.
2. [`XExecutionStack`](%gh-ic%/platform/xdebugger-api/src/com/intellij/xdebugger/frame/XExecutionStack.java) represents a thread and provides its stack frames shown in the <control>Frames</control> view.
   `getTopFrame()` returns the top frame, and `computeStackFrames()` provides the frames from the given index.
3. [`XStackFrame`](%gh-ic%/platform/xdebugger-api/src/com/intellij/xdebugger/frame/XStackFrame.java) represents a stack frame.
   `getSourcePosition()` returns the position the editor highlights as the execution point,
   `customizePresentation()` defines the text in the <control>Frames</control> view,
   and `computeChildren()` provides the variables shown in the <control>Variables</control> view.
4. [`XValue`](%gh-ic%/platform/xdebugger-api/src/com/intellij/xdebugger/frame/XValue.java) represents a variable or another value.
   `computePresentation()` defines how the value is shown, and `computeChildren()` provides its child values, for example, the fields of an object.
   Extend [`XNamedValue`](%gh-ic%/platform/xdebugger-api/src/com/intellij/xdebugger/frame/XNamedValue.java) for values with a name.

To create an [`XSourcePosition`](%gh-ic%/platform/xdebugger-api/src/com/intellij/xdebugger/XSourcePosition.java),
call [`XDebuggerUtil.createPosition()`](%gh-ic%/platform/xdebugger-api/src/com/intellij/xdebugger/XDebuggerUtil.java) with a file and a 0-based line number.

The `compute...()` methods report their results via the passed node or container, for example:

```kotlin
override fun computeChildren(node: XCompositeNode) {
  // request the variables from the engine, then call:
  val children = XValueChildrenList()
  children.add(MyValue("count", "42"))
  node.addChildren(children, true)
}
```

```kotlin
class MyValue(name: String, private val value: String) :
  XNamedValue(name) {

  override fun computePresentation(node: XValueNode,
                                   place: XValuePlace) {
    node.setPresentation(AllIcons.Nodes.Variable, "int", value, false)
  }
}
```

The IntelliJ Platform calls these methods on the EDT, so they must return quickly.
Request the data from the engine in a background thread and pass the result to the node when it arrives.
The methods of the node can be called from any thread.
If the result is not needed anymore, for example, because the program was resumed, `isObsolete()` of the node returns `true`, and the computation can stop.

To let the user change a value in the <control>Variables</control> view, return an [`XValueModifier`](%gh-ic%/platform/xdebugger-api/src/com/intellij/xdebugger/frame/XValueModifier.java) from `XValue.getModifier()`.
For long values, pass a truncated text to `setPresentation()` and provide the full text using `XValueNode.setFullValueEvaluator()`.

**Examples**:
- [`PySuspendContext`](%gh-ic%/python/src/com/jetbrains/python/debugger/PySuspendContext.java),
  [`PyExecutionStack`](%gh-ic%/python/src/com/jetbrains/python/debugger/PyExecutionStack.java),
  [`PyStackFrame`](%gh-ic%/python/src/com/jetbrains/python/debugger/PyStackFrame.java),
  [`PyDebugValue`](%gh-ic%/python/pydevSrc/src/com/jetbrains/python/debugger/PyDebugValue.java)
- [`JavaExecutionStack`](%gh-ic%/java/debugger/impl/src/com/intellij/debugger/engine/JavaExecutionStack.java),
  [`JavaStackFrame`](%gh-ic%/java/debugger/impl/src/com/intellij/debugger/engine/JavaStackFrame.java),
  [`JavaValue`](%gh-ic%/java/debugger/impl/src/com/intellij/debugger/engine/JavaValue.java)

## Expression Evaluation

Expressions are evaluated in the <control>Evaluate Expression</control> dialog, in watches, and for breakpoint conditions and log expressions.
The debugger needs two parts for that:
an [evaluator](#evaluator) that evaluates an expression in the debugging engine,
and an [editors provider](#expression-editors) that creates the editors for entering expressions.

### Evaluator

To support evaluation in a stack frame, return an [`XDebuggerEvaluator`](%gh-ic%/platform/xdebugger-api/src/com/intellij/xdebugger/evaluation/XDebuggerEvaluator.java) from `XStackFrame.getEvaluator()`.
Implement `evaluate()`, which receives the expression and an `XEvaluationCallback`.
Like the `compute...()` methods described in [](#frames-and-values), it must return quickly.
When the engine returns the result, pass it as an `XValue` to `XEvaluationCallback.evaluated()`, or pass the error message to `errorOccurred()`.

To show values when the user hovers over an expression in the editor during a session,
override `getExpressionInfoAtOffsetAsync()` to return the range of the expression at the given offset.

**Example**: [`JavaDebuggerEvaluator`](%gh-ic%/java/debugger/impl/src/com/intellij/debugger/engine/JavaDebuggerEvaluator.java)

### Expression Editors

[`XDebuggerEditorsProvider`](%gh-ic%/platform/xdebugger-api/src/com/intellij/xdebugger/evaluation/XDebuggerEditorsProvider.java) returned from `XDebugProcess.getEditorsProvider()` creates the documents of the expression editors.
`getFileType()` returns the file type used for highlighting the expression, and `createDocument()` creates the document for an expression in the context of a source position.

If the language has a [PSI](implementing_parser_and_psi.md) implementation, extend [`XDebuggerEditorsProviderBase`](%gh-ic%/platform/xdebugger-api/src/com/intellij/xdebugger/evaluation/XDebuggerEditorsProviderBase.java)
and create a code fragment in `createExpressionCodeFragment()`.
A code fragment resolves references in the context of the source position, so that code completion and highlighting work in the expression editors.

**Examples**:
- [`PyDebuggerEditorsProvider`](%gh-ic%/python/src/com/jetbrains/python/debugger/PyDebuggerEditorsProvider.java)
- [`JavaDebuggerEditorsProvider`](%gh-ic%/java/debugger/impl/src/org/jetbrains/java/debugger/JavaDebuggerEditorsProvider.java)

## Listening to Debugger Events

To be notified when debug sessions start or stop, or when the current session changes,
implement [`XDebuggerManagerListener`](%gh-ic%/platform/xdebugger-api/src/com/intellij/xdebugger/XDebuggerManagerListener.java)
and subscribe to `XDebuggerManager.TOPIC` (see [](plugin_listeners.md)).

To follow the state of a single session, for example, when it is paused, resumed, or the user selects another stack frame,
pass an [`XDebugSessionListener`](%gh-ic%/platform/xdebugger-api/src/com/intellij/xdebugger/XDebugSessionListener.java) to `XDebugSession.addSessionListener()` together with a parent [disposable](disposers.md).

To be notified when breakpoints are added, removed, or changed, subscribe to [`XBreakpointListener.TOPIC`](%gh-ic%/platform/xdebugger-api/src/com/intellij/xdebugger/breakpoints/XBreakpointListener.java).

## Debugger Settings

To add settings of the plugin's debugger to the <ui-path>Settings | Build, Execution, Deployment | Debugger</ui-path> page,
extend [`XDebuggerSettings`](%gh-ic%/platform/xdebugger-api/src/com/intellij/xdebugger/settings/XDebuggerSettings.java)
and register it in the <include from="snippets.topic" element-id="ep"><var name="ep" value="com.intellij.xdebugger.settings"/></include>.
`XDebuggerSettings` is a [persistent component](persisting_state_of_components.md) that stores the settings,
and `createConfigurables()` returns the [configurables](settings_guide.md) for a settings category, such as stepping or data views.
