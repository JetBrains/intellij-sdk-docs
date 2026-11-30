<!-- Copyright 2000-2026 JetBrains s.r.o. and contributors. Use of this source code is governed by the Apache 2.0 license. -->

# IntelliJ Platform Gradle Plugin (2.x)

<link-summary>IntelliJ Platform Gradle Plugin user and migration guide.</link-summary>

<tldr id="tldr">

**Current Release**: %intellij-platform-gradle-plugin-version%

**GitHub**: [Releases & Changelog](https://github.com/JetBrains/intellij-platform-gradle-plugin/releases), [Issue Tracker](https://github.com/JetBrains/intellij-platform-gradle-plugin/issues)

**JetBrains Platform Forum**: [Gradle Build Scripts](https://platform.jetbrains.com/c/intellij-platform/gradle-build-scripts/6) category

</tldr>

The _IntelliJ Platform Gradle Plugin 2.x_ is a [Gradle](https://docs.gradle.org/current/userguide/userguide.html) plugin for building, testing, verifying, configuring environments, and publishing plugins for IntelliJ-based IDEs.
It is the successor of _[](tools_gradle_intellij_plugin.md)_ which is no longer under active development.

Learn more about it in the [Release Announcement](https://blog.jetbrains.com/platform/2024/07/intellij-platform-gradle-plugin-2-0/).

<snippet id="faq">

> See [](tools_intellij_platform_gradle_plugin_faq.md) and [](tools_intellij_platform_gradle_plugin_migration.md).
>
{title="FAQ"}

</snippet>

## Requirements

The current IntelliJ Platform Gradle Plugin 2.x release requires the following *minimal* versions:

- IntelliJ Platform: **2023.3**
- Gradle: **9.0.0**

  See [the Gradle Installation guide](https://gradle.org/install/) on how to upgrade.
- Java Runtime: **17**

  See <control>Gradle JVM</control> in <ui-path>Settings | Build, Execution, Deployment | Build Tools | Gradle</ui-path>.

These are the requirements for running the Gradle plugin.
The target IDE can require a newer Java runtime; the plugin configures the Java toolchain language version from the target IntelliJ Platform by default.
See [](tools_intellij_platform_gradle_plugin_jetbrains_runtime.md) and [Platform Versions](build_number_ranges.md#platformVersions).

When upgrading an older 2.x build, see [](tools_intellij_platform_gradle_plugin_migration.md#upgrading-2-x).

## Setup

> Note that the plugin has a new ID `org.jetbrains.intellij.platform`.
>
{style="note"}

To apply the IntelliJ Platform Gradle Plugin to a project, add the following entry to the `plugins` block in the Gradle build file:

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

```kotlin
plugins {
  id("org.jetbrains.intellij.platform") version "%intellij-platform-gradle-plugin-version%"
}
```

</tab>
<tab title="Groovy" group-key="groovy">

```groovy
plugins {
  id 'org.jetbrains.intellij.platform' version '%intellij-platform-gradle-plugin-version%'
}
```

</tab>
</tabs>

### Using Snapshot Release
{collapsible="true" default-state="collapsed"}

To use the latest snapshot version of this plugin, add the following to the Gradle Settings file:

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

<path>settings.gradle.kts</path>
```kotlin
pluginManagement {
  repositories {
    maven("https://central.sonatype.com/repository/maven-snapshots/")
    gradlePluginPortal()
  }
}
```

</tab>
<tab title="Groovy" group-key="groovy">

<path>settings.gradle</path>
```groovy
pluginManagement {
  repositories {
    maven {
      url 'https://central.sonatype.com/repository/maven-snapshots/'
    }
    gradlePluginPortal()
  }
}
```

</tab>
</tabs>


> The current IntelliJ Platform Gradle Plugin Snapshot version is ![Maven Snapshots](https://img.shields.io/maven-metadata/v?metadataUrl=https%3A%2F%2Fcentral.sonatype.com%2Frepository%2Fmaven-snapshots%2Forg%2Fjetbrains%2Fintellij%2Fplatform%2Fintellij-platform-gradle-plugin%2Fmaven-metadata.xml&label=)
>
> The snapshot release is published with a fixed version, so Gradle can resort to the cached version of the plugin.
>
> To update all dependencies in the dependency cache, use the `--refresh-dependencies` command line option.

### Plugins

The IntelliJ Platform Gradle Plugin consists of [plugins](tools_intellij_platform_gradle_plugin_plugins.md) which can be applied depending on the purpose.
By default, the [](tools_intellij_platform_gradle_plugin_plugins.md#platform) plugin (`org.jetbrains.intellij.platform`) should be applied to the main plugin project module.

When working in a [multi-module project](#multi-module-project-structure), it is required to use the [Module plugin](tools_intellij_platform_gradle_plugin_plugins.md#module) (`org.jetbrains.intellij.platform.module`) instead of creating tasks and configurations specific to the main module only.

The [](tools_intellij_platform_gradle_plugin_plugins.md#settings) plugin (`org.jetbrains.intellij.platform.settings`) allows for adding plugin development related repositories right in the <path>settings.gradle.kts</path> file if project configuration involves [](#configuration.dependencyResolutionManagement).

### Attaching Sources in the IDE

To attach IntelliJ Platform sources in the IDE, the <control>Download sources</control> setting has to be enabled in IDE versions 2023.2 and later.
This option respects the plugin's [](tools_intellij_platform_gradle_plugin_gradle_properties.md#downloadSources) property, which is enabled by default.

<tabs>

<tab title="2023.3+">

In <ui-path>Settings | Advanced Settings</ui-path> enable option <control>Download sources</control> in section <ui-path>Build Tools. Gradle</ui-path>.
Then invoke <control>Reload All Gradle Projects</control> action from the <control>Gradle</control> tool window.

</tab>

<tab title="2023.2">

In <ui-path>Settings | Build, Execution, Deployment | Build Tools | Gradle</ui-path> enable <control>Download sources for dependencies</control>.
Then invoke the <control>Reload All Gradle Projects</control> action from the <control>Gradle</control> tool window.

</tab>

<tab title="Earlier versions">

No additional IDE settings are required.

</tab>

</tabs>

The attaching sources operation in the IDE is handled by the _Plugin DevKit_ plugin, thus it is recommended to always use the latest available IDE version.

If the opened compiled class has no sources available locally, the _Plugin DevKit_ plugin will detect the relevant source coordinates and provide an action to <control>Download IntelliJ Platform sources</control> or <control>Attach \$API_NAME\$ sources</control>.

## Configuration

> Auto-completion, Quick Documentation, and other code insight features are available for many extension functions and properties.
>
{title="Exploring Configuration Options"}

### Setting Up Repositories

{#configuration.repositories}

IntelliJ Maven repositories (see [](intellij_artifacts.md)) provide Maven distributions for products that publish them.
Available distributions vary by product and format; see the [`IntelliJPlatformType` product table](tools_intellij_platform_gradle_plugin_types.md#IntelliJPlatformType) for Maven and installer coordinates.
IntelliJ Maven repositories are available in three variants:

- releases
- snapshots
- nightly (only selected artifacts)

<include from="tools_intellij_platform_gradle_plugin_repositories_extension.md" element-id="recommendedCallout"/>

**Example #2:**

Build a plugin against a release version of the IntelliJ Platform with dependency on a plugin from the JetBrains Marketplace:

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

```kotlin
repositories {
  mavenCentral()

  intellijPlatform {
    localPlatformArtifacts()
    jetbrainsIdeInstallers()
    jetbrainsRuntime()
    releases()
    marketplace()
    intellijDependencies()
  }
}
```

</tab>
<tab title="Groovy" group-key="groovy">

```groovy
repositories {
  mavenCentral()

  intellijPlatform {
    localPlatformArtifacts()
    jetbrainsIdeInstallers()
    jetbrainsRuntime()
    releases()
    marketplace()
    intellijDependencies()
  }
}
```

</tab>
</tabs>


See [](tools_intellij_platform_gradle_plugin_repositories_extension.md) on how to configure additional repositories.

#### Dependency Resolution Management

{#configuration.dependencyResolutionManagement}

To access the IntelliJ Platform Gradle Plugin within the Gradle Settings file to use with `dependencyResolutionManagement`, add:

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

<path>settings.gradle.kts</path>

```kotlin
import org.jetbrains.intellij.platform.gradle.extensions.intellijPlatform

plugins {
  id("org.jetbrains.intellij.platform.settings") version "%intellij-platform-gradle-plugin-version%"
}

dependencyResolutionManagement {
  repositoriesMode = RepositoriesMode.FAIL_ON_PROJECT_REPOS

  repositories {
    mavenCentral()

    intellijPlatform {
      defaultRepositories()
    }
  }
}
```

</tab>

<tab title="Groovy" group-key="groovy">

<path>settings.gradle</path>

```groovy
plugins {
  id 'org.jetbrains.intellij.platform.settings' version '%intellij-platform-gradle-plugin-version%'
}

dependencyResolutionManagement {
  repositoriesMode = RepositoriesMode.FAIL_ON_PROJECT_REPOS

  repositories {
    mavenCentral()

    intellijPlatform {
      defaultRepositories()
    }
  }
}
```

</tab>
</tabs>

#### Cache Redirector
{#configuration.cacheRedirector}

Some repositories, by default, point to JetBrains Cache Redirector to provide better resource resolution.
However, it is possible to use the direct repository URL, if available.

To switch off the default usage of JetBrains Cache Redirector, see the [](tools_intellij_platform_gradle_plugin_gradle_properties.md#useCacheRedirector) Gradle property.

### Setting Up IntelliJ Platform

Dependencies and [repositories](#configuration.repositories) are handled using explicit entries within `dependencies {}` and `repositories {}` blocks in the Gradle build file.

A minimum configuration for targeting IntelliJ IDEA %ijPlatform%:

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

```kotlin
repositories {
  mavenCentral()

  intellijPlatform {
    defaultRepositories()
  }
}

dependencies {
  intellijPlatform {
    intellijIdea("%ijPlatform%")
  }
}
```

</tab>
<tab title="Groovy" group-key="groovy">

```groovy
repositories {
  mavenCentral()

  intellijPlatform {
    defaultRepositories()
  }
}

dependencies {
  intellijPlatform {
    intellijIdea('%ijPlatform%')
  }
}
```

</tab>
</tabs>

The `intellijIdea` in the previous sample is one of the extension functions available for adding IntelliJ Platform dependencies to the project.
See [](tools_intellij_platform_gradle_plugin_dependencies_extension.md) on how to target other IDEs.

> When declaring a dependency on IntelliJ Platform, the IDE installer is resolved by default.
> IDE installers are OS-specific and contain [](tools_intellij_platform_gradle_plugin_jetbrains_runtime.md) bundled.
> Available release channels depend on the product's published distributions.
>
> For Maven-only snapshots or multi-OS archives, opt out from installer releases in the dependency helper configuration with `useInstaller = false`.
>
> **Important:** non-installer archives have no JetBrains Runtime (JBR) bundled; the plugin attempts to resolve a separate runtime from the IDE's metadata.
>
> Read more about [](tools_intellij_platform_gradle_plugin_dependencies_extension.md#target-versions).
>
{style="note"}

#### Parametrize IntelliJ Platform Dependency

{#dependenciesParametrizePlatform}

The dependency helpers accept Gradle providers, allowing the target platform to be configured through <path>gradle.properties</path>:

```properties
platformType = IU
platformVersion = %ijPlatform%
```

The above Gradle properties can be referenced in the Gradle build file with:

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

```kotlin
dependencies {
  intellijPlatform {
    val type = providers.gradleProperty("platformType")
    val version = providers.gradleProperty("platformVersion")

    create(type, version)
  }
}
```

</tab>
<tab title="Groovy" group-key="groovy">

```groovy
dependencies {
  intellijPlatform {
    def type = providers.gradleProperty('platformType')
    def version = providers.gradleProperty('platformVersion')

    create(type, version)
  }
}
```

</tab>
</tabs>


The `create()` helper also accepts the [`IntelliJPlatformType`](tools_intellij_platform_gradle_plugin_types.md#IntelliJPlatformType) type:

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

```kotlin
import org.jetbrains.intellij.platform.gradle.IntelliJPlatformType

dependencies {
  intellijPlatform {
    val version = providers.gradleProperty("platformVersion")

    create(IntelliJPlatformType.IntellijIdea, version)
  }
}
```

</tab>
<tab title="Groovy" group-key="groovy">

```groovy
import org.jetbrains.intellij.platform.gradle.IntelliJPlatformType

dependencies {
  intellijPlatform {
    def version = providers.gradleProperty('platformVersion')

    create(IntelliJPlatformType.IntellijIdea, version)
  }
}
```

</tab>
</tabs>

#### Local IntelliJ Platform IDE Instance

{#dependenciesLocalPlatform}

It is possible to refer to the locally available IntelliJ-based IDE using the `local` helper function:

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

```kotlin
repositories {
  intellijPlatform {
    defaultRepositories()
  }
}

dependencies {
  intellijPlatform {
    local("/Users/user/Applications/IntelliJ IDEA Ultimate.app")
  }
}
```

</tab>
<tab title="Groovy" group-key="groovy">

```groovy
repositories {
  intellijPlatform {
    defaultRepositories()
  }
}

dependencies {
  intellijPlatform {
    local '/Users/user/Applications/IntelliJ IDEA Ultimate.app'
  }
}
```

</tab>
</tabs>


<include from="tools_intellij_platform_gradle_plugin_repositories_extension.md" element-id="localPlatformArtifacts_required"/>

### Setting Up Plugin Dependencies

To specify a dependency on a plugin, it is important to distinguish bundled plugins from plugins available in JetBrains Marketplace.

The [](tools_intellij_platform_gradle_plugin_dependencies_extension.md) provides a set of helpers to manage [plugin dependencies](tools_intellij_platform_gradle_plugin_dependencies_extension.md#plugins):

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

```kotlin
repositories {
  intellijPlatform {
    defaultRepositories()
  }
}

dependencies {
  intellijPlatform {
    intellijIdea("%ijPlatform%")

    bundledPlugin("com.intellij.java")
    compatiblePlugin("org.intellij.scala")
  }
}
```

</tab>
<tab title="Groovy" group-key="groovy">

```groovy
repositories {
  intellijPlatform {
    defaultRepositories()
  }
}

dependencies {
  intellijPlatform {
    intellijIdea '%ijPlatform%'

    bundledPlugin 'com.intellij.java'
    compatiblePlugin 'org.intellij.scala'
  }
}
```

</tab>
</tabs>


<include from="tools_intellij_platform_gradle_plugin_repositories_extension.md" element-id="localPlatformArtifacts_required"/>

### Multi-Module Project Structure

When working on a complex plugin, it is often convenient to split the code base into multiple submodules.
To avoid polluting submodules with tasks or configurations specific to the root module only (for example, tasks for signing, publishing, or running the plugin),
a dedicated sub-plugin was introduced.

The root module of the IntelliJ-based plugin project must apply the main [](tools_intellij_platform_gradle_plugin_plugins.md#platform) plugin as follows:

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

```kotlin
plugins {
  id("org.jetbrains.intellij.platform") version "%intellij-platform-gradle-plugin-version%"
}
```

</tab>
<tab title="Groovy" group-key="groovy">

```groovy
plugins {
  id 'org.jetbrains.intellij.platform' version '%intellij-platform-gradle-plugin-version%'
}
```

</tab>
</tabs>


Submodules containing IntelliJ Platform-dependent plugin code should use the [](tools_intellij_platform_gradle_plugin_plugins.md#module) plugin instead:

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

```kotlin
plugins {
  id("org.jetbrains.intellij.platform.module")
}
```

</tab>
<tab title="Groovy" group-key="groovy">

```groovy
plugins {
  id 'org.jetbrains.intellij.platform.module'
}
```

</tab>
</tabs>

Module projects inherit the root project's target IntelliJ Platform when they do not declare their own `intellijPlatform {}` dependency target.
Project dependencies on module projects added to the root project's `api`, `implementation`, or `runtimeOnly` configurations are automatically packaged as plugin modules under <path>lib/modules/</path>.
Use `pluginComposedModule(dependency)` only when a module's classes must be merged into the main plugin JAR instead.


<include from="snippets.topic" element-id="missingContent"/>
