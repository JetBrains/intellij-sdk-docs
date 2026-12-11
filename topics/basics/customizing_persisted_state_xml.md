<!-- Copyright 2000-2026 JetBrains s.r.o. and contributors. Use of this source code is governed by the Apache 2.0 license. -->

# Customizing the XML Format of Persisted Values

<link-summary>Use annotations to control how state properties appear in XML.</link-summary>

Use annotations from `com.intellij.util.xmlb.annotations` to control the XML the IDE writes when it persists a component's state.
Set annotation parameters to match a required XML format, such as the format from an earlier plugin version.

> Consider using annotation parameters only to achieve backward compatibility.
> Otherwise, feel free to file issues about specific serialization cosmetics.
>
{style="note"}

> Before changing the XML format of a released setting, verify that the plugin can still load saved values.
>
{style="warning"}

## Keeping the Default XML Format

Use [`@Property`](%gh-ic%/platform/util/src/com/intellij/util/xmlb/annotations/Property.java) without parameters to make a property eligible for persistence in the default XML format.
- For a simple value, the IDE writes an `<option>` element with `name` and `value` attributes.
- For a nested state object, a collection, or a map, it writes the value inside the `<option>` element.
- Values that that match their defaults are normally omitted.


In Java, use `@Property` on a private field without a public getter and setter.
Public non-final instance fields and properties with a public getter and setter do not need the annotation.

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

Annotate Kotlin `val` properties that must persist, including lists and maps.

Give each constructor parameter a default value so that Kotlin generates a no-argument constructor.

```kotlin
data class State(@Property val count: Int = 0)
```

</tab>
<tab title="Java" group-key="java">

```java
public final class State {
  @Property
  private int count;
}
```

</tab>
</tabs>

For a component named `MyComponent` with `count = 42`, the Platform serializer persists this XML:

```xml
<component name="MyComponent">
  <option name="count" value="42" />
</component>
```

### Changing the Format with `@Property`

Use `@Property` on the nested `endpoint` property and [`@Attribute`](%gh-ic%/platform/util/src/com/intellij/util/xmlb/annotations/Attribute.java) to write `host` as an XML attribute.

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

```kotlin
data class State(
  @Property val endpoint: Endpoint = Endpoint(),
) {
  data class Endpoint(@Attribute var host: String = "")
}
```

</tab>
<tab title="Java" group-key="java">

```java
public final class State {
  @Property
  public Endpoint endpoint = new Endpoint();

  public static final class Endpoint {
    @Attribute
    public String host = "";
  }
}
```

</tab>
</tabs>

The first three rows show how `@Property` changes the saved XML when `endpoint.host` is `example.org`.

<table>
    <tr>
        <td>
            Annotation
        </td>
        <td>
            Example XML
        </td>
    </tr>
    <tr>
        <td>
            <code>@Property</code> on <code>endpoint</code>
        </td>
        <td>
            <code-block lang="XML">
                &lt;component name="MyComponent">
                  &lt;option name="endpoint">
                    &lt;Endpoint host="example.org" />
                  &lt;/option>
                &lt;/component>
            </code-block>
        </td>
    </tr>
    <tr>
        <td>
            <code>@Property(surroundWithTag = false)</code> on <code>endpoint</code>
        </td>
        <td>
            <code-block lang="XML">
                &lt;component name="MyComponent">
                  &lt;Endpoint host="example.org" />
                &lt;/component>
            </code-block>
        </td>
    </tr>
    <tr>
        <td>
            <code>@Property(flat = true)</code> on <code>endpoint</code>
        </td>
        <td>
            <code-block lang="XML">
                &lt;component name="MyComponent" host="example.org" />
            </code-block>
        </td>
    </tr>
    <tr>
        <td>
            <code>@Property(alwaysWrite = true)</code> on <code>count</code>
        </td>
        <td>
            <code-block lang="XML">
                &lt;component name="MyComponent">
                  &lt;option name="count" value="0" />
                &lt;/component>
            </code-block>
            <p>Written even when <code>0</code> is the default.</p>
        </td>
    </tr>
    <tr>
        <td>
            <code>@Property(style = Property.Style.ATTRIBUTE)</code> on <code>State</code>
        </td>
        <td>
            <code-block lang="XML">
                &lt;component name="MyComponent" count="42" />
            </code-block>
            <p>Used for <code>var count: Int = 0</code> in Kotlin or <code>public int count;</code> in Java.</p>
        </td>
    </tr>
</table>

Use class-level `@Property(style = Property.Style.ATTRIBUTE)` only for simple values.
With this style, the Platform serializer can write nested objects, collections, and maps as attributes, but might not load them back from XML.

