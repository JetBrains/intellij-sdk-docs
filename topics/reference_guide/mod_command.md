<!-- Copyright 2000-2026 JetBrains s.r.o. and contributors. Use of this source code is governed by the Apache 2.0 license. -->

# ModCommand
<primary-label ref="2024.1"/>

<web-summary>
Implement intentions and quick fixes in IntelliJ Platform plugins with the ModCommand API, which computes changes in the background and returns them as declarative commands that the IDE previews and executes.
</web-summary>

<link-summary>Implementing intentions and quick fixes that return declarative commands instead of modifying code directly.</link-summary>

<tldr>

**Reference**: [](code_intentions.md), [](code_inspections.md), [](code_intentions_preview.md)

</tldr>

A [`ModCommand`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModCommand.java)
is a declarative description of a change to the project or workspace state, such as updating a file, moving the caret, or showing a popup.
An intention or a quick fix implemented with the ModCommand API doesn't modify code directly.
Instead, it computes a `ModCommand` in a background read action and returns it, and the IntelliJ Platform executes the command.

Compared to the classic [`IntentionAction`](%gh-ic%/platform/analysis-api/src/com/intellij/codeInsight/intention/IntentionAction.java)
and [`LocalQuickFix`](%gh-ic%/platform/analysis-api/src/com/intellij/codeInspection/LocalQuickFix.java) API, this has the following advantages for a plugin:

* The action doesn't block the UI thread while it computes the change.
* The IntelliJ Platform builds the [intention preview](code_intentions_preview.md) from the command, so the action doesn't need a separate preview implementation.
* The same action works as an intention, as a quick fix, and in batch mode, for example, when the user applies a fix to all problems in a file.
* All commands are records, so the IntelliJ Platform can serialize them, for example, to send them to another process.

