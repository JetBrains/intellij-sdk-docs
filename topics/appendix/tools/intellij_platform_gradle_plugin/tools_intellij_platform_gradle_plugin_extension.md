<!-- Copyright 2000-2026 JetBrains s.r.o. and contributors. Use of this source code is governed by the Apache 2.0 license. -->

# IntelliJ Platform Extension

<link-summary>IntelliJ Platform Gradle Plugin extension.</link-summary>

<include from="tools_intellij_platform_gradle_plugin.md" element-id="faq"/>

The _IntelliJ Platform Gradle Plugin_ introduces a top-level `intellijPlatform` extension.
It consists of sections dedicated to the general Gradle plugin configuration, <path>plugin.xml</path> definition, publishing, signing, and verifying of the output plugin for IntelliJ-based IDEs.


## IntelliJ Platform
{#intellijPlatform}

After the IntelliJ Platform Gradle Plugin is [applied](tools_intellij_platform_gradle_plugin.md#setup), the `intellijPlatform` extension can be used to configure the plugin and common settings of the provided tasks.

**Example:**

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

```kotlin
intellijPlatform {
  buildSearchableOptions = true
  instrumentCode = true
  projectName = project.name
  sandboxContainer = layout.buildDirectory.dir("idea-sandbox")
  subscriptionKey = layout.projectDirectory.file("idea.key")

  pluginConfiguration {
    // ...
  }
  publishing {
    // ...
  }
  signing {
    // ...
  }
  pluginVerification {
    // ...
  }
}
```

</tab>
<tab title="Groovy" group-key="groovy">

```groovy
intellijPlatform {
  buildSearchableOptions = true
  instrumentCode = true
  projectName = project.name
  sandboxContainer = layout.buildDirectory.dir('idea-sandbox')
  subscriptionKey = layout.projectDirectory.file('idea.key')

  pluginConfiguration {
    // ...
  }
  publishing {
    // ...
  }
  signing {
    // ...
  }
  pluginVerification {
    // ...
  }
}
```

</tab>
</tabs>



### `platformPath`
{#intellijPlatform-platformPath}

Provides read-only access to the IntelliJ Platform dependency artifact path.

{type="narrow"}
Access
: Read-only

Type
: `Path`

Default value
: Path of the current IntelliJ Platform


### `productInfo`
{#intellijPlatform-productInfo}

Provides read-only access to the [`ProductInfo`](tools_intellij_platform_gradle_plugin_types.md#ProductInfo) object associated with the IntelliJ Platform dependency configured for the current project.

{type="narrow"}
Access
: Read-only

Type
: [`ProductInfo`](tools_intellij_platform_gradle_plugin_types.md#ProductInfo)

Default value
: [`ProductInfo`](tools_intellij_platform_gradle_plugin_types.md#ProductInfo) of the current IntelliJ Platform


### `autoReload`
{#intellijPlatform-autoReload}

Enables auto-reload of dynamic plugins.
Dynamic plugin will be reloaded automatically when its content is modified.

This allows a much faster development cycle by avoiding a full restart of the development instance after code changes.

{type="narrow"}
Type
: `Property<Boolean>`

Default value
: `true`

See also:
- [](ide_development_instance.md#enabling-auto-reload)
- [Task Awares: `AutoReloadAware`](tools_intellij_platform_gradle_plugin_task_awares.md#AutoReloadAware)


### `buildSearchableOptions`
{#intellijPlatform-buildSearchableOptions}

<secondary-label ref="gradle-plugin-changed-2.15.0"/>

Builds an index of UI components (searchable options) for the plugin.
Controls the execution of the [`buildSearchableOptions`](tools_intellij_platform_gradle_plugin_tasks.md#buildSearchableOptions) task.

The task is skipped automatically when descriptor analysis finds no `Configurable` extension points.
The [`forceBuildSearchableOptions`](tools_intellij_platform_gradle_plugin_gradle_properties.md#forceBuildSearchableOptions) Gradle property overrides both this optimization and an explicit `buildSearchableOptions = false` setting.

{type="narrow"}
Type
: `Property<Boolean>`

Default value
: `true`

See also:
- [Gradle Property: `noSearchableOptionsWarning`](tools_intellij_platform_gradle_plugin_gradle_properties.md#noSearchableOptionsWarning)


### `instrumentCode`
{#intellijPlatform-instrumentCode}

Enables the [code instrumentation](tools_intellij_platform_gradle_plugin_tasks.md#instrumentCode) of the compiled classes.

Controls the execution of the [`instrumentCode`](tools_intellij_platform_gradle_plugin_tasks.md#instrumentCode) task.

{type="narrow"}
Type
: `Property<Boolean>`

Default value
: `true`


### `projectName`
{#intellijPlatform-projectName}

Defines the project name, which is used for creating file structure and the build archive.

{type="narrow"}
Type
: `Property<String>`

Default value
: `project.name`


### `sandboxContainer`
{#intellijPlatform-sandboxContainer}

<secondary-label ref="gradle-plugin-changed-2.12.0"/>
<secondary-label ref="gradle-plugin-changed-2.13.0"/>

The path to the sandbox container where tests and IDE instances read and write data.

The default moved from <path>build/idea-sandbox/</path> to <path>.intellijPlatform/sandbox/</path>, outside the build directory.
The default sandboxes survive `clean`; use [`cleanSandbox`](tools_intellij_platform_gradle_plugin_tasks.md#cleanSandbox) to remove them.

Sandbox paths beneath this container also include the project name.

{type="narrow"}
Type
: `DirectoryProperty`

Default value
: <path>[intellijPlatform.caching.path](#intellijPlatform-caching-path)/sandbox</path>

See also:
- [Tasks: `prepareSandbox`](tools_intellij_platform_gradle_plugin_tasks.md#prepareSandbox)
- [Task Awares: `SandboxAware`](tools_intellij_platform_gradle_plugin_task_awares.md#SandboxAware)


### `subscriptionKey`
{#intellijPlatform-subscriptionKey}

<primary-label ref="gradle-plugin-2.19.0"/>
<secondary-label ref="incubating"/>

Specifies the IntelliJ IDEA subscription key file used by sandbox-producing tasks.
The key file is copied to <path>config/idea.key</path>, and `com.intellij.modules.ultimate` is removed from <path>config/disabled_plugins.txt</path> in each prepared sandbox.
An individual [`PrepareSandboxTask`](tools_intellij_platform_gradle_plugin_tasks.md#prepareSandbox-subscriptionKey) can override this project-level value.
Relative paths supplied through the Gradle property are resolved against the current project directory.

{type="narrow"}
Type
: `RegularFileProperty`

Default value
: [`subscriptionKey`](tools_intellij_platform_gradle_plugin_gradle_properties.md#subscriptionKey) Gradle property


### `splitMode`
{#intellijPlatform-splitMode}

<secondary-label ref="gradle-plugin-changed-2.14.0"/>

> [Split Mode](split_mode_and_remote_development.md) requires the IntelliJ Platform in version `241.14473` or later.
>
{style="warning"}

Allows for checking how a plugin works in remote development mode, when one machine is running the backend part and another is running a frontend part (JetBrains Client) which connects to the backend.

This property allows running the IDE with backend and frontend parts running in separate processes.
Use [`pluginInstallationTarget`](#intellijPlatform-pluginInstallationTarget) to specify whether the developed plugin is installed in the frontend, backend, or both parts.

The dedicated [`runIdeBackend`](tools_intellij_platform_gradle_plugin_tasks.md#runIdeBackend) and [`runIdeFrontend`](tools_intellij_platform_gradle_plugin_tasks.md#runIdeFrontend) tasks can launch the two processes separately.

{type="narrow"}
Type
: `Property<Boolean>`

Default value
: `false`

See also:
- [Task Awares: `SplitModeAware`](tools_intellij_platform_gradle_plugin_task_awares.md#SplitModeAware)


### `pluginInstallationTarget` (formerly `splitModeTarget`)
{#intellijPlatform-pluginInstallationTarget}

<primary-label ref="gradle-plugin-2.14.0"/>

> [Split Mode](split_mode_and_remote_development.md) requires the IntelliJ Platform in version `241.14473` or later.
>
{style="warning"}

Specifies in which part of the product the developed plugin should be installed.
The default is backend-only, but [split plugins](split_mode_and_remote_development.md) often use `BOTH`.
Module projects can also configure this property to control which side receives their plugin dependencies.

{type="narrow"}
Type
: [`Property<PluginInstallationTarget>`](tools_intellij_platform_gradle_plugin_types.md#SplitModeAware-PluginInstallationTarget)

Default value
: [`PluginInstallationTarget.BACKEND`](tools_intellij_platform_gradle_plugin_types.md#SplitModeAware-PluginInstallationTarget)

See also:
- [Task Awares: `SplitModeAware`](tools_intellij_platform_gradle_plugin_task_awares.md#SplitModeAware)


### `splitModeTarget`
{#intellijPlatform-splitModeTarget}

<secondary-label ref="gradle-plugin-changed-2.14.0"/>

Deprecated in favor of [](#intellijPlatform-pluginInstallationTarget) and retained as a compatibility alias.
Use `pluginInstallationTarget` for new configurations.

{type="narrow"}
Type
: `Property<SplitModeTarget>`

Default value
: `SplitModeTarget.BACKEND` (effective default)


## Native Variants
{#intellijPlatform-nativeVariants}

<primary-label ref="gradle-plugin-2.19.0"/>

The `nativeVariants` extension configures OS- and architecture-specific files that are added to plugin distributions.
It is useful when a plugin ships native executables or libraries that differ between target platforms.
Building the variant archives requires the [](tools_intellij_platform_gradle_plugin_plugins.md#platform) plugin.

Enabling native variants activates all six combinations of Linux, macOS, and Windows with the `x86_64` and `arm64` architectures.
Each file collection can be empty, but an empty collection does not disable its corresponding target.

> Native variants require plugin compatibility to start at IntelliJ Platform 2026.1 ([`sinceBuild`](#intellijPlatform-pluginConfiguration-ideaVersion-sinceBuild) `261`) or later.
> Variant preparation fails if the effective `sinceBuild` value is absent or lower than `261`.
>
{style="warning"}

**Example:**

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

```kotlin
intellijPlatform {
  pluginConfiguration.ideaVersion.sinceBuild = "261"

  nativeVariants {
    enabled = true

    linux {
      x86_64.from(layout.projectDirectory.dir("native/linux-x86_64"))
      arm64.from(layout.projectDirectory.dir("native/linux-arm64"))
    }
    mac {
      x86_64.from(layout.projectDirectory.dir("native/mac-x86_64"))
      arm64.from(layout.projectDirectory.dir("native/mac-arm64"))
    }
    windows {
      x86_64.from(layout.projectDirectory.dir("native/windows-x86_64"))
      arm64.from(layout.projectDirectory.dir("native/windows-arm64"))
    }
  }
}
```

</tab>
<tab title="Groovy" group-key="groovy">

```groovy
intellijPlatform {
  pluginConfiguration.ideaVersion.sinceBuild = '261'

  nativeVariants {
    enabled = true

    linux {
      x86_64.from(layout.projectDirectory.dir('native/linux-x86_64'))
      arm64.from(layout.projectDirectory.dir('native/linux-arm64'))
    }
    mac {
      x86_64.from(layout.projectDirectory.dir('native/mac-x86_64'))
      arm64.from(layout.projectDirectory.dir('native/mac-arm64'))
    }
    windows {
      x86_64.from(layout.projectDirectory.dir('native/windows-x86_64'))
      arm64.from(layout.projectDirectory.dir('native/windows-arm64'))
    }
  }
}
```

</tab>
</tabs>

The architecture-specific file collections can also be configured through direct property access, for example, with `windows.x86_64.from(...)`.

The contents of each file collection are copied to the plugin directory in the corresponding distribution while preserving their relative paths.
The patched variant JAR and variant-specific files take precedence over duplicate paths from the shared plugin sandbox.

Each variant also receives a copy of the composed plugin JAR with its <path>META-INF/plugin.xml</path> descriptor adjusted for the target:

- The plugin version is suffixed with `-<os>-<arch>`.
- Dependencies on `com.intellij.modules.os.<os>` and `com.intellij.modules.arch.<arch>` are added if they are not already present.

The [`buildPluginVariants`](tools_intellij_platform_gradle_plugin_tasks.md#buildPluginVariants) task builds all six distributions.
Individual [`buildPluginVariants_<os>_<arch>`](tools_intellij_platform_gradle_plugin_tasks.md#buildPluginVariants-variant-tasks) tasks produce archives with an `-<os>-<arch>` classifier, for example, <path>myPlugin-1.0.0-linux-x86_64.zip</path>.
The corresponding [`preparePluginVariant_<os>_<arch>`](tools_intellij_platform_gradle_plugin_tasks.md#preparePluginVariant) tasks prepare the patched plugin JARs.

The standard `runIde` and split-mode sandboxes, the ordinary Gradle `test` sandbox, the standard `testIdePerformance` sandbox, and custom `intellijPlatformTesting.runIde` sandboxes use the variant matching the operating system and architecture of the Gradle host.
In these native-aware sandboxes, the matching files are overlaid onto the shared sandbox and the patched variant JAR replaces the base plugin JAR.
The base [`prepareSandbox`](tools_intellij_platform_gradle_plugin_tasks.md#prepareSandbox) and [`buildPlugin`](tools_intellij_platform_gradle_plugin_tasks.md#buildPlugin) outputs remain platform-independent.
Custom `testIde`, `testIdeUi`, and `testIdePerformance` sandboxes do not apply a native variant automatically.


### `enabled`
{#intellijPlatform-nativeVariants-enabled}

Enables creation and use of native plugin variants.

{type="narrow"}
Type
: `Property<Boolean>`

Default value
: `false`


### Variant File Collections
{#intellijPlatform-nativeVariants-fileCollections}

Each supported OS and architecture pair exposes a `ConfigurableFileCollection`:

| Operating system | `x86_64` | `arm64` |
|------------------|----------|---------|
| Linux | `linux.x86_64` | `linux.arm64` |
| macOS | `mac.x86_64` | `mac.arm64` |
| Windows | `windows.x86_64` | `windows.arm64` |

{type="narrow"}
Type
: `ConfigurableFileCollection`

Default value
: Empty file collection


## Plugin Configuration
{#intellijPlatform-pluginConfiguration}

Configures the plugin definition and stores values in the `plugin.xml` file.
Data provided to the `intellijPlatform.pluginConfiguration {}` extension is passed to the [`patchPluginXml`](tools_intellij_platform_gradle_plugin_tasks.md#patchPluginXml) task, which augments the <path>plugin.xml</path> file with new values.

Requires the [](tools_intellij_platform_gradle_plugin_plugins.md#platform) plugin to be applied.

**Example:**

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

```kotlin
intellijPlatform {
  // ...

  pluginConfiguration {
    id = "my-plugin-id"
    name = "My Awesome Plugin"
    version = "1.0.0"
    description = "It's an awesome plugin!"
    changeNotes =
      """
      A descriptive release note...
      """.trimIndent()

    productDescriptor {
      // ...
    }
    ideaVersion {
      // ...
    }
    vendor {
      // ...
    }
  }
}
```

</tab>
<tab title="Groovy" group-key="groovy">

```groovy
intellijPlatform {
  // ...

  pluginConfiguration {
    id = 'my-plugin-id'
    name = 'My Awesome Plugin'
    version = '1.0.0'
    description = 'It\'s an awesome plugin!'
    changeNotes =
      """
      A descriptive release note...
      """.stripIndent()

    productDescriptor {
      // ...
    }
    ideaVersion {
      // ...
    }
    vendor {
      // ...
    }
  }
}
```

</tab>
</tabs>


See also:
- [](#intellijPlatform-pluginConfiguration-productDescriptor)
- [](#intellijPlatform-pluginConfiguration-ideaVersion)
- [](#intellijPlatform-pluginConfiguration-vendor)


### `id`
{#intellijPlatform-pluginConfiguration-id}

The plugin's unique identifier.
This should mirror the structure of fully qualified Java packages and must remain distinct from the IDs of existing plugins.
This ID is a technical descriptor used not only within the IDE, but also on [JetBrains Marketplace](https://plugins.jetbrains.com/).

Please restrict input to characters, numbers, and `.`/`-`/`_` symbols, and aim for a concise length.

The provided value will populate the [`<id>`](plugin_configuration_file.md#idea-plugin__id) element.

{type="narrow"}
Type
: `Property<String>`

See also:
- [Tasks: `patchPluginXml.pluginId`](tools_intellij_platform_gradle_plugin_tasks.md#patchPluginXml-pluginId)


### `name`
{#intellijPlatform-pluginConfiguration-name}

The plugin's display name, visible to users.
It should use Title Case.

The provided value is used to populate the [`<name>`](plugin_configuration_file.md#idea-plugin__name) element.

{type="narrow"}
Type
: `Property<String>`

See also:
- [Tasks: `patchPluginXml.pluginName`](tools_intellij_platform_gradle_plugin_tasks.md#patchPluginXml-pluginName)


### `version`
{#intellijPlatform-pluginConfiguration-version}

The plugin version, presented in the Plugins settings dialog and on its JetBrains Marketplace page.

For plugins uploaded to the JetBrains Marketplace, [semantic versioning](https://plugins.jetbrains.com/docs/marketplace/semver.html) must be adhered to.

The provided value is used as a [`<version>`](plugin_configuration_file.md#idea-plugin__version) element.

{type="narrow"}
Type
: `Property<String>`

Default value
: `project.version`, or empty when the project version is `unspecified`

See also:
- [Tasks: `patchPluginXml.pluginVersion`](tools_intellij_platform_gradle_plugin_tasks.md#patchPluginXml-pluginVersion)


### `description`
{#intellijPlatform-pluginConfiguration-description}

The plugin description, which is presented on the JetBrains Marketplace plugin page and in the Plugins settings dialog.
Basic HTML elements such as text formatting, paragraphs, and lists are permitted.

The description content is automatically enclosed in `<![CDATA[... ]]>`.

The provided value is used to populate the [`<description>`](plugin_configuration_file.md#idea-plugin__description) element.

{type="narrow"}
Type
: `Property<String>`

See also:
- [Tasks: `patchPluginXml.pluginDescription`](tools_intellij_platform_gradle_plugin_tasks.md#patchPluginXml-pluginDescription)


### `changeNotes`
{#intellijPlatform-pluginConfiguration-changeNotes}

A concise summary of new features, bug fixes, and alterations provided in the latest plugin version.
These change notes will be displayed on the JetBrains Marketplace plugin page and in the Plugins settings dialog.
Basic HTML elements such as text formatting, paragraphs, and lists are permitted.

The change notes content is automatically enclosed in `<![CDATA[... ]]>`.

The provided value is used to populate the [`<change-notes>`](plugin_configuration_file.md#idea-plugin__change-notes) element.

{type="narrow"}
Type
: `Property<String>`

See also:
- [Tasks: `patchPluginXml.changeNotes`](tools_intellij_platform_gradle_plugin_tasks.md#patchPluginXml-changeNotes)

If the Gradle Changelog Plugin (`org.jetbrains.changelog`) is applied, this value defaults to the rendered changelog entry for the current plugin version, or to the unreleased entry when no matching version exists.
The entry is rendered as HTML without a header or empty sections.
The IntelliJ Platform Gradle Plugin also configures the Changelog Plugin defaults for empty groups and the repository URL from `pluginRepositoryUrl`.


## Product Descriptor
{#intellijPlatform-pluginConfiguration-productDescriptor}

A part of the [](#intellijPlatform-pluginConfiguration) which describes the `product-descriptor` element.

**Example:**

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

```kotlin
intellijPlatform {
  // ...

  pluginConfiguration {
    // ...

    productDescriptor {
      code = "MY_CODE"
      releaseDate = "20240217"
      releaseVersion = "20241"
      optional = false
      eap = false
    }
  }
}
```

</tab>
<tab title="Groovy" group-key="groovy">

```groovy
intellijPlatform {
  // ...

  pluginConfiguration {
    // ...

    productDescriptor {
      code = 'MY_CODE'
      releaseDate = '20240217'
      releaseVersion = '20241'
      optional = false
      eap = false
    }
  }
}
```

</tab>
</tabs>


See also:
- [How to add required parameters for paid plugins](https://plugins.jetbrains.com/docs/marketplace/add-required-parameters.html)


### `code`
{#intellijPlatform-pluginConfiguration-productDescriptor-code}

The product code for the plugin, used in the JetBrains Sales System.
The value must be pre-approved by JetBrains and must adhere to [specified requirements](https://plugins.jetbrains.com/docs/marketplace/add-required-parameters.html).

The provided value is used for a `<product-descriptor code="">` element attribute.

{type="narrow"}
Type
: `Property<String>`

See also:
- [Tasks: `patchPluginXml.productDescriptorCode`](tools_intellij_platform_gradle_plugin_tasks.md#patchPluginXml-productDescriptorCode)
- [Plugin Configuration File: `product-descriptor`](plugin_configuration_file.md#idea-plugin__product-descriptor)


### `releaseDate`
{#intellijPlatform-pluginConfiguration-productDescriptor-releaseDate}

The release date of the major version, formatted as `YYYYMMDD`.

The provided value is used for the `<product-descriptor release-date="">` element attribute.

{type="narrow"}
Type
: `Property<String>`

See also:
- [Tasks: `patchPluginXml.productDescriptorReleaseDate`](tools_intellij_platform_gradle_plugin_tasks.md#patchPluginXml-productDescriptorReleaseDate)
- [Plugin Configuration File: `product-descriptor`](plugin_configuration_file.md#idea-plugin__product-descriptor)


### `releaseVersion`
{#intellijPlatform-pluginConfiguration-productDescriptor-releaseVersion}

The major version, represented in a specific numerical format.

The provided value is used for the `<product-descriptor release-version="">` element attribute.

{type="narrow"}
Type
: `Property<String>`

See also:
- [Tasks: `patchPluginXml.productDescriptorReleaseVersion`](tools_intellij_platform_gradle_plugin_tasks.md#patchPluginXml-productDescriptorReleaseVersion)
- [Plugin Configuration File: `product-descriptor`](plugin_configuration_file.md#idea-plugin__product-descriptor)


### `optional`
{#intellijPlatform-pluginConfiguration-productDescriptor-optional}

The boolean value that indicates if the plugin is a [Freemium](https://plugins.jetbrains.com/docs/marketplace/freemium.html) plugin.

The provided value is used for the `<product-descriptor optional="">` element attribute.

{type="narrow"}
Type
: `Property<Boolean>`

Default value
: Unset

See also:
- [Tasks: `patchPluginXml.productDescriptorOptional`](tools_intellij_platform_gradle_plugin_tasks.md#patchPluginXml-productDescriptorOptional)
- [Plugin Configuration File: `product-descriptor`](plugin_configuration_file.md#idea-plugin__product-descriptor)


### `eap`
{#intellijPlatform-pluginConfiguration-productDescriptor-eap}

Specifies the boolean value determining whether the plugin is an EAP release.

The provided value is used for the `<product-descriptor eap="">` element attribute.

{type="narrow"}
Type
: `Property<Boolean>`

Default value
: Unset

See also:
- [Tasks: `patchPluginXml.productDescriptorEap`](tools_intellij_platform_gradle_plugin_tasks.md#patchPluginXml-productDescriptorEap)
- [Plugin Configuration File: `product-descriptor`](plugin_configuration_file.md#idea-plugin__product-descriptor)


## Idea Version
{#intellijPlatform-pluginConfiguration-ideaVersion}

A part of the [](#intellijPlatform-pluginConfiguration) which describes the [`<idea-version>`](plugin_configuration_file.md#idea-plugin__idea-version) element.

**Example:**

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

```kotlin
intellijPlatform {
  // ...

  pluginConfiguration {
    // ...

    ideaVersion {
      sinceBuild = "241"
      untilBuild = "241.*"
    }
  }
}
```

</tab>
<tab title="Groovy" group-key="groovy">

```groovy
intellijPlatform {
  // ...

  pluginConfiguration {
    // ...

    ideaVersion {
      sinceBuild = '241'
      untilBuild = '241.*'
    }
  }
}
```

</tab>
</tabs>


See also:

- [](build_number_ranges.md)

### `sinceBuild`
{#intellijPlatform-pluginConfiguration-ideaVersion-sinceBuild}

<secondary-label ref="gradle-plugin-changed-2.14.0"/>

The earliest IDE version that is compatible with the plugin.

The provided value is used for the `<idea-version since-build=""/>` element attribute.

When [`nativeVariants`](#intellijPlatform-nativeVariants) are enabled, the effective value must resolve to `261` (IntelliJ Platform 2026.1) or later.

The default is the `MAJOR` build number of the currently selected IntelliJ Platform, like `233`, rather than `MAJOR.MINOR`.

{type="narrow"}
Type
: `Property<String>`

Default value
: `MAJOR`

See also:
- [Tasks: `patchPluginXml.sinceBuild`](tools_intellij_platform_gradle_plugin_tasks.md#patchPluginXml-sinceBuild)


### `untilBuild`
{#intellijPlatform-pluginConfiguration-ideaVersion-untilBuild}

<secondary-label ref="gradle-plugin-changed-2.6.0"/>

The latest IDE version that is compatible with the plugin.
An undefined value signifies compatibility with all IDEs starting from the version mentioned in `since-build`,
including potential future builds that may cause compatibility issues.

The provided value is used for the `<idea-version until-build=""/>` element attribute.

The extension no longer assigns a default value (previously `MAJOR.*`).
To configure an upper compatibility bound, set a value such as `233.*` explicitly.

The `until-build` attribute can be unset by providing `provider { null }` as a value:

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

```kotlin
intellijPlatform {
  pluginConfiguration {
    ideaVersion {
      untilBuild = provider { null }
    }
  }
}
```

</tab>

<tab title="Groovy" group-key="groovy">

```groovy
intellijPlatform {
  pluginConfiguration {
    ideaVersion {
      untilBuild = provider { null }
    }
  }
}
```

</tab>
</tabs>

{type="narrow"}
Type
: `Property<String>`

Default value
: Unset

See also:
- [Tasks: `patchPluginXml.untilBuild`](tools_intellij_platform_gradle_plugin_tasks.md#patchPluginXml-untilBuild)


## Vendor
{#intellijPlatform-pluginConfiguration-vendor}

A part of the [](#intellijPlatform-pluginConfiguration) which describes the [`<vendor>`](plugin_configuration_file.md#idea-plugin__vendor) element.

**Example:**

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

```kotlin
intellijPlatform {
  // ...

  pluginConfiguration {
    // ...

    vendor {
      name = "JetBrains"
      email = "hello@jetbrains.com"
      url = "https://www.jetbrains.com"
    }
  }
}
```

</tab>
<tab title="Groovy" group-key="groovy">

```groovy
intellijPlatform {
  // ...

  pluginConfiguration {
    // ...

    vendor {
      name = 'JetBrains'
      email = 'hello@jetbrains.com'
      url = 'https://www.jetbrains.com'
    }
  }
}
```

</tab>
</tabs>


### `name`
{#intellijPlatform-pluginConfiguration-vendor-name}

The name of the vendor or the organization ID (if created), as displayed in the <control>Plugins</control> settings dialog and on the JetBrains Marketplace plugin page.

The provided value is used as the value of the [`<vendor>`](plugin_configuration_file.md#idea-plugin__vendor) element.

{type="narrow"}
Type
: `Property<String>`

See also:
- [Tasks: `patchPluginXml.vendorName`](tools_intellij_platform_gradle_plugin_tasks.md#patchPluginXml-vendorName)


### `email`
{#intellijPlatform-pluginConfiguration-vendor-email}

The email address of the vendor.

The provided value is used for the `<vendor email="">` element attribute.

{type="narrow"}
Type
: `Property<String>`

See also:
- [Tasks: `patchPluginXml.vendorEmail`](tools_intellij_platform_gradle_plugin_tasks.md#patchPluginXml-vendorEmail)


### `url`
{#intellijPlatform-pluginConfiguration-vendor-url}

The URL to the vendor's homepage.

The provided value is used for the `<vendor url="">` element attribute.

{type="narrow"}
Type
: `Property<String>`

See also:
- [Tasks: `patchPluginXml.vendorUrl`](tools_intellij_platform_gradle_plugin_tasks.md#patchPluginXml-vendorUrl)



## Caching
{#intellijPlatform-caching}

<primary-label ref="gradle-plugin-2.8.0"/>

Configures caching related to resolving IntelliJ Platform dependencies and storing plugin-generated artifacts.

The caching extension provides:
- Project cache path used by the IntelliJ Platform Gradle Plugin.
- IDEs sub-extension to control caching of downloaded IDEs (enable/disable, storage path, IDE directories naming).

Example:

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

```kotlin
intellijPlatform {
  // ...

  caching {
    ides {
      enabled.set(true)
      // path = layout.buildDirectory.dir("ides-cache")
      // Customize directory name for a resolved IDE
      name.set { requested -> "${requested.type}-${requested.version}-${requested.productMode}" }
    }
  }
}
```

</tab>
<tab title="Groovy" group-key="groovy">

```groovy
intellijPlatform {
  // ...

  caching {
    ides {
      enabled = true
      // path = layout.buildDirectory.dir('ides-cache')
      // Customize directory name for a resolved IDE
      name = { requested ->
        "${requested.type}-${requested.version}-${requested.productMode}".toString()
      } as kotlin.jvm.functions.Function1
    }
  }
}
```

</tab>
</tabs>



### `path`
{#intellijPlatform-caching-path}

Provides read-only access to the IntelliJ Platform project cache location.

The IntelliJ Platform cache is used for storing IntelliJ Platform Gradle Plugin-specific files, such as:
- XML files generated for the [`localPlatformArtifacts()`](tools_intellij_platform_gradle_plugin_repositories_extension.md#additional-repositories) local Ivy repository
- coroutines Java agent file resolved for tasks using [`CoroutinesJavaAgentAware`](tools_intellij_platform_gradle_plugin_task_awares.md#CoroutinesJavaAgentAware)
- extracted IntelliJ Platform archives instead of using Gradle cache
- serialized IDE layout indices used for bundled plugin and module dependency resolution

This path is read-only and finalized when the extension is registered.
Configure it with the [`org.jetbrains.intellij.platform.intellijPlatformCache`](tools_intellij_platform_gradle_plugin_gradle_properties.md#intellijPlatformCache) Gradle property rather than assigning it in the extension.

{type="narrow"}
Access
: Read-only

Type
: `DirectoryProperty`

Default value
: <path>[rootProject]/.intellijPlatform/</path>


## Caching IDEs
{#intellijPlatform-caching-ides}

<primary-label ref="gradle-plugin-2.8.0"/>

Controls caching of IntelliJ Platform IDE distributions downloaded by the plugin.

Example:

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

```kotlin
intellijPlatform.caching.ides {
  enabled = false
  path = layout.projectDirectory.dir(".intellijPlatform/ides")
  name = { requested -> "${requested.type}-${requested.version}-${requested.productMode}" }
}
```

</tab>
<tab title="Groovy" group-key="groovy">

```groovy
intellijPlatform.caching.ides {
  enabled = false
  path = layout.projectDirectory.dir('.intellijPlatform/ides')
  name = { requested ->
    "${requested.type}-${requested.version}-${requested.productMode}".toString()
  } as kotlin.jvm.functions.Function1
}
```

</tab>
</tabs>


#### `enabled`
{#intellijPlatform-caching-ides-enabled}

<secondary-label ref="gradle-plugin-changed-2.10.5"/>

Indicates whether caching for IntelliJ Platform IDEs is enabled globally.
Individual dependency declarations can override this value with `useCache`.

The default comes from the [`intellijPlatformIdesCacheEnabled`](tools_intellij_platform_gradle_plugin_gradle_properties.md#intellijPlatformIdesCacheEnabled) Gradle property.
Caching remains disabled by default.

{type="narrow"}
Type
: `Property<Boolean>`

Default value
: [`intellijPlatformIdesCacheEnabled`](tools_intellij_platform_gradle_plugin_gradle_properties.md#intellijPlatformIdesCacheEnabled) Gradle property (`false` by default)


#### `path`
{#intellijPlatform-caching-ides-path}

The cache root directory for storing downloaded IDEs.

{type="narrow"}
Type
: `DirectoryProperty`

Default value
: <path>[intellijPlatform.caching.path](#intellijPlatform-caching-path)/ides/</path>

See also:
- [Gradle Property: `intellijPlatformIdesCache`](tools_intellij_platform_gradle_plugin_gradle_properties.md#intellijPlatformIdesCache)


#### `name`
{#intellijPlatform-caching-ides-name}

<secondary-label ref="gradle-plugin-changed-2.14.0"/>

Function that returns a cache directory name for a given requested IntelliJ Platform artifact.
The default appends the lowercase product mode for backend and frontend requests to keep their writable IDE homes separate.
Custom naming functions should also distinguish product modes.

{type="narrow"}
Type
: `Property<(RequestedIntelliJPlatform) -> String>`

Default value
: `$type-$version` for `MONOLITH`; `$type-$version-backend` or `$type-$version-frontend` otherwise

See also:
- [Types: `RequestedIntelliJPlatform`](tools_intellij_platform_gradle_plugin_types.md#RequestedIntelliJPlatform)


## Publishing
{#intellijPlatform-publishing}

Configures the publishing process of the plugin.
All values are passed to the [](tools_intellij_platform_gradle_plugin_tasks.md#publishPlugin) task.
When the Gradle Changelog Plugin is applied, `publishPlugin` also depends on `patchChangelog`.

Requires the [](tools_intellij_platform_gradle_plugin_plugins.md#platform) plugin to be applied.

**Example:**

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

```kotlin
intellijPlatform {
  // ...

  publishing {
    host = "https://plugins.jetbrains.com"
    token = providers.environmentVariable("PUBLISH_TOKEN")
    channels = listOf("default")
    ideServices = false
    hidden = false
  }
}
```

</tab>
<tab title="Groovy" group-key="groovy">

```groovy
intellijPlatform {
  // ...

  publishing {
    host = 'https://plugins.jetbrains.com'
    token = providers.environmentVariable('PUBLISH_TOKEN')
    channels = ['default']
    ideServices = false
    hidden = false
  }
}
```

</tab>
</tabs>



### `host`
{#intellijPlatform-publishing-host}

The hostname used for publishing the plugin.

{type="narrow"}
Type
: `Property<String>`

Default value
: `https://plugins.jetbrains.com`

See also:
- [Tasks: `publishPlugin.host`](tools_intellij_platform_gradle_plugin_tasks.md#publishPlugin-host)


### `token`
{#intellijPlatform-publishing-token}

Authorization token.
Defaults to the `PUBLISH_TOKEN` environment variable.

{type="narrow"}
Type
: `Property<String>`

Required
: yes

Default value
: `PUBLISH_TOKEN` environment variable

See also:
- [Tasks: `publishPlugin.token`](tools_intellij_platform_gradle_plugin_tasks.md#publishPlugin-token)


### `channels`
{#intellijPlatform-publishing-channels}

A list of channel names to upload plugin to.

{type="narrow"}
Type
: `ListProperty<String>`

Default value:
: `listOf("default")`

See also:
- [Tasks: `publishPlugin.channels`](tools_intellij_platform_gradle_plugin_tasks.md#publishPlugin-channels)


### `ideServices`
{#intellijPlatform-publishing-ideServices}

Specify if the [IDE Services](https://www.jetbrains.com/ide-services/) plugin repository service should be used.

{type="narrow"}
Type
: `Property<Boolean>`

Default value
: `false`

See also:
- [Tasks: `publishPlugin.ideServices`](tools_intellij_platform_gradle_plugin_tasks.md#publishPlugin-ideServices)


### `hidden`
{#intellijPlatform-publishing-hidden}

Publish the plugin update and mark it as hidden to prevent public visibility after approval.

{type="narrow"}
Type
: `Property<Boolean>`

Default value
: `false`

See also:
- [Tasks: `publishPlugin.hidden`](tools_intellij_platform_gradle_plugin_tasks.md#publishPlugin-hidden)
- [Hidden release](https://plugins.jetbrains.com/docs/marketplace/hidden-plugin.html)


## Signing
{#intellijPlatform-signing}

Plugin signing configuration.

Requires the [](tools_intellij_platform_gradle_plugin_plugins.md#platform) plugin to be applied.

**Example:**

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

```kotlin
intellijPlatform {
  // ...

  signing {
    cliPath = file("/path/to/marketplace-zip-signer-cli.jar")
    keyStore = file("/path/to/keyStore.ks")
    keyStorePassword = "..."
    keyStoreKeyAlias = "..."
    keyStoreType = "..."
    keyStoreProviderName = "..."
    privateKey = "..."
    privateKeyFile = file("/path/to/private.pem")
    password = "..."
    certificateChain = "..."
    certificateChainFile = file("/path/to/chain.crt")
  }
}
```

</tab>
<tab title="Groovy" group-key="groovy">

```groovy
intellijPlatform {
  // ...

  signing {
    cliPath = file('/path/to/marketplace-zip-signer-cli.jar')
    keyStore = file('/path/to/keyStore.ks')
    keyStorePassword = '...'
    keyStoreKeyAlias = '...'
    keyStoreType = '...'
    keyStoreProviderName = '...'
    privateKey = '...'
    privateKeyFile = file('/path/to/private.pem')
    password = '...'
    certificateChain = '...'
    certificateChainFile = file('/path/to/chain.crt')
  }
}
```

</tab>
</tabs>


See also:
- [](plugin_signing.md)
- [Tasks: `signPlugin`](tools_intellij_platform_gradle_plugin_tasks.md#signPlugin)
- [Task Awares: `SigningAware`](tools_intellij_platform_gradle_plugin_task_awares.md#SigningAware)
- [Marketplace ZIP Signer](https://github.com/JetBrains/marketplace-zip-signer)


### `cliPath`
{#intellijPlatform-signing-cliPath}

A path to the local Marketplace ZIP Signer CLI tool to be used.

{type="narrow"}
Type
: `RegularFileProperty`

See also:
- [Task Awares: `SigningAware`](tools_intellij_platform_gradle_plugin_task_awares.md#SigningAware)


### `keyStore`
{#intellijPlatform-signing-keyStore}

KeyStore file path.
Refers to `ks` CLI option.

{type="narrow"}
Type
: `RegularFileProperty`

See also:
- [Tasks: `signPlugin.keyStore`](tools_intellij_platform_gradle_plugin_tasks.md#signPlugin-keyStore)


### `keyStorePassword`
{#intellijPlatform-signing-keyStorePassword}

KeyStore password.
Refers to `ks-pass` CLI option.

{type="narrow"}
Type
: `Property<String>`

See also:
- [Tasks: `signPlugin.keyStorePassword`](tools_intellij_platform_gradle_plugin_tasks.md#signPlugin-keyStorePassword)


### `keyStoreKeyAlias`
{#intellijPlatform-signing-keyStoreKeyAlias}

KeyStore key alias.
Refers to `ks-key-alias` CLI option.

{type="narrow"}
Type
: `Property<String>`

See also:
- [Tasks: `signPlugin.keyStoreKeyAlias`](tools_intellij_platform_gradle_plugin_tasks.md#signPlugin-keyStoreKeyAlias)


### `keyStoreType`
{#intellijPlatform-signing-keyStoreType}

KeyStore type.
Refers to `ks-type` CLI option.

{type="narrow"}
Type
: `Property<String>`

See also:
- [Tasks: `signPlugin.keyStoreType`](tools_intellij_platform_gradle_plugin_tasks.md#signPlugin-keyStoreType)


### `keyStoreProviderName`
{#intellijPlatform-signing-keyStoreProviderName}

JCA KeyStore Provider name.
Refers to `ks-provider-name` CLI option.

{type="narrow"}
Type
: `Property<String>`

See also:
- [Tasks: `signPlugin.keyStoreProviderName`](tools_intellij_platform_gradle_plugin_tasks.md#signPlugin-keyStoreProviderName)


### `privateKey`
{#intellijPlatform-signing-privateKey}

Encoded private key in the PEM format.
Refers to `key` CLI option.

Takes precedence over the [](#intellijPlatform-signing-privateKeyFile) property.
Defaults to the `PRIVATE_KEY` environment variable when `privateKeyFile` is not set.

{type="narrow"}
Type
: `Property<String>`

Default value
: `PRIVATE_KEY` environment variable

See also:
- [Tasks: `signPlugin.privateKey`](tools_intellij_platform_gradle_plugin_tasks.md#signPlugin-privateKey)


### `privateKeyFile`
{#intellijPlatform-signing-privateKeyFile}

A file with an encoded private key in the PEM format.
Refers to `key-file` CLI option.

{type="narrow"}
Type
: `RegularFileProperty`

See also:
- [Tasks: `signPlugin.privateKeyFile`](tools_intellij_platform_gradle_plugin_tasks.md#signPlugin-privateKeyFile)


### `password`
{#intellijPlatform-signing-password}

Password required to decrypt the private key.
Refers to `key-pass` CLI option.
Defaults to the `PRIVATE_KEY_PASSWORD` environment variable.

{type="narrow"}
Type
: `Property<String>`

Default value
: `PRIVATE_KEY_PASSWORD` environment variable

See also:
- [Tasks: `signPlugin.password`](tools_intellij_platform_gradle_plugin_tasks.md#signPlugin-password)


### `certificateChain`
{#intellijPlatform-signing-certificateChain}

A string containing X509 certificates.
The first certificate from the chain will be used as a certificate authority (CA).
Refers to `cert` CLI option.

Takes precedence over the [](#intellijPlatform-signing-certificateChainFile) property.
Defaults to the `CERTIFICATE_CHAIN` environment variable when `certificateChainFile` is not set.

{type="narrow"}
Type
: `Property<String>`

Default value
: `CERTIFICATE_CHAIN` environment variable

See also:
- [Tasks: `signPlugin.certificateChain`](tools_intellij_platform_gradle_plugin_tasks.md#signPlugin-certificateChain)


### `certificateChainFile`
{#intellijPlatform-signing-certificateChainFile}

Path to the file containing X509 certificates.
The first certificate from the chain will be used as a certificate authority (CA).
Refers to `cert-file` CLI option.

{type="narrow"}
Type
: `RegularFileProperty`

See also:
- [Tasks: `signPlugin.certificateChainFile`](tools_intellij_platform_gradle_plugin_tasks.md#signPlugin-certificateChainFile)


## Verify Plugin
{#intellijPlatform-pluginVerification}

IntelliJ Plugin Verifier CLI tool configuration.

Requires the [](tools_intellij_platform_gradle_plugin_plugins.md#platform) plugin to be applied.

**Example:**

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

```kotlin
import org.jetbrains.intellij.platform.gradle.tasks.VerifyPluginTask

intellijPlatform {
  // ...

  pluginVerification {
    cliPath = file("/path/to/plugin-verifier-cli.jar")
    freeArgs = listOf("foo", "bar")
    failureLevel = VerifyPluginTask.FailureLevel.ALL
    verificationReportsDirectory = layout.buildDirectory.dir("reports/pluginVerifier")
    verificationReportsFormats = VerifyPluginTask.VerificationReportsFormats.ALL
    externalPrefixes = listOf("com.example")
    teamCityOutputFormat = false
    subsystemsToCheck = VerifyPluginTask.Subsystems.ALL
    useBundledRuntime = true
    ignoredProblemsFile = file("/path/to/ignoredProblems.txt")

    ides {
      // ...
    }
  }
}
```

</tab>
<tab title="Groovy" group-key="groovy">

```groovy
import org.jetbrains.intellij.platform.gradle.tasks.VerifyPluginTask

intellijPlatform {
  // ...

  pluginVerification {
    cliPath = file('/path/to/plugin-verifier-cli.jar')
    freeArgs = ['foo', 'bar']
    failureLevel = VerifyPluginTask.FailureLevel.ALL
    verificationReportsDirectory = layout.buildDirectory.dir('reports/pluginVerifier')
    verificationReportsFormats = VerifyPluginTask.VerificationReportsFormats.ALL
    externalPrefixes = ['com.example']
    teamCityOutputFormat = false
    subsystemsToCheck = VerifyPluginTask.Subsystems.ALL
    useBundledRuntime = true
    ignoredProblemsFile = file('/path/to/ignoredProblems.txt')

    ides {
      // ...
    }
  }
}
```

</tab>
</tabs>


See also:
- [](verifying_plugin_compatibility.md)
- [Tasks: `verifyPlugin`](tools_intellij_platform_gradle_plugin_tasks.md#verifyPlugin)
- [Task Awares: `PluginVerifierAware`](tools_intellij_platform_gradle_plugin_task_awares.md#PluginVerifierAware)
- [](#intellijPlatform-pluginVerification-ides)
- [IntelliJ Plugin Verifier CLI](https://github.com/JetBrains/intellij-plugin-verifier)


### `cliPath`
{#intellijPlatform-pluginVerification-cliPath}

A path to the local IntelliJ Plugin Verifier CLI tool to be used.

{type="narrow"}
Type
: `RegularFileProperty`

See also:
- [Task Awares: `PluginVerifierAware`](tools_intellij_platform_gradle_plugin_task_awares.md#PluginVerifierAware)


### `failureLevel`
{#intellijPlatform-pluginVerification-failureLevel}

<secondary-label ref="gradle-plugin-changed-2.15.0"/>

Defines the verification level at which the task should fail if any reported issue matches.

The defaults also include `INTERNAL_API_USAGES` and `OVERRIDE_ONLY_API_USAGES`, in addition to `COMPATIBILITY_PROBLEMS`.
An upgrade can therefore fail verification for issues that did not fail the build with earlier defaults.

{type="narrow"}
Type
: [`ListProperty<FailureLevel>`](tools_intellij_platform_gradle_plugin_types.md#FailureLevel)

Default value
: [`FailureLevel.COMPATIBILITY_PROBLEMS`](tools_intellij_platform_gradle_plugin_types.md#FailureLevel), [`FailureLevel.INTERNAL_API_USAGES`](tools_intellij_platform_gradle_plugin_types.md#FailureLevel), [`FailureLevel.OVERRIDE_ONLY_API_USAGES`](tools_intellij_platform_gradle_plugin_types.md#FailureLevel)

See also:
- [Tasks: `verifyPlugin.failureLevel`](tools_intellij_platform_gradle_plugin_tasks.md#verifyPlugin-failureLevel)


### `externalPrefixes`
{#intellijPlatform-pluginVerification-externalPrefixes}

The list of class prefixes from the external libraries.
The Plugin Verifier will not report `No such class` for classes of these packages.

{type="narrow"}
Type
: `ListProperty<String>`

See also:
- [Tasks: `verifyPlugin.externalPrefixes`](tools_intellij_platform_gradle_plugin_tasks.md#verifyPlugin-externalPrefixes)


### `freeArgs`
{#intellijPlatform-pluginVerification-freeArgs}

The list of free arguments is passed directly to the IntelliJ Plugin Verifier CLI tool.

They can be used in addition to the arguments that are provided by dedicated options.

{type="narrow"}
Type
: `ListProperty<String>`

See also:
- [Tasks: `verifyPlugin.freeArgs`](tools_intellij_platform_gradle_plugin_tasks.md#verifyPlugin-freeArgs)


### `ignoredProblemsFile`
{#intellijPlatform-pluginVerification-ignoredProblemsFile}

A file that contains a list of problems that will be ignored in a report.

{type="narrow"}
Type
: `RegularFileProperty`

See also:
- [Tasks: `verifyPlugin.ignoredProblemsFile`](tools_intellij_platform_gradle_plugin_tasks.md#verifyPlugin-ignoredProblemsFile)


### `subsystemsToCheck`
{#intellijPlatform-pluginVerification-subsystemsToCheck}

Which subsystems of the IDE should be checked.

{type="narrow"}
Type
: `Property<Subsystems>`

Default value
: [`Subsystems.ALL`](tools_intellij_platform_gradle_plugin_types.md#Subsystems)

See also:
- [Tasks: `verifyPlugin.subsystemsToCheck`](tools_intellij_platform_gradle_plugin_tasks.md#verifyPlugin-subsystemsToCheck)


### `teamCityOutputFormat`
{#intellijPlatform-pluginVerification-teamCityOutputFormat}

A flag that controls the output format.
If set to `true`, the [TeamCity](https://www.jetbrains.com/teamcity/) compatible output will be returned to stdout.

{type="narrow"}
Type
: `Property<Boolean>`

Default value
: `false`

See also:
- [Tasks: `verifyPlugin.teamCityOutputFormat`](tools_intellij_platform_gradle_plugin_tasks.md#verifyPlugin-teamCityOutputFormat)


### `useBundledRuntime`
{#intellijPlatform-pluginVerification-useBundledRuntime}

<primary-label ref="gradle-plugin-2.19.0"/>

Controls whether the IntelliJ Plugin Verifier resolves plugin classes against the JetBrains Runtime bundled with each verified IDE.
When enabled, no `-runtime-dir` option is passed to the verifier.
The task's resolved runtime, normally associated with the build's IntelliJ Platform, is exposed through `JAVA_HOME` as a fallback for IDEs without a bundled runtime.

When disabled, that runtime is passed with `-runtime-dir` and used for every verified IDE, restoring the behavior before `2.19.0`.

This extension property supplies the convention for the plugin-provided [`verifyPlugin`](tools_intellij_platform_gradle_plugin_tasks.md#verifyPlugin) task.
An explicit assignment to the task's [`useBundledRuntime`](tools_intellij_platform_gradle_plugin_tasks.md#verifyPlugin-useBundledRuntime) property takes precedence.

{type="narrow"}
Type
: `Property<Boolean>`

Default value
: `true`

See also:
- [Tasks: `verifyPlugin.useBundledRuntime`](tools_intellij_platform_gradle_plugin_tasks.md#verifyPlugin-useBundledRuntime)


### `verificationReportsDirectory`
{#intellijPlatform-pluginVerification-verificationReportsDirectory}

The path to the directory where verification reports will be saved.

{type="narrow"}
Type
: `DirectoryProperty`

Default value
: <path>[buildDirectory]/reports/pluginVerifier</path>

See also:
- [Tasks: `verifyPlugin.verificationReportsDirectory`](tools_intellij_platform_gradle_plugin_tasks.md#verifyPlugin-verificationReportsDirectory)


### `verificationReportsFormats`
{#intellijPlatform-pluginVerification-verificationReportsFormats}

The output formats of the verification reports.
When `failureLevel` includes `FailureLevel.NOT_DYNAMIC`, a Markdown report is requested additionally because it records dynamic plugin eligibility.

{type="narrow"}
Type
: `ListProperty<VerificationReportsFormats>`

Default value
: [`VerificationReportsFormats.PLAIN`](tools_intellij_platform_gradle_plugin_types.md#VerificationReportsFormats), [`VerificationReportsFormats.HTML`](tools_intellij_platform_gradle_plugin_types.md#VerificationReportsFormats)

See also:
- [Tasks: `verifyPlugin.verificationReportsFormats`](tools_intellij_platform_gradle_plugin_tasks.md#verifyPlugin-verificationReportsFormats)


## Verify Plugin IDEs
{#intellijPlatform-pluginVerification-ides}

<secondary-label ref="gradle-plugin-changed-2.14.0"/>

The extension to define the IDEs to be used along with the IntelliJ Plugin Verifier CLI tool for the binary plugin verification.

It provides a set of helpers which add relevant entries to the configuration, which later is used to resolve IntelliJ-based IDE binary releases.

When no IDEs are configured explicitly, `recommended()` is applied by default.
Disable this fallback with the [`verifyPluginDefaultRecommendedIdes`](tools_intellij_platform_gradle_plugin_gradle_properties.md#verifyPluginDefaultRecommendedIdes) Gradle property.
Explicit calls to `create()`, `local()`, `current()`, `latest()`, `recommended()`, or `select()` replace this automatic fallback.
An explicit `recommended()` call still works when the fallback is disabled.
Keep the recommended defaults for normal compatibility checks.

> `recommended()`, `latest()`, and `select()` resolve against current product release catalogs.
> Their target IDE set can change as catalog entries are added or removed, even without changes to the build configuration or Gradle plugin version.
> Review the resolved IDE list when investigating changes in verification coverage or results.
>
{title="Verifier IDE catalog drift" style="warning"}

**Example:**

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

```kotlin
intellijPlatform {
  // ...

  pluginVerification {
    // ...

    ides {
      create(IntelliJPlatformType.RustRover, "2023.3")
      local(file("/path/to/ide/"))
      current()
      latest()
      recommended()
      select {
        types = listOf(IntelliJPlatformType.PhpStorm)
        channels = listOf(ProductRelease.Channel.RELEASE)
        sinceBuild = "232"
        untilBuild = "241.*"
      }
    }
  }
}
```

</tab>
<tab title="Groovy" group-key="groovy">

```groovy
import org.jetbrains.intellij.platform.gradle.IntelliJPlatformType
import org.jetbrains.intellij.platform.gradle.models.ProductRelease

intellijPlatform {
  // ...

  pluginVerification {
    // ...

    ides {
      create IntelliJPlatformType.RustRover, "2023.3"
      local file('/path/to/ide/')
      current()
      latest()
      recommended()
      select {
        it.types = [IntelliJPlatformType.PhpStorm]
        it.channels = [ProductRelease.Channel.RELEASE]
        it.sinceBuild = '232'
        it.untilBuild = '241.*'
      }
    }
  }
}
```

</tab>
</tabs>


See also:
- [](verifying_plugin_compatibility.md)
- [Tasks: `verifyPlugin`](tools_intellij_platform_gradle_plugin_tasks.md#verifyPlugin)
- [Types: `IntelliJPlatformType`](tools_intellij_platform_gradle_plugin_types.md#IntelliJPlatformType)
- [Types: `ProductRelease.Channel`](tools_intellij_platform_gradle_plugin_types.md#ProductRelease-Channel)
- [Types: `ProductReleasesFilterParameters`](tools_intellij_platform_gradle_plugin_types.md#ProductReleasesFilterParameters)

| Function            | Description                                                                                                                                                                                         |
|---------------------|-----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| `create(configure)` | Adds an IDE using a dependency configuration block.                                                                                                                                               |
| `create(type, version, configure)` | Adds an IDE by product type or code and version, with an optional dependency configuration block. The version can also be a `Provider<String>`; provider-based types require a provider-based version. |
| `create(provider, configure)` | Adds IDEs from a `Provider<List<String>>` of `TYPE-VERSION` notations, optionally mapping each item in a configuration block. A `Provider<String>` requires a mapping block.                    |
| `local(localPath)`  | Adds a local IDE. Accepts a `String`, `File`, `Directory`, or a provider of one of these types.                                                                                                       |
| `current()`         | Adds the currently targeted IntelliJ Platform to the verification IDE list.                                                                                                                         |
| `latest(configure)` | Resolves the latest available IDE release for each selected type.                                                                                                                                   |
| `recommended()`     | Retrieves matching IDEs using the default configuration based on the currently used IntelliJ Platform and applies them for IntelliJ Plugin Verifier.                                                |
| `select(configure)` | Retrieves matching IDEs using custom [`ProductReleasesFilterParameters`](tools_intellij_platform_gradle_plugin_types.md#ProductReleasesFilterParameters). |

`latest()`, `recommended()`, and `select()` request installer distributions.
The `create()` configuration blocks support the [dependency configuration parameters](tools_intellij_platform_gradle_plugin_dependencies_extension.md#dependency-configuration-parameters), including `useInstaller` and `useCache`.
Groovy calls using provider lists must supply a mapping closure explicitly.

The Kotlin DSL provides `orRecommended()` for `Provider<String>` and `Provider<List<String>>` values to fall back to the recommended IDE list when the provider has no value.
A present but empty list does not trigger this fallback.
In Groovy, call `orRecommended(provider)` for a list provider.

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

```kotlin
intellijPlatform.pluginVerification.ides {
  create(
    providers.gradleProperty("verificationIdes")
      .map { it.split(',') }
      .orRecommended()
  )
}
```

</tab>
<tab title="Groovy" group-key="groovy">

```groovy
import static org.jetbrains.intellij.platform.gradle.extensions.ExtensionsKt.parseIdeNotation

intellijPlatform.pluginVerification.ides {
  create(orRecommended(
    providers.gradleProperty('verificationIdes')
      .map { it.split(',').toList() }
  )) { ide, notation ->
    def target = parseIdeNotation(notation)
    ide.type = target.first
    ide.version = target.second
  }
}
```

</tab>
</tabs>


<include from="snippets.topic" element-id="missingContent"/>