The class-level annotation changes the format of properties that the Platform serializer already includes.
It does not include an unannotated Kotlin `val`.

Use `flat = true` only for nested state objects.

## Customizing Individual Values

Each row shows an annotation on a property or nested state class. The XML examples show how the IDE saves the component.

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

| Kotlin | Example XML | Usage |
|--------|-------------|-------|
| `@Property val count: Int = 0` | `<component name="MyComponent"><option name="count" value="42" /></component>` | Use without parameters to persist a `val` in the default XML format. |
| `@Attribute("id") val key: String = ""` | `<component name="MyComponent" id="n1" />` | Use for simple values. Set `converter` to use a custom string representation. |
| `@Tag("label") val name: String = ""` | `<component name="MyComponent"><label>Inbox</label></component>` | Use `@Tag` to write a value in a named XML element. |
| `@Tag("Settings") class Endpoint(@Attribute var host: String = "")` nested in `State` | `<component name="MyComponent"><option name="endpoint"><Settings host="example.org" /></option></component>` | Name the XML element for a nested state class. |
| `@OptionTag("label") val name: String = ""` | `<component name="MyComponent"><option name="label" value="Inbox" /></component>` | Use to keep the XML name when you rename a property. Set `converter` to use a custom string representation. |
| `@Text val body: String = ""` | `<component name="MyComponent">Hello</component>` | Use at most one `@Text` property per class.|
| `@get:Transient var description: String = ""` | Not written to the component XML | |

</tab>
<tab title="Java" group-key="java">

| Java | Example XML | Usage |
|------|-------------|-------|
| `@Property private int count;` | `<component name="MyComponent"><option name="count" value="42" /></component>` | Use without parameters to persist a private field in the default XML format. |
| `@Attribute("id") public String key;` | `<component name="MyComponent" id="n1" />` | Use for simple values. Set `converter` to use a custom string representation. |
| `@Tag("label") public String name;` | `<component name="MyComponent"><label>Inbox</label></component>` | Use `@Tag` to write a value in a named XML element. |
| `@Tag("Settings") public static final class Endpoint { @Attribute public String host; }` nested in `State` | `<component name="MyComponent"><option name="endpoint"><Settings host="example.org" /></option></component>` | Name the XML element for a nested state class. |
| `@OptionTag("label") public String name;` | `<component name="MyComponent"><option name="label" value="Inbox" /></component>` | Use to keep the XML name when you rename a property. Set `converter` to use a custom string representation. |
| `@Text public String body;` | `<component name="MyComponent">Hello</component>` | Use at most one `@Text` property per class.|
| `@Transient public String description;` | Not written to the component XML | |

</tab>
</tabs>

> The Platform reserves the `name` attribute on the top-level `<component>` element.
> If a state property writes to this attribute, the Platform replaces its value with the component name.
>
{style="warning"}

For nested state objects, use `@Tag` or `@Property`.

## Customizing Collections and Maps

### Customizing Collections

Use [`@XCollection`](%gh-ic%/platform/util/src/com/intellij/util/xmlb/annotations/XCollection.java) to write the items of a list, set, or object array directly inside the property’s XML wrapper.

> `@XCollection` does not support primitive arrays, such as Kotlin's `IntArray` or Java's `int[]`.
>
{style="warning"}

