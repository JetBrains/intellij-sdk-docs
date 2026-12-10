<!-- Copyright 2000-2026 JetBrains s.r.o. and contributors. Use of this source code is governed by the Apache 2.0 license. -->

# Version Control Systems

<web-summary>
Integrate a version control system into IntelliJ Platform-based IDEs: the key VCS concepts, the AbstractVcs entry point, and tracking local changes with ChangeProvider.
</web-summary>

<link-summary>Overview of the Version Control Integration API allowing to implement a custom Version Control System support.</link-summary>

<tldr>

**Sample Plugins**: [OSS plugins providing VCS](https://jb.gg/ipe?extensions=com.intellij.vcs)

**VCS Extension Points**: [](intellij_platform_extension_point_list.md#version-control)

**Bundled VCS Plugins Extension Points**: [](intellij_community_plugins_extension_point_list.md#vcs-plugins)

</tldr>

The IntelliJ Platform provides the common UI and infrastructure for version control systems (VCS), such as the <control>Commit</control> tool window, local changelists, diffs, file history, and annotations.
A plugin adding support for a VCS implements the Version Control Integration API, and the IntelliJ Platform uses this implementation to retrieve the data it displays and to run the VCS operations.

Bundled VCS plugins, such as Git, Mercurial, and Subversion, are complete examples of such an implementation.

## Key Concepts

The Version Control Integration API describes files, revisions, and changes with the following classes, which are used throughout the components described in [](#plugin-components).
A changelist groups changes, and each change consists of the file revisions before and after the change.
The following sections describe these classes from the top down:

```plantuml
@startuml

skinparam DefaultFontName JetBrains Sans
skinparam DefaultFontSize 14
hide empty members
hide circle

interface ChangeList
abstract class LocalChangeList
interface CommittedChangeList
class Change
interface FileStatus
interface ContentRevision
interface ByteBackedContentRevision
interface BinaryContentRevision
class CurrentContentRevision
interface FilePath
interface VcsRevisionNumber

ChangeList <|.. LocalChangeList
ChangeList <|-- CommittedChangeList
ChangeList o-- "*" Change

Change --> "1..2" ContentRevision: before / after
Change --> "1" FileStatus

ContentRevision <|-- ByteBackedContentRevision
ByteBackedContentRevision <|-- BinaryContentRevision
ByteBackedContentRevision <|.. CurrentContentRevision

ContentRevision --> "1" FilePath
ContentRevision --> "1" VcsRevisionNumber

@enduml
```

### `ChangeList`

A [`ChangeList`](%gh-ic%/platform/vcs-api/shared/src/com/intellij/openapi/vcs/changes/ChangeList.java) represents a named group of related [changes](#change).
There are two main kinds of changelists:

* [`LocalChangeList`](%gh-ic%/platform/vcs-api/shared/src/com/intellij/openapi/vcs/changes/LocalChangeList.java) represents a group of modifications done by a user locally.
  If the VCS also supports the concept of changelists (like Perforce does), the VCS plugin can synchronize the IDE's local changelist structure with that of the VCS.
  Otherwise, a local changelist is simply a subset of the files checked out or modified by the user.
* [`CommittedChangeList`](%gh-ic%/platform/vcs-api/src/com/intellij/openapi/vcs/versionBrowser/CommittedChangeList.java) represents a set of modifications checked in to the VCS repository.
  For VCSes which support atomic commit, every committed revision is represented by a `CommittedChangeList`.
  For VCSes which use per-file commit (like CVS), the plugin can use heuristics to group a sequence of individual file commits into a `CommittedChangeList`.

> The <control>Unversioned Files</control>, <control>Ignored Files</control>, and other similar nodes in the <control>Changes</control> view are not changelists,
> and files under those nodes are not represented by `ChangeList` objects.
>
{style="note"}

### `Change`

A [`Change`](%gh-ic%/platform/vcs-api/vcs-api-core/src/com/intellij/openapi/vcs/changes/Change.java) represents a single file operation (creation, modification, move/rename or deletion) from a VCS point of view.
A `Change` can represent a modification which the user has performed locally and not yet committed, a committed modification,
or some other type of modification, for example, a shelved change or a difference between two arbitrary revisions.

A `Change` essentially consists of two [content revisions](#contentrevision):

* before revision (`null` if the `Change` represents file creation)
* after revision (`null` if the `Change` represents file deletion)

A move or rename is represented by a `Change` where the before revision and the after revision have different file paths.

If a `Change` represents a non-standard modification of the file, for example, a file which has been merged with conflicts,
pass a custom [file status](#filestatus) to the `Change(ContentRevision, ContentRevision, FileStatus)` constructor.
Otherwise, `Change` calculates the status from the change type.

### `FileStatus`

A [`FileStatus`](%gh-ic%/platform/editor-ui-api/src/com/intellij/openapi/vcs/FileStatus.java) represents a status of a file in regard to VCS (unversioned, not changed, added, modified and so on).
It determines the color used to render the name of the file in the UI.

### `ContentRevision`

A [`ContentRevision`](%gh-ic%/platform/vcs-api/vcs-api-core/src/com/intellij/openapi/vcs/changes/ContentRevision.java) represents a particular revision of a file, which exists either locally or in a VCS repository.
It has three main attributes, the first two of which are described in the following sections:

* [`FilePath`](%gh-ic%/platform/ide-core/src/com/intellij/openapi/vcs/FilePath.java) specifying the file of which this is a revision.
  If some version of the file exists locally, this should be a local path.
* [`VcsRevisionNumber`](%gh-ic%/platform/vcs-api/vcs-api-core/src/com/intellij/openapi/vcs/history/VcsRevisionNumber.java) specifying the revision number of the revision,
  or `VcsRevisionNumber.NULL` if the revision number is not applicable, for example, for a revision that exists only locally.
  Revisions with the same file path and revision number other than `VcsRevisionNumber.NULL` must have the same content.
* Content of the revision, returned by `getContent()`.
  It returns `null` if the path denotes a directory or the content can't be retrieved.

`getContent()` returns the content as a string, and the VCS plugin is responsible for converting the file content to the correct encoding.
To decode the content based on the encoding of the file in the IDE and the byte order mark, use
[`ContentRevisionCache.getAsString()`](%gh-ic%/platform/vcs-api/src/com/intellij/openapi/vcs/impl/ContentRevisionCache.java)
with a `null` charset.
If retrieving the content is expensive, for example, because it requires a connection to the VCS server, load it lazily on the first call.

Also implement [`ByteBackedContentRevision`](%gh-ic%/platform/vcs-api/vcs-api-core/src/com/intellij/openapi/vcs/changes/ByteBackedContentRevision.java),
which provides the raw content via `getContentAsBytes()`, so that the IntelliJ Platform doesn't need to encode the string content back to bytes.
Represent revisions of binary files as [`BinaryContentRevision`](%gh-ic%/platform/vcs-api/src/com/intellij/openapi/vcs/changes/BinaryContentRevision.java).
For binary revisions, the result of `getContent()` is undefined, and `getBinaryContent()` returns the content as a byte array.

To represent the current on-disk version of a file, use [`CurrentContentRevision`](%gh-ic%/platform/vcs-api/src/com/intellij/openapi/vcs/changes/CurrentContentRevision.java).

### `VcsRevisionNumber`

A [`VcsRevisionNumber`](%gh-ic%/platform/vcs-api/vcs-api-core/src/com/intellij/openapi/vcs/history/VcsRevisionNumber.java) represents a revision number of a file.
If the VCS stores revision numbers as simple numbers, use the standard `VcsRevisionNumber.Int` or `VcsRevisionNumber.Long` implementations.
If the VCS has a more complex format of revision numbers (for example, a commit hash or a series of numbers delimited with dots), the plugin provides a custom implementation.

### `FilePath`

A [`FilePath`](%gh-ic%/platform/ide-core/src/com/intellij/openapi/vcs/FilePath.java) represents a path to a file or directory on disk or in the VCS repository.
Unlike a [virtual file](virtual_file.md), a `FilePath` can represent a path to a file which doesn't exist on disk.
The main difference between a `FilePath` and a [`java.io.File`](https://docs.oracle.com/en/java/javase/24/docs/api/java.base/java/io/File.html) is that a local `FilePath` caches the `VirtualFile` corresponding to the path, so it can be retrieved without doing a VFS search.

To create instances of `FilePath`, use the methods of
[`VcsContextFactory`](%gh-ic%/platform/vcs-api/shared/src/com/intellij/openapi/vcs/actions/VcsContextFactory.java),
for example, `createFilePath()`.

To create a `FilePath` representing a path in a VCS repository rather than a local path, use `VcsContextFactory.createFilePathOnNonLocal()`.
`FilePath.isNonLocal()` returns `true` for such paths.

## Plugin Components

This section describes the components of a VCS integration plugin, roughly in the order in which they should be implemented.

### `AbstractVcs`

[`AbstractVcs`](%gh-ic%/platform/vcs-api/src/com/intellij/openapi/vcs/AbstractVcs.java) is the main entry point for a VCS plugin, which the IntelliJ Platform uses to retrieve all other services provided by the plugin.
Register the `AbstractVcs` implementation in <include from="snippets.topic" element-id="ep"><var name="ep" value="com.intellij.vcs"/></include> in <path>[plugin.xml](plugin_configuration_file.md)</path>.
For example, the Subversion plugin registers its implementation as follows:

```xml
<extensions defaultExtensionNs="com.intellij">
  <vcs
      name="svn"
      vcsClass="org.jetbrains.idea.svn.SvnVcs"
      displayName="Subversion"
      administrativeAreaName=".svn, _svn"/>
</extensions>
```

The attributes are:

* `name`: the unique internal name of the VCS.
  It must match the name passed to the `AbstractVcs` constructor, which `AbstractVcs.getName()` returns.
* `vcsClass`: the implementation class.
* `displayName`: the name of the VCS displayed in the UI.
* `administrativeAreaName`: the comma-separated names of the directories in which the VCS stores its metadata.
  The IntelliJ Platform uses them to detect directories that are probably under this VCS.

Each VCS feature supported by the plugin is provided by a separate object returned from a getter of `AbstractVcs`.
The default implementations return `null`, which means that the VCS doesn't support the feature.
The main getters are:

* `getChangeProvider()`: [`ChangeProvider`](#changeprovider) tracking local changes in the working copy.
* `getCheckinEnvironment()`: [`CheckinEnvironment`](%gh-ic%/platform/vcs-api/src/com/intellij/openapi/vcs/checkin/CheckinEnvironment.java) committing changes.
* `getRollbackEnvironment()`: [`RollbackEnvironment`](%gh-ic%/platform/vcs-api/src/com/intellij/openapi/vcs/rollback/RollbackEnvironment.java) reverting local changes.
* `getDiffProvider()`: [`DiffProvider`](%gh-ic%/platform/vcs-api/src/com/intellij/openapi/vcs/diff/DiffProvider.java) providing the current and the latest revisions of a file for comparison.
* `getVcsHistoryProvider()`: [`VcsHistoryProvider`](%gh-ic%/platform/vcs-api/src/com/intellij/openapi/vcs/history/VcsHistoryProvider.java) providing the history of a file.
* `getAnnotationProvider()`: [`AnnotationProvider`](%gh-ic%/platform/vcs-api/src/com/intellij/openapi/vcs/annotate/AnnotationProvider.java) providing per-line modification information for a file, like `git blame`.
* `getUpdateEnvironment()`: [`UpdateEnvironment`](%gh-ic%/platform/vcs-api/src/com/intellij/openapi/vcs/update/UpdateEnvironment.java) updating the working copy from the repository.
* `getCommittedChangesProvider()`: [`CommittedChangesProvider`](%gh-ic%/platform/vcs-api/src/com/intellij/openapi/vcs/CommittedChangesProvider.java) loading committed changelists from the repository.
* `getEditFileProvider()`: [`EditFileProvider`](%gh-ic%/platform/vcs-api/src/com/intellij/openapi/vcs/EditFileProvider.java) checking out files for editing in VCSes with an explicit checkout model.

Other features, such as commit and rollback, operate on the local changes reported by the `ChangeProvider`, so implement it first.

### `ChangeProvider`

[`ChangeProvider`](%gh-ic%/platform/vcs-api/src/com/intellij/openapi/vcs/changes/ChangeProvider.java) is responsible for tracking user changes to the working copy, and reporting these changes to the IntelliJ Platform.
An implementation of this interface is returned from [`AbstractVcs.getChangeProvider()`](%gh-ic%/platform/vcs-api/src/com/intellij/openapi/vcs/AbstractVcs.java).

`ChangeProvider` works in tandem with
[`VcsDirtyScopeManager`](%gh-ic%/platform/vcs-api/src/com/intellij/openapi/vcs/changes/VcsDirtyScopeManager.java),
which keeps track of the _dirty scope_: the set of files for which the VCS file status may be out of date.
Files are added to the dirty scope either when they are modified on disk, or when the plugin invalidates their VCS status
by calling `VcsDirtyScopeManager.fileDirty()` or `VcsDirtyScopeManager.dirDirtyRecursively()`.
Call these methods whenever the plugin expects that the VCS status of some files has changed, so that the `ChangeProvider` is called again for these files.

After some files have been added to the dirty scope, the IntelliJ Platform calls `ChangeProvider.getChanges()` in a background thread.
It passes the [`VcsDirtyScope`](%gh-ic%/platform/vcs-api/src/com/intellij/openapi/vcs/changes/VcsDirtyScope.java)
and a [`ChangelistBuilder`](%gh-ic%/platform/vcs-api/src/com/intellij/openapi/vcs/changes/ChangelistBuilder.java),
which serves as a sink to which the `ChangeProvider` feeds the data about the changed files.
The IntelliJ Platform then updates the local changelists and the <control>Changes</control> view from the reported data.

The following diagram shows a refresh after the plugin marks a file as dirty:

```plantuml
@startuml

skinparam DefaultFontName JetBrains Sans
skinparam DefaultFontSize 14

participant "Plugin" as Plugin
participant "VcsDirtyScopeManager" as Manager
participant "IntelliJ Platform\n(ChangeListManager)" as Platform
participant "ChangeProvider" as Provider
participant "ChangelistBuilder" as Builder

Plugin -> Manager: fileDirty(file)
note over Plugin, Manager: or the file is modified on disk
Manager -> Platform: schedule update

== Background thread ==

Platform -> Provider: getChanges(dirtyScope, builder, ...)
Provider -> Provider: query the VCS for the\nstatus of the dirty scope
Provider -> Builder: processChange(change, vcsKey)
Provider -> Builder: processUnversionedFile(filePath)
Provider --> Platform
Platform -> Platform: update local changelists\nand the Changes view

@enduml
```

The `ChangeProvider` retrieves the contents of the dirty scope using `VcsDirtyScope.getDirtyFiles()` and `VcsDirtyScope.getRecursivelyDirtyDirectories()`.
If the VCS can report the local changes for many files at once, request the status of the whole scope in a single VCS call instead of querying files one by one,
as this scales much better for large working copies.
Changes reported outside the dirty scope are ignored.

The `ChangeProvider` reports data to `ChangelistBuilder` using the following methods:

* `processChange()` is called for files which have been checked out (or modified if the VCS doesn't use an explicit checkout model), scheduled for addition or deletion, moved or renamed.
  To put the change into a specific changelist, for example, one synchronized with the VCS changelists, call `processChangeInList()` instead.
* `processUnversionedFile()` is called for files which exist on disk, but are not managed by the VCS, not scheduled for addition, and not ignored.
* `processLocallyDeletedFile()` is called for files which exist in the VCS repository, but do not exist on disk and are not scheduled for deletion.
* `processIgnoredFile()` is called for files which are not managed by the VCS and are ignored, for example, by the `svn:ignore` property in Subversion.
* `processSwitchedFile()` is called for files or directories for which the working copy corresponds to a different branch compared to the working copy of their parent directory.
  Files reported with `processChange()` can also be reported as switched.

If retrieving unversioned or ignored files is much slower than retrieving modified files, load them separately,
so that they don't delay the refresh of local changes.
To do so, provide them with the <include from="snippets.topic" element-id="epLink"><var name="ep" value="com.intellij.vcs.unversionedFilesHolder"/></include>
and <include from="snippets.topic" element-id="epLink"><var name="ep" value="com.intellij.vcs.ignoredFilesHolder"/></include> extension points,
as the Git plugin does.
In this case, the `ChangeProvider` doesn't report these files,
and the holders track the file modifications themselves, as `VcsDirtyScopeManager` serves only the `ChangeProvider`.
