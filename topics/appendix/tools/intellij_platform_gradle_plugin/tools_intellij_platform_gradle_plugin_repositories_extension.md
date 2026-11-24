<!-- Copyright 2000-2026 JetBrains s.r.o. and contributors. Use of this source code is governed by the Apache 2.0 license. -->

# Repositories Extension

<link-summary>IntelliJ Platform Gradle Plugin repositories extension.</link-summary>

<include from="tools_intellij_platform_gradle_plugin.md" element-id="faq"/>

This is an extension class for managing IntelliJ Platform repositories in a Gradle build script.
It's applied to the `RepositoryHandler`.

Available in both `Project` scope and Gradle Settings for `DependencyResolutionManagement`.

It provides methods to add:

- IntelliJ Platform repositories (for releases, snapshots, and nightly builds)
- JetBrains Marketplace repository (for dependencies on non-bundled plugins)
- JetBrains Runtime repository
- Android Studio and IntelliJ Platform binary release repositories (for IntelliJ Plugin Verifier)
- Ivy local repository (for access to local dependencies)

<snippet id="recommendedCallout">

> In most cases, the [`defaultRepositories()`](tools_intellij_platform_gradle_plugin_repositories_extension.md#default-repositories) repository should be enough.
>
{style="tip"}

**Example:**

Setup Maven Central and [`defaultRepositories()`](tools_intellij_platform_gradle_plugin_repositories_extension.md#default-repositories) repositories:

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

```kotlin
repositories {
  mavenCentral()

  intellijPlatform {
    defaultRepositories()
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
```

</tab>
</tabs>


</snippet>

## Default Repositories
{#default-repositories}

The default repository definition is suitable for most plugins.

| Function                | Description                                                                                                |
|-------------------------|------------------------------------------------------------------------------------------------------------|
| `defaultRepositories()` | Applies a set of recommended repositories required for building plugins and running the most common tasks. |

It includes:
- `jetbrainsIdeInstallers()` and `androidStudioInstallers()` – IntelliJ Platform and Android Studio installer releases channels required for development and running the IntelliJ Plugin Verifier
- `releases()` and `snapshots()` – IntelliJ Platform releases channels
- `localPlatformArtifacts()` – required to use plugins bundled with IntelliJ Platform or refer to a local IDE
- `jetbrainsRuntime()` – JetBrains Runtime releases
- `marketplace()` – JetBrains Marketplace plugins repository
- `intellijDependencies()` – required for resolving extra IntelliJ Platform dependencies used for running specific tasks

## Working in Isolated Networks
{#mirrored-repositories}

When Gradle runs in an isolated network, it cannot reach the public repositories used by IntelliJ Platform artifacts, plugins, and additional dependencies.
In such setups, avoid using `defaultRepositories()` and replace it with internal mirror repositories.
Even with mirrors, keep `localPlatformArtifacts()` in `repositories {}` because it is a local Ivy repository required for bundled plugins, local IDEs, and other local artifacts.

The `defaultRepositories()` helper adds the following remote repositories.
Mirror or proxy these endpoints internally:

Cache redirector endpoints (used by default):
- IntelliJ Platform releases: `https://cache-redirector.jetbrains.com/www.jetbrains.com/intellij-repository/releases`
- IntelliJ Platform snapshots: `https://cache-redirector.jetbrains.com/www.jetbrains.com/intellij-repository/snapshots`
- IntelliJ Platform dependencies: `https://cache-redirector.jetbrains.com/intellij-dependencies`
- JetBrains Marketplace (Maven): `https://cache-redirector.jetbrains.com/plugins.jetbrains.com/maven`
- JetBrains Runtime (Ivy): `https://cache-redirector.jetbrains.com/intellij-jbr`

Direct endpoints (when cache redirector is disabled):
- IntelliJ Platform releases: `https://www.jetbrains.com/intellij-repository/releases`
- IntelliJ Platform snapshots: `https://www.jetbrains.com/intellij-repository/snapshots`
- IntelliJ Platform dependencies: `https://packages.jetbrains.team/maven/p/ij/intellij-dependencies`
- JetBrains Marketplace (Maven): `https://plugins.jetbrains.com/maven`

Installer repositories (Ivy):
- JetBrains IDE installers: `https://download.jetbrains.com`
- Android Studio installers: `https://redirector.gvt1.com/edgedl/android/studio`

Most repository helpers accept a configuration action to override the URL, credentials, or content filters of the created repository.
For example, `releases { url = uri("https://example.com/intellij-releases") }` replaces the release repository URL without changing the other repositories.
The `customPluginRepository()` helper is an exception; see [Plugin Repositories](#plugin-repositories) for its local shim and authentication constraints.

Repository mirrors do not redirect separate metadata requests, such as IDE release listings or the plugin update check.
For these requests, see the [`productsReleasesCdnBuildsUrl`](tools_intellij_platform_gradle_plugin_gradle_properties.md#productsReleasesCdnBuildsUrl),
[`productsReleasesAndroidStudioUrl`](tools_intellij_platform_gradle_plugin_gradle_properties.md#productsReleasesAndroidStudioUrl),
and [`selfUpdateCheck`](tools_intellij_platform_gradle_plugin_gradle_properties.md#selfUpdateCheck) properties.
See also [](tools_intellij_platform_gradle_plugin_faq.md#offline-mode).

## IntelliJ Platform Installers

IntelliJ Platform installers are the final IDE distributions delivered to end-users for installing and running products on their machines.
Those installers can also be used for development and running the IntelliJ Plugin Verifier tool integrated with the [`verifyPlugin`](tools_intellij_platform_gradle_plugin_tasks.md#verifyPlugin) task.

| Function                    | Description                                                |
|-----------------------------|------------------------------------------------------------|
| `jetbrainsIdeInstallers()`  | Adds a repository for accessing JetBrains IDEs installers. |
| `androidStudioInstallers()` | Adds a repository for accessing Android Studio installers. |

See also:
- [](tools_intellij_platform_gradle_plugin_dependencies_extension.md#target-versions-installers)
- [](intellij_artifacts.md)
- [](verifying_plugin_compatibility.md)


## IntelliJ Maven Repositories

IntelliJ Platform artifacts can be also delivered as multi-OS archives, however they do not contain [](tools_intellij_platform_gradle_plugin_jetbrains_runtime.md) bundled and require adding it explicitly to the project dependencies.

The following IntelliJ Platform repositories contain not only the IntelliJ Platform releases in stable, snapshot, and nightly versions, but also various dependencies, such as:
- Java Compiler required for [](tools_intellij_platform_gradle_plugin_dependencies_extension.md#code-instrumentation)
- Test Framework required for [](tools_intellij_platform_gradle_plugin_dependencies_extension.md#testing)

| Function      | Description                                                                                 |
|---------------|---------------------------------------------------------------------------------------------|
| `releases()`  | Adds a repository for accessing IntelliJ Platform stable releases.                          |
| `snapshots()` | Adds a repository for accessing IntelliJ Platform snapshot releases.                        |
| `nightly()`   | Adds a repository for accessing IntelliJ Platform nightly releases, not available publicly. |

See also:
- [](tools_intellij_platform_gradle_plugin_dependencies_extension.md#target-versions-multi-os-archives)
- [](intellij_artifacts.md)


## Plugin Repositories

It is possible to define a dependency on another plugin using [](tools_intellij_platform_gradle_plugin_dependencies_extension.md#plugins) helpers.
Such plugins are resolved as any other dependencies in Gradle using repositories added to the project configuration.

The common repository hosting plugins is [JetBrains Marketplace](https://plugins.jetbrains.com), which can be added with the `marketplace()` helper.
To refer to its plugins, use the [`plugin(id, version)`](tools_intellij_platform_gradle_plugin_dependencies_extension.md#plugins) dependency helper.

It is also possible to resolve plugins from regular Maven repositories other than JetBrains Marketplace.
In such a case, refer to them using [`plugin(id, version, group)`](tools_intellij_platform_gradle_plugin_dependencies_extension.md#plugins), which will build `group:id:version` plugin coordinates.

The third possibility is to use a [custom plugin repository](custom_plugin_repository.md) with optional authorization credentials provided by defining the URL to the XML listing file, like:

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

```kotlin
import org.jetbrains.intellij.platform.gradle.CustomPluginRepositoryType

repositories {
  intellijPlatform {
    customPluginRepository("https://example.com/plugins.xml", CustomPluginRepositoryType.SIMPLE) {
      credentials<HttpHeaderCredentials> {
        name = "Authorization"
        value = "Automation amFrdWJfdGVzdDotX...MkV2UkFwekFWTnNwZjA="
      }
      authentication {
        create<HttpHeaderAuthentication>("header")
      }
    }
  }
}
```

</tab>
<tab title="Groovy" group-key="groovy">

```groovy
import org.jetbrains.intellij.platform.gradle.CustomPluginRepositoryType

repositories {
  intellijPlatform {
    customPluginRepository('https://example.com/plugins.xml', CustomPluginRepositoryType.SIMPLE) { repository ->
      repository.credentials(HttpHeaderCredentials) {
        name = 'Authorization'
        value = 'Automation amFrdWJfdGVzdDotX...MkV2UkFwekFWTnNwZjA='
      }
      repository.authentication {
        header(HttpHeaderAuthentication)
      }
    }
  }
}
```

</tab>
</tabs>

`customPluginRepository()` exposes the XML listing and plugin downloads to Gradle through a local HTTP shim server.
Pass the upstream listing URL as the `url` argument; the configuration action cannot change it.
The action configures the local Ivy repository after its shim URL is assigned; changing `url` replaces that endpoint, not the upstream URL.
The helper does not reset the URL afterward, so overriding it can break plugin resolution.
Only `PasswordCredentials` and `HttpHeaderCredentials` configured by the action are forwarded upstream, not arbitrary Gradle authentication settings.
For the shim server's port configuration, see [`shimServerPort`](tools_intellij_platform_gradle_plugin_gradle_properties.md#shimServerPort).

The final plugin archive is eventually resolved using the same credentials used for resolving the listing.

| Function                            | Description                                                                                                                                                              |
|-------------------------------------|--------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| `marketplace()`                     | Adds a repository for accessing plugins hosted on [JetBrains Marketplace](https://plugins.jetbrains.com).                                                                |
| `customPluginRepository(url, type)` | Creates a custom plugin repository from which plugins can be resolved. Supports optional credentials (e.g., HttpHeaderCredentials). See [](custom_plugin_repository.md). |

> If using macOS and [Configuration Cache](https://docs.gradle.org/current/userguide/configuration_cache.html) is enabled, see [this FAQ entry](tools_intellij_platform_gradle_plugin_faq.md#external-process-unsupported-macos).
{style="note"}


## Additional Repositories

| Function                            | Description                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          |
|-------------------------------------|------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| `localPlatformArtifacts()`          | Certain dependencies, such as the [local IntelliJ Platform instance](tools_intellij_platform_gradle_plugin.md#dependenciesLocalPlatform) and bundled IDE plugins, need extra pre-processing before they can be correctly used by the IntelliJ Platform Gradle Plugin and loaded by Gradle. <p>This pre-processing involves generating XML files that detail these specific artifacts. Once created, these are stored in a unique custom [Ivy](https://ant.apache.org/ivy/) repository directory.</p> |
| `intellijDependencies()`            | Adds a repository for accessing IntelliJ Platform dependencies.                                                                                                                                                                                                                                                                                                                                                                                                                                      |
| `jetbrainsRuntime()`                | Adds a repository for accessing [JetBrains Runtime](ide_development_instance.md#using-a-jetbrains-runtime-for-the-development-instance) releases.                                                                                                                                                                                                                                                                                                                                                    |

See also:

- [](plugin_dependencies.md)

<snippet id="localPlatformArtifacts_required">

> Note that unless using recommended default [`defaultRepositories()`](tools_intellij_platform_gradle_plugin_repositories_extension.md#default-repositories),
> the [`localPlatformArtifacts()`](tools_intellij_platform_gradle_plugin_repositories_extension.md#additional-repositories) entry needs to be added to the `repositories {}` block explicitly to use local dependencies (bundled plugins, local IDE, custom plugin repositories, etc.).
>
{style="tip" title="localPlatformArtifacts() and defaultRepositories()"}

</snippet>

<include from="snippets.topic" element-id="missingContent"/>