The set of commands is limited to the `ModCommand` sealed hierarchy listed in [](#available-commands).
An action that needs anything else, such as a custom dialog or a complex cross-file refactoring, can't be implemented with the ModCommand API.

> `ModCommand` is not related to the [commands](documents.md) of [`CommandProcessor`](%gh-ic%/platform/core-api/src/com/intellij/openapi/command/CommandProcessor.java), which group modifications for undo.
>
{style="note"}

## Key Classes

The ModCommand API separates computing a change from executing it.
The following diagram shows the relations between the key classes:

```plantuml
@startuml
skinparam DefaultFontName JetBrains Sans
skinparam DefaultFontSize 14
hide empty members
hide circle

interface ModCommandAction
abstract class PsiBasedModCommandAction<E>
abstract class PsiUpdateModCommandAction<E>
class ActionContext
interface ModCommand
interface ModCommandExecutor

ModCommandAction <|.. PsiBasedModCommandAction
PsiBasedModCommandAction <|-- PsiUpdateModCommandAction
ModCommandAction ..> ActionContext : uses
ModCommandAction ..> ModCommand : produces
ModCommandExecutor ..> ModCommand : executes
@enduml
```

[`ModCommandAction`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModCommandAction.java)
is an action that produces a [`ModCommand`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModCommand.java).
It replaces [`IntentionAction`](%gh-ic%/platform/analysis-api/src/com/intellij/codeInsight/intention/IntentionAction.java) and is registered as an intention or used as a quick fix.
The _action_ in the name refers to `IntentionAction`, not to [`AnAction`](action_system.md).
The base classes
[`PsiBasedModCommandAction`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/PsiBasedModCommandAction.java)
and [`PsiUpdateModCommandAction`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/PsiUpdateModCommandAction.java)
implement it and are described in [](#implementing-an-action).

[`ActionContext`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ActionContext.java)
describes where the action is invoked: the project, the file, the caret offset, the selection, and optionally the PSI element the action is invoked on.

`ModCommand` is the resulting command.
[Commands](#available-commands) can be combined into a composite command, which executes them one after another.

[`ModCommandExecutor`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModCommandExecutor.java)
is the application service that executes commands: interactively in the editor, in batch mode without user interaction, or on a file copy to build the preview.

When the user invokes the action, the IntelliJ Platform:

1. Calls `ModCommandAction.getPresentation()` to check whether the action is available in the context, and to get its name, icon, and priority.
2. Calls `ModCommandAction.perform()` in a background read action to compute the command.
3. Executes the command with `ModCommandExecutor` on the UI thread.

To show the [preview](#preview), the IntelliJ Platform also calls `perform()` and applies the command to a copy of the file.

## Implementing an Action

Implement [`ModCommandAction`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModCommandAction.java) directly only if the action needs full control over finding its target.
In most cases, extend one of the following base classes, which find the PSI element the action applies to.

### PSI-Based Actions

[`PsiBasedModCommandAction`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/PsiBasedModCommandAction.java)
is the base class for actions that apply to a PSI element of a given type.
It has two constructors:

* The constructor with an element class makes the action look for an element of this class at the caret, starting from the leaf element and continuing to its parents.
  Use it for intentions.
* The constructor with an element binds the action to this element.
  Use it for quick fixes created for a specific problem.

The following methods customize the behavior:

* `perform(ActionContext, E)` returns the command for the found element.
  This method is required.
* `getPresentation(ActionContext, E)` returns `null` if the action isn't available for the element.
  By default, the action is always available and uses its family name as its text.
* `isElementApplicable()` filters the elements the action looks for at the caret.
  If it returns `false`, the action continues with the parent elements.
  `stopSearchAt()` stops this search at a given element.
* `isFileAllowed()` checks whether the action is allowed in a file.
  By default, the action is available only in files that can be modified.

For example, [`GrCopyStringConcatenationContentIntention`](%gh-ic%/plugins/groovy/src/org/jetbrains/plugins/groovy/intentions/other/GrCopyStringConcatenationContentIntention.java)
looks for a Groovy string concatenation at the caret and returns a command that copies its content to the clipboard.

### PSI Update Actions

[`PsiUpdateModCommandAction`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/PsiUpdateModCommandAction.java)
extends [`PsiBasedModCommandAction`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/PsiBasedModCommandAction.java) for actions that modify the file containing the element and, optionally, the editor state.
Instead of `perform()`, it requires `invoke()`, which receives a writable copy of the element and a [`ModPsiUpdater`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModPsiUpdater.java).
The action modifies the copy as if it was the original element, and the IntelliJ Platform turns the recorded changes into a command, as described in [](#psi-updates).

For example, [`GrCreateFieldForParameterIntention`](%gh-ic%/plugins/groovy/src/org/jetbrains/plugins/groovy/intentions/declaration/GrCreateFieldForParameterIntention.java)
adds a field to a Groovy class and starts renaming it.

### Presentation

[`Presentation`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/Presentation.java)
defines how the action is shown in the list of intentions and quick fixes.
Create it with `Presentation.of()` and customize it with the following methods:

* `withPriority()` sets the [priority](%gh-ic%/platform/analysis-api/src/com/intellij/codeInsight/intention/PriorityAction.java) that sorts the action among other actions.
* `withIcon()` sets the icon displayed next to the action name.
* `withHighlighting()` highlights text ranges in the editor while the action is selected in the list.
  [`PsiBasedModCommandAction`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/PsiBasedModCommandAction.java) highlights the element it applies to automatically.
* `withFixAllOption()` adds an option to apply the action to all similar problems in the file.

To change the presentation of an existing action, for example, its name in a chooser, call [`ModCommandAction.withPresentation()`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModCommandAction.java).

### Preview

The default implementation of [`ModCommandAction.generatePreview()`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModCommandAction.java) calls `perform()` and builds the [preview](code_intentions_preview.md) by applying the resulting command to a copy of the file.
Therefore, `perform()` must not have any side effects: it must not modify physical PSI, documents, or settings.

Unlike [`IntentionAction.generatePreview()`](%gh-ic%/platform/analysis-api/src/com/intellij/codeInsight/intention/IntentionAction.java), `ModCommandAction.generatePreview()` receives the context with the physical file, not a copy.
Override it only if the default preview doesn't describe the action well, and return an
[`IntentionPreviewInfo`](%gh-ic%/platform/analysis-api/src/com/intellij/codeInsight/intention/preview/IntentionPreviewInfo.java).

### Actions with Multiple Targets

If an action can be applied to several targets, it can let the user choose one of them.
To do so, return a command created with [`ModCommand.chooseAction()`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModCommand.java), which shows a [popup](#user-interaction) with one action per target.
These actions are used only in the popup, so they don't need a separate class.
Create them with one of the following methods:

* `ModCommand.psiBasedStep()` creates an action that computes the command from the given element, like [`PsiBasedModCommandAction`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/PsiBasedModCommandAction.java).
* `ModCommand.psiUpdateStep()` creates an action that modifies a writable copy of the given element, like [`PsiUpdateModCommandAction`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/PsiUpdateModCommandAction.java).

Both methods take the text shown in the popup.
While the action is selected in the popup, the editor highlights the text range of the element or the range returned by the optional `range` function.

When the user selects an action in the popup, the IntelliJ Platform performs it and executes the resulting command.
For example, [`EliminateParenthesesIntention`](%gh-ic%/java/java-impl/src/com/siyeh/ipp/expression/eliminate/EliminateParenthesesIntention.java)
creates an action with `ModCommand.psiUpdateStep()` for each pair of parentheses around the caret that can be removed and lets the user choose one of them.

## Using the Action

A [`ModCommandAction`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModCommandAction.java) doesn't need an adapter to work as an intention, and it can be added as a quick fix to any reported problem.

### Intentions

To register a [`ModCommandAction`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModCommandAction.java) as an [intention](code_intentions.md),
specify its class in the `<className>` element of the <include from="snippets.topic" element-id="ep"><var name="ep" value="com.intellij.intentionAction"/></include>, the same way as for an [`IntentionAction`](%gh-ic%/platform/analysis-api/src/com/intellij/codeInsight/intention/IntentionAction.java).
The [intention description](code_intentions.md#intention-description-and-examples) is required as well.

To pass an action to an API that expects an `IntentionAction`, call `ModCommandAction.asIntention()`.

### Quick Fixes

To add a [`ModCommandAction`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModCommandAction.java) as a quick fix to a problem reported by an [inspection](code_inspections.md), use one of the following methods:

* Call [`ProblemsHolder.problem()`](%gh-ic%/platform/analysis-api/src/com/intellij/codeInspection/ProblemsHolder.java) and add the action with `fix()` or `maybeFix()` of the returned
  [`ProblemBuilder`](%gh-ic%/platform/analysis-api/src/com/intellij/codeInspection/ProblemsHolder.java).
* Convert the action with [`LocalQuickFix.from()`](%gh-ic%/platform/analysis-api/src/com/intellij/codeInspection/LocalQuickFix.java)
  and pass it to any method that accepts a `LocalQuickFix`, for example, `ProblemsHolder.registerProblem()`.

The IntelliJ Platform calls the action with an [`ActionContext`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ActionContext.java) created from the problem:
the caret offset and the selection correspond to the highlighted range, and the context element is the start element of the problem.
For quick fixes that need the reported problem itself, extend
[`ModCommandQuickFix`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModCommandQuickFix.java)
and implement `perform()`, which receives the
[`ProblemDescriptor`](%gh-ic%/platform/analysis-api/src/com/intellij/codeInspection/ProblemDescriptor.java)
and returns the command.
For a quick fix that only modifies the problem's start element, extend
[`PsiUpdateModCommandQuickFix`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/PsiUpdateModCommandQuickFix.java)
and implement `applyFix()`, which receives a writable copy of the element and a [`ModPsiUpdater`](#psi-updates), as in [`PsiUpdateModCommandAction`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/PsiUpdateModCommandAction.java).
For example, see [`RemoveProhibitedPropertyFix`](%gh-ic%/json/backend/src/com/jetbrains/jsonSchema/impl/fixes/RemoveProhibitedPropertyFix.java).

Classes extending `ModCommandQuickFix` must not implement `ModCommandAction` or `IntentionAction`.
To use the same code both as an intention and as a quick fix, implement `ModCommandAction` and convert it with `LocalQuickFix.from()`.

To provide a quick fix for a problem reported by an [annotator](syntax_highlighting_and_error_highlighting.md#annotator),
pass the action to [`AnnotationBuilder.withFix()`](%gh-ic%/platform/analysis-api/src/com/intellij/lang/annotation/AnnotationBuilder.java) or `AnnotationBuilder.newFix()`, which accept `ModCommandAction` as well.

### Batch Mode

Besides applying a quick fix interactively in the editor, the user can apply it to many problems at once, for example, from the inspection results.
In this batch mode, [`ModCommandExecutor`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModCommandExecutor.java) executes the commands without user interaction:
it skips navigation, conflict views, and renaming, selects the first action in choosers, and uses the default values of template fields.

If the action doesn't make sense without user interaction, exclude it from batch mode:

<tabs>

<tab title="2026.2+">

Override [`ModCommandAction.availableInBatchMode()`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModCommandAction.java) and return `false`.
The IntelliJ Platform then doesn't offer quick fixes created from the action in batch mode.

</tab>

<tab title="Pre-2026.2">

Create the quick fix with
[`LocalQuickFix.from(ModCommandAction, boolean)`](%gh-ic-261-master%/platform/analysis-api/src/com/intellij/codeInspection/LocalQuickFix.java)
and pass `false` as the second argument.
This method was removed in 2026.2.

</tab>

</tabs>

## PSI Updates

Most intentions and quick fixes modify code and then adjust the editor, for example, move the caret to the inserted code or start renaming a new variable.
With the ModCommand API, the action makes these modifications in a non-physical copy of the file, and the IntelliJ Platform turns them into a command:

1. Creates a non-physical copy of the file containing the element.
2. Calls the action code with a writable copy of the element and a
   [`ModPsiUpdater`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModPsiUpdater.java).
3. Records all changes in the copy and all editor operations requested from `ModPsiUpdater`.
4. Returns a command that applies the changes to the original file and performs the editor operations.

[`PsiUpdateModCommandAction`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/PsiUpdateModCommandAction.java)
and [`PsiUpdateModCommandQuickFix`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/PsiUpdateModCommandQuickFix.java)
do this automatically and pass the copy and the updater to `invoke()` and `applyFix()`.

To combine a modification with other commands in `perform()`, create the modification with
[`ModCommand.psiUpdate()`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModCommand.java).
For example, [`ConvertInterfaceToClassIntention`](%gh-ic%/java/java-impl/src/com/intellij/codeInsight/daemon/impl/quickfix/ConvertInterfaceToClassIntention.java)
finds the inheritors of an interface, shows conflicts, and then converts the interface with `showConflicts(conflicts).andThen(psiUpdate(...))`.

`psiUpdate()` takes an element and a function that receives a writable copy of the element and, optionally, a `ModPsiUpdater`.
Another overload takes an [`ActionContext`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ActionContext.java) and passes only the updater, from which the function requests the writable copies.

`ModPsiUpdater` provides the following capabilities:

* Modifying other files: `getWritable()` returns a writable copy of an element in another file.
  For a [`PsiDirectory`](%gh-ic%/platform/core-api/src/com/intellij/psi/PsiDirectory.java), the copy only supports creating new files.
  Request all writable copies before modifying any of them, as a copy can't be created from a file that was already modified.
* Adjusting the editor: `moveCaretTo()` moves the caret, `select()` selects an element or a text range, and `highlight()` highlights an element or a text range.
  Offsets are adjusted automatically if the code makes more changes afterwards.
* Letting the user complete the change: `rename()` starts renaming an element with the suggested names, and `templateBuilder()` returns a
  [`ModTemplateBuilder`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModTemplateBuilder.java)
  that starts a [live template](live_templates.md) with fields for the user to fill in.
* Informing the user: `showConflicts()` shows conflicts before any modification, and the user can cancel the change.
  `message()` displays a message, and `cancel()` discards all changes and displays an error message instead.

The experimental methods `trackDeclaration()`, `editorAction()`, and `registerTabOut()` create the commands described in [](#available-commands).
Call `trackDeclaration()` before changing the declaration.

## Executing Commands

Intentions and quick fixes don't execute commands themselves, as the IntelliJ Platform does it for them.
To execute a command from other code, for example, from an [action](action_system.md), call [`ModCommandExecutor.executeInteractively()`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModCommandExecutor.java) on the UI thread.
It computes the command in the background, which the user can cancel if it takes long, and executes it in the editor.

The [`ActionContext`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ActionContext.java) for the call is created with `ActionContext.from()` from an editor and a file, or from a [`ProblemDescriptor`](%gh-ic%/platform/analysis-api/src/com/intellij/codeInspection/ProblemDescriptor.java).
If the file contains [injected language fragments](language_injection.md), `ActionContext.mapToInjected()` returns the context for a fragment.
Since 2026.3, the overload without parameters finds the fragment at the caret offset.

## Available Commands

The [`ModCommand`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModCommand.java) hierarchy is sealed, so only the commands listed below exist.
Create them with the static factory methods in `ModCommand` or [`ModPsiUpdater`](#psi-updates) instead of their constructors.
To combine several commands, call `ModCommand.andThen()`.

### File Modifications

| Command                                                                                                    | Created by                                        | Description                                                         |
|------------------------------------------------------------------------------------------------------------|---------------------------------------------------|---------------------------------------------------------------------|
| [`ModUpdateFileText`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModUpdateFileText.java)     | `psiUpdate()`                                     | Updates the content of a file.                                      |
| [`ModCreateFile`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModCreateFile.java)             | `psiUpdate()` with a writable copy of a directory | Creates a file or a directory with the given content.              |
| [`ModDeleteFile`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModDeleteFile.java)             | `psiUpdate()`                                     | Deletes a file.                                                     |
| [`ModMoveFile`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModMoveFile.java)                 | `ModCommand.moveFile()`                           | Moves or renames a file.                                            |
| [`ModUpdateReferences`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModUpdateReferences.java) | `ModPsiUpdater.trackDeclaration()`                | Updates the usages of a changed declaration. Experimental.         |

### Editor

| Command                                                                                                | Created by                                                     | Description                                                                 |
|--------------------------------------------------------------------------------------------------------|----------------------------------------------------------------|-----------------------------------------------------------------------------|
| [`ModNavigate`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModNavigate.java)             | `ModCommand.moveTo()`, `ModCommand.select()`                   | Moves the caret and changes the selection.                                  |
| [`ModHighlight`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModHighlight.java)           | `ModCommand.highlight()`                                       | Highlights text ranges in the editor.                                       |
| [`ModStartTemplate`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModStartTemplate.java)   | `ModPsiUpdater.templateBuilder()`                              | Starts a live template in the editor.                                       |
| [`ModStartRename`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModStartRename.java)       | `ModPsiUpdater.rename()`                                       | Starts renaming a symbol in the editor.                                     |
| [`ModLaunchEditorAction`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModLaunchEditorAction.java) | `ModPsiUpdater.editorAction()`                          | Runs an editor action, for example, code completion. Experimental.          |
| [`ModRegisterTabOut`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModRegisterTabOut.java) | `ModPsiUpdater.registerTabOut()`                               | Lets the user move the caret out of a range with <shortcut>Tab</shortcut>.  |

### User Interaction

| Command                                                                                                | Created by                                         | Description                                                                                   |
|--------------------------------------------------------------------------------------------------------|----------------------------------------------------|-----------------------------------------------------------------------------------------------|
| [`ModChooseAction`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModChooseAction.java)     | `ModCommand.chooseAction()`                        | Shows a popup to choose the `ModCommandAction` to perform next.                               |
| [`ModEditOptions`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModEditOptions.java)       | `ModCommand.chooseMultipleMembers()`               | Lets the user edit options, for example, select members, and computes the next command.       |
| [`ModShowConflicts`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModShowConflicts.java)   | `ModCommand.showConflicts()`                       | Shows conflicts and continues only if the user confirms.                                      |
| [`ModDisplayMessage`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModDisplayMessage.java) | `ModCommand.info()`, `ModCommand.error()`          | Shows an informational or error message in the editor.                                        |

In the preview and in batch mode, `ModChooseAction` uses the first action.
For example, the quick fix in [`IncompletePropertyInspection`](%gh-ic%/plugins/properties/properties-psi-impl/src/com/intellij/lang/properties/codeInspection/IncompletePropertyInspection.java)
creates an action with `ModCommand.psiUpdateStep()` for each properties file missing a translation and lets the user choose one of them.

### IDE State

| Command                                                                                                          | Created by                                                                                           | Description                                                                           |
|------------------------------------------------------------------------------------------------------------------|------------------------------------------------------------------------------------------------------|---------------------------------------------------------------------------------------|
| [`ModUpdateSystemOptions`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModUpdateSystemOptions.java) | `ModCommand.updateInspectionOption()`, `ModCommand.updateOption()`, `ModCommand.updateOptionList()` | Changes [inspection options](inspection_options.md) or other IDE options. Experimental. |
| [`ModCopyToClipboard`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModCopyToClipboard.java)         | `ModCommand.copyToClipboard()`                                                                       | Copies text to the clipboard.                                                         |
| [`ModOpenUrl`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModOpenUrl.java)                         | `ModCommand.openUrl()`                                                                               | Opens a URL in the browser.                                                           |

### Other Commands

| Command                                                                                                    | Created by                                   | Description                                         |
|------------------------------------------------------------------------------------------------------------|----------------------------------------------|-----------------------------------------------------|
| [`ModNothing`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModNothing.java)                   | `ModCommand.nop()`                           | Does nothing.                                       |
| [`ModCompositeCommand`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModCompositeCommand.java) | `ModCommand.andThen()`                       | Executes several commands one after another.        |

## Migrating Existing Intentions and Quick Fixes

<procedure id="migrating-quick-fixes" title="Converting a Quick Fix">

Most quick fixes implementing [`LocalQuickFix`](%gh-ic%/platform/analysis-api/src/com/intellij/codeInspection/LocalQuickFix.java) can be converted to [`PsiUpdateModCommandQuickFix`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/PsiUpdateModCommandQuickFix.java):

1. Replace `implements LocalQuickFix` with `extends PsiUpdateModCommandQuickFix`.
2. Move the body of `applyFix(Project, ProblemDescriptor)` to `applyFix(Project, PsiElement, ModPsiUpdater)`.
3. Replace the calls to [`ProblemDescriptor.getStartElement()`](%gh-ic%/platform/analysis-api/src/com/intellij/codeInspection/ProblemDescriptor.java) or `ProblemDescriptor.getPsiElement()` with the `element` parameter.
4. Replace the code that moves the caret, starts a template, or starts renaming an element with the corresponding [`ModPsiUpdater`](#psi-updates) methods.

</procedure>

<procedure id="migrating-intentions" title="Converting an Intention">

Intentions extending
[`PsiElementBaseIntentionAction`](%gh-ic%/platform/lang-api/src/com/intellij/codeInsight/intention/PsiElementBaseIntentionAction.java)
can be converted to [`PsiUpdateModCommandAction`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/PsiUpdateModCommandAction.java):

1. Replace `extends PsiElementBaseIntentionAction` with `extends PsiUpdateModCommandAction<E>` and pass the class of the element to the constructor.
2. Move the code from `isAvailable()` to `getPresentation()`.
3. Move the code from `invoke()` to `invoke(ActionContext, E, ModPsiUpdater)`.
4. Replace the code that moves the caret, starts a template, or starts renaming an element with the corresponding [`ModPsiUpdater`](#psi-updates) methods.
5. Remove the `generatePreview()` implementation unless the default preview isn't sufficient.

</procedure>

If an intention or a quick fix can't be converted, because it needs UI or modifications that the ModCommand API doesn't support,
keep it and additionally provide a simplified [`ModCommandAction`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/ModCommandAction.java) version of it.
Environments that can only execute commands, for example, headless applications, use this version instead.
IntelliJ Platform-based IDEs still use the original intention or quick fix.
Since 2026.3, implement one of the following experimental interfaces and return the simplified action from `getFallbackModCommandAction()`:

* [`IntentionActionWithModCommandFallback`](%gh-ic%/platform/analysis-api/src/com/intellij/codeInsight/intention/IntentionActionWithModCommandFallback.java) for intentions.
  If the intention doesn't override `generatePreview()`, the IntelliJ Platform builds its preview from the fallback action.
* [`LocalQuickFixWithModCommandFallback`](%gh-ic%/platform/analysis-api/src/com/intellij/modcommand/LocalQuickFixWithModCommandFallback.java) for quick fixes.

For example, [`RenameFix`](%gh-ic%/java/java-impl/src/com/siyeh/ig/fixes/RenameFix.java) runs the rename refactoring in the IDE,
and its fallback action only starts renaming the element with `ModPsiUpdater.rename()`.
