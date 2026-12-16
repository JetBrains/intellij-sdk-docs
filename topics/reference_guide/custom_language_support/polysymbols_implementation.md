<!-- Copyright 2000-2026 JetBrains s.r.o. and contributors. Use of this source code is governed by the Apache 2.0 license. -->

# Implementing Poly Symbols
<primary-label ref="2025.2"/>

<link-summary>Implementation details for the Poly Symbols API.</link-summary>

The core element of the framework is a [`PolySymbol`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/PolySymbol.kt).
It is identified through `name` and `kind` properties.
The symbol has a very generic meaning and may represent a variable in some language, or an endpoint of some web server, or a file.

The symbol lifecycle is limited to a single read action.
To ensure its survival between read actions, use `PolySymbol.createPointer()` to create a symbol pointer.
Provided the symbol remains valid, dereferencing the pointer will return a new instance of the symbol.
It should be noted that during a write action, the symbol might not survive a PSI tree commit.
Therefore, creating a pointer prior to the commit and dereferencing it post-commit is advised.

Symbols, which share some common characteristics, should be grouped using the same `kind`.
The symbol `kind` consists of a `namespace`, which roughly indicates a language or a framework the symbol belongs to,
and a `kindName`, which roughly indicates what the symbol's basic characteristics are.

Examples:
- a CSS property: `namespace: CSS`, `kindName: properties`
- a Java class: `namespace: Java`, `kindName: classes`
- a plugin extension: `namespace: ij-plugin`, `kindName: extensions`

A Poly Symbol can originate from source code analysis, or it can be a symbol statically defined through [Web Types](polysymbols_web_types.md) (JSON) or some other custom format.

Consumers of symbols should avoid casting the `PolySymbol` to some other specialized interface,
as it prevents third party symbol providers from customizing symbols or providing additional symbols.
Instead, symbols should use the `PolySymbol.Property` annotation to define property value getters
and `PolySymbol.get` operator to retrieve values.

## General Properties

`PolySymbol` has a number of properties which are used across IDE features:

{style="full"}
`kind`
: Describes which group of symbols (kindName) within the particular language or concept (namespace) the symbol belongs to.

`name`
: The name of the symbol.
If the symbol does not have a pattern, the name will be used as-is for matching.

`icon`
: An optional icon associated with the symbol, which is going to be used across the IDE.
If none is specified, a default icon of the `origin` will be used, and if that’s not available, a default icon for symbol `namespace` and `kind`.

`priority`
: Symbols with higher priority will have precedence over those with lower priority when matching is performed.
Symbols with higher priority will also show higher on the completion list.

`apiStatus`
: Documents API status of the symbol.
It is one of the sub-interfaces of [`PolySymbolApiStatus`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/PolySymbolApiStatus.kt):
`Stable`, `Experimental` or `Deprecated`.
Deprecated symbols are appropriately highlighted in the code editor, code completion, and quick documentation.

`modifiers`
: A set of symbol modifiers.
The framework contains constants for many modifiers known from various programming languages.
However, implementations are free to define other modifiers using `PolySymbolModifier.get`.

: When a match is performed over a sequence of symbols, use `PolySymbolMatchCustomizer` to customize how modifiers from different symbols in the sequence are merged for the resulting `PolySymbolMatch` modifiers.

