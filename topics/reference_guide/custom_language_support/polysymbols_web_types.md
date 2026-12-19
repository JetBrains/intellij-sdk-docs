<!-- Copyright 2000-2026 JetBrains s.r.o. and contributors. Use of this source code is governed by the Apache 2.0 license. -->

# Web Types
<primary-label ref="2025.2"/>

<link-summary>Web Types - contributing statically defined Poly Symbols through JSONs.</link-summary>

Web Types is a JSON metadata format, which provides an easy way to contribute statically defined Poly Symbols.
The JSON Web Types detailed schema can be accessed by
[following this link](https://github.com/JetBrains/web-types/blob/master/schema/web-types.json).
The format is open source and IDE-agnostic by itself.
However, currently it is being actively used mostly by JetBrains IDEs.

Originally, it was created to facilitate the contribution of statically defined symbols for the
[Vue](https://vuejs.org/) framework, which may explain the presence of some deprecated properties in the schema.

A simple Web Types file looks as follows, where this file defines a `my-element` HTML element with a `foo` attribute:

```JSON
{
  "$schema": "https://raw.githubusercontent.com/JetBrains/web-types/master/schema/web-types.json",
  "name": "example",
  "version": "0.0.1",
  "description-markup": "markdown",
  "contributions": {
    "html": {
      "elements": [
        {
          "name": "my-element",
          "description": "A custom HTML element",
          "doc-url": "https://example.com/docs/my-element",
          "attributes": [
            {
              "name": "foo",
              "description": "A custom attribute of `my-element`"
            }
          ]
        }
      ]
    }
  }
}
```

## File Structure

The Web Types file should, at least, contain `name`, `version` and `contributions` properties.
It should also include `$schema` property which can be either
`https://raw.githubusercontent.com/JetBrains/web-types/master/schema/web-types.json`
or
`http://json.schemastore.org/web-types`.
The schema contains detailed documentation for all the JSON entities.

Directly under `contributions` property are listed namespaces with their contributions.
Currently only `html`, `css` or `js` namespaces are allowed.
However, in the future this limitation will be lifted to support Web Types for other technologies.

The `namespace` object contains symbol kind names listed as properties.
Some symbol kinds are predefined and directly supported by IDE (see [](#direct-support) for reference).
The kind of symbol should be related to its role.
For instance, a Vue directive should be of the kind `vue-directives`.
Each framework should define a set of custom symbol kinds if needed.
Reference for the most important symbol kinds defined by frameworks supported by IDEs is below.

Each symbol kind name property of a namespace object is an array of symbol contributions.
A symbol contribution should have at least a name.
Contributions in addition to standard properties can define sub-contributions and custom properties.
A custom property is a JSON property, whose value is of a simple type (string, number or boolean),
or is an array of simple types.
If a contribution’s JSON property’s value is an object value or an array of objects, it is treated as a list of sub-contributions.
Such contributions will be assigned to the same namespace as the parent contributions.
To use a different namespace for sub-contributions, nest symbol kind JSON property name under a `js`, `css` or `html` property, e.g.:

```JSON
{
  "contributions": {
    "html": {
      "elements": [
        {
          "name": "my-element",
          "description": "A custom HTML element",
          "attributes": [
            {
              "name": "foo",
              "description": "A custom HTML attribute of `my-element`"
            }
          ],
          "css": {
            "properties": [
              {
                "name": "--bg-color",
                "description": "Background color of my-element"
              }
            ]
          }
        }
      ]
    }
  }
}
```

In the example below, Web Types contributes information that the `my-element` HTML element supports a custom CSS property `--bg-color`.
The `attributes` are implicitly under the `html` namespace.
To contribute a `foo` attribute, one could also write it in longer form:

```JSON
{
  "name": "my-element",
  "description": "A custom HTML element",
  "html": {
    "attributes": [
      {
        "name": "foo",
        "description": "A custom attribute of `my-element`"
      }
    ]
  }
}
```

Each Web Types contribution is represented in the Poly Symbols framework by a
[`PsiLinkedPolySymbol`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/search/PsiLinkedPolySymbol.kt)
object.
All the Web Types contributions are mapped one-to-one, and custom properties are accessible through `properties` property.

## Including Web Types

Web Types can currently be discovered by the IDE in the following ways:

{style="full"}
NPM
: The IDE will automatically discover any Web Types shipped with the NPM library and specified in the
`web-types` property of `package.json`.
The property accepts a string or an array of strings with relative paths to Web Types files shipped with the package.

Local Project
: In JavaScript projects, specify the `web-types` property in `package.json` files similarly to the NPM package.
The property accepts a string or an array of strings with relative paths to Web Types files within the project.

IDE Plugin
: Web Types JSON can be shipped with an IDE plugin.
To point an IDE to its location, use <include from="snippets.topic" element-id="ep"><var name="ep" value="com.intellij.polySymbols.webTypes"/></include> and pass the file location in `source` attribute value.
The `enableByDefault` attribute specifies whether the Web Types file should be contributed to Poly Symbols scope by default,
or only if an NPM package with the same name is present in the project.
Since 2027.1, define the symbols of a plugin as [static web symbols](#static-web-symbols) instead.

## Special Properties

{style="full"}
`inject-language`
: Supported by `html/elements` and `html/attributes`, allows to inject the specified language into HTML element text or HTML attribute value.

`doc-hide-pattern`
: If a symbol uses a RegEx pattern, usually it will be displayed in a documentation popup section "pattern".
Setting this property to `true` hides that section.

`hide-from-completion`
: By default, all symbols show up in code completion.
Setting this property to `true` prevents a symbol from showing up in the code completion.

## Symbol Kinds

Web Types files are used internally by IDEs and tools to define rules for frameworks.
Following is the reference for symbol kinds used by framework support.

### Direct Support

IDEs provide direct support for the following symbol kinds:
- `html/elements`
- `html/attributes`
- `css/properties`
- `css/pseudo-classes`
- `css/pseudo-elements`
- `css/functions`
- `css/classes`
- `css/parts` (*since 2023.2*)

Prior to 2023.1, IDEs were required to have JavaScript plugin installed for the support to work.

### Angular

Angular plugin Web Types are available
[here](%gh-ij-plugins%/Angular/angular-backend/resources/web-types)
for reference.
Any Web Types file targeting only Angular support should have `framework` property set to `angular`.
Highlights: `js/ng-custom-events` contribute symbols with patterns for any custom events supported by Angular `EventManager`s, e.g.:

```JSON
{
  "ng-custom-events": [
    {
      "name": "Custom modifiers for declarative events handling",
      "priority": "normal",
      "pattern": {
        "template": [
          {
            "items": {
              "path": "/js/events",
              "includeVirtual": false
            }
          },
          {
            "items": "ng-event-plugins-modifiers",
            "template": [
              ".",
              "#...",
              "#item:modifiers"
            ],
            "priority": "high",
            "repeat": true,
            "unique": true,
            "required": false
          }
        ]
      },
      "ng-event-plugins-modifiers": [
        {
          "name": "prevent"
        },
        {
          "name": "stop"
        }
      ]
    }
  ]
}
```

### Vue

Vue plugin Web Types are available
[here](%gh-ij-plugins%/vuejs/vuejs-backend/resources/web-types)
for reference.
Any Web Types file targeting only Vue support should have `framework` property set to `vue`.
Highlights:

{style="full"}
`/html/vue-components`
: Use `/html/vue-components` to contribute Vue components.

`/html/vue-directives`
: Use `/html/vue-directives` to contribute Vue directives.
Use `attribute-value` property to specify the type of value expression.
E.g.:

```JSON
{
    "attribute-value": {
      "type": "boolean",
      "required": true
    }
}
```

`/html/vue-file-top-elements`
: Use `/html/vue-file-top-elements` to contribute any custom top-level elements available in Vue Single Component File

A Vue `/html/vue-components` contribution supports:

{style="full"}
`/html/props`
: Use `/html/props` to contribute Vue component props, e.g:
```JSON
{
    "props": [{
      "name": "appear",
      "description": "Whether to apply transition on initial render.",
      "type": "boolean",
      "default": "false"
    }]
}
```

`/html/slots`
: Use `/html/slots` to contribute Vue component slots.
For scoped slots, use `vue-properties` to provide a list of scoped slot properties.
Example:

```JSON
{
    "slots": [{
      "name": "img",
      "description": "Expects the [v-img](/components/images) component.",
      "doc-url": "https://vuetifyjs.com/en/api/v-app-bar/#slots",
      "vue-properties": [
        {
          "name": "props",
          "type": "{ height: string, src: string | srcObject }"
        }
      ]
    }]
}
```

`/js/events`
: Use `/js/events` to contribute Vue component events, e.g.:
```JSON
{
    "js": {
      "events": [
        {
          "name": "input",
          "description": "The updated bound model"
        }
      ]
    }
}
```

`html/vue-model`
: Use `html/vue-model` to contribute settings for Vue model directive.
E.g.:

```JSON
{
    "vue-model": {
      "prop": "show",
      "event": "input"
    }
}
```


A Vue `/html/vue-directives` contribution supports:

{style="full"}
`/html/argument`
: Use `/html/argument` as a Vue directive argument.
E.g.:

```JSON
{
    "argument": {
      "name": "attribute or property name",
      "description": "Optional attribute or property name",
      "pattern": {
        "items": [
          {
            "path": "/html/attributes",
            "includeVirtual": false
          }
        ]
      }
    }
}
```

`/html/modifiers`
: Use `/html/modifiers` as a Vue directive modifier.
E.g.:

```JSON
{
    "modifiers": [
      {
        "name": "body",
        "description": "Make the mask append to the body element",
        "type": "boolean"
      },
      {
        "name": "fullscreen",
        "type": "boolean"
      }
    ]
}
```


### Web Components

For Lit support, install it in the Node project as a `devDependency` `@web-types/lit`.
Web Types are available
[here](https://github.com/JetBrains/web-types/blob/master/packages/lit/lit%402.0.0/lit.web-types.json)
for reference.

Web Components should use:

- `/html/attributes`: for attributes available in HTML
- `/js/properties`: for Web Component DOM class properties
- `/js/events`: for Web Component events

Example Web Component:

```JSON
{
  "$schema": "https://raw.githubusercontent.com/JetBrains/web-types/master/schema/web-types.json",
  "name": "Cool library",
  "version": "1.0.0",
  "js-types-syntax": "typescript",
  "description-markup": "markdown",
  "contributions": {
    "html": {
      "elements": [
        {
          "name": "cool-component",
          "description": "Use the cool component to make your website more attractive.",
          "doc-url": "https://example.com/docs/cool-component",
          "attributes": [
            {
              "name": "color",
              "description": "Choose color for coolness",
              "default": "blue",
              "required": false,
              "doc-url": "https://example.com/docs/cool-component#attrs",
              "value": {
                "type": "string"
              }
            }
          ],
          "slots": [
            {
              "name": "container"
            }
          ],
          "events": [
            {
              "name": "color:changed",
              "description": "Emitted when color changes"
            }
          ],
          "js": {
            "properties": [
              {
                "name": "color",
                "type": "string",
                "default": "blue"
              }
            ]
          },
          "css": {
            "properties": [
              {
                "name": "--cool-degree"
              }
            ]
          }
        }
      ]
    }
  }
}
```

## Static Web Symbols
<primary-label ref="2027.1"/>

Instead of shipping a Web Types file with a plugin, define the symbols in Kotlin with the
[`staticWebSymbols()`](%gh-ic-master%/platform/polySymbols/web/src/com/intellij/polySymbols/web/staticSymbols/StaticWebSymbolDsl.kt) DSL.
Static web symbols are immutable and not bound to a project, so all projects share them.
Web Types files shipped with NPM packages or defined in a project are not affected.

### Library

[`StaticWebSymbolLibrary`](%gh-ic-master%/platform/polySymbols/web/src/com/intellij/polySymbols/web/staticSymbols/StaticWebSymbolLibrary.kt)
replaces the header of a Web Types file.
The library is immutable, so declare each library once as a constant:

```kotlin
val MY_LIBRARY = StaticWebSymbolLibrary(
  name = "my-library",
  bundle = MySymbolsBundle,
  framework = "my-framework",
  icon = MyIcons.Logo,
)
```

The library has the following properties:
- `name` - the name of the library shown in the documentation.
  If `versionPackage` is set to a [registered package](polysymbols_context.md#package-versions) and the package is installed, the documentation shows its version too.
- `bundle` - the message bundle with the descriptions of the symbols in Markdown.
  The texts are used as they are, without the mnemonic processing of bundle messages, so write `&` without escaping.
- `framework` - the framework of the symbols.
  A symbol with a framework matches only a context with the same framework or with no framework.
- `icon` - the icon of each symbol.
  Set `docHideIcon` to `true` to hide the icon in the documentation.
- `typeSupport` - a function returning the `PolySymbolTypeSupport`, which resolves the JS types of the symbols, or `null` if the JS types are not available.

### Symbols

`staticWebSymbols()` builds the symbols of each library, grouped by symbol kind, as the sections of a Web Types file are.
The following code defines the symbols of the Web Types example at the top of this page:

```kotlin
fun buildMySymbols(): List<StaticWebSymbol> = staticWebSymbols {
  library(MY_LIBRARY) {
    HTML_ELEMENTS {
      symbol("my-element") {
        description("my.element") // a key in the bundle of the library
        docUrl("https://example.com/docs/my-element")
        HTML_ATTRIBUTES {
          symbol("foo") {
            description("my.element.foo")
          }
        }
      }
    }
  }
}
```

The symbol kinds nested in a symbol, such as `HTML_ATTRIBUTES` above, define the nested symbols, as the nested contributions of a Web Types file do.
A [`StaticWebSymbol`](%gh-ic-master%/platform/polySymbols/web/src/com/intellij/polySymbols/web/staticSymbols/StaticWebSymbol.kt) is a `PolySymbolScope` of its nested symbols.

The symbol builder provides a function for each property of the Web Types format, for example:
- `description()`, `descriptionSection()` - the keys of the description texts in the bundle of the library
- `docUrl()`, `defaultValue()`, `priority()`
- `deprecated()`, `since()`, `required()`, `virtual()`, `extension()`
- `hideFromCompletion()`, `docHidePattern()`, `noDocumentation()` (`ij-no-doc`), `ignoreReferences()` (`ij-no-psi-refs`)
- `attributeValue()` - the HTML attribute value, with `langType` being a JS type name resolved by the type support of the library
- `type()` - the JS type of the symbol, resolved by the type support of the library
- `textAttributesKey()`, `exclusiveFor()`
- `pattern()`, `regexPattern()` - the pattern of the symbol, see [Pattern DSL](polysymbols_implementation.md#pattern-dsl)
- `property()` - a custom property, for example, a framework-specific property

To resolve the symbols of some kinds in a pattern, as the `items` of a Web Types pattern do, call `items()` in a group of the pattern:

```kotlin
symbol("my-directive") {
  pattern {
    group {
      items(MY_DIRECTIVES)
      symbolReference("directive")
    }
  }
}
```

To exclude virtual symbols or to apply name conversion rules, pass
[`StaticWebSymbolsResolver.Reference`](%gh-ic-master%/platform/polySymbols/web/src/com/intellij/polySymbols/web/staticSymbols/StaticWebSymbolsResolver.kt)
objects to `items()`.

To add symbols or properties for some versions of a library only, use plain `if` statements in the builders.

For a symbol with its own structure, extend
[`StaticWebSymbolBase`](%gh-ic-master%/platform/polySymbols/web/src/com/intellij/polySymbols/web/staticSymbols/StaticWebSymbolBase.kt),
which provides the icon, the framework filter, and the documentation from the library.

### Contributing Static Web Symbols

Add the symbols to a scope built with the [Scope DSL](polysymbols_implementation.md#scope-dsl),
which builds the symbols on the first query,
and contribute it through a [`PolySymbolQueryScopeContributor`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/query/PolySymbolQueryScopeContributor.kt):

```kotlin
private val MY_SCOPES: List<PolySymbolScope> = listOf(
  polySymbolScope {
    provides(HTML_ELEMENTS)
    requiresResolve(false)
    initialize { addAll(buildMySymbols()) }
  }
)

class MySymbolsQueryScopeContributor : PolySymbolQueryScopeContributor {
  override fun registerProviders(registrar: PolySymbolQueryScopeProviderRegistrar) {
    registrar
      .forAnywhere()
      .inContext { it.framework == "my-framework" }
      .contributeScopeProvider { _, _ -> MY_SCOPES }
  }
}
```

If the symbols differ between versions of a library, create one scope for each version range,
and select the scope based on the [package version](polysymbols_context.md#package-versions) at the location.

To replace the `contexts-config` and `framework-config` of a Web Types file, use [static context rules](polysymbols_context.md#static-context-rules).
