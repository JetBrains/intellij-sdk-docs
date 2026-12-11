<!-- Copyright 2000-2026 JetBrains s.r.o. and contributors. Use of this source code is governed by the Apache 2.0 license. -->

# Extending the Java Debugger

<web-summary>
Extend the Java debugger of IntelliJ IDEA from IntelliJ Platform plugins: support breakpoints, stepping, and evaluation for JVM languages, customize how objects are shown, filter stepping, and provide async stack traces.
</web-summary>

<link-summary>Extending the JVM debugger of the Java plugin for other JVM languages and frameworks.</link-summary>

<tldr>

**Product Help**: [Debug code](https://www.jetbrains.com/help/idea/debugging-code.html)

**Reference**: [](debugger.md), [](idea.md#java-plugin)

</tldr>

The Java plugin provides the debugger for programs running in a JVM.
It implements the [XDebugger API](debugger.md) on top of the Java Debug Interface (JDI) and works with the bytecode of the debugged program, independently of the language it was compiled from.
Plugins for other JVM languages and for frameworks don't implement their own debug process.
Instead, they extend the Java debugger with the extension points described on this page,
for example, to map the bytecode of a JVM language to its sources, to evaluate expressions in the language, or to show framework objects in a readable form.

The API is provided by the Java plugin.
Declare a [dependency](plugin_dependencies.md) on the plugin with ID `com.intellij.java`, see [](idea.md#java-plugin).

## Debugger Manager Thread

The Java debugger performs all communication with the debugged JVM in a single thread, the _debugger manager thread_.
JDI objects, such as `com.sun.jdi.Value` or `com.sun.jdi.Location`, must be accessed only in this thread.

The Java debugger calls extensions that receive JDI objects or an
[`EvaluationContext`](%gh-ic%/java/debugger/openapi/src/com/intellij/debugger/engine/evaluation/EvaluationContext.java)
in the debugger manager thread, so they can access JDI directly.
Because the thread processes all debugger events and commands one after another, a slow extension blocks the whole debugger.
Keep the work in this thread short, and do not wait for the EDT or for other threads there.

To access JDI from other code, for example, from an [action](action_system.md),
schedule a command with `DebugProcessImpl.getManagerThread().schedule()`.
To use the state of the suspended program, pass a
[`SuspendContextCommandImpl`](%gh-ic%/java/debugger/impl/src/com/intellij/debugger/engine/events/SuspendContextCommandImpl.kt),
which runs only if the program is still suspended:

```kotlin
val context = session.suspendContext as? SuspendContextImpl ?: return
val command = object : SuspendContextCommandImpl(context) {
  override fun contextAction(suspendContext: SuspendContextImpl) {
    // access JDI objects here
  }
}
context.debugProcess.managerThread.schedule(command)
```

## Supporting JVM Languages

A JVM language compiles to bytecode that the Java debugger can debug as is.
For a good debugging experience, the language plugin tells the debugger how the bytecode relates to the sources of the language.

### Mapping Bytecode to Sources

[`PositionManager`](%gh-ic%/java/debugger/openapi/src/com/intellij/debugger/PositionManager.java) translates between bytecode locations and source positions:

* `getSourcePosition()` returns the source position of a bytecode location, for example, to show the execution point and stack frames.
* `getAllClasses()` and `locationsOfLine()` return the loaded classes and bytecode locations of a source position, for example, to set a breakpoint.
* `createPrepareRequest()` requests a notification when a class containing a source position is loaded, so that the debugger can set breakpoints in classes loaded later.

To provide a position manager, implement [`PositionManagerFactory`](%gh-ic%/java/debugger/openapi/src/com/intellij/debugger/PositionManagerFactory.java)
and register it in <include from="snippets.topic" element-id="ep"><var name="ep" value="com.intellij.debugger.positionManagerFactory"/></include>.
The debugger calls `createPositionManager()` once for every debug process.

The debugger asks the position managers of all plugins and the default Java position manager in turn and uses the first result.
A position manager throws `NoDataException` for locations and positions not related to its language, so that the next position manager is asked.
Override `PositionManager.isAcceptedFileType()` to skip the position manager for files of other languages.

If one source position corresponds to classes with different names, for example, a file with several top-level classes,
implement [`MultiRequestPositionManager`](%gh-ic%/java/debugger/openapi/src/com/intellij/debugger/MultiRequestPositionManager.java) to create several class prepare requests.

**Examples**:
- [`GroovyPositionManager`](%gh-ic%/plugins/groovy/src/org/jetbrains/plugins/groovy/debugger/GroovyPositionManager.java)
  created by [`GroovyPositionManagerFactory`](%gh-ic%/plugins/groovy/src/org/jetbrains/plugins/groovy/debugger/GroovyPositionManagerFactory.java)
- [`KotlinPositionManager`](%gh-ic%/plugins/kotlin/jvm-debugger/core/src/org/jetbrains/kotlin/idea/debugger/core/KotlinPositionManager.kt)

### Line Breakpoints in Other Languages

The Java debugger allows Java line breakpoints only in Java files and files of languages that declare JVM debugging support.
To allow them in files of another language, extend [`JavaDebugAware`](%gh-ic%/java/debugger/openapi/src/com/intellij/debugger/engine/JavaDebugAware.java),
return `true` from `isBreakpointAware()` for these files,
and register it in <include from="snippets.topic" element-id="ep"><var name="ep" value="com.intellij.debugger.javaDebugAware"/></include>.
The [position manager](#mapping-bytecode-to-sources) of the language then maps the breakpoints to the bytecode.

To highlight only a part of a line as the execution point, for example, a lambda,
extend [`SourcePositionHighlighter`](%gh-ic%/java/debugger/openapi/src/com/intellij/debugger/engine/SourcePositionHighlighter.java)
and register it in <include from="snippets.topic" element-id="ep"><var name="ep" value="com.intellij.debugger.sourcePositionHighlighter"/></include>.
For example, see [`KotlinSourcePositionHighlighter`](%gh-ic%/plugins/kotlin/jvm-debugger/core/src/org/jetbrains/kotlin/idea/debugger/core/KotlinSourcePositionHighlighter.kt).

### Evaluating Expressions in Other Languages

By default, the user enters expressions to evaluate, watches, and breakpoint conditions in Java.
To support expressions in the language of the current source position,
extend [`CodeFragmentFactory`](%gh-ic%/java/debugger/openapi/src/com/intellij/debugger/engine/evaluation/CodeFragmentFactory.java)
and register it in <include from="snippets.topic" element-id="ep"><var name="ep" value="com.intellij.debugger.codeFragmentFactory"/></include>:

* `isContextAccepted()` returns `true` for PSI elements of the language.
* `getFileType()` returns the file type of the language.
* `createPsiCodeFragment()` creates a code fragment that resolves references in the context of the source position, so that code completion and highlighting work in the expression editors.
* `getEvaluatorBuilder()` returns the builder of the evaluators that evaluate the code fragment in the debugged JVM.

If the code fragment can be converted to Java code, the factory can use the evaluator builder of the Java debugger, as described in the Javadoc of `getEvaluatorBuilder()`.

To define which expression the <control>Evaluate Expression</control> action and the value hints use for the element at the caret,
implement [`EditorTextProvider`](%gh-ic%/java/debugger/impl/src/com/intellij/debugger/impl/EditorTextProvider.java)
and register it in <include from="snippets.topic" element-id="ep"><var name="ep" value="com.intellij.debuggerEditorTextProvider"/></include> with the `language` attribute.

**Examples**:
- [`GroovyCodeFragmentFactory`](%gh-ic%/plugins/groovy/src/org/jetbrains/plugins/groovy/debugger/GroovyCodeFragmentFactory.java)
- [`GroovyEditorTextProvider`](%gh-ic%/plugins/groovy/src/org/jetbrains/plugins/groovy/debugger/GroovyEditorTextProvider.java)

### Stepping in Other Languages

The stepping actions of the Java debugger work with the bytecode,
which can lead to unexpected results for languages that generate additional code, for example, inline functions.
Several extension points adjust the stepping:

* To provide the targets of <control>Smart Step Into</control> for calls in the language,
  extend [`JvmSmartStepIntoHandler`](%gh-ic%/java/debugger/impl/src/com/intellij/debugger/actions/JvmSmartStepIntoHandler.java)
  and register it in <include from="snippets.topic" element-id="ep"><var name="ep" value="com.intellij.debugger.jvmSmartStepIntoHandler"/></include>.
  For example, see [`KotlinSmartStepIntoHandler`](%gh-ic%/plugins/kotlin/jvm-debugger/core/src/org/jetbrains/kotlin/idea/debugger/stepping/smartStepInto/KotlinSmartStepIntoHandler.kt).
* To replace the commands performed by the stepping actions,
  extend [`JvmSteppingCommandProvider`](%gh-ic%/java/debugger/impl/src/com/intellij/debugger/impl/JvmSteppingCommandProvider.java)
  and register it in <include from="snippets.topic" element-id="ep"><var name="ep" value="com.intellij.debugger.jvmSteppingCommandProvider"/></include>.
  For example, see [`KotlinSteppingCommandProvider`](%gh-ic%/plugins/kotlin/jvm-debugger/core/src/org/jetbrains/kotlin/idea/debugger/core/stepping/KotlinSteppingCommandProvider.kt).
* To treat generated methods and fields as synthetic, for example, so that stepping can skip them,
  implement [`SyntheticTypeComponentProvider`](%gh-ic%/java/debugger/openapi/src/com/intellij/debugger/engine/SyntheticTypeComponentProvider.java)
  and register it in <include from="snippets.topic" element-id="ep"><var name="ep" value="com.intellij.debugger.syntheticProvider"/></include>.
  For example, see [`KotlinSyntheticTypeComponentProvider`](%gh-ic%/plugins/kotlin/jvm-debugger/core/src/org/jetbrains/kotlin/idea/debugger/core/filter/KotlinSyntheticTypeComponentProvider.kt).

## Stepping Filters

When the user steps into a method, the Java debugger skips classes that match the stepping filters, such as the classes of the JDK.
Languages and frameworks provide filters for their runtime classes, which are usually not interesting to the user.

To skip whole classes, implement [`DebuggerClassFilterProvider`](%gh-ic%/java/openapi/src/com/intellij/ui/classFilter/DebuggerClassFilterProvider.java)
and register it in <include from="snippets.topic" element-id="ep"><var name="ep" value="com.intellij.debuggerClassFilterProvider"/></include>.
`getFilters()` returns [`ClassFilter`](%gh-ic%/platform/util/src/com/intellij/ui/classFilter/ClassFilter.java) objects with class name patterns,
for example, `org.codehaus.groovy.*`.
The debugger applies these filters independently of the stepping filters configured by the user.
To let the user turn them off, return the filters depending on a [debugger setting](debugger.md#debugger-settings) of the plugin, as the Groovy example below does.

To skip only specific places, for example, generated code in otherwise relevant classes,
implement [`ExtraSteppingFilter`](%gh-ic%/java/debugger/impl/src/com/intellij/debugger/engine/ExtraSteppingFilter.java)
and register it in <include from="snippets.topic" element-id="ep"><var name="ep" value="com.intellij.debugger.extraSteppingFilter"/></include>.
If `isApplicable()` returns `true` for the location where the program stopped after a step,
the debugger continues stepping with the step depth returned by `getStepRequestDepth()`, for example, `StepRequest.STEP_OUT`.

**Examples**:
- [`GroovyDebuggerClassFilterProvider`](%gh-ic%/plugins/groovy/src/org/jetbrains/plugins/groovy/debugger/GroovyDebuggerClassFilterProvider.java)
- [`KotlinExtraSteppingFilter`](%gh-ic%/plugins/kotlin/jvm-debugger/core/src/org/jetbrains/kotlin/idea/debugger/core/filter/KotlinExtraSteppingFilter.kt)

## Customizing Data Views

The Java debugger shows values using _renderers_, which define the text of a value and its children in the <control>Variables</control> view.
Users can define renderers for their classes in the settings, see [Customize views](https://www.jetbrains.com/help/idea/customizing-views.html) in the product help.
Plugins provide renderers for the classes of a library or framework, so that, for example, a collection-like class shows its elements instead of its internal fields.

The debugger uses the first enabled and applicable renderer for a value,
in the following order: the renderers defined by the user, the renderers provided by plugins, and the default renderers.

### Compound Renderers

To provide a renderer, extend [`CompoundRendererProvider`](%gh-ic%/java/debugger/impl/src/com/intellij/debugger/ui/tree/render/CompoundRendererProvider.java)
and register it in <include from="snippets.topic" element-id="ep"><var name="ep" value="com.intellij.debugger.compoundRendererProvider"/></include>.
The provider combines parts that are all optional:

* `getClassName()` returns the fully qualified name of the class the renderer applies to, including its subclasses.
  For other conditions, override `getIsApplicableChecker()`.
* `getValueLabelRenderer()` returns the renderer of the value text.
* `getChildrenRenderer()` returns the renderer of the child nodes.
* `getIconRenderer()` returns the renderer of the value icon.
* `getFullValueEvaluatorProvider()` provides a link next to the value, for example, to show the full text or to navigate to a file.

Override `isEnabled()` to return `true`; otherwise, the renderer is disabled by default.

The renderers can evaluate Java expressions on the value, where `this` refers to the value.
For example, the following provider shows the name of `com.example.Node` objects as the value text, and their children as child nodes:

```kotlin
class NodeRendererProvider : CompoundRendererProvider() {
  override fun getName(): String = "Node"

  override fun getClassName(): String = "com.example.Node"

  override fun isEnabled(): Boolean = true

  override fun getValueLabelRenderer(): ValueLabelRenderer =
    LabelRenderer().apply {
      labelExpression =
        TextWithImportsImpl(CodeFragmentKind.EXPRESSION, "getName()")
    }

  override fun getChildrenRenderer(): ChildrenRenderer =
    NodeRendererSettings.createExpressionChildrenRenderer(
      "getChildren()",
      "!getChildren().isEmpty()"
    )
}
```

Evaluating expressions invokes methods in the debugged program, which can be slow and have side effects.

**Examples**:
- [`FileObjectRenderer`](%gh-ic%/java/debugger/impl/src/com/intellij/debugger/ui/tree/render/FileObjectRenderer.kt), which adds a link to open the file
- [`ColorObjectRenderer`](%gh-ic%/java/debugger/impl/src/com/intellij/debugger/ui/tree/render/ColorObjectRenderer.java), which shows the color as the value icon

### Other Data View Extensions

To implement a renderer completely in code, implement [`NodeRenderer`](%gh-ic%/java/debugger/impl/src/com/intellij/debugger/ui/tree/render/NodeRenderer.java)
and register it in <include from="snippets.topic" element-id="ep"><var name="ep" value="com.intellij.debugger.nodeRenderer"/></include>.
For example, see [`GroovyRefRenderer`](%gh-ic%/plugins/groovy/src/org/jetbrains/plugins/groovy/debugger/GroovyRefRenderer.java).

To hide fields, for example, fields generated by a framework,
implement [`FieldVisibilityProvider`](%gh-ic%/java/debugger/openapi/src/com/intellij/debugger/engine/FieldVisibilityProvider.kt)
and register it in <include from="snippets.topic" element-id="ep"><var name="ep" value="com.intellij.debugger.fieldVisibilityProvider"/></include>.
The debugger shows a field only if all providers return `true` from `shouldDisplay()`.

To show additional variables in a stack frame, which are not local variables at the current position,
implement [`FrameExtraVariablesProvider`](%gh-ic%/java/debugger/impl/src/com/intellij/debugger/engine/FrameExtraVariablesProvider.java)
and register it in <include from="snippets.topic" element-id="ep"><var name="ep" value="com.intellij.debugger.frameExtraVarsProvider"/></include>.
`collectVariables()` returns the expressions to evaluate and show in the <control>Variables</control> view.
The debugger calls it only if the <control>Variables</control> view is configured to show auto expressions or auto variables.

## Async Stack Traces

In asynchronous code, the stack of a thread shows only the code that executes a task, not the code that scheduled it.
The Java debugger can replace the frames below a frame with the frames of the code that scheduled the task, the _async stack trace_.

To provide async stack traces for a framework, implement [`AsyncStackTraceProvider`](%gh-ic%/java/debugger/impl/src/com/intellij/debugger/engine/AsyncStackTraceProvider.java)
and register it in <include from="snippets.topic" element-id="ep"><var name="ep" value="com.intellij.debugger.asyncStackTraceProvider"/></include>.
The debugger calls `getAsyncStackTrace()` for each frame of the stack.
If it returns a list of [`StackFrameItem`](%gh-ic%/java/debugger/impl/src/com/intellij/debugger/memory/utils/StackFrameItem.java) objects,
they replace the rest of the stack.

The provider must have collected the stack of the scheduling code earlier, for example, with a breakpoint that doesn't suspend the program.
For example, see [`StackCapturingLineBreakpoint`](%gh-ic%/java/debugger/impl/src/com/intellij/debugger/ui/breakpoints/StackCapturingLineBreakpoint.java),
which implements async stack traces for the capture points configured in the <ui-path>Settings | Build, Execution, Deployment | Debugger | Async Stack Traces</ui-path> settings.

## Custom Breakpoints

To support a custom [breakpoint type](debugger.md#breakpoint-types) in the Java debugger,
for example, a breakpoint on a framework-specific element,
implement [`JavaBreakpointHandlerFactory`](%gh-ic%/java/debugger/impl/src/com/intellij/debugger/engine/JavaBreakpointHandlerFactory.java)
and register it in <include from="snippets.topic" element-id="ep"><var name="ep" value="com.intellij.debugger.javaBreakpointHandlerFactory"/></include>.
`createHandler()` returns a [`JavaBreakpointHandler`](%gh-ic%/java/debugger/impl/src/com/intellij/debugger/engine/JavaBreakpointHandler.java) for the breakpoint type,
which creates the breakpoint implementation that sets the requests in the JVM.

For example, see [`KotlinLineBreakpointHandlerFactory`](%gh-ic%/plugins/kotlin/jvm-debugger/core/src/org/jetbrains/kotlin/idea/debugger/core/breakpoints/KotlinBreakpointHandlerFactory.kt).

## Listening to Debug Process Events

To be notified when the debugged JVM is attached, paused, or resumed, or when threads start or stop,
implement [`DebugProcessListener`](%gh-ic%/java/debugger/openapi/src/com/intellij/debugger/engine/DebugProcessListener.java)
and add it with `DebugProcess.addDebugProcessListener()` together with a parent [disposable](disposers.md).
The Java debugger calls the listener in the debugger manager thread, so the listener can access JDI, but must return quickly.

To get the `DebugProcess` of a session, subscribe to [`XDebuggerManager.TOPIC`](%gh-ic%/platform/xdebugger-api/src/com/intellij/xdebugger/XDebuggerManager.java) as described in [](debugger.md#listening-to-debugger-events).
If the started debug process is a [`JavaDebugProcess`](%gh-ic%/java/debugger/impl/src/com/intellij/debugger/engine/JavaDebugProcess.java),
get it with `JavaDebugProcess.getDebuggerSession().getProcess()`.