`psiContext`
: A `PsiElement`, which is a file or an element, which can be used to roughly locate the source of the symbol within a project to provide a context for loading additional information, like types.
If the symbol is
[`PsiLinkedPolySymbol`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/search/PsiLinkedPolySymbol.kt)
(see [](#psilinkedpolysymbol)), then `psiContext` is equal to `linkedElement`.
Since 2026.2, query executors filter out symbols with an invalid `psiContext` and log an error,
which includes the scope that provided the symbol and the origin of the scope, to help find the source of the problem.

`presentation`
: Returns
[`TargetPresentation`](%gh-ic%/platform/core-api/src/com/intellij/platform/backend/presentation/TargetPresentation.kt)
used by
[`SearchTarget`](%gh-ic%/platform/lang-impl/src/com/intellij/find/usages/api/SearchTarget.kt)
and
[`RenameTarget`](%gh-ic%/platform/lang-impl/src/com/intellij/refactoring/rename/api/RenameTarget.kt).
Default implementations of
[`PolySymbolRenameTarget`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/refactoring/PolySymbolRenameTarget.kt)
and
[`PolySymbolSearchTarget`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/search/PolySymbolSearchTarget.kt)
use the `presentation` property.

`searchTarget`
: Implement to provide usage search for the symbol.
In most cases the implementation would simply call `PolySymbolSearchTarget.create`.
Do not implement for symbols linked with a PSI element, see [](#psilinkedpolysymbol).

: Symbol can also implement `SearchTarget` directly and override its methods, in which case `PolySymbolSearchTarget` returned by `searchTarget` property is ignored.
If the returned target is not a `PolySymbolSearchTarget`, a dedicated `UsageSearcher` needs to be implemented to handle it.

`renameTarget`
: Implement to provide rename refactoring for the symbol.
In most cases the implementation would simply call `PolySymbolRenameTarget.create`.
Do not implement for symbols linked with a PSI element, see [](#psilinkedpolysymbol).

: Symbol can also implement `RenameTarget` directly and override its methods, in which case `PolySymbolRenameTarget` returned by `renameTarget` property is ignored.
If the returned target is not a `PolySymbolRenameTarget`, a dedicated `RenameUsageSearcher` needs to be implemented to handle it.

## Query Related Properties

The following properties are related to name matching and code completion queries:

`queryScope`
: When a pattern is being evaluated, matched symbols can provide additional scope for further resolution in the pattern.
By default, the `queryScope` returns the symbol itself if it implements `PolySymbolScope`.

`extension`
: Specifies whether the symbol is an extension.
When matched along with a non-extension symbol, it can provide or override some properties of the symbol, or it can extend its scope contents.

## Methods
{#query-methods}

{style="full"}
`get(property: PolySymbolProperty<T>)`
: Accessor for various symbol properties.
All properties supported by the PolySymbol framework are defined through `*Property` objects within `PolySymbol`.
Check their documentation for further reference.
Overall, avoid overriding this method to provide property values
and instead define property getters by annotating properties, fields, or methods with `PolySymbol.Property` annotation.

E.g., to provide custom presentation for a symbol, implement getter for `PolySymbol.TextAttributesKeyProperty`:

```kotlin
  class MySymbol: PolySymbol {

  @PolySymbol.Property(TextAttributesKeyProperty::class)
  private val textAttributesKey: TextAttributesKey
    get() = EditorColors.REFERENCE_HYPERLINK_COLOR

}
```

`getDocumentationTarget(location: PsiElement?)`
: Used by the Poly Symbols framework to get a [`DocumentationTarget`](%gh-ic%/platform/lang-impl/src/com/intellij/platform/backend/documentation/DocumentationTarget.kt), which handles documentation rendering for the symbol.
The additional ` location ` parameter allows calculating more specific properties for the symbol documentation, like inferred generic parameters.

: By default, the
[`PolySymbolDocumentationTarget.create()`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/documentation/PolySymbolDocumentationTarget.kt)
method should be used to build the documentation target for the symbol.
It allows for documentation to be further customized by [`PolySymbolDocumentationCustomizer`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/documentation/PolySymbolDocumentationCustomizer.kt)s.
See [](#symbol-documentation) for details.

`getNavigationTargets(project: Project)`
: Override to provide navigation targets for the symbol.
The `SymbolNavigationService` may be used to create navigation targets.

`isEquivalentTo(symbol: Symbol)`
: Returns true if two symbols are the same or equivalent for resolve purposes.

`matchContext(context: PolyContext)`
: Allows filtering out symbol from query results if the context is not matched.
By default, only the current symbol framework from the `origin` property is checked.

`createPointer()`
: Returns the pointer to the symbol, which can survive between read actions.
The dereferenced symbol should be valid, for example, any PSI-based properties should return valid `PsiElement`s.

## PolySymbol DSL
<primary-label ref="2026.2"/>

To define a symbol without creating a dedicated class, use the `polySymbol()` function from
[`PolySymbolDsl.kt`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/PolySymbolDsl.kt).
It returns a `BuiltPolySymbol`, which supports pointers, `equals()`, and `hashCode()` out-of-the-box:

```kotlin
val MY_PROPERTIES = PolySymbolKind["my-framework", "properties"]
val MY_DOC_PROPERTY = PolySymbolProperty["my-doc", String::class.java]

fun createPropertySymbol(element: MyPropertyElement): BuiltPolySymbol =
  polySymbol(MY_PROPERTIES, element.name) {
    val element by dependency(element)
    declaredInPsi {
      PolySymbolDeclarationSite(element, element.nameRange)
    }
    icon(AllIcons.Nodes.Property)
    priority(PolySymbol.Priority.HIGH)
    property(MY_DOC_PROPERTY) { element.docComment }
    documentation { symbol, location ->
      description(symbol[MY_DOC_PROPERTY])
    }
  }
```

Most of the builder methods accept either a value or a provider lambda.
A value is stored when the symbol is built, while a provider lambda is evaluated each time the property is accessed.

The symbol can survive between read actions, so provider lambdas must not capture PSI elements or other symbols directly.
Instead, declare them with `dependency()` and use the returned
[`DependencyHandle`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/PolySymbolDsl.kt)
in lambdas, either with the `by` syntax, through the `value` property, or by invoking it.
The DSL creates pointers to the dependencies only when `createPointer()` is called, and a symbol without dependencies uses a hard pointer.
To access a dependency value in the `documentation()` lambda, use the `get` operator on the provided symbol, for example, `symbol[handle]`.
In tests, internal mode, and EAP builds, an error is logged if a lambda captures a PSI element or a symbol.

The builder provides methods to configure the [general properties](#general-properties) and [methods](#query-methods) of the symbol,
like `priority()`, `apiStatus()`, `modifiers()`, `icon()`, `property()`, `extension()`, `psiContext()`, `presentation()`,
`documentation()`, `navigationTargets()`, `matchContext()`, or `isEquivalentTo()`.
Call `searchTarget()` or `renameTarget()` to provide the usage search or rename refactoring
with the default `PolySymbolSearchTarget` or `PolySymbolRenameTarget`.

Additionally, call one of the following methods to make the built symbol implement a specialized interface:

`pattern()`
: Makes the symbol a [`PolySymbolWithPattern`](#polysymbolwithpattern).
The pattern is defined with the [pattern DSL](#pattern-dsl).

`linkWithPsiElement()`
: Makes the symbol a [`PsiLinkedPolySymbol`](#psilinkedpolysymbol).

`declaredInPsi()`
: Makes the symbol a [`PolySymbolDeclaredInPsi`](#declarations).

The methods are mutually exclusive.
With `linkWithPsiElement()` and `declaredInPsi()`, the framework provides the PSI context, usage search, and rename refactoring,
so calling `psiContext()`, `searchTarget()`, or `renameTarget()` results in an exception.

## `PsiLinkedPolySymbol`

> In 2026.2, `PsiSourcedPolySymbol` was renamed to `PsiLinkedPolySymbol`, and its `source` property was renamed to `linkedElement`.
> See the [incompatible changes list](api_changes_list_2026.md#polysymbols-20262) for related breaking changes.
>
{style="note"}

A symbol should implement
[`PsiLinkedPolySymbol`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/search/PsiLinkedPolySymbol.kt)
if its declaration is a regular `PsiElement`, for example, a variable or a declared type.
Once a symbol implements this interface, it can be searched and refactored together with the PSI element declaration:
- When usages of the PSI element are searched for, or the element is renamed,
  references resolving to the symbol, which linked element is equivalent to the PSI element, are recognized as usages of the element.
- When usages of the symbol are searched for, or the symbol is renamed, the usage search or rename refactoring is also run for the linked PSI element.

The symbol should not override the `searchTarget` and `renameTarget` properties, as the framework handles both features based on the linked PSI element.
Since 2026.2, if the linked element is a `PsiNamedElement`, the framework provides a default `PolySymbolSearchTarget` for the symbol,
so the usage search works the same way as for the PSI element.

In case a symbol is:
- a part of `PsiElement` (for instance, being part of a string literal)
- spans multiple PSI elements
- does not correlate one-to-one with a PSI element

then, a contribution of a dedicated declaration provider instead of implementing this interface is recommended.

Register the class of the linked element, or one of its superclasses, as a host in the
<include from="snippets.topic" element-id="epLink"><var name="ep" value="com.intellij.polySymbols.psiLinkedSymbol"/></include> extension point:

```xml
<extensions defaultExtensionNs="com.intellij">
  <polySymbols.psiLinkedSymbol host="com.example.psi.MyDeclaration"/>
</extensions>
```

Since 2026.2, an error is logged if the linked element class is not registered.

If the symbol name can differ from the linked element name, for example, because of
[`PolySymbolNameConversionRules`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/query/PolySymbolNameConversionRules.kt),
implement
[`PsiLinkedPolySymbolProvider`](%gh-ic%/platform/polySymbols/backend/src/com/intellij/polySymbols/search/PsiLinkedPolySymbolProvider.kt)
and register it in the <include from="snippets.topic" element-id="ep"><var name="ep" value="com.intellij.polySymbols.psiLinkedSymbolProvider"/></include>.
It returns the symbols linked with a PSI element, so that the framework can search for usages of all the symbol name variants when the usage search or rename refactoring is invoked on the PSI element.

### Properties
{#psilinkedpolysymbol-properties}

{style="full"}
`linkedElement`
: The `PsiElement`, which is the symbol declaration.

## `PolySymbolWithPattern`

The [`PolySymbolWithPattern`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/query/PolySymbolWithPattern.kt) represents a symbol, which might consist of other symbols and provides a pattern,
which describes the relationship.

### Properties
{#polysymbolwithpattern-properties}

{style="full"}
`pattern`
: The pattern to match names against.
As a result of pattern matching, a [`PolySymbolMatch`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/query/PolySymbolMatch.kt) will be created.
A pattern may specify that a reference to other Poly Symbols is expected in some part of it.
For such places, appropriate segments with referenced Poly Symbols will be created, and navigation, validation, and refactoring support are available out-of-the-box.

## `CompositePolySymbol`

[`PolySymbolMatch`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/query/PolySymbolMatch.kt)
and some special symbols can have a name, which consists of other Poly Symbols.

### Properties
{#compositepolysymbol-properties}

{style="full"}
`nameSegments`
: List of
[`PolySymbolNameSegment`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/PolySymbolNameSegment.kt).
Each segment describes a range in the symbol name.
Segments can be built of other Poly Symbols and/or have related matching problems – missing the required part, unknown symbol name or be a duplicate of another segment.
See the [Model Queries Example](#model-queries-example) section for an example.

## `PolySymbolScope`

Each `PolySymbol` can contain other Poly Symbols, in which case it should implement `PolySymbolScope`.
For instance, an HTML element symbol would contain some HTML attribute symbols, or a JavaScript class symbol would contain field and method symbols.

When configuring queries, `PolySymbolScope`s contributed by
[`PolySymbolQueryScopeContributor`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/query/PolySymbolQueryScopeContributor.kt)
for the given location are added to a
[`PolySymbolQueryStack`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/query/PolySymbolQueryStack.kt)
to create an initial scope for symbol resolve.
During pattern matching with symbol sequences, all matched symbols' query scopes (`PolySymbol.queryScope`) are added to the stack allowing for extending scope matching.

### Methods
{#polysymbolscope-methods}

{style="full"}
`getSymbols()`
: Returns symbols within the scope.
If the provided `name` is `null`, no pattern evaluation will happen, and all symbols of a particular kind and from a particular namespace will be returned.

`getCodeCompletions()`
: Returns code completions for symbols within the scope.

`isExclusiveFor()`
: When scope is exclusive for a particular namespace and kind, resolve will not continue down the stack during pattern matching.

`createPointer()`
: Returns the pointer to the symbol scope, which can survive between read actions.
The dereferenced symbol scope should be valid.

When implementing a scope containing many elements, use the [`polySymbolScopeCached()`](#scope-dsl) DSL or extend
[`PolySymbolScopeWithCache`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/utils/PolySymbolScopeWithCache.kt).
This structure caches the list of symbols and uses an efficient cache mechanism to speed up queries.
On extension of this class, it's only necessary to override `initialize()` and provide parameters to the super constructor to specify the caching strategy for the results.

### Scope DSL
<primary-label ref="2026.2"/>

To define a scope without creating a dedicated class, use one of the functions from
[`PolySymbolScopeDsl.kt`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/query/PolySymbolScopeDsl.kt):

`polySymbolScope()`
: Builds a simple, non-cached scope for a small, fixed set of symbols.
The `initialize()` block runs lazily, when the scope is queried for the first time, or when a pointer to the scope is created.

`polySymbolScopeCached()`
: Builds a scope backed by `PolySymbolScopeWithCache`.
The overloads accept a `PsiElement`, a `Project`, or a `UserDataHolder` as the holder of the cached symbols, and an optional key to distinguish scopes created for the same holder.
For a `UserDataHolder`, specify how to create a pointer to it with `pointer()`.

The following example creates a scope with symbols for properties declared in a file, which is recalculated when the file changes:

```kotlin
fun createPropertiesScope(file: MyFile): PolySymbolScope =
  polySymbolScopeCached(file) {
    provides(MY_PROPERTIES)
    initialize {
      cacheDependencies(element)
      for (property in element.properties) {
        add(createPropertySymbol(property))
      }
    }
  }
```

The `initialize()` block emits symbols to the scope with `add()`, `addAll()`, or the unary `+` operator.
To build a symbol with the [PolySymbol DSL](#polysymbol-dsl) and add it in one call, use `addSymbol(kind, name) { ... }`.
To add a `ReferencingPolySymbol`, use `referenceSymbols()`.
In the `polySymbolScopeCached()` scope, the `initialize()` block must register at least one cache dependency with `cacheDependencies()`.
For scopes, which never change, use `ModificationTracker.NEVER_CHANGED`.

Both builders require specifying the kinds of provided symbols with `provides()`.
Additionally, they provide the following methods:

`exclusiveFor()`
: Marks the scope as exclusive for the given kinds, or for kinds matching a predicate.
See `PolySymbolScope.isExclusiveFor()`.

`requiresResolve()`
: Specifies whether the scope provides symbols only to query executors, which allow resolve (`PolySymbolQueryExecutor.allowResolve`).
Defaults to `true`.
Set to `false` if the scope does not need to resolve references to compute its symbols, so that it also provides symbols to query executors created with `allowResolve` set to `false`.

`filterCodeCompletions()`, `filterNameMatches()`
: Filter code completion items and name match query results provided by the scope.

`partialMatchingSupport()`
: Only in `polySymbolScopeCached()`, since 2026.3.
Provides a faster path for name match queries, which looks up symbols directly, for example, in an index, instead of building the whole cache of symbols first.
Use it only if the full set of symbols is expensive to compute, for example, when it spans the whole project.
Inside the block, call `provideMatchingSymbols()` with the cache dependencies of the lookup results and the lookup lambda, which is called for each name variant needed to resolve a query.
If the block does not call `provideMatchingSymbols()`, the scope uses the full cache.
The overloads accepting cache dependencies cache the result of the block with the dependencies, while the block of the overload without them is evaluated once per scope instance.
See also `PolySymbolScopeWithCache.partialMatchingSupport`.

: ```kotlin
  polySymbolScopeCached(project) {
    provides(MY_CLASSES)
    initialize {
      cacheDependencies(PsiModificationTracker.getInstance(project))
      addAll(findAllMyClassSymbols(project))
    }
    partialMatchingSupport {
      provideMatchingSymbols(PsiModificationTracker.getInstance(project)) { kind, name ->
        findMyClassSymbolsByName(project, name)
      }
    }
  }
  ```

The builder lambda can be invoked again in another read action, for example, when the pointer to the scope is dereferenced.
Therefore, it must not capture PSI elements or symbols, and should use the holder from the builder receiver instead, like `element` in the example above.
The cache of `polySymbolScopeCached()` scope is shared by scopes created with the same builder lambda, holder, and key.

### Compound Scopes

[`PolySymbolCompoundScope`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/query/PolySymbolCompoundScope.kt)
is a special purpose scope, which provides other scopes.
It is useful if the list of scopes depends on the location and requires querying the model with a `PolySymbolQueryExecutor`.
It can be provided by a `PolySymbolQueryScopeContributor`, added as an additional scope to any query, or used to encapsulate logic related to building a list of scopes.

A compound scope can be queried only through `PolySymbolQueryExecutor` and cannot contain other compound scopes.
If a provided scope is a `PolySymbol`, its `queryScope` is used.

#### Compound Scope DSL
<primary-label ref="2026.2"/>

To build a compound scope without creating a dedicated class, use the `polySymbolCompoundScope()` function from
[`PolySymbolScopeDsl.kt`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/query/PolySymbolScopeDsl.kt).
The `initialize()` block runs on each query.
It has access to the `queryExecutor` and emits scopes with `add()`, `addAll()`, or the unary `+` operator:

```kotlin
fun createTagComponentScope(tag: XmlTag): PolySymbolCompoundScope =
  polySymbolCompoundScope {
    val tag by dependency(tag)
    initialize {
      queryExecutor.nameMatchQuery(MY_COMPONENTS, tag.name).run()
        .forEach { addAll(it.queryScope) }
    }
  }
```

Similarly to the [PolySymbol DSL](#polysymbol-dsl), declare PSI elements and other objects used in the `initialize()` block with `dependency()`,
so that the DSL can create a pointer to the scope.
The builder also provides `priority()` and `requiresResolve()` methods.
By default, the scope requires resolve and provides scopes only to query executors, which allow resolve.


## Model Queries

Poly Symbols can contain patterns, which allow composing them from other Poly Symbols.
Such symbols should implement [`PolySymbolWithPattern`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/query/PolySymbolWithPattern.kt).

To find which symbols match available patterns, make a match query.
One can also run a code completion query, which will produce a list of valid completions in the provided context,
or a symbol list query, which will list all available symbols.

To perform a query, create a
[`PolySymbolQueryExecutor`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/query/PolySymbolQueryExecutor.kt)
using
[`PolySymbolQueryExecutorFactory`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/query/PolySymbolQueryExecutorFactory.kt).
The query executor will be configured by all registered
[`PolySymbolQueryScopeContributor`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/query/PolySymbolQueryScopeContributor.kt)
and
[`PolySymbolQueryConfigurator`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/query/PolySymbolQueryConfigurator.kt)
extensions based on the provided PSI context.
Scope contributors will provide initial Poly Symbol scopes, and configurators will provider rules for calculating Poly Symbols context, and rules for symbol names conversion.

The result of the match query is a list of `PolySymbol`s.
Some of them might be
[`PolySymbolMatch`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/query/PolySymbolMatch.kt)es.
Such objects represent complex matches when patterns are used.
Poly Symbol Match has `nameSegments` property, which precisely describes how segments of the name relate to referenced Poly Symbols and whether there are any problems with resolution or the name itself.

When working with code completion, one can query for the list of code completions.
To properly calculate completions, a position in the current text under completion is required.
As a result, a list of
[`PolySymbolCodeCompletionItem`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/completion/PolySymbolCodeCompletionItem.kt)
will be provided.

### Example
{#model-queries-example}

Consider a Vue directive.

It is a special HTML attribute processed by the Vue framework at runtime or during compilation, which results in additional code being attached to the DOM element.
Its structure looks as follows:

![JavaScript Example Image](polysymbols_web_types.svg){ width="706"}

An example of how a Vue directive might be declared in Web Types is here.
Once a match query is run on `v-on:click.once.alt`, the result is a
[`PolySymbolMatch`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/query/PolySymbolMatch.kt)
with the following segments:

1. `v-`: Vue directive pattern symbol
2. `on`: Vue `on` directive
3. `:`
4. `click`: DOM `click` event symbol
5. `.`
6. `once`: Vue `on` directive `once` modifier
7. `alt`: Vue `on` directive `alt` modifier

### Patterns

Usually, patterns are defined statically in [Web Types](polysymbols_web_types.md).
To define them programmatically, use the [pattern DSL](#pattern-dsl).

To simplify resolution and make it less ambiguous, a segment to match is selected by taking everything up to static prefixes of the following patterns.
Thus, symbol references and regular expressions in the pattern either have to terminate the pattern or must be followed by a static text.
A regular pattern static prefix is also considered a static text.

There are seven types of patterns:

1. String match (`literal()`): try to match an exact text, the match is case-sensitive.
2. Regular expression match (`regex()`): try to match a regular expression, the match can be case-insensitive.
3. Symbol reference placeholder (`symbolReference()`): a symbol reference resolve will be attempted when this pattern is reached.
   A resolve will be made by the symbol provider from an enclosing complex pattern.
   If none of the symbols match the segment, the segment will have a [`MatchProblem.UNKNOWN_SYMBOL`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/PolySymbolNameSegment.kt) problem reported.
   The matched symbol might be a [`PolySymbolMatch`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/query/PolySymbolMatch.kt) itself, which allows for nesting patterns.
4. Pattern sequence (`sequence()`): a sequence of patterns.
   If some patterns are not matched, an empty segment with `MatchProblem.MISSING_REQUIRED_PART` will be created.
5. Complex pattern (`group()`, `optional()`, `repeating()`, `optionalRepeating()`, and `oneOf()`): this pattern is called complex because it makes several things:
    - The provided patterns are treated as alternatives.
    - It can have symbols resolver, which is used by nested symbol reference placeholder patterns.
    - It allows adding an extra scope to resolve stack.
    - A complex pattern might be optional, in which case its absence is not reported as an error in an enclosing sequence or complex pattern.
    - The match can be repeated, and any duplicate segments might have a `MatchProblem.DUPLICATE` problem set.
    - It can override priority, API status, and other properties of the match, which by default are based on the properties of matched symbols.

   {style="alpha-lower"}
6. Completion auto popup (`completionPopup()` and `completionPopupWithPrefixKept()`): a special pattern, which works only in code completion queries.
   It delimits the place where when creating code completion items, pattern evaluation should be stopped and `...` added.
   Selecting such items will result in adding the prefix part, and then another code completion popup will open.
   The pattern can be sticky (`completionPopupWithPrefixKept()`), which means that the prefix will be shown in the nested code completion list.
7. Single symbol reference (`symbolReference(path)`, *since 2023.2*): try to match text against the symbol name, but put a reference to another element.

#### Pattern DSL
<primary-label ref="2026.2"/>

To build a pattern programmatically, use the `polySymbolPattern()` function from
[`PolySymbolPatternDsl.kt`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/patterns/PolySymbolPatternDsl.kt).
It replaces the internal `PolySymbolPatternFactory` available in earlier versions.

The following example matches names like `my-directive.modifier1.modifier2`, where the directive name is resolved from the `my-directives` symbols
and the modifiers are resolved from the `my-modifiers` symbols, which can be contributed by the matched directive symbol scope:

```kotlin
val MY_DIRECTIVES = PolySymbolKind["my-framework", "my-directives"]
val MY_MODIFIERS = PolySymbolKind["my-framework", "my-modifiers"]

class MyDirectivePatternSymbol : PolySymbolWithPattern {
  // ...
  override val pattern: PolySymbolPattern =
    polySymbolPattern {
      literal("my-")
      group {
        symbols { from(MY_DIRECTIVES) }
        symbolReference("directive")
      }
      optionalRepeating {
        unique(true)
        symbols { from(MY_MODIFIERS) }
        literal(".")
        symbolReference("modifier")
      }
    }
}
```

If the `polySymbolPattern()` body or a group body contains several patterns, they are wrapped in a sequence.
To specify alternatives, use `oneOf()` with a `branch()` for each alternative.

The group builders (`group()`, `optional()`, `repeating()`, and `optionalRepeating()`) provide the following methods:

`symbols()`
: Builds a symbols resolver for nested `symbolReference()` patterns from one or more `from(kind, location)` entries.
Each entry can be further configured with a filter, excluded modifiers, and name conversion rules.

`symbolsResolver()`
: Sets a custom [`PolySymbolPatternSymbolsResolver`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/patterns/PolySymbolPatternSymbolsResolver.kt) instead of the `symbols()` block.

`additionalScope()`
: Adds scopes to the query stack while matching the group content.

`priority()`, `apiStatus()`
: Override the priority and the API status of the match.

`overrideMatchProperties()`
: Overrides properties of the resulting `PolySymbolMatch`, like `priority`, `apiStatus`, `modifiers`, `icon`, or any custom `PolySymbolProperty`.

`unique()`
: Only in `repeating()` and `optionalRepeating()`, reports a `MatchProblem.DUPLICATE` problem for repeated segments.

### Query Context

When performing queries, some symbols should be excluded and others included in particular contexts.
For instance, in an Angular project, none of the Vue components should be available.
[`PolyContext`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/context/PolyContext.kt)
is created using rules provided by [`PolySymbolQueryConfigurator`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/query/PolySymbolQueryConfigurator.kt)s with the addition of custom
[`PolyContextProvider`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/context/PolyContextProvider.kt).
As a result, for each kind of context, there is at most a single name assigned.
`PolyContext` can also be used outside the
[`PolySymbolQueryExecutor`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/query/PolySymbolQueryExecutor.kt)
as an efficient way to determine whether to enable or disable particular functionality in the IDE based on PSI or VFS context.

### Query stack

The stack is used as a scope for resolving symbols.
All scopes provided by
[`PolySymbolQueryConfigurator`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/query/PolySymbolQueryConfigurator.kt)s
together with the list of additional scopes passed as arguments to the query create an initial query stack.
Each time a symbol is matched, the list returned by `queryScope` property is added to the stack for any subsequent matches further right the pattern.

## Declarations

To provide locations of declarations of Poly Symbols, which are not
[`PsiLinkedPolySymbol`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/search/PsiLinkedPolySymbol.kt)s,
a dedicated
[`PolySymbolDeclarationProvider`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/declarations/PolySymbolDeclarationProvider.kt)
should be registered.
It should return a list of
[`PolySymbolDeclaration`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/declarations/PolySymbolDeclaration.kt)s
in a particular `PsiElement` at a particular offset.
Symbols may implement the [`PolySymbolDeclaredInPsi`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/utils/PolySymbolDeclaredInPsi.kt)
interface to avoid boilerplate related to declaration building.

## References and Code Completion

Usually, it is enough to provide a [`PolySymbolQueryScopeContributor`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/query/PolySymbolQueryScopeContributor.kt) for the [supported language features](polysymbols_integration.md#supported-language-features).
However, when implementing integration for a language feature, reference providers and code completions need to be implemented from scratch.

To provide references, a
[`PsiPolySymbolReferenceProvider`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/references/PsiPolySymbolReferenceProvider.kt)
should be registered.
If references resolve to a single `PolySymbol`, even if it may be a composite `PolySymbol`, the `getReferencedSymbol` method should be implemented.
If the symbol reference is offset within the `PsiElement`, for example, within a string literal, the `getReferencedSymbolNameOffset` should also be implemented.
If there are multiple symbol references within the `PsiElement` and it is not possible to use a [`PolySymbolWithPattern`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/query/PolySymbolWithPattern.kt) to represent that, `getOffsetsToReferencedSymbols` should be overridden instead.
The `PsiPolySymbolReferenceProvider` should use `PolySymbolQueryExecutor` to produce the list of the symbols at the given location.

The name of a referenced symbol, or the matched name for a `PolySymbolMatch`, must match the text at the reference range.
Similarly, the name of a symbol returned in a `PolySymbolDeclaration` must match the text at the declaration range.
The names are compared case-insensitively, and references or declarations with an empty range are not checked.
Since 2026.3, an error is logged in tests, internal mode, and EAP builds if the names do not match, as such references and declarations cause problems with highlighting.
If a reference resolves to a symbol, which name differs from the reference text, for example, because the name is normalized to a canonical form,
wrap the symbol with `PolySymbol.withName()` from
[`PolySymbolUtils.kt`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/utils/PolySymbolUtils.kt) (since 2026.3).
It reports the provided name as the symbol name, is equivalent to the original symbol, and delegates other properties to it, except for `renameTarget`, which is `null`.

Together with references, completion providers should also be implemented.
Due to the nature of Poly Symbol patterns, providers need to be implemented separately from reference contributions.
A regular `CompletionContributor` should be registered, which in turn should register a pattern for completion provider, which extends [`PolySymbolsCompletionProviderBase`](%gh-ic%/platform/polySymbols/backend/src/com/intellij/polySymbols/completion/PolySymbolsCompletionProviderBase.kt).

### Own References
<primary-label ref="2026.3"/>

References provided by `PsiPolySymbolReferenceProvider` are external references, which are contributed to a `PsiExternalReferenceHost` element by other languages or frameworks.
If Poly Symbols should provide the language's own references of a PSI element,
for example, when replacing a `PsiReferenceContributor` in a language implementation,
build them with the `polySymbolOwnReferences()` function from
[`PolySymbolOwnReferences.kt`](%gh-ic%/platform/polySymbols/backend/src/com/intellij/polySymbols/references/PolySymbolOwnReferences.kt)
and return them from `PsiElement.getOwnReferences()`.
The element must implement the
[`PolySymbolOwnReferenceHost`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/references/PolySymbolOwnReferenceHost.kt)
marker interface:

```kotlin
class MyReferenceElementImpl(node: ASTNode) : ASTWrapperPsiElement(node), PolySymbolOwnReferenceHost {

  override fun getOwnReferences(): Collection<PsiSymbolReference> =
    polySymbolOwnReferences(this) {
      resolveFromNameMatchQuery(MY_PROPERTIES, text)
    }
}
```

The builder provides the following methods:

`resolveFromNameMatchQuery()`
: Adds a reference resolved with a name match query for the given kind and name, optionally filtered.
By default, the reference range starts at the beginning of the element and spans the name length.

`reference()`
: Adds a reference with the given range and kind, resolved with a custom resolver lambda.

The references are resolved lazily and support only simple references to symbols of a particular kind.
To use symbol patterns, use `PsiPolySymbolReferenceProvider` instead.
If the own references of an element are not empty, they take precedence over the external references,
so a PSI element should use one of the mechanisms only.

## Documentation, Navigation, Find Usages, and Rename Refactoring

These platform features are based on the reference resolve, so once the reference is resolved to a `PolySymbol`, it is up to implementations of the interface to provide particular support.
Override `getDocumentationTarget`, `getNavigationTargets` methods, or `searchTarget`, `renameTarget` properties to inform the platform about how it should use the symbol.
To customize symbols documentation generically, [`PolySymbolDocumentationCustomizer`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/documentation/PolySymbolDocumentationCustomizer.kt) should be implemented.

### Symbol Documentation

To provide documentation for a symbol, override `getDocumentationTarget()` and build the target with
[`PolySymbolDocumentationTarget.create()`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/documentation/PolySymbolDocumentationTarget.kt).
The builder lambda receives a
[`PolySymbolDocumentationBuilder`](%gh-ic%/platform/polySymbols/src/com/intellij/polySymbols/documentation/PolySymbolDocumentationBuilder.kt)
as the receiver, prefilled with default values based on the symbol properties, like `name`, `apiStatus`, or `icon`:

```kotlin
override fun getDocumentationTarget(location: PsiElement?): DocumentationTarget =
  PolySymbolDocumentationTarget.create(this, location) { symbol, location ->
    description(symbol.description)
    docUrl(symbol.docUrl)
    defaultValue(symbol.defaultValue)
    library(symbol.library)
  }
```

The documentation is built lazily, possibly in another read action, with the symbol and location dereferenced from pointers.
Therefore, the builder lambda must use only its `symbol` and `location` parameters
and must not capture the enclosing symbol instance (`this`) or any variables from the enclosing scope.
In tests, internal mode, and EAP builds, an error is logged if the lambda captures the enclosing instance or method parameters.

Use the builder methods, like `description()`, `definition()`, `docUrl()`, `descriptionSection()`, or `footnote()`, to set the documentation parts.

> Before 2026.2, `PolySymbolDocumentationBuilder` also exposed properties for reading and writing the values.
> They were removed, as their names often conflicted with local variables and properties of the enclosing symbol.
>
{style="note"}

Since 2026.2, the builder also provides the following methods:

`copyFrom(other: PolySymbol?)`
: Replaces the builder contents with the documentation of the other symbol.
It is useful when a symbol wraps or delegates to another symbol.
Call the method at the beginning of the lambda, and then override selected values.
Returns `false` if the other symbol is `null` or if its documentation target was not created with `PolySymbolDocumentationTarget.create()`.

: ```kotlin
  PolySymbolDocumentationTarget.create(this, location) { symbol, location ->
    copyFrom(symbol.delegate)
    library(symbol.library)
  }
  ```

`iconProvider(provider: (String) -> Icon?)`
: Registers a provider of icons for images with relative paths in the documentation HTML, for example, `<img src="icons/my-icon.svg"/>`.
The first non-null icon returned by the registered providers is rendered.

To provide a custom presentation of the documentation target, use the `create()` overload accepting a `PolySymbolDocumentationTarget.PresentationProvider` (since 2026.2).

## Semantic Highlighting

Poly Symbol framework supports semantic highlighting of symbols.
The simplest method is to provide the `TextAttributesKey` for the symbol through the `PolySymbol.TextAttributesKeyProperty` property
(see the [example](#query-methods) of the `get()` method).

For a more generic approach, implement
[`PolySymbolHighlightingCustomizer`](%gh-ic%/platform/polySymbols/backend/src/com/intellij/polySymbols/highlighting/PolySymbolHighlightingCustomizer.kt)
and register it in the <include from="snippets.topic" element-id="ep"><var name="ep" value="com.intellij.polySymbols.highlightingCustomizer"/></include>.
It can provide text attributes for a particular symbol and host element (`getSymbolTextAttributes()`), for all symbols of a particular kind (`getSymbolKindTextAttributes()`),
or default text attributes for host element classes (`getDefaultHostClassTextAttributes()`).
The first non-null value returned by the registered customizers is used.
For a symbol, the text attributes are resolved in the following order: `getSymbolTextAttributes()`, the `TextAttributesKeyProperty` value of the symbol, and `getSymbolKindTextAttributes()`.

Since 2026.3, the framework highlights symbols and reports reference problems only in PSI elements implementing
[`PsiExternalReferenceHost`](%gh-ic%/platform/core-api/src/com/intellij/model/psi/PsiExternalReferenceHost.java)
or [`PolySymbolOwnReferenceHost`](#own-references).
Elements with symbol declarations must implement one of these interfaces too, to have the declarations highlighted.

## Testing
<primary-label ref="2026.2"/>

The Poly Symbols test framework provides a base test case and utilities for testing Poly Symbols integrations.
To use it, add the `TestFrameworkType.Plugin.PolySymbols` [test framework](tools_intellij_platform_gradle_plugin_types.md#TestFrameworkType) dependency.

Extend
[`PolySymbolsTestCase`](%gh-ic%/platform/polySymbols/testFramework/com/intellij/polySymbols/testFramework/PolySymbolsTestCase.kt)
and provide the following properties:

`testDataRoot`, `testCasePath`
: The test data directory and the path of the test case data within it.
The test data path is `$testDataRoot/$testCasePath`.

`defaultExtension`
: The extension of the test files.
By default, each test configures the `<test name>.<defaultExtension>` file.

`defaultDependencies`
: The dependencies to configure by default for each test, used by subclasses.
Return an empty map if the tests do not need any.

```kotlin
class MyFrameworkHighlightingTest : PolySymbolsTestCase() {
  override val testDataRoot: String = "src/test/testData"
  override val testCasePath: String = "highlighting"
  override val defaultExtension: String = "html"
  override val defaultDependencies: Map<String, String> = emptyMap()

  fun testDirectives() = doHighlightingTest()

  fun testDirectiveRename() = doSymbolRenameTest("newName", dir = false)
}
```

The test case provides `do*Test()` methods for testing common features, for example,
`doHighlightingTest()`, `doLookupTest()`, `doEditorTypingTest()`, `doGotoDeclarationTest()`, `doFindUsagesTest()`, `doUsageHighlightingTest()`, or `doSymbolRenameTest()`.
Each method can be configured to use a single file or a whole directory of test data,
and accepts a list of [`PolySymbolsTestConfigurator`](%gh-ic%/platform/polySymbols/testFramework/com/intellij/polySymbols/testFramework/PolySymbolsTestConfigurator.kt)s to configure the test fixture, for example, to set up project dependencies.
For other scenarios, call `doConfiguredTest()` with a lambda running the test on the configured `CodeInsightTestFixture`.

[`PolySymbolsTestUtil.kt`](%gh-ic%/platform/polySymbols/testFramework/com/intellij/polySymbols/testFramework/PolySymbolsTestUtil.kt)
provides `CodeInsightTestFixture` extension functions for testing features based on the Symbol API,
like `symbolAtCaret()`, `resolveSymbolReference()`, `usagesAtCaret()`, `renameSymbolAtCaret()`, `checkLookupItems()`, or `checkDocumentationAtCaret()`.
Functions accepting a signature, like `resolveSymbolReference()`, locate the position by a text fragment of the configured file with the `<caret>` marker, for example, `"v-<caret>on"`.
If no symbol is found at the caret, `usagesAtCaret()` and `renameSymbolAtCaret()` fall back to the classic PSI-based usage search and rename refactoring,
so the tests work for both features migrated to Poly Symbols and features not migrated yet.

> Before 2026.2, the utility functions were located in `WebTestUtil.kt`, and the base test case was available only for web frameworks as `WebFrameworkTestCase` in the JavaScript test framework.
>
{style="note"}
