<!-- Copyright 2000-2026 JetBrains s.r.o. and contributors. Use of this source code is governed by the Apache 2.0 license. -->

# Diff

<web-summary>
Show differences between files, documents, and text in IntelliJ Platform-based IDEs with the Diff API, show merge dialogs, compare text programmatically, and extend the diff viewer from plugins.
</web-summary>

<link-summary>Showing diffs and merges, comparing text, and extending the diff viewer.</link-summary>

<tldr>

**Product Help**: [Compare files, folders, and text sources](https://www.jetbrains.com/help/idea/comparing-files-and-folders.html), [Diff Viewer](https://www.jetbrains.com/help/idea/differences-viewer.html), [Resolve conflicts](https://www.jetbrains.com/help/idea/resolve-conflicts.html)

</tldr>

The diff viewer shows the differences between two or three versions of text, documents, or files.
The IntelliJ Platform uses it for local changes and commits of [version control systems](vcs_integration_for_plugins.md), the _Compare With_ actions, [](local_history.md), and many other features.

A plugin uses the Diff API to show the differences between its own content, for example, between a generated file and its previous version,
to let the user resolve conflicts in a merge dialog, or to compute the differences between texts without showing any UI.
A plugin can also extend the existing diff viewers or provide a new viewer for its own kind of content.

## Diff Model

The Diff API describes what to compare with a _diff request_, which consists of _diff contents_.
Several requests, for example, for all files of a commit, form a _diff request chain_.
To show a request, the IntelliJ Platform chooses a _diff tool_ that supports it and creates a viewer:

```plantuml
@startuml

skinparam DefaultFontName JetBrains Sans
skinparam DefaultFontSize 14
hide empty members
hide circle

interface DiffRequestChain
interface DiffRequestProducer
abstract class DiffRequest
abstract class ContentDiffRequest
class SimpleDiffRequest
interface DiffContent
interface DocumentContent
interface FileContent
class EmptyContent
interface DiffTool
interface FrameDiffTool
interface "FrameDiffTool.DiffViewer" as DiffViewer

DiffRequestChain o-- "*" DiffRequestProducer
DiffRequestProducer --> DiffRequest: creates
DiffRequest <|-- ContentDiffRequest
ContentDiffRequest <|-- SimpleDiffRequest
ContentDiffRequest o-- "2..3" DiffContent
DiffContent <|-- DocumentContent
DiffContent <|-- FileContent
DiffContent <|.. EmptyContent
DiffTool <|-- FrameDiffTool
DiffTool --> DiffRequest: can show
FrameDiffTool --> DiffViewer: creates

@enduml
```

A [`DiffRequest`](%gh-ic%/platform/diff-api/src/com/intellij/diff/requests/DiffRequest.java) represents what to compare.
The default viewers show a [`ContentDiffRequest`](%gh-ic%/platform/diff-api/src/com/intellij/diff/requests/ContentDiffRequest.java)
with two contents (before and after) or three contents (left, base, and right), which are described below.
To create such a request, use [`SimpleDiffRequest`](%gh-ic%/platform/diff-api/src/com/intellij/diff/requests/SimpleDiffRequest.java),
which takes the window title, the contents, and the content titles,
or the methods of [`DiffRequestFactory`](%gh-ic%/platform/diff-api/src/com/intellij/diff/DiffRequestFactory.java), for example, `createFromFiles()`.

A [`DiffContent`](%gh-ic%/platform/diff-api/src/com/intellij/diff/contents/DiffContent.java) represents one side of the comparison:
text in a `DocumentContent`, a binary file in a `FileContent`, or the missing side of an addition or deletion in an `EmptyContent`.
Create contents with [`DiffContentFactory`](%gh-ic%/platform/diff-api/src/com/intellij/diff/DiffContentFactory.java), for example:

* `create(project, text, fileType)` for a text, highlighted according to the file type.
* `create(project, document)` for a [document](documents.md).
* `create(project, virtualFile)` for a [virtual file](virtual_file.md).
* `createClipboardContent(project)` for the clipboard content.
* `createEmpty()` for a missing side.

A [`DiffRequestChain`](%gh-ic%/platform/diff-api/src/com/intellij/diff/chains/DiffRequestChain.java) is a list of requests that the user navigates in a single diff window,
for example, the changed files of a commit.
The chain contains [`DiffRequestProducer`](%gh-ic%/platform/diff-api/src/com/intellij/diff/chains/DiffRequestProducer.java) objects,
which create the requests in a background thread when the user selects them.

A [`DiffTool`](%gh-ic%/platform/diff-api/src/com/intellij/diff/DiffTool.java) provides a viewer, such as the side-by-side or the unified viewer.
The IntelliJ Platform offers the user the tools whose `canShow()` method accepts the request.

The following sections describe how to use these classes to [show a diff](#showing-a-diff) or a [merge](#showing-a-merge),
and how to [extend the diff viewer](#extending-the-diff-viewer).

## Showing a Diff

To show a diff, create the contents and the request, and pass the request to
[`DiffManager.showDiff()`](%gh-ic%/platform/diff-api/src/com/intellij/diff/DiffManager.java) on the [EDT](threading_model.md):

```kotlin
val contentFactory = DiffContentFactory.getInstance()
val request = SimpleDiffRequest(
  MyBundle.message("diff.generated.file.title"),
  contentFactory.create(project, previousText, file.fileType),
  contentFactory.create(project, file),
  MyBundle.message("diff.previous.version"),
  MyBundle.message("diff.current.version")
)
DiffManager.getInstance().showDiff(project, request)
```

By default, the diff opens in an editor tab, or in a modal window if it is shown from a modal dialog.
To choose the window type, pass [`DiffDialogHints`](%gh-ic%/platform/diff-api/src/com/intellij/diff/DiffDialogHints.java),
for example, `DiffDialogHints.MODAL`.
If the user has configured an external diff tool, `showDiff()` can open it instead.

To adjust a viewer, put the keys from [`DiffUserDataKeys`](%gh-ic%/platform/diff-api/src/com/intellij/diff/util/DiffUserDataKeys.java)
to the request or its contents with `putUserData()`, for example, `FORCE_READ_ONLY` to prevent editing, or `SCROLL_TO_LINE` to set the initial caret position.
The viewers can ignore these hints.

### Several Files

To show several files in one window, pass a [`SimpleDiffRequestChain`](%gh-ic%/platform/diff-api/src/com/intellij/diff/chains/SimpleDiffRequestChain.java)
to [`DiffManager.showDiff()`](%gh-ic%/platform/diff-api/src/com/intellij/diff/DiffManager.java)
together with `DiffDialogHints`, for example, `DiffDialogHints.DEFAULT`.
If loading the contents is slow, for example, because it requires reading file revisions from a VCS,
create the chain with `SimpleDiffRequestChain.fromProducers()` and
[`SimpleDiffRequestProducer.create()`](%gh-ic%/platform/diff-api/src/com/intellij/diff/chains/SimpleDiffRequestProducer.java),
so that the requests are created in a background thread only when the user selects a file.

To show the diff for VCS [changes](vcs_integration_for_plugins.md#change), use
[`ShowDiffAction.showDiffForChange()`](%gh-ic%/platform/vcs-impl/src/com/intellij/openapi/vcs/changes/actions/diff/ShowDiffAction.java).

### Embedding a Diff Viewer

To show a diff inside a plugin's own UI, for example, in a dialog or a tool window, create a
[`DiffRequestPanel`](%gh-ic%/platform/diff-api/src/com/intellij/diff/DiffRequestPanel.java)
with [`DiffManager.createRequestPanel()`](%gh-ic%/platform/diff-api/src/com/intellij/diff/DiffManager.java).
Add the component returned by `getComponent()` to the UI, and call `setRequest()` to show or replace the request.
The panel is disposed together with the [parent disposable](disposers.md) passed to `createRequestPanel()`.

## Showing a Merge

To let the user resolve conflicts between three versions of a text, create a merge request with
[`DiffRequestFactory.createMergeRequest()`](%gh-ic%/platform/diff-api/src/com/intellij/diff/DiffRequestFactory.java),
and show it with [`DiffManager.showMerge()`](%gh-ic%/platform/diff-api/src/com/intellij/diff/DiffManager.java).
The request takes the output document, the texts of the left, base, and right versions, and their titles.

The merge viewer writes the result to the output document.
When the user closes the merge window, the IntelliJ Platform calls the callback passed to `createMergeRequest()` with the
[`MergeResult`](%gh-ic%/platform/diff-api/src/com/intellij/diff/merge/MergeResult.java):
`RESOLVED` if the user resolved the conflicts, `LEFT` or `RIGHT` if the user accepted one of the versions as a whole,
or `CANCEL` if the user canceled the merge, in which case the request restores the original content of the output document.

## Comparing Text

To compute the differences between two texts without showing them, use
[`ComparisonManager`](%gh-ic%/platform/diff-api/src/com/intellij/diff/comparison/ComparisonManager.java):

* `compareLines()` returns the changed line ranges as
  [`LineFragment`](%gh-ic%/platform/util/diff/src/com/intellij/diff/fragments/LineFragment.kt) objects.
* `compareLinesInner()` additionally compares the changed lines by words and returns the results in `LineFragment.innerFragments`.
* `compareWords()` and `compareChars()` return the changed ranges at a finer granularity.

All methods take a [`ComparisonPolicy`](%gh-ic%/platform/util/diff/src/com/intellij/diff/comparison/ComparisonPolicy.kt),
which specifies whether to ignore whitespace, and a `ProgressIndicator` for cancellation.
The texts must use `\n` as the line separator.
For texts that are too large to compare, the methods throw
[`DiffTooBigException`](%gh-ic%/platform/util/diff/src/com/intellij/diff/comparison/DiffTooBigException.kt).

## Extending the Diff Viewer

The following extension points customize the existing viewers or add new ones.

### Customizing Existing Viewers

To customize the viewers created by any diff tool, for example, to add listeners to the viewer or to connect it to a plugin's own UI,
implement [`DiffExtension`](%gh-ic%/platform/diff-api/src/com/intellij/diff/DiffExtension.java) and register it in <include from="snippets.topic" element-id="ep"><var name="ep" value="com.intellij.diff.DiffExtension"/></include>.
The IntelliJ Platform calls `onViewerCreated()` for every new viewer.

**Examples:**
* [`ExtractMethodDiffViewerCustomizer`](%gh-ic%/java/java-impl-refactorings/src/com/intellij/refactoring/extractMethod/preview/ExtractMethodDiffViewerCustomizer.java) - connects the viewer to the preview of the _Extract Method_ refactoring

### Providing a Diff Viewer

To show a custom kind of request, or to provide an alternative view of the default requests,
implement [`FrameDiffTool`](%gh-ic%/platform/diff-api/src/com/intellij/diff/FrameDiffTool.java) and register it in <include from="snippets.topic" element-id="ep"><var name="ep" value="com.intellij.diff.DiffTool"/></include>:

* `canShow()` returns whether the tool supports the request.
  For a custom kind of comparison, create a `DiffRequest` subclass and accept only its instances.
* `createComponent()` creates the `FrameDiffTool.DiffViewer` showing the request.

To hide other tools when this tool supports a request, for example, to replace the default binary viewer for images,
also implement [`SuppressiveDiffTool`](%gh-ic%/platform/diff-api/src/com/intellij/diff/SuppressiveDiffTool.java)
and return the classes of the hidden tools from `getSuppressedTools()`.

To provide a merge viewer, implement [`MergeTool`](%gh-ic%/platform/diff-api/src/com/intellij/diff/merge/MergeTool.kt) and register it in <include from="snippets.topic" element-id="ep"><var name="ep" value="com.intellij.diff.merge.MergeTool"/></include>.
To show some merge requests in a different application instead, implement
[`AutomaticExternalMergeTool`](%gh-ic%/platform/diff-api/src/com/intellij/diff/merge/external/AutomaticExternalMergeTool.java) and register it in <include from="snippets.topic" element-id="ep"><var name="ep" value="com.intellij.diff.merge.external.AutomaticExternalMergeTool"/></include>.

**Examples:**
* [`SvnPropertiesDiffTool`](%gh-ic%/plugins/svn4idea/src/org/jetbrains/idea/svn/difftool/properties/SvnPropertiesDiffTool.java) - shows a custom
  [`SvnPropertiesDiffRequest`](%gh-ic%/plugins/svn4idea/src/org/jetbrains/idea/svn/difftool/properties/SvnPropertiesDiffRequest.java)
* [`ApplyPatchMergeTool`](%gh-ic%/platform/vcs-impl/src/com/intellij/openapi/vcs/changes/patch/tool/ApplyPatchMergeTool.java) - shows conflicts when applying a patch

### Ignoring Language-Specific Changes

The text viewers have an <control>Ignore formatting</control> option.
To define the ranges ignored by this option for a language, for example, whitespace and imports,
implement [`DiffIgnoredRangeProvider`](%gh-ic%/platform/diff-impl/src/com/intellij/diff/lang/DiffIgnoredRangeProvider.java) and register it in <include from="snippets.topic" element-id="ep"><var name="ep" value="com.intellij.diff.lang.DiffIgnoredRangeProvider"/></include>.
The text returned by `getDescription()` replaces the name of the option in the viewer.
For PSI-based languages, extend [`LangDiffIgnoredRangeProvider`](%gh-ic%/platform/diff-impl/src/com/intellij/diff/lang/LangDiffIgnoredRangeProvider.java).

**Examples:**
* [`JavaDiffIgnoredRangeProvider`](%gh-ic%/java/java-impl/src/com/intellij/diff/lang/JavaDiffIgnoredRangeProvider.java) - ignores whitespace and imports in Java code

### Providing Diffs for VCS Changes

To show a custom diff for some VCS [changes](vcs_integration_for_plugins.md#change), for example, for a VCS-specific kind of change,
implement [`ChangeDiffRequestProvider`](%gh-ic%/platform/vcs-impl/src/com/intellij/openapi/vcs/changes/actions/diff/ChangeDiffRequestProvider.java) and register it in <include from="snippets.topic" element-id="ep"><var name="ep" value="com.intellij.openapi.vcs.changes.actions.diff.ChangeDiffRequestProvider"/></include>.
`canCreate()` returns whether the provider handles the change, and `process()` creates the request in a background thread.

**Examples:**
* [`SvnTreeConflictDiffRequestProvider`](%gh-ic%/plugins/svn4idea/src/org/jetbrains/idea/svn/difftool/SvnTreeConflictDiffRequestProvider.java) - shows Subversion tree conflicts with a custom request and diff tool
