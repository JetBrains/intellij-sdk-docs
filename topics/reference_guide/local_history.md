<!-- Copyright 2000-2026 JetBrains s.r.o. and contributors. Use of this source code is governed by the Apache 2.0 license. -->

# Local History

<web-summary>
Use the Local History API in IntelliJ Platform plugins to group file changes into named entries, mark points in the history with labels, revert files to a label, and read earlier file content.
</web-summary>

<link-summary>Grouping file changes, putting labels, reverting files, and reading earlier file content using the Local History API.</link-summary>

<tldr>

**Product Help**: [Local History](https://www.jetbrains.com/help/idea/local-history.html)

</tldr>

Local History records changes to files independently of any version control system, so the user can review and revert them in the <control>Local History</control> view.
The IntelliJ Platform records changes made by plugins automatically.
A plugin uses the Local History API to present its changes as a single named entry, to mark points in the history before or after an operation, to revert files to such a point, or to read the content a file had at an earlier time.

The API is provided by [`LocalHistory`](%gh-ic%/platform/lvcs-api/src/com/intellij/history/LocalHistory.kt), an application service available via `LocalHistory.getInstance()`.

## Recorded Changes

Local History listens to [Virtual File System](virtual_file_system.md) events and stores the changes as _change sets_.
Changes performed in a [command](documents.md) are grouped into one change set named after the command, and changes detected by a VFS refresh are grouped as external changes.
Local History also stores the content of documents that have not been saved yet when an action starts or finishes, or when a label is put.

Local History tracks the following files from the local file system:

* Files under a content or library root of an open project, unless they are excluded or ignored.
* Files outside all open projects, for example, scratch files, unless they match an ignored file pattern.

Local History doesn't track <path>.class</path>, <path>workspace.xml</path>, and <path>.iws</path> files, and it records content changes only for files of non-binary file types and scratch files.
To check whether a file is tracked, call [`LocalHistory.isUnderControl()`](%gh-ic%/platform/lvcs-api/src/com/intellij/history/LocalHistory.kt).

By default, files of other virtual file systems are not tracked.
A custom virtual file system controls this by implementing
[`VersionManagingFileSystem`](%gh-ic%/platform/core-api/src/com/intellij/openapi/vfs/VersionManagingFileSystem.java)
and returning a `VersioningType` from `getVersioningType()`:

* `DISABLED` excludes the file from Local History.
* `LOCAL` tracks the file if it is a local file, which is the default behavior.
* `ENFORCED_NON_LOCAL` tracks the file even though it is not a local file.

Local History keeps changes only for a limited period, five days by default, and then purges them together with their labels.

## Grouping Changes

To present the changes of an operation as one entry with a meaningful name, wrap the operation with [`LocalHistory.startAction()`](%gh-ic%/platform/lvcs-api/src/com/intellij/history/LocalHistory.kt).
It returns a [`LocalHistoryAction`](%gh-ic%/platform/lvcs-api/src/com/intellij/history/LocalHistoryAction.java),
and all file changes made until `LocalHistoryAction.finish()` is called are grouped together.
Always call `finish()` in a `finally` block, as an unbalanced action breaks the grouping of the following changes:

```kotlin
val action = LocalHistory.getInstance().startAction(MyBundle.message("local.history.generate.sources"))
try {
  // modify files, or refresh the VFS to pick up changes made by an external tool
}
finally {
  action.finish()
}
```

The name is shown in the UI, so it must be a localized string (see [](internationalization.md)).
Starting an action finishes the current change set, so the changes of the operation are not mixed with earlier changes.
If the action runs inside a command, the change set gets the name of the outermost command.
To name the change set after the action, start the action outside the command.

For example, [`PatchApplier`](%gh-ic%/platform/vcs-impl/src/com/intellij/openapi/diff/impl/patch/formove/PatchApplier.java)
starts an action and then runs the command applying a patch inside it.

## Labels

A label marks a point in the Local History of a project.
Put a label before an operation that changes many files, such as a code generation or a VCS update, so that the user can find the state before the operation and revert to it.

To put a label, call [`LocalHistory.putSystemLabel()`](%gh-ic%/platform/lvcs-api/src/com/intellij/history/LocalHistory.kt) with the project and a localized label name.
Optionally, pass the color of the label as returned by `java.awt.Color.getRGB()`.
Whether system labels are shown depends on the settings of the <control>Local History</control> view.
For example, [`VcsUpdateTask`](%gh-ic%/platform/vcs-impl/src/com/intellij/openapi/vcs/update/VcsUpdateTask.kt) puts labels before and after updating the project from VCS.

To mark an IDE event that the user is expected to see in the history, for example, a commit, call `LocalHistory.putEventLabel()`.
It requires an [`ActivityId`](%gh-ic%/platform/lvcs-api/src/com/intellij/history/ActivityId.kt) described in [](#activity-presentation).

The methods return a [`Label`](%gh-ic%/platform/lvcs-api/src/com/intellij/history/Label.kt),
or `Label.NULL_INSTANCE` if Local History is not available.

### Reverting to a Label

<tabs>

<tab title="2026.2+">

To revert a file or a directory with everything under it to the state at a label, call the suspending [`LocalHistory.revertToLabel()`](%gh-ic%/platform/lvcs-api/src/com/intellij/history/LocalHistory.kt) function with the ID of the label returned by `Label.id`.
Because Local History purges old changes, check that the label still exists with `LocalHistory.isLabelValid()` first:

```kotlin
val localHistory = LocalHistory.getInstance()
if (localHistory.isLabelValid(project, labelId)) {
  localHistory.revertToLabel(project, labelId, directory)
}
```

`revertToLabel()` throws [`LocalHistoryException`](%gh-ic%/platform/lvcs-api/src/com/intellij/history/LocalHistoryException.java) if Local History is not available or the revert fails.

</tab>

<tab title="Pre-2026.2">

To revert a file or a directory with everything under it to the state at a label, call `Label.revert()` on the label with the project and the file or directory.
It throws [`LocalHistoryException`](%gh-ic%/platform/lvcs-api/src/com/intellij/history/LocalHistoryException.java) if the revert fails.

```kotlin
val label = LocalHistory.getInstance().putSystemLabel(project, labelName)
// ...
label.revert(project, directory)
```

`Label.revert()` is obsolete since 2026.2.

</tab>

</tabs>

## Reading Earlier File Content

To get the content a file had at an earlier time, call [`LocalHistory.getByteContent()`](%gh-ic%/platform/lvcs-api/src/com/intellij/history/LocalHistory.kt) in a background thread.
It takes a [`FileRevisionTimestampComparator`](%gh-ic%/platform/lvcs-api/src/com/intellij/history/FileRevisionTimestampComparator.java)
and returns the content of the most recent revision for which `isSuitable()` returns `true`.
The method returns `null` if the file is not tracked, no revision matches, or the content is not available.

For example, [`LineHistoryMapper`](%gh-ic%/plugins/coverage-common/src/com/intellij/coverage/LineHistoryMapper.java) gets the content of a file at the time of a coverage run to map the coverage data to the current lines.

## Activity Presentation

> `ActivityId` and `ActivityPresentationProvider` are marked as `@ApiStatus.Experimental`.
>
{style="note"}

An [`ActivityId`](%gh-ic%/platform/lvcs-api/src/com/intellij/history/ActivityId.kt) identifies the IDE activity that created a change set or a label and customizes its presentation in the <control>Local History</control> view.
It consists of the ID of a presentation provider and a `kind` interpreted by the provider.
Pass it to [`LocalHistory.startAction()`](%gh-ic%/platform/lvcs-api/src/com/intellij/history/LocalHistory.kt) or `LocalHistory.putEventLabel()`.

To provide an icon for the activities of a plugin, implement [`ActivityPresentationProvider`](%gh-ic%/platform/lvcs-api/src/com/intellij/history/ActivityPresentationProvider.kt)
and register it in <include from="snippets.topic" element-id="ep"><var name="ep" value="com.intellij.history.activityPresentationProvider"/></include>.
Its `id` must match the provider ID of the plugin's `ActivityId` objects, and `getIcon()` returns the icon for a `kind`.

For example, [`VcsActivityPresentationProvider`](%gh-ic%/platform/vcs-impl/src/com/intellij/vcs/VcsActivityPresentationProvider.kt) defines the VCS activities, such as commit and update, and their icons.
