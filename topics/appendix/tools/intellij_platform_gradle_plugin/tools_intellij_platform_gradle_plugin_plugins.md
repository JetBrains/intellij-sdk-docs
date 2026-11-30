<!-- Copyright 2000-2026 JetBrains s.r.o. and contributors. Use of this source code is governed by the Apache 2.0 license. -->

# Plugins

<link-summary>IntelliJ Platform Gradle Plugin plugins.</link-summary>

<include from="tools_intellij_platform_gradle_plugin.md" element-id="faq"/>

The IntelliJ Platform Gradle Plugin consists of sub-plugins which should be applied depending on the project structure.

Subplugins architecture allows applying a subset of features, for example, to provide the IntelliJ Platform dependency to a project submodule without creating unnecessary tasks.

The following diagram describes dependencies between plugins provided with the IntelliJ Platform Gradle Plugin.


```mermaid
flowchart TB

    subgraph SETTINGS_LEVEL ["<div style='margin: 5px auto; font-size: 0.8rem'>settings.gradle.kts</div>"]
        Settings("<b>Settings</b>")
    end

    subgraph PROJECT_LEVEL ["<div style='margin: 5px auto; font-size: 0.8rem'>build.gradle.kts</div>"]
        Platform("<b>Platform</b>")
        Module("<b>Module</b>")
        GrammarKit("<b>GrammarKit</b>")
        Base
    end

    Module --> Base
    Platform --> Module & Base
    GrammarKit --> Base

    click Platform "#platform"
    click Module "#module"
    click Settings "#settings"
    click GrammarKit "#grammarkit"
    click Base "#base"

    style Platform stroke-width: 3px
    style Module stroke-width: 3px
    style Settings stroke-width: 3px
    style SETTINGS_LEVEL fill:transparent,stroke:#666,stroke-dasharray: 10 10
    style PROJECT_LEVEL fill:transparent,stroke:#666,stroke-dasharray: 10 10
```

The legacy `org.jetbrains.intellij.platform.migration` plugin was removed in `2.12.0`.
The migration guide remains available as historical reference.


