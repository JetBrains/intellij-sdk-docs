<!-- Copyright 2000-2026 JetBrains s.r.o. and contributors. Use of this source code is governed by the Apache 2.0 license. -->

# Component Model

<web-summary>
How the IntelliJ Platform hosts the services, extensions, and listeners of plugins in application, project, and module containers, how it creates them, and when it disposes them.
</web-summary>

<link-summary>How the application, project, and module containers create, provide, and dispose the services, extensions, and listeners of plugins.</link-summary>

Plugins do not create their main objects directly.
A plugin declares [services](plugin_services.md), [extensions](plugin_extensions.md), and [listeners](plugin_listeners.md)
in its <path>[plugin.xml](plugin_configuration_file.md)</path> file or with annotations,
and _containers_ of the IntelliJ Platform create them when they are first needed, pass them their dependencies, and dispose them when they are no longer needed.

The container that holds an object defines:

* Where plugin code gets the object.
* Which parameters the object receives in its constructor.
* How long the object lives, and which other objects it can safely reference.

These rules apply to every plugin.
Breaking them leads to memory leaks after closing a project, errors after unloading a plugin, and slower IDE startup.

> The name _component model_ comes from plugin components, which containers created eagerly in older versions of the IntelliJ Platform.
> [Components](plugin_components.md) are deprecated.
> New plugins use services, extensions, and listeners instead.
>
{style="note"}

## Containers

Every container implements [`ComponentManager`](%gh-ic%/platform/extensions/src/com/intellij/openapi/components/ComponentManager.java).
There are three kinds of containers:

* The [`Application`](%gh-ic%/platform/core-api/src/com/intellij/openapi/application/Application.java) container exists once for the whole IDE session.
  Plugin code gets it with [`ApplicationManager.getApplication()`](%gh-ic%/platform/core-api/src/com/intellij/openapi/application/ApplicationManager.java).
* A [`Project`](%gh-ic%/platform/core-api/src/com/intellij/openapi/project/Project.java) container exists for each open [project](project.md).
  The _default project_ returned by
  [`ProjectManager.getDefaultProject()`](%gh-ic%/platform/projectModel-api/src/com/intellij/openapi/project/ProjectManager.java)
  is a project container too: it stores the template settings for new projects.
  `Project.isDefault()` returns `true` for it.
* A [`Module`](%gh-ic%/platform/core-api/src/com/intellij/openapi/module/Module.java) container exists for each [module](module.md) of a project.

The containers form a hierarchy:
the application container is the parent of all project containers, and each project container is the parent of the containers of its modules.
A container never outlives its parent: closing a project disposes its modules, and exiting the IDE closes all projects.

```plantuml
@startuml

skinparam DefaultFontName JetBrains Sans
skinparam DefaultFontSize 14
hide empty members
hide circle

interface ComponentManager
interface Application
interface Project
interface Module

ComponentManager <|-- Application
ComponentManager <|-- Project
ComponentManager <|-- Module

Application "1" o-- "*" Project : parent of
Project "1" o-- "*" Module : parent of

@enduml
```

Each container holds the objects that plugins declare for its level, and it provides some infrastructure for them:

| Container   | Services                                                                                                         | Extensions of extension points with area | Listeners                | Message bus and coroutine scope |
|-------------|------------------------------------------------------------------------------------------------------------------|------------------------------------------|--------------------------|---------------------------------|
| Application | `<applicationService>`, [`@Service`](%gh-ic%/platform/core-api/src/com/intellij/openapi/components/Service.java) | `IDEA_APPLICATION` (default)             | `<applicationListeners>` | Yes                             |
| Project     | `<projectService>`, `@Service(Service.Level.PROJECT)`                                                            | `IDEA_PROJECT`                           | `<projectListeners>`     | Yes                             |
| Module      | `<moduleService>` ([not recommended](plugin_services.md#types))                                                  | `IDEA_MODULE` (deprecated)               | –                        | No                              |

Most extension points are application-level, including the ones for project-specific features, such as [inspections](code_inspections_and_intentions.md).
Their extensions receive the project as a method parameter, so a single extension instance serves all open projects.
For the message bus of each container, see [](messaging_infrastructure.md).
For the coroutine scopes of the application and project containers, see [](coroutine_scopes.md).

## Creating Objects

When the IntelliJ Platform creates a container, the container registers the services, extensions, and listeners that enabled plugins declare for its level.
Except for deprecated components, it does not create any instances at this point.
It creates them on first use:

* A service when plugin or platform code first [retrieves it](plugin_services.md#retrieving-a-service).
* The extensions of an extension point when code first requests them, for example, with
  [`ExtensionPointName.getExtensionList()`](%gh-ic%/platform/extensions/src/com/intellij/openapi/extensions/ExtensionPointName.kt).
* A listener when the first message is sent to its topic.

Therefore, the objects of a plugin cost nothing until they are used.
Do not create them early, for example, by retrieving services on IDE startup "to be ready", as this slows down startup for all users of the plugin.

The container creates the instance of a service in the first thread that requests it, and other threads requesting the same service wait until it is ready.
The creation can't be canceled, and if creating a service requires the same service again, for example, through another service, the container reports an error.
Keep constructors fast, and do not get other services in constructors, see [](#getting-objects-on-demand).

### Constructor Parameters

The container calls a constructor with one of the parameter lists it supports for the object kind and container level:

| Object                | Application              | Project                                                            | Module           |
|-----------------------|--------------------------|--------------------------------------------------------------------|------------------|
| Service               | `()`, `(CoroutineScope)` | `()`, `(Project)`, `(CoroutineScope)`, `(Project, CoroutineScope)` | `()`, `(Module)` |
| Extension or listener | `()`                     | `()`, `(Project)`                                                  | `()`, `(Module)` |

A `Project` or `Module` parameter receives the container that creates the instance.
A `CoroutineScope` parameter receives a [service scope](coroutine_scopes.md#service-scopes), which the IntelliJ Platform cancels when the container is disposed or the plugin is unloaded.

Injecting other services in constructors is deprecated and not supported for light services, see [](#why-there-is-no-dependency-injection).

> Use inspection <control>Plugin DevKit | Code | Non-default constructors for service and extension class</control> to highlight constructors with unsupported parameters.

## Retrieving Objects

Retrieve an object from the container whose level matches the object's declaration:

* Application-level services from the `Application`, for example, with `ApplicationManager.getApplication().getService()` or `service<T>()` in Kotlin.
* Project-level services from the `Project` they belong to, for example, with `project.getService()` or `project.service<T>()` in Kotlin.
* Extensions of application-level extension points with
  [`ExtensionPointName.getExtensionList()`](%gh-ic%/platform/extensions/src/com/intellij/openapi/extensions/ExtensionPointName.kt),
  and extensions of project-level extension points with
  [`ProjectExtensionPointName.getExtensions(project)`](%gh-ic%/platform/extensions/src/com/intellij/openapi/extensions/ProjectExtensionPointName.kt).

Retrieving a service from the wrong container doesn't fail, but it doesn't work as expected either:

* A project container finds an application-level service declared in <path>plugin.xml</path> through its parent, but logs an error.
* A container creates a light service when code retrieves it from this container, regardless of the level in the `@Service` annotation.
  For example, retrieving an application-level light service from a project creates a separate instance for this project.

Use inspection <control>Plugin DevKit | Code | Incorrect service retrieving</control> to highlight such calls.

When code must not create a service that doesn't exist yet, for example, to clean up the service's data only if it was used,
call [`ComponentManager.getServiceIfCreated()`](%gh-ic%/platform/extensions/src/com/intellij/openapi/components/ComponentManager.java) (`serviceIfCreated<T>()` in Kotlin).

Retrieve an object each time code needs it, and do not keep it in a field for later use.
The reasons follow from the lifetimes of objects, described in the next section, and are summarized in [](#getting-objects-on-demand).

## Lifetimes

An object lives as long as both its container and its plugin.
The IntelliJ Platform creates it on first use, as described in [](#creating-objects), and ends its life in one of two cases:
when the container is disposed, or when the plugin is unloaded.

### Disposing a Container

When the user closes a project, the IntelliJ Platform disposes its project and module containers.
When the user exits the IDE, the IntelliJ Platform disposes all project containers and then the application container.
A container goes through the following steps:

1. The container disposes the objects registered with it as a parent [disposable](disposers.md) and the connections to its message bus.
   From now on, [`ComponentManager.isDisposed()`](%gh-ic%/platform/extensions/src/com/intellij/openapi/components/ComponentManager.java) returns `true`.
2. The container cancels its coroutine scope, and with it the scopes injected into its services.
3. The container disposes its created services that implement [`Disposable`](%gh-ic%/platform/util/src/com/intellij/openapi/Disposable.java) and releases all instances it holds.

Extensions and listeners are not disposed, see [](disposers.md#automatically-disposed-objects).

Disposal affects plugin code in two ways.

First, asynchronous code can run while its project is being closed.
From the moment disposal starts, `getService()` throws a `CancellationException`.
Treat it like any other [cancellation](background_processes.md#handling-cancellation) and never swallow or log it.
An [`AlreadyDisposedException`](%gh-ic%/platform/core-api/src/com/intellij/serviceContainer/AlreadyDisposedException.java) in the IDE log usually means that the code caught this exception and logged it instead of rethrowing it.

> Use inspection <control>Plugin DevKit | Code | Cancellation exception handled incorrectly</control> to highlight such code.

Launch coroutines [in a service scope](launching_coroutines.md#launching-coroutine-from-service-scope), so that the IntelliJ Platform cancels them when the project closes.
For [`Application.invokeLater()`](%gh-ic%/platform/core-api/src/com/intellij/openapi/application/Application.java), pass `project.getDisposed()` as the `expired` condition, so that the IntelliJ Platform does not run the code after the project is disposed.

Second, an object must not keep references to objects in a container with a shorter lifetime.
For example, an application-level service that stores a `Project` in a field keeps the closed project in memory until the IDE exits.
Pass the project as a method parameter instead, or move the project-specific state to a project-level service.

### Unloading a Plugin

When the user installs, updates, or uninstalls a [dynamic plugin](dynamic_plugins.md), the IntelliJ Platform unloads the plugin without restarting the IDE.
Each container then unregisters the services, extensions, and listeners of the plugin,
disposes the plugin's created services that implement `Disposable`,
and cancels the coroutine scopes of the plugin.
The containers and the objects of other plugins remain.

The plugin can be unloaded only if no remaining object references its classes.
Therefore:

* Register the resources of a plugin with a service of the plugin as the parent disposable, not with the `Application` or `Project`.
  See [](disposers.md#choosing-a-disposable-parent).
* Register listeners and callbacks with a parent disposable or a coroutine scope of the plugin, so that the IntelliJ Platform and other plugins don't keep references to them after the plugin is unloaded.

To find objects that keep a closed project or an unloaded plugin in memory, see [](disposers.md#diagnosing-disposer-leaks) and [](dynamic_plugins.md#diagnosing-leaks).

## Getting Objects on Demand

Plugin code must not keep instances of services or extensions in fields, properties, static variables, or Kotlin objects.
Instead, it gets them in the method that uses them, each time the method runs.

Keeping an instance in a local variable while the method runs is fine, because the variable does not outlive the method call.
A lambda or an anonymous class that captures the variable and runs later, such as a callback, keeps the instance like a field.
Retrieve the object inside the callback instead.

The following example gets a service in a method and keeps it in a local variable:

<tabs group="languages">

<tab title="Java" group-key="java">

```java
@Service(Service.Level.PROJECT)
public final class MyProjectService {
  private final Project myProject;

  MyProjectService(Project project) {
    myProject = project;
  }

  public void update() {
    // get the service when it is needed:
    // a local variable is fine, a field is not
    MyCacheService cache = MyCacheService.getInstance(myProject);
    cache.invalidate();
    cache.rebuild();
  }
}
```

</tab>

<tab title="Kotlin" group-key="kotlin">

```kotlin
@Service(Service.Level.PROJECT)
class MyProjectService(private val project: Project) {
  fun update() {
    // get the service when it is needed:
    // a local variable is fine, a property is not
    val cache = project.service<MyCacheService>()
    cache.invalidate()
    cache.rebuild()
  }
}
```

</tab>

</tabs>

A reference kept in a field fixes the instance that existed when the code retrieved it.
The container, however, controls the lifetime of the instance and can end it at any time, as described in [](#lifetimes):

* After the user closes a project, a project-level service kept in a field is a disposed object with an outdated state, and it keeps the closed project in memory.
  A new `getService()` call throws a `CancellationException` instead, which the calling code handles like any other cancellation.
* After a plugin is unloaded, a field referencing its service or extension prevents unloading the plugin's classes.
  After the plugin is loaded again, the container creates new instances, and the field still references the old one.
* The list of extensions of a [dynamic extension point](plugin_extension_points.md#dynamic-extension-points) changes when plugins are loaded or unloaded.
  A list kept in a field misses the new extensions and keeps the removed ones.
* In tests, [`ComponentManager.replaceService()`](%gh-ic%/platform/testFramework/common/src/ServiceContainerUtil.kt) from the test framework replaces a service with a test implementation for a single test.
  A field initialized before the replacement bypasses it.
* A service assigned to a field when its owner is created is created together with the owner, even if the owner never uses it.
  This slows down IDE startup and project opening.

Getting an object again is cheap:
after the first call, `getService()` returns the existing instance found by its class, and `ExtensionPointName.getExtensionList()` returns the cached list.

### Why There Is No Dependency Injection

Many frameworks inject the dependencies of an object as constructor parameters.
Older versions of the IntelliJ Platform did this for components and services too, and the IntelliJ Platform deprecated it for the following reasons:

* Injecting creates all dependencies of an instance together with it.
  Creating one service would create its entire dependency tree, even if the code using a dependency never runs.
* Injected dependencies are stored in fields, so they have all the problems of [references kept in fields](#getting-objects-on-demand).
* Two services that use each other can't be created by injecting them into each other.
  With services retrieved on demand, they work as long as their constructors don't retrieve each other.

The container injects only objects that live at least as long as the instance it creates:
the `Project` or `Module` that owns the instance, and the coroutine scope of the instance itself.
Therefore, a project-level service can keep its `Project` in a field, as shown in the example above.

## Choosing a Level

The level of a service, extension point, or listener follows from the data it works with:

* For state that belongs to a project, use a project-level service, even if every project uses the same logic.
  For state shared by the whole IDE, such as caches that don't depend on a project, use an application-level service.
* Avoid module-level services, as each module of every open project gets its own instance.
  Use a project-level service with methods that take the module as a parameter instead.
  Light services are not available on the module level.
* For new extension points, use the default application level and pass the `Project` as a method parameter.
  See the `area` attribute in [](plugin_configuration_file.md#idea-plugin__extensionPoints__extensionPoint).
* For events of a specific project, register a project-level listener.
  Its instance receives the `Project` in the constructor.
  To receive the events of an application-level topic in a project-level listener, the topic must [broadcast](messaging_infrastructure.md#broadcasting) to child buses.
