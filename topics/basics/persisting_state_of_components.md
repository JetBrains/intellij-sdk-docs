<!-- Copyright 2000-2026 JetBrains s.r.o. and contributors. Use of this source code is governed by the Apache 2.0 license. -->

# Persisting State of Components

<!-- https://jb.gg/ij-psoc -->

<web-summary>
Persisting the state of components for IntelliJ Platform plugins and sharing settings between IDE installations.
</web-summary>

<link-summary>Persisting data that is available after the IDE restarts and can be shared between different IDE installations.</link-summary>

The IntelliJ Platform provides an API that allows components or services to persist their state between restarts of the IDE.
The API allows for persisting simple key-value entries and complex state classes.

## Choosing a Persistence API

- Use [`PasswordSafe`](persisting_sensitive_data.md) for credentials, passwords, API keys and other sensitive data.
- Use [`PropertiesComponent`](#using-propertiescomponent-for-simple-non-roamable-persistence) for a few simple local values.
- Use [`PersistentStateComponent`](#implementing-the-persistentstatecomponent-interface) for structured settings or when you need to define an explicit [storage location](#defining-the-storage-location).

```mermaid
flowchart TB
    A{"Is the data sensitive?"}
    A -->|Yes| S["PasswordSafe"]
    A -->|No| B{"A few simple local values in a map-like structure?"}
    B -->|Yes| P["PropertiesComponent"]
    B -->|No| C{"Language?"}
    C -->|Kotlin| K["SerializablePersistentStateComponent"]
    C -->|Java| J["PersistentStateComponent"]

    click S "persisting_sensitive_data.md"
    click P "#using-propertiescomponent-for-simple-non-roamable-persistence"
    click K "#SerializablePersistentStateComponent"
    click J "#implementing-the-persistentstatecomponent-interface"
```

## Using `PersistentStateComponent`

[`PersistentStateComponent`](%gh-ic%/platform/projectModel-api/src/com/intellij/openapi/components/PersistentStateComponent.java) allows for persisting state classes and gives the most flexibility for defining the values to be persisted, their format, and storage location.

Choose scope, service, state and storage:

1. Choose the [scope](#defining-the-component-scope): application-level settings or project-level settings.
2. Declare the persistent state component as a [light service](plugin_services.md#light-services) or [register it in the plugin configuration file](plugin_services.md#declaring-a-service).
3. Define the [state class](#implementing-the-state-class).
4. [Implement the persistent state component](#implementing-the-persistentstatecomponent-interface).
5. Configure the [storage location](#defining-the-storage-location) in [`@State`](%gh-ic%/platform/projectModel-api/src/com/intellij/openapi/components/State.java) and [`@Storage`](%gh-ic%/platform/projectModel-api/src/com/intellij/openapi/components/Storage.java).

Optionally, consider the following aspects:

6. For application-level settings, decide how to share them across IDE installations.
   See [Roaming Settings](roaming_settings.md).
7. For [split plugins](split_mode_and_remote_development.md), check whether you need explicit frontend and backend synchronization metadata.
   See [](persistent_state_in_split_mode.md).

> Instances of extensions can't persist their state by implementing `PersistentStateComponent`.
> If an extension needs to have a persistent state, define a separate service responsible for managing that state.
>
{style="note"}

### Defining the Component Scope

The service registration determines whether the component persists settings at the application level or separately for each project.

For [light services](plugin_services.md#light-services), the [`@Service`](%gh-ic%/platform/core-api/src/com/intellij/openapi/components/Service.java) annotation determines the scope:

- Use `@Service(Service.Level.PROJECT)` for project-level settings.
- Use `@Service` or `@Service(Service.Level.APP)` for application-level settings.

For services registered in the [plugin configuration file](plugin_configuration_file.md),
use `<projectService>` for project-level settings or `<applicationService>` for application-level settings.

The following example declares a project-scoped light service and retrieves it from a `Project` instance.

<tabs group="languages">

<tab title="Kotlin" group-key="kotlin">

```kotlin
import com.intellij.openapi.components.Service

@Service(Service.Level.PROJECT)
// additional annotations
class MySettings /* ... */
```

This persistent component can be retrieved using the `service` extension function:

```kotlin
val settings = project.service<MySettings>()
settings.compactMode = true
```

</tab>

<tab title="Java" group-key="java">

```java
import com.intellij.openapi.components.Service;

@Service(Service.Level.PROJECT)
// additional annotations
public final class MySettings { /* ... */ }
```

This persistent component can be retrieved from a project:

```java
MySettings settings = project.getService(MySettings.class);
settings.setCompactMode(true);
```

</tab>

</tabs>

### Implementing a Persistent State Component
{#implementing-the-persistentstatecomponent-interface}

A **state class** holds the values that a service persists, such as user settings.
See [](#implementing-the-state-class) for serialization rules and supported types.

<tabs group="languages">

<tab title="Kotlin" group-key="kotlin">

<chapter title="SerializablePersistentStateComponent" id="SerializablePersistentStateComponent">

Extend [`SerializablePersistentStateComponent`](%gh-ic%/platform/projectModel-api/src/com/intellij/openapi/components/SerializablePersistentStateComponent.kt) with an immutable state class represented as a Kotlin `data class` whose properties have default values.

Expose state values through properties on the component.
Read each value from `state` in the getter, and use `updateState()` with `copy()` in the setter to replace the state atomically.

Example:

```kotlin
import com.intellij.util.xmlb.annotations.Property

@Service
@State(...)
class MySettings : SerializablePersistentStateComponent<MySettings.State>(State()) {

  var stringValue: String
    get() = state.stringValue
    set(value) {
      updateState {
        it.copy(stringValue = value)
      }
    }

  fun addNumber(number: Int) {
    updateState { current ->
      current.copy(numbers = current.numbers + number)
    }
  }

  data class State (
    @Property val stringValue: String = "default value",
    @Property val numbers: List<Int> = emptyList()
  )
}
```

> `SerializablePersistentStateComponent` implements [`PersistentStateComponentWithModificationTracker`](%gh-ic%/platform/projectModel-api/src/com/intellij/openapi/components/PersistentStateComponentWithModificationTracker.java) and tracks modifications internally.
> Copy-on-write updates with `updateState()` ensure atomic modifications and thread safety, and allow the component to track changes.
> During save processing, the Platform can use `getStateModificationCount()` to detect changes and skip calling `getState()` when the state has not changed.
>
{style="note"}

</chapter>

</tab>

<tab title="Java" group-key="java">

The state class can either be a separate class or the class implementing `PersistentStateComponent`.
Prefer a separate state class.

<chapter title="Persistent Component with Separate State Class">

The state class must have a no-argument constructor.
Initialize its public fields with default values, which define the component's default state when nothing has been persisted.

`getState()` returns the current state object for serialization, and `loadState()` replaces it with the state loaded from storage.

```java
@Service
@State(...)
public final class MySettings implements PersistentStateComponent<MySettings.State> {

  public static class State {
    public String stringValue = "default value";
  }

  private State myState = new State();

  @Override
  public State getState() {
    return myState;
  }

  @Override
  public void loadState(State state) {
    myState = state;
  }
}
```

</chapter>

<chapter title="Persistent Component Being a State Class">

Alternatively, the component itself can be the state class.
In this case, `getState()` returns the component, and `loadState()` copies the loaded state to it.

```java
@Service
@State(...)
public final class MySettings implements PersistentStateComponent<MySettings> {

  public String stringValue = "default value";

  @Override
  public MySettings getState() {
    return this;
  }

  @Override
  public void loadState(MySettings state) {
    XmlSerializerUtil.copyBean(state, this);
  }
}
```

</chapter>

</tab>

</tabs>

### Implementing the State Class

By default, the Platform XML Serializer serializes:
* public fields,
* [annotated](%gh-ic%/platform/util/src/com/intellij/util/xmlb/annotations) private fields (see also [Customizing the XML format of persisted values](#customizing-the-xml-format-of-persisted-values)),
* and bean properties.

The following data types can be persisted:

- numbers (both primitive types, such as `int`, and boxed types, such as `Integer`)
- booleans
- strings
- collections
- maps
- enums

For other types, use a custom converter as shown in [](#persisting-values-with-a-custom-converter).

<tabs group="languages">

<tab title="Kotlin" group-key="kotlin">

For `SerializablePersistentStateComponent`, declare the state as a `data class` with persisted values as `val` properties in its primary constructor.

- Annotate those properties with [`@Property`](%gh-ic%/platform/util/src/com/intellij/util/xmlb/annotations/Property.java), so the serializer can use their backing fields without setters.
- Give every primary-constructor parameter a default value; Kotlin then generates a JVM no-argument constructor.
- Ensure immutable values for collections and maps.
A `val` property does not make a collection or map immutable, because its contents can still change.

Kotlin generates an `equals()` method for a `data class` that compares the properties declared in its primary constructor.

For an example of updating a collection without mutating it in place, see the [Kotlin implementation](#SerializablePersistentStateComponent).

</tab>

<tab title="Java" group-key="java">

In a Java state class, use public fields or bean properties with public getters and setters for persisted values.
If the state class is nested inside the component, declare it `static` so it does not require a component instance to construct it.

Set default values in field initializers or in the no-argument constructor.

Remember to provide default constructor -- either explicitly defined or generated by the compiler.

Override `equals()` to compare state values rather than object identity.
Without an override, the serializer compares serializable members field by field.

</tab>

</tabs>

### Defining the Storage Location

To specify where the component stores its state, annotate the `PersistentStateComponent` implementation with [`@State`](%gh-ic%/platform/projectModel-api/src/com/intellij/openapi/components/State.java) annotation containing [`@Storage`](%gh-ic%/platform/projectModel-api/src/com/intellij/openapi/components/Storage.java).

The following example configures application-level settings persisted to `mySettings.xml` under the IDE configuration directory.

<tabs group="languages">

<tab title="Kotlin" group-key="kotlin">

```kotlin
import com.intellij.openapi.components.Service
import com.intellij.openapi.components.State
import com.intellij.openapi.components.Storage

@Service
@State(
  name = "MySettings",
  storages = [Storage("mySettings.xml")]
)
class MySettings /* ...  */
```

</tab>

<tab title="Java" group-key="java">

```java
import com.intellij.openapi.components.Service;
import com.intellij.openapi.components.State;
import com.intellij.openapi.components.Storage;

@Service
@State(
  name = "MySettings",
  storages = @Storage("mySettings.xml")
)
public final class MySettings { /* ... */ }
```

</tab>

</tabs>

> For a Java example that persists application-level settings into an explicit storage file with [`@Storage`](%gh-ic%/platform/projectModel-api/src/com/intellij/openapi/components/Storage.java), see [`AppSettings` in the Settings Tutorial](settings_tutorial.md#the-appsettings-class).
>
{style="note"}

The [`@State`](%gh-ic%/platform/projectModel-api/src/com/intellij/openapi/components/State.java) annotation has the following fields:
- **`name`** (required): identifies the persisted component and appears as the `name` attribute of its `<component>` element in the persisted XML.
- **`storages`**: lists the [`@Storage`](%gh-ic%/platform/projectModel-api/src/com/intellij/openapi/components/Storage.java) annotations that specify the storage locations.


| Data to persist | Storage configuration |
|---|---|
| Application-level settings | Application service with named storage, such as [`@Storage("myPlugin.xml")`](%gh-ic%/platform/projectModel-api/src/com/intellij/openapi/components/Storage.java). |
| Shared project settings | Project service with named storage, such as [`@Storage("myPlugin.xml")`](%gh-ic%/platform/projectModel-api/src/com/intellij/openapi/components/Storage.java). |
| Personal or machine-specific settings for one project | Project service with [`@Storage(StoragePathMacros.WORKSPACE_FILE)`](%gh-ic%/platform/projectModel-api/src/com/intellij/openapi/components/Storage.java). |
| Rebuildable project or application data | [`@Storage(StoragePathMacros.CACHE_FILE)`](%gh-ic%/platform/projectModel-api/src/com/intellij/openapi/components/Storage.java) at the corresponding scope. Use only for data that is safe to delete and rebuild. |

For default storage locations and version-control recommendations, see [Typical Storage Locations](#typical-storage-locations).

> For application-level settings, the `storages` parameter must contain at least one [`@Storage`](%gh-ic%/platform/projectModel-api/src/com/intellij/openapi/components/Storage.java) entry.
> Use a custom file instead of the deprecated <path>other.xml</path>.
>
> For project-level settings, it is strongly recommend to use [`@Storage`](%gh-ic%/platform/projectModel-api/src/com/intellij/openapi/components/Storage.java) with an explicit file name, as in [`@Storage("myPlugin.xml")`](%gh-ic%/platform/projectModel-api/src/com/intellij/openapi/components/Storage.java).
> A dedicated file makes it clear where your plugin stores its settings.
>
> Without an explicit project storage location, the IntelliJ Platform uses <path>.idea/misc.xml</path> in directory-based projects.
> That file can contain settings from multiple plugins.
>
{style="note"}

Refer to [`StoragePathMacros`](%gh-ic%/platform/projectModel-api/src/com/intellij/openapi/components/StoragePathMacros.java) for commonly used macros.

The `roamingType` parameter of the [`@Storage`](%gh-ic%/platform/projectModel-api/src/com/intellij/openapi/components/Storage.java) annotation specifies whether and how the settings are shared between IDE installations.
See [](roaming_settings.md#roaming-types) for details.

If `reloadable` is `false`, a full project or application reload is required when the XML file changes externally and the state has changed.

### Customizing the XML Format of Persisted Values

> Consider using annotation parameters only to achieve backward compatibility.
> Otherwise, feel free to file issues about specific serialization cosmetics.
>
{style="note"}

To use the default bean serialization but customize the storage format in XML (for example, for compatibility with previous versions of a plugin or externally defined XML formats), use the
[`@Tag`](%gh-ic%/platform/util/src/com/intellij/util/xmlb/annotations/Tag.java),
[`@Attribute`](%gh-ic%/platform/util/src/com/intellij/util/xmlb/annotations/Attribute.java),
[`@Property`](%gh-ic%/platform/util/src/com/intellij/util/xmlb/annotations/Property.java),
[`@MapAnnotation`](%gh-ic%/platform/util/src/com/intellij/util/xmlb/annotations/MapAnnotation.java),
[`@XMap`](%gh-ic%/platform/util/src/com/intellij/util/xmlb/annotations/XMap.java),
and [`@XCollection`](%gh-ic%/platform/util/src/com/intellij/util/xmlb/annotations/XCollection.java)
annotations.

Use [`@Transient`](%gh-ic%/platform/util/src/com/intellij/util/xmlb/annotations/Transient.java) to exclude a state property from serialization.

<tabs group="languages">

<tab title="Kotlin" group-key="kotlin">

```kotlin
import com.intellij.util.xmlb.annotations.Transient

data class State (
  @Transient val transientValue: String = "Not persisted"
)
```

</tab>

<tab title="Java" group-key="java">

Place [`@Transient`](%gh-ic%/platform/util/src/com/intellij/util/xmlb/annotations/Transient.java) on the field or, for a bean property, on the getter.

```java
import com.intellij.util.xmlb.annotations.Transient;

public final class State {
  @Transient
  public String transientValue = "Not persisted";
}
```

</tab>

</tabs>

If the state to serialize doesn't map cleanly to a JavaBean, then `org.jdom.Element` can be used as the state class.
In that case, use the `getState()` method to build an XML element with an arbitrary structure, which then is saved directly in the state XML file.
In the `loadState()` method, deserialize the JDOM element tree using any custom logic.
This is not recommended and should be avoided whenever possible.

Path macros in persisted values can be expanded when the IntelliJ Platform reads them.
To disable this expansion, implement [`PathMacroFilter`](%gh-ic%/jps/model-serialization/src/com/intellij/openapi/application/PathMacroFilter.java)
and register it in <include from="snippets.topic" element-id="ep"><var name="ep" value="com.intellij.pathMacroFilter"/></include>.

#### Persisting Values with a Custom Converter

Extend [`Converter`](%gh-ic%/platform/util/src/com/intellij/util/xmlb/api.kt) to convert a custom state value to a string when saving it to XML and back to its original type when loading it.
This example stores a `LocalDateTime` as a string containing the number of milliseconds since the Unix epoch.

<tabs group="languages">

<tab title="Kotlin" group-key="kotlin">

```kotlin
class LocalDateTimeConverter : Converter<LocalDateTime>() {
  override fun fromString(value: String): LocalDateTime {
    val instant = Instant.ofEpochMilli(value.toLong())
    return LocalDateTime.ofInstant(instant, ZoneId.systemDefault())
  }

  override fun toString(value: LocalDateTime): String {
    val instant = value.atZone(ZoneId.systemDefault()).toInstant()
    return instant.toEpochMilli().toString()
  }
}
```

</tab>

<tab title="Java" group-key="java">

```java
class LocalDateTimeConverter extends Converter<LocalDateTime> {
  public LocalDateTime fromString(@NotNull String value) {
    long epochMilli = Long.parseLong(value);
    ZoneId zoneId = ZoneId.systemDefault();
    return Instant.ofEpochMilli(epochMilli)
        .atZone(zoneId)
        .toLocalDateTime();
  }

  public String toString(LocalDateTime value) {
    ZoneId zoneId = ZoneId.systemDefault();
    long toEpochMilli = value.atZone(zoneId)
        .toInstant()
        .toEpochMilli();
    return Long.toString(toEpochMilli);
  }
}
```

</tab>

</tabs>

Specify the converter in [`@OptionTag`](%gh-ic%/platform/util/src/com/intellij/util/xmlb/annotations/OptionTag.java)
or [`@Attribute`](%gh-ic%/platform/util/src/com/intellij/util/xmlb/annotations/Attribute.java):

<tabs group="languages">

<tab title="Kotlin" group-key="kotlin">

```kotlin
data class State(
  @OptionTag(converter = LocalDateTimeConverter::class)
  var dateTime: LocalDateTime? = null,
)
```

</tab>

<tab title="Java" group-key="java">

```java
class State {
  @OptionTag(converter = LocalDateTimeConverter.class)
  public LocalDateTime dateTime;
}
```

</tab>

</tabs>

### Migrating Persisted Values

#### Project-scoped Settings Migration

If a plugin changes the format of persisted project configuration files, create a  [`ConverterProvider`](%gh-ic%/platform/lang-impl/src/com/intellij/conversion/ConverterProvider.java) implementation
and register it in the <include from="snippets.topic" element-id="ep"><var name="ep" value="com.intellij.project.converterProvider"/></include>.

Such a `ConverterProvider` creates a [`ProjectConverter`](%gh-ic%/platform/lang-impl/src/com/intellij/conversion/ProjectConverter.java), which runs before the project is loaded and migrates XML configuration files.

```xml
<extensions defaultExtensionNs="com.intellij">
  <project.converterProvider
    implementation="com.example.myplugin.project.MyProjectConverterProvider" />
</extensions>
```

> Use a converter only for major format changes.
>For a simple state property change, prefer migration in `PersistentStateComponent` methods or deprecate the old [`Storage`](%gh-ic%/platform/projectModel-api/src/com/intellij/openapi/components/Storage.java).
>

Use the `create*Converter()` methods to return a [`ConversionProcessor`](%gh-ic%/platform/lang-impl/src/com/intellij/conversion/ConversionProcessor.java) for supported project files.
Each `ConversionProcessor.isConversionNeeded()` checks whether the settings handled by that processor use the old format.
Its `process()` method converts those settings.

`ProjectConverter.isConversionNeeded()` reports whether files not covered by a `ConversionProcessor` need conversion.
Override `getAdditionalAffectedFiles()` to list those files.
Migrate them in `preProcessingFinished()`, `processingFinished()`, or `postProcessingFinished()`.
Return `true` only when those files need migration, so the IDE does not show a conversion dialog for a project that does not need it.

#### Application-scoped Settings Migration

For an application-level migration, keep the state backward compatible and migrate old values in the component state code, for example in `loadState()`.

If a component moves to a new storage file, keep the old storage as deprecated:

<tabs group="languages">

<tab title="Kotlin" group-key="kotlin">

```kotlin
@State(
  name = "MySettings",
  storages = [
    Storage("new-settings.xml"),
    Storage("old-settings.xml", deprecated = true),
  ],
)
```

</tab>

<tab title="Java" group-key="java">

```java
@State(
  name = "MySettings",
  storages = {
    @Storage("new-settings.xml"),
    @Storage(value = "old-settings.xml", deprecated = true)
  }
)
```

</tab>

</tabs>

The IntelliJ Platform reads state from deprecated storage only if the new storage does not exist, and does not write state to deprecated storage.

### Persistent Component Lifecycle

#### Saving the persistent state to XML

During save processing, the IntelliJ Platform calls `getState()` to obtain the state to persist.

With default XML serialization, the IntelliJ Platform serializes only state properties that differ from their default values.
For example, if the default state has `count = 0` and `enabled = false`, and the current state has `count = 1` and `enabled = false`, only `count` is persisted to XML.
If all properties have their default values, no state values are written for the component.

For persistent components that implement [`PersistentStateComponentWithModificationTracker`](%gh-ic%/platform/projectModel-api/src/com/intellij/openapi/components/PersistentStateComponentWithModificationTracker.java), the Platform can skip calling `getState()` if the value returned by `getStateModificationCount()` has not changed.
As a result, the Platform may not save state changes that do not update the modification count.

> `SerializablePersistentStateComponent` and `SimplePersistentStateComponent` implement this interface and track changes made through their supported update patterns.
>
{style="note"}

#### Loading the persistent state from XML

When the IntelliJ Platform creates a persistent component, it loads its persisted state.

If persisted state exists, the Platform calls `loadState()`.
Otherwise, it calls `noStateLoaded()`, which does nothing by default.

While the IDE is running, an external change to the state file can cause the Platform to call `loadState()` again.
For example, this can happen after a project file is updated from version control.
The component must apply the new state to its UI and related runtime objects.

## Using `PropertiesComponent` for Simple Non-Roamable Persistence

Use the [`PropertiesComponent`](%gh-ic%/platform/core-api/src/com/intellij/ide/util/PropertiesComponent.java) service to persist a small number of simple values,
such as toggle states, counters, or strings.

This map-like API supports primitive types (`boolean`, `int`, `long`, and `float`),
`String` values, and collections of `String` values.
It can persist application-level and project-level values.

> [Roaming](roaming_settings.md) is disabled for `PropertiesComponent`, so use it only for local or temporary properties that do not need backup or sync.
>
{style="warning"}

To retrieve a `PropertiesComponent` instance, use:

* `PropertiesComponent.getInstance()` for application-level values.
* `PropertiesComponent.getInstance(Project)` for project-level values.

> When using `PropertiesComponent`, follow these guidelines:
> - `PropertiesComponent` is a service-like class, so [service retrieval rules](plugin_services.md#retrieving-a-service) apply.
> - Prefix keys with the plugin ID because all plugins share the same persistence namespace.
>
{style="warning"}

### Persisting a Toggle, Switch or Other Boolean Values

To persist a boolean value that is disabled by default:

<tabs>

<tab title="Java">

```java
// Key is prefixed with plugin ID to prevent conflicts
private static final String PREVIEW_KEY = "com.example.plugin.preview";

// Persist a toggle
PropertiesComponent.getInstance().setValue(PREVIEW_KEY, value);
```

</tab>

<tab title="Kotlin">

```kotlin
// Key is prefixed with plugin ID to prevent conflicts
private const val PREVIEW_KEY = "com.example.plugin.preview"

// Persist a toggle
PropertiesComponent.getInstance().setValue(PREVIEW_KEY, value)
```

</tab>

</tabs>

Calling `setValue(PREVIEW_KEY, true)` stores `true` under the key.
Calling `setValue(PREVIEW_KEY, false)` doesn't store `false`.
Instead, it removes the key, because `false` is the default value for the two-argument `setValue()`.

To retrieve the value:

<tabs>

<tab title="Java">

```java
// Enable the preview if the stored value is "true" (a missing key counts as "false")
if (PropertiesComponent.getInstance().isTrueValue(PREVIEW_KEY)) {
  enablePreview();
}
```

</tab>

<tab title="Kotlin">

```kotlin
// Enable the preview if the stored value is "true" (a missing key counts as `false`)
if (PropertiesComponent.getInstance().isTrueValue(PREVIEW_KEY)) {
  enablePreview()
}
```

</tab>

</tabs>

`isTrueValue()` parses the stored value with [`Boolean.parseBoolean()`](https://docs.oracle.com/en/java/javase/21/docs/api/java.base/java/lang/Boolean.html#parseBoolean(java.lang.String)),
so it returns `true` only if the value is the string `true` (ignoring case), and `false` for any other value or a missing key.

To persist a boolean value that should be enabled by default, specify the default value.

<tabs>

<tab title="Java">

```java
// Persist a value only when it differs from the default
PropertiesComponent.getInstance().setValue(PREVIEW_KEY, value, true);
```

</tab>

<tab title="Kotlin">

```kotlin
// Persist a value only when it differs from the default
PropertiesComponent.getInstance().setValue(PREVIEW_KEY, value, true)
```

</tab>

</tabs>

The three-argument `setValue()` stores the value only when it differs from the default.
Otherwise, it removes the key.

To retrieve the value, pass the same default value to `getBoolean()`:

<tabs>

<tab title="Java">

```java
// Retrieve a value with `true` as the default
boolean isPreviewVisible = PropertiesComponent.getInstance().getBoolean(PREVIEW_KEY, true);
```

</tab>

<tab title="Kotlin">

```kotlin
// Retrieve a value with `true` as the default
val isPreviewVisible = PropertiesComponent.getInstance().getBoolean(PREVIEW_KEY, true)
```

</tab>

</tabs>

If the key is missing, `getBoolean()` returns the specified default value.

Use `updateValue()` when a value change must also trigger additional work:

<tabs>

<tab title="Java">

```java
if (PropertiesComponent.getInstance().updateValue(PREVIEW_KEY, enabled)) {
  updatePreview();
}
```

</tab>

<tab title="Kotlin">

```kotlin
if (PropertiesComponent.getInstance().updateValue(PREVIEW_KEY, enabled)) {
  updatePreview()
}
```

</tab>

</tabs>

`updateValue()` always stores `true` or `false` and returns `true` only when the value changed.
Unlike `setValue()`, it does not remove the key when the value equals a default.

### Persisting Primitive Values

Use typed methods for `int`, `float`, and `String` values.
Use the same default value in the getter and setter.

<tabs>

<tab title="Java">

```java
// Keys are prefixed with plugin ID to prevent conflicts
private static final String PREVIEW_LIMIT_KEY = "com.example.plugin.previewLimit";
private static final String PREVIEW_ZOOM_KEY = "com.example.plugin.previewZoom";
private static final String PREVIEW_STYLE_KEY = "com.example.plugin.previewStyle";

PropertiesComponent properties = PropertiesComponent.getInstance();
// Persist values only when they differ from the defaults
properties.setValue(PREVIEW_LIMIT_KEY, limit, 20);
properties.setValue(PREVIEW_ZOOM_KEY, zoom, 1.0f);
properties.setValue(PREVIEW_STYLE_KEY, style, "compact");
```

</tab>

<tab title="Kotlin">

```kotlin
// Keys are prefixed with plugin ID to prevent conflicts
private const val PREVIEW_LIMIT_KEY = "com.example.plugin.previewLimit"
private const val PREVIEW_ZOOM_KEY = "com.example.plugin.previewZoom"
private const val PREVIEW_STYLE_KEY = "com.example.plugin.previewStyle"

val properties = PropertiesComponent.getInstance()
// Persist values only when they differ from the defaults
properties.setValue(PREVIEW_LIMIT_KEY, limit, 20)
properties.setValue(PREVIEW_ZOOM_KEY, zoom, 1.0f)
properties.setValue(PREVIEW_STYLE_KEY, style, "compact")
```

</tab>

</tabs>

To retrieve the values, pass the same default values:

<tabs>

<tab title="Java">

```java
PropertiesComponent properties = PropertiesComponent.getInstance();
// Retrieve values with the same defaults as used when persisting them
int limit = properties.getInt(PREVIEW_LIMIT_KEY, 20);
float zoom = properties.getFloat(PREVIEW_ZOOM_KEY, 1.0f);
String style = properties.getValue(PREVIEW_STYLE_KEY, "compact");
```

</tab>

<tab title="Kotlin">

```kotlin
val properties = PropertiesComponent.getInstance()
// Retrieve values with the same defaults as used when persisting them
val limit = properties.getInt(PREVIEW_LIMIT_KEY, 20)
val zoom = properties.getFloat(PREVIEW_ZOOM_KEY, 1.0f)
val style = properties.getValue(PREVIEW_STYLE_KEY, "compact")
```

</tab>

</tabs>

`getInt()` and `getFloat()` return the default when the key is absent or invalid,
whereas `getValue()` returns it only when the key is absent.
Each three-argument `setValue()` follows the same default-value rule:
it stores the value only when it differs from the default and otherwise removes the key.

### Persisting Multiple Strings

Use `setList()` and `getList()` to persist a collection of strings.

<tabs>

<tab title="Java">

```java
// Key is prefixed with plugin ID to prevent conflicts
private static final String RECENT_PREVIEWS_KEY = "com.example.plugin.recentPreviews";

// Persist a list of strings
PropertiesComponent.getInstance().setList(RECENT_PREVIEWS_KEY, recentPreviews);
```

</tab>

<tab title="Kotlin">

```kotlin
// Key is prefixed with plugin ID to prevent conflicts
private const val RECENT_PREVIEWS_KEY = "com.example.plugin.recentPreviews"

// Persist a list of strings
PropertiesComponent.getInstance().setList(RECENT_PREVIEWS_KEY, recentPreviews)
```

</tab>

</tabs>

`setList()` stores a copy of the collection.

To retrieve the list:

<tabs>

<tab title="Java">

```java
// Retrieve the list, or `null` if no list is stored
List<String> recentPreviews = PropertiesComponent.getInstance().getList(RECENT_PREVIEWS_KEY);
```

</tab>

<tab title="Kotlin">

```kotlin
// Retrieve the list, or `null` if no list is stored
val recentPreviews = PropertiesComponent.getInstance().getList(RECENT_PREVIEWS_KEY)
```

</tab>

</tabs>

If the key is missing, `getList()` returns `null`, so handle this case before using the list.

### Resetting Stored Values

Use `unsetValue()` to remove a stored value for a key.

<tabs>

<tab title="Java">

```java
PropertiesComponent.getInstance().unsetValue(PREVIEW_STYLE_KEY);
```

</tab>

<tab title="Kotlin">

```kotlin
PropertiesComponent.getInstance().unsetValue(PREVIEW_STYLE_KEY)
```

</tab>

</tabs>

The next read returns the default value because the key is absent.

### Detecting the Presence of a Value

<tabs>

<tab title="Java">

```java
boolean hasSavedStyle = PropertiesComponent.getInstance().isValueSet(PREVIEW_STYLE_KEY);
```

</tab>

<tab title="Kotlin">

```kotlin
val hasSavedStyle = PropertiesComponent.getInstance().isValueSet(PREVIEW_STYLE_KEY)
```

</tab>

</tabs>

Use `isValueSet()` only when a saved value must be distinguished from an absent key.

### Storage Mechanism

The underlying storage mechanism is an internal implementation detail.

Project-level values are stored in the project’s <path>.idea/workspace.xml</path> file, while application-level values are stored in the IDE [configuration directory](https://www.jetbrains.com/help/idea/directories-used-by-the-ide-to-store-settings-caches-plugins-and-logs.html#config-directory).

## Legacy Kotlin API (`SimplePersistentStateComponent`) {id="SimplePersistentStateComponent" collapsible="true"}

> For plugins targeting IntelliJ Platform 2022.3 or later, prefer [`SerializablePersistentStateComponent`](#SerializablePersistentStateComponent).
>
{style="note"}

[`SimplePersistentStateComponent`](%gh-ic%/platform/projectModel-api/src/com/intellij/openapi/components/SimplePersistentStateComponent.kt) uses a mutable Kotlin state class that extends [`BaseState`](%gh-ic%/platform/projectModel-api/src/com/intellij/openapi/components/BaseState.kt).
Use the [property delegates](https://kotlinlang.org/docs/delegated-properties.html) provided by `BaseState` to declare properties with default values and track changes made through their setters.

For properties declared with `stringSet()`, `treeSet()`, or `linkedMap()`, call `BaseState.incrementModificationCount()` after each in-place change to the collection.
The `list()` and `map()` delegates track changes such as adding or removing entries,
but you still need to call `incrementModificationCount()` if you modify a list element or a map key or value in place.

Example:

```kotlin
@Service
@State(...)
class MySettings : SimplePersistentStateComponent<MySettings.State>(State()) {
  class State : BaseState() {
    var value by string("default value")
  }
}
```

## Legacy API (`JDOMExternalizable`) {collapsible="true"}

Older components use [`JDOMExternalizable`](%gh-ic%/platform/util/src/com/intellij/openapi/util/JDOMExternalizable.java) for persisting state.
It uses the `readExternal()` method for reading the state from a JDOM element, and `writeExternal()` to write the state.

Implementations can manually store the state in attributes and sub-elements or use [`DefaultJDOMExternalizer`](%gh-ic%/platform/util/src/com/intellij/openapi/util/DefaultJDOMExternalizer.java) to store the values of all public fields automatically.

Components save their state in the following files:

- Project-level: project (<path>.ipr</path>) file.
  However, if the workspace option in the <path>[plugin.xml](plugin_configuration_file.md)</path> file is set to `true`, then the workspace (<path>.iws</path>) file is used instead.
- Module-level: module (<path>.iml</path>) file.

## Typical Storage Locations

| Storage | Typical use | VCS recommendation |
|---|---|---|
| <path>workspace.xml</path> (`StoragePathMacros.WORKSPACE_FILE`) | Personal settings for a single project. | Do not track. |
| `StoragePathMacros.CACHE_FILE` | Data that is safe to delete and regenerate. Project-level caches are stored outside the project directory, and application-level caches are stored outside the IDE configuration directory. | Do not track. |
| <path>misc.xml</path> | Default storage for project-level settings in directory-based projects when no explicit storage is configured. It can contain settings from multiple plugins, so prefer a [dedicated file](#defining-the-storage-location) for your plugin. | Tracking is optional if the file contains only shared project settings. Do not track it if it contains user-specific or machine-specific values. |
| <path>other.xml</path> (`StoragePathMacros.NON_ROAMABLE_FILE`) | Deprecated storage for [non-roaming](roaming_settings.md#roaming-types) application-level settings. | N/A |

For guidance on which project files to track, see [Share project settings through VCS](https://www.jetbrains.com/help/idea/configure-project-settings.html#share-project-through-vcs) in the IntelliJ IDEA documentation.