## Platform
{#platform}

<link-summary>Top-level plugin that applies all the tooling for plugin development for IntelliJ-based IDEs.</link-summary>

**Plugin ID: `org.jetbrains.intellij.platform`**

This is a top-level plugin that applies all the tooling for plugin development for IntelliJ-based IDEs.
For a plugin built from multiple modules, apply it to the root project that produces that plugin and use the [](#module) plugin in its submodules.
If a Gradle build contains sibling projects that each produce an independently packaged plugin, apply this plugin in the root of each plugin project; the guidance is per distributable, not once for the entire build.

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

<path>build.gradle.kts</path>
```kotlin
plugins {
  id("org.jetbrains.intellij.platform") version "%intellij-platform-gradle-plugin-version%"
}
```

</tab>
<tab title="Groovy" group-key="groovy">

<path>build.gradle</path>
```groovy
plugins {
  id 'org.jetbrains.intellij.platform' version '%intellij-platform-gradle-plugin-version%'
}
```

</tab>
</tabs>

### Available tasks
{#platform-available-tasks}

Also includes the diagnostic and dump tasks inherited from [](#base-available-tasks).

[`buildPlugin`](tools_intellij_platform_gradle_plugin_tasks.md#buildPlugin),
[`buildPluginVariants`](tools_intellij_platform_gradle_plugin_tasks.md#buildPluginVariants),
[`buildPluginVariants_<os>_<arch>`](tools_intellij_platform_gradle_plugin_tasks.md#buildPluginVariants-variant-tasks),
[`buildSearchableOptions`](tools_intellij_platform_gradle_plugin_tasks.md#buildSearchableOptions),
[`cleanSandbox`](tools_intellij_platform_gradle_plugin_tasks.md#cleanSandbox),
[`composedJar`](tools_intellij_platform_gradle_plugin_tasks.md#composedJar),
[`generateManifest`](tools_intellij_platform_gradle_plugin_tasks.md#generateManifest),
[`generateSplitModeRunConfigurations`](tools_intellij_platform_gradle_plugin_tasks.md#generateSplitModeRunConfigurations),
[`initializeIntelliJPlatformPlugin`](tools_intellij_platform_gradle_plugin_tasks.md#initializeIntelliJPlatformPlugin),
[`instrumentCode`](tools_intellij_platform_gradle_plugin_tasks.md#instrumentCode),
[`instrumentedJar`](tools_intellij_platform_gradle_plugin_tasks.md#instrumentedJar),
[`jarSearchableOptions`](tools_intellij_platform_gradle_plugin_tasks.md#jarSearchableOptions),
[`patchPluginXml`](tools_intellij_platform_gradle_plugin_tasks.md#patchPluginXml),
[`prepareJarSearchableOptions`](tools_intellij_platform_gradle_plugin_tasks.md#prepareJarSearchableOptions),
[`preparePluginVariant_<os>_<arch>`](tools_intellij_platform_gradle_plugin_tasks.md#preparePluginVariant),
[`prepareSandbox`](tools_intellij_platform_gradle_plugin_tasks.md#prepareSandbox),
[`prepareSandbox_runIde`](tools_intellij_platform_gradle_plugin_tasks.md#prepareSandbox-runIde),
[`prepareSandbox_runIdeBackend`](tools_intellij_platform_gradle_plugin_tasks.md#prepareSandbox-runIde),
[`prepareSandbox_runIdeFrontend`](tools_intellij_platform_gradle_plugin_tasks.md#prepareSandbox-runIde),
[`prepareTest`](tools_intellij_platform_gradle_plugin_tasks.md#prepareTest),
[`prepareTestIdePerformanceSandbox`](tools_intellij_platform_gradle_plugin_tasks.md#prepareTestIdePerformanceSandbox),
[`prepareTestSandbox`](tools_intellij_platform_gradle_plugin_tasks.md#prepareTestSandbox),
[`printBundledModules`](tools_intellij_platform_gradle_plugin_tasks.md#printBundledModules),
[`printBundledPlugins`](tools_intellij_platform_gradle_plugin_tasks.md#printBundledPlugins),
[`printProductsReleases`](tools_intellij_platform_gradle_plugin_tasks.md#printProductsReleases),
[`publishPlugin`](tools_intellij_platform_gradle_plugin_tasks.md#publishPlugin),
[`runIde`](tools_intellij_platform_gradle_plugin_tasks.md#runIde),
[`runIdeBackend`](tools_intellij_platform_gradle_plugin_tasks.md#runIdeBackend),
[`runIdeFrontend`](tools_intellij_platform_gradle_plugin_tasks.md#runIdeFrontend),
[`runIdeSplitMode`](tools_intellij_platform_gradle_plugin_tasks.md#runIdeSplitMode),
[`signPlugin`](tools_intellij_platform_gradle_plugin_tasks.md#signPlugin),
[`test`](tools_intellij_platform_gradle_plugin_tasks.md#test),
[`testIdePerformance`](tools_intellij_platform_gradle_plugin_tasks.md#testIdePerformance),
[`testUi`](tools_intellij_platform_gradle_plugin_tasks.md#testIdeUi),
[`verifyPluginProjectConfiguration`](tools_intellij_platform_gradle_plugin_tasks.md#verifyPluginProjectConfiguration),
[`verifyPluginSignature`](tools_intellij_platform_gradle_plugin_tasks.md#verifyPluginSignature),
[`verifyPluginStructure`](tools_intellij_platform_gradle_plugin_tasks.md#verifyPluginStructure),
[`verifyPlugin`](tools_intellij_platform_gradle_plugin_tasks.md#verifyPlugin)

The [`testIde`](tools_intellij_platform_gradle_plugin_tasks.md#testIde) task type is preconfigured, but no task with that name is registered by default.
Register named test tasks through [](tools_intellij_platform_gradle_plugin_testing_extension.md#intellijPlatformTesting).


## Module
{#module}

<secondary-label ref="gradle-plugin-changed-2.14.0"/>
<secondary-label ref="gradle-plugin-composed-module-2.7.0"/>

<link-summary>Applies a smaller set of functionalities for compiling and testing submodules when working in a multi-module architecture.</link-summary>

**Plugin ID: `org.jetbrains.intellij.platform.module`**

This plugin applies a smaller set of functionalities for compiling and testing submodules when working in a multi-module architecture.

Compared to the main plugin, it omits IDE-running, UI testing, performance testing, publishing, signing, searchable-options generation, and binary plugin verification tasks.
The [](tools_intellij_platform_gradle_plugin_testing_extension.md) can register custom `testIde` tasks in module projects, but not `runIde`, `testIdeUi`, or `testIdePerformance` tasks.


<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

<path>settings.gradle.kts</path>

```kotlin
rootProject.name = "..."

include(":submodule")
```

<path>submodule/build.gradle.kts</path>

```kotlin
plugins {
  id("org.jetbrains.intellij.platform.module")
}

repositories {
  mavenCentral()

  intellijPlatform {
    defaultRepositories()
  }
}
```

<path>build.gradle.kts</path>

```kotlin
plugins {
  id("org.jetbrains.intellij.platform") version "%intellij-platform-gradle-plugin-version%"
}

repositories {
  mavenCentral()

  intellijPlatform {
    defaultRepositories()
  }
}

dependencies {
  implementation(project(":submodule"))

  intellijPlatform {
    intellijIdea("%ijPlatform%")
  }
}
```

</tab>
<tab title="Groovy" group-key="groovy">

<path>settings.gradle</path>

```groovy
rootProject.name = '...'

include ':submodule'
```

<path>submodule/build.gradle</path>

```groovy
plugins {
  id 'org.jetbrains.intellij.platform.module'
}

repositories {
  mavenCentral()

  intellijPlatform {
    defaultRepositories()
  }
}
```

<path>build.gradle</path>

```groovy
plugins {
  id 'org.jetbrains.intellij.platform' version '%intellij-platform-gradle-plugin-version%'
}

repositories {
  mavenCentral()

  intellijPlatform {
    defaultRepositories()
  }
}

dependencies {
  implementation project(':submodule')

  intellijPlatform {
    intellijIdea '%ijPlatform%'
  }
}
```

</tab>
</tabs>


Module projects inherit the root project's IntelliJ Platform dependency when the root applies the [](#platform) plugin and declares a target platform, and the module doesn't configure its own target platform.
Project dependencies on IntelliJ Platform module projects added to the root project's `api`, `implementation`, or `runtimeOnly` configuration are packaged automatically into the `lib/modules/` directory in the final plugin distribution.

To merge submodule content into the main plugin JAR file, use `pluginComposedModule(project(":submodule"))` instead.

### Available tasks
{#module-available-tasks}

Also includes the diagnostic and dump tasks inherited from [](#base-available-tasks).

[`cleanSandbox`](tools_intellij_platform_gradle_plugin_tasks.md#cleanSandbox),
[`composedJar`](tools_intellij_platform_gradle_plugin_tasks.md#composedJar),
[`generateManifest`](tools_intellij_platform_gradle_plugin_tasks.md#generateManifest),
[`initializeIntelliJPlatformPlugin`](tools_intellij_platform_gradle_plugin_tasks.md#initializeIntelliJPlatformPlugin),
[`instrumentCode`](tools_intellij_platform_gradle_plugin_tasks.md#instrumentCode),
[`instrumentedJar`](tools_intellij_platform_gradle_plugin_tasks.md#instrumentedJar),
[`prepareSandbox`](tools_intellij_platform_gradle_plugin_tasks.md#prepareSandbox),
[`prepareTest`](tools_intellij_platform_gradle_plugin_tasks.md#prepareTest),
[`prepareTestSandbox`](tools_intellij_platform_gradle_plugin_tasks.md#prepareTestSandbox),
[`printBundledModules`](tools_intellij_platform_gradle_plugin_tasks.md#printBundledModules),
[`printBundledPlugins`](tools_intellij_platform_gradle_plugin_tasks.md#printBundledPlugins),
[`printProductsReleases`](tools_intellij_platform_gradle_plugin_tasks.md#printProductsReleases),
[`test`](tools_intellij_platform_gradle_plugin_tasks.md#test),
[`verifyPluginProjectConfiguration`](tools_intellij_platform_gradle_plugin_tasks.md#verifyPluginProjectConfiguration)


## Settings
{#settings}

<secondary-label ref="gradle-plugin-changed-2.20.0"/>

<link-summary>Plugin available for use in Gradle settings file.</link-summary>

**Plugin ID: `org.jetbrains.intellij.platform.settings`**

If project repositories are defined within the <path>settings.gradle.kts</path> using the `dependencyResolutionManagement`, make sure to include the Settings plugin in <path>settings.gradle.kts</path>.

This approach allows for omitting the `repositories {}` definition in the <path>build.gradle.kts</path> files.
See [](tools_intellij_platform_gradle_plugin.md#configuration.dependencyResolutionManagement) for more details.

The Settings plugin also defaults the `kotlin.stdlib.default.dependency` property to `false` for every project before project plugins are applied.
This prevents the Kotlin Gradle plugin from adding the Kotlin Standard Library dependency automatically, which could conflict with the version bundled in the IntelliJ Platform.
An explicitly configured Gradle property or an existing project extra property with the same name takes precedence and is left unchanged.
See [](using_kotlin.md#kotlin-standard-library) for more information about the Kotlin Standard Library dependency.

The Settings plugin also registers the `composed-jar` compatibility rule in every project.
This lets projects that do not apply the IntelliJ Platform Gradle Plugin accept plain JAR variants when consuming a module's dependencies.

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

<path>settings.gradle.kts</path>

```kotlin
import org.jetbrains.intellij.platform.gradle.extensions.intellijPlatform

plugins {
  id("org.jetbrains.intellij.platform.settings") version "%intellij-platform-gradle-plugin-version%"
}

rootProject.name = "..."

dependencyResolutionManagement {
  repositoriesMode = RepositoriesMode.FAIL_ON_PROJECT_REPOS

  repositories {
    mavenCentral()

    intellijPlatform {
      defaultRepositories()
    }
  }
}

include(":submodule")
```

<path>build.gradle.kts</path>

```kotlin
plugins {
  id("org.jetbrains.intellij.platform")
}

dependencies {
  implementation(project(":submodule"))

  intellijPlatform {
    intellijIdea("%ijPlatform%")
  }
}
```

> Note that <path>build.gradle.kts</path> doesn't define the IntelliJ Platform Gradle Plugin version anymore as it was earlier declared in the <path>settings.gradle.kts</path> file.
> Specifying the version in two places may result in the following Gradle exception:
>
> `The request for this plugin could not be satisfied because the plugin is already on the classpath with an unknown version, so compatibility cannot be checked.`


<path>submodule/build.gradle.kts</path>

```kotlin
plugins {
  id("org.jetbrains.intellij.platform.module")
}
```

</tab>
<tab title="Groovy" group-key="groovy">

<path>settings.gradle</path>

```groovy
plugins {
  id 'org.jetbrains.intellij.platform.settings' version '%intellij-platform-gradle-plugin-version%'
}

rootProject.name = '...'

dependencyResolutionManagement {
  repositoriesMode = RepositoriesMode.FAIL_ON_PROJECT_REPOS

  repositories {
    mavenCentral()

    intellijPlatform {
      defaultRepositories()
    }
  }
}

include ':submodule'
```

<path>build.gradle</path>

```groovy
plugins {
  id 'org.jetbrains.intellij.platform'
}

dependencies {
  implementation project(':submodule')

  intellijPlatform {
    intellijIdea '%ijPlatform%'
  }
}
```

> Note that <path>build.gradle</path> doesn't define the IntelliJ Platform Gradle Plugin version anymore as it was earlier declared in the <path>settings.gradle</path> file.
> Specifying the version in two places may result in the following Gradle exception:
>
> `The request for this plugin could not be satisfied because the plugin is already on the classpath with an unknown version, so compatibility cannot be checked.`


<path>submodule/build.gradle</path>

```groovy
plugins {
  id 'org.jetbrains.intellij.platform.module'
}
```

</tab>
</tabs>


## GrammarKit
{#grammarkit}

<primary-label ref="gradle-plugin-2.12.0"/>

<link-summary>Adds GrammarKit and JFlex tasks for generating parsers and lexers.</link-summary>

**Plugin ID: `org.jetbrains.intellij.platform.grammarkit`**

This plugin applies the [](#base) plugin and adds task support for generating lexers with JFlex and parsers with GrammarKit.

See [](tools_intellij_platform_gradle_plugin_recipes.md#generate-a-lexer-and-parser-with-grammar-kit) for a complete setup that registers the generator tasks and wires their output into the source set.

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

<path>build.gradle.kts</path>
```kotlin
plugins {
  id("org.jetbrains.intellij.platform.grammarkit") version "%intellij-platform-gradle-plugin-version%"
}
```

</tab>
<tab title="Groovy" group-key="groovy">

<path>build.gradle</path>
```groovy
plugins {
  id 'org.jetbrains.intellij.platform.grammarkit' version '%intellij-platform-gradle-plugin-version%'
}
```

</tab>
</tabs>

### Available tasks
{#grammarkit-available-tasks}

Also includes the diagnostic and dump tasks inherited from [](#base-available-tasks).

[`generateLexer`](tools_intellij_platform_gradle_plugin_tasks.md#generateLexer),
[`generateParser`](tools_intellij_platform_gradle_plugin_tasks.md#generateParser),
[`initializeIntelliJPlatformPlugin`](tools_intellij_platform_gradle_plugin_tasks.md#initializeIntelliJPlatformPlugin),
[`printBundledModules`](tools_intellij_platform_gradle_plugin_tasks.md#printBundledModules),
[`printBundledPlugins`](tools_intellij_platform_gradle_plugin_tasks.md#printBundledPlugins),
[`printProductsReleases`](tools_intellij_platform_gradle_plugin_tasks.md#printProductsReleases)


## Base
{#base}

<secondary-label ref="gradle-plugin-changed-2.14.0"/>

<link-summary>Prepares all the custom configurations, transformers, and base tasks needed to manage the IntelliJ Platform dependency, JetBrains Runtime, CLI tools, and others.</link-summary>

**Plugin ID: `org.jetbrains.intellij.platform.base`**

Prepares all the custom configurations, transformers, and base tasks needed to manage the IntelliJ Platform dependency, JetBrains Runtime, CLI tools, and others.

Applies Gradle's `java-library` and `idea` plugins.
The Java toolchain language version defaults to the Java version required by the target IntelliJ Platform.
When the Kotlin JVM plugin is present, its JVM target defaults to the configured Java toolchain language version.
These conventions can be overridden in the build script.

It also introduces the [](tools_intellij_platform_gradle_plugin_extension.md) to the <path>build.gradle.kts</path> file along with [](tools_intellij_platform_gradle_plugin_dependencies_extension.md) and [](tools_intellij_platform_gradle_plugin_repositories_extension.md) to help preconfigure project dependencies:

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

```kotlin
repositories {
  ...

  // Repositories Extension
  intellijPlatform { ... }
}

dependencies {
  ...

  // Dependencies Extension
  intellijPlatform { ... }
}

// IntelliJ Platform Extension
intellijPlatform { ... }
```

</tab>
<tab title="Groovy" group-key="groovy">

```groovy
repositories {
  ...

  // Repositories Extension
  intellijPlatform { ... }
}

dependencies {
  ...

  // Dependencies Extension
  intellijPlatform { ... }
}

// IntelliJ Platform Extension
intellijPlatform { ... }
```

</tab>
</tabs>


The plugin also introduces a task listener which allows for creating custom tasks decorated with [](tools_intellij_platform_gradle_plugin_task_awares.md).
See [](tools_intellij_platform_gradle_plugin_recipes.md) for more details.

### Available tasks
{#base-available-tasks}

[`initializeIntelliJPlatformPlugin`](tools_intellij_platform_gradle_plugin_tasks.md#initializeIntelliJPlatformPlugin),
[`printBundledModules`](tools_intellij_platform_gradle_plugin_tasks.md#printBundledModules),
[`printBundledPlugins`](tools_intellij_platform_gradle_plugin_tasks.md#printBundledPlugins),
[`printProductsReleases`](tools_intellij_platform_gradle_plugin_tasks.md#printProductsReleases)

#### Diagnostic and dump tasks

<primary-label ref="gradle-plugin-2.20.0"/>

The Base plugin also registers the following diagnostic and dump tasks, which are inherited by the Platform, Module, and GrammarKit plugins:

| Area | Tasks |
|------|-------|
| Environment and configuration | [`intellijPlatformInfo`](tools_intellij_platform_gradle_plugin_tasks.md#intellijPlatformInfo), [`intellijPlatformDoctor`](tools_intellij_platform_gradle_plugin_tasks.md#intellijPlatformDoctor) |
| Tooling discovery | [`intellijPlatformDiscover`](tools_intellij_platform_gradle_plugin_tasks.md#intellijPlatformDiscover), [`intellijPlatformSdk`](tools_intellij_platform_gradle_plugin_tasks.md#intellijPlatformSdk) |
| Project and dependency structure | [`intellijPlatformProjectGraph`](tools_intellij_platform_gradle_plugin_tasks.md#intellijPlatformProjectGraph), [`intellijPlatformDistribution`](tools_intellij_platform_gradle_plugin_tasks.md#intellijPlatformDistribution), [`intellijPlatformDependencyGraph`](tools_intellij_platform_gradle_plugin_tasks.md#intellijPlatformDependencyGraph) |
| Testing and compatibility | [`intellijPlatformTestMatrix`](tools_intellij_platform_gradle_plugin_tasks.md#intellijPlatformTestMatrix), [`intellijPlatformCompatibilityMatrix`](tools_intellij_platform_gradle_plugin_tasks.md#intellijPlatformCompatibilityMatrix) |
| Product and bundled component dumps | [`dumpProductsReleases`](tools_intellij_platform_gradle_plugin_tasks.md#dumpProductsReleases), [`dumpBundledPlugins`](tools_intellij_platform_gradle_plugin_tasks.md#dumpBundledPlugins), [`dumpBundledModules`](tools_intellij_platform_gradle_plugin_tasks.md#dumpBundledModules) |