> With `@XCollection`, the Platform serializer writes `LinkedHashSet` and `SortedSet` elements in their iteration order.
> For other sets with two or more elements, such as a plain `HashSet`, the Platform serializer sorts a copy of the elements.
> Saving can fail if an element does not implement [`java.lang.Comparable`](https://docs.oracle.com/en/java/javase/21/docs/api/java.base/java/lang/Comparable.html) or if the elements cannot be compared with one another.
>
{style="warning"}

Use the following parameters to customize the wrapper:

- `propertyElementName`:  to name the wrapper element.
For example, set to `"paths"` to use `<paths>` as the wrapper.
- `elementName`: to name the element for each simple item.
  The default is `option`, and the name must not be empty.
  For example, `elementName = "path"` uses `<path>` instead of `<option>`.
- `valueAttributeName` to choose where to write the simple value.
    With `elementName = "path"`, the value `/tmp` gives these results:

    | `valueAttributeName` | Where the value goes | Example XML |
    |----------------------|----------------------|-------------|
    | Omitted (default: `"value"`) | In the `value` attribute | `<path value="/tmp" />` |
    | A non-empty name, such as `"location"` | In the attribute with that name | `<path location="/tmp" />` |
    | An empty name (`""`) | In the item element as text, with no value attribute | `<path>/tmp</path>` |

> The `elementName` and `valueAttributeName` parameters apply only to simple items, such as strings and numbers.
> Nested state objects use their own XML element names.
>

#### Wrapper Named After the Property (`v2`)
{#style-v2}

With `XCollection.Style.v2`, the wrapper’s element name matches the property name by default.

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

```kotlin
data class CollectionState(
  @XCollection(style = XCollection.Style.v2, elementName = "path", valueAttributeName = "")
  val paths: List<String> = emptyList(),
)
```

</tab>
<tab title="Java" group-key="java">

```java
public final class CollectionState {
  @XCollection(style = XCollection.Style.v2, elementName = "path", valueAttributeName = "")
  public List<String> paths = new ArrayList<>();
}
```

</tab>
</tabs>

When `paths` contains `/tmp`, the Platform serializer persists this XML fragment inside the component:

```xml
<paths>
  <path>/tmp</path>
</paths>
```

#### Default `<option>` Wrapper (`v1`)
{#style-v1}

By default (`XCollection.Style.v1`), the wrapper is an `<option>` element whose `name` attribute matches the property name.
Leave out `style` and `propertyElementName` to use the default wrapper.

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

```kotlin
data class CollectionState(
  @XCollection(elementName = "path", valueAttributeName = "")
  val paths: List<String> = emptyList(),
)
```

</tab>
<tab title="Java" group-key="java">

```java
public final class CollectionState {
  @XCollection(elementName = "path", valueAttributeName = "")
  public List<String> paths = new ArrayList<>();
}
```

</tab>
</tabs>

When `paths` contains `/tmp`, the Platform serializer persists this XML fragment inside the component:

```xml
<option name="paths">
  <path>/tmp</path>
</option>
```

### Customizing Maps

Use [`@XMap`](%gh-ic%/platform/util/src/com/intellij/util/xmlb/annotations/XMap.java) for a map with simple or nested state values.

| Parameter | Default | What it names |
|-----------|---------|---------------|
| `propertyElementName` | The property name | The XML element that contains all entries. For example, `"settings"` uses `<settings>` instead of `<options>` for the `options` property. |
| `entryTagName` | `entry` | The XML element for each key-value pair. For example, `"setting"` uses `<setting>` instead of `<entry>`. |
| `keyAttributeName` | `key` | The XML attribute that holds a simple key. For example, `"name"` writes `name="theme"` instead of `key="theme"`. |
| `valueAttributeName` | `value` | The XML attribute that holds a simple value. For example, `"data"` writes `data="dark"` instead of `value="dark"`. |

Use an empty map as the default so a map saved without entries loads as empty.
Use `@Property` without parameters for a map with collection values.

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

```kotlin
data class MapState(
  @XMap
  val options: Map<String, String> = emptyMap(),
)
```

</tab>
<tab title="Java" group-key="java">

```java
public final class MapState {
  @XMap
  public Map<String, String> options = new LinkedHashMap<>();
}
```

</tab>
</tabs>

When `options` contains the key `theme` with the value `dark`, the Platform serializer persists this XML fragment inside the component:

```xml
<options>
  <entry key="theme" value="dark" />
</options>
```

#### Default Map Format

To use the default map format in the Kotlin example, replace `@XMap` with `@Property` without parameters.
If you only remove `@XMap`, the Platform serializer omits `val options`.
In the Java example, remove `@XMap` from the public field.

For an `options` property, this format wraps the entries in `<option name="options">` and `<map>`:

```xml
<option name="options">
  <map>
    <entry key="theme" value="dark" />
  </map>
</option>
```

Use [`@MapAnnotation`](%gh-ic%/platform/util/src/com/intellij/util/xmlb/annotations/MapAnnotation.java) to customize the entry element or its attribute names in this format.
Set `surroundWithTag = false` to omit the `<map>` wrapper but keep the `<option>` element.
By contrast, `@XMap` puts the entries directly inside `<options>` by default.

## Compatibility with Existing XML

### Lists Saved by `JDOMExternalizableStringList`

Use [`@CollectionBean`](%gh-ic%/platform/util/src/com/intellij/util/xmlb/annotations/CollectionBean.java) on an initialized, mutable list of strings to read XML saved by
[`JDOMExternalizableStringList`](%gh-ic%/platform/util/src/com/intellij/openapi/util/JDOMExternalizableStringList.java).
For a `paths` property, it reads this XML:

```xml
<option name="paths">
  <value>
    <list size="1">
      <item index="0" class="java.lang.String" itemvalue="/tmp" />
    </list>
  </value>
</option>
```

When the component saves the list, it keeps the values but writes a different XML format:

```xml
<paths>
  <item value="/tmp" />
</paths>
```
