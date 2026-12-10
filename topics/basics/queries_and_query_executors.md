<!-- Copyright 2000-2026 JetBrains s.r.o. and contributors. Use of this source code is governed by the Apache 2.0 license. -->

# Queries and Query Executors

<web-summary>
Run IntelliJ Platform searches, such as references or class inheritors searches, with the Query API, and contribute additional search results from plugins with query executors.
</web-summary>

<link-summary>Running searches with the Query API and contributing search results with query executors.</link-summary>

The IntelliJ Platform provides searches for common questions about code, for example, which references point to an element, which methods override a method, or which classes inherit from a class.
IDE features like _Find Usages_, _Rename_, and _Go to Implementation_ use these searches, and plugins can run them too, for example, to check whether a declaration is used.

A search finds results only in the places its implementations know about.
To make a search find results in other places, for example, references to a Java field from a custom configuration file,
a plugin registers a _query executor_ for the search.
All code running the search, including the IDE features, then gets the results of the executor together with the built-in results.

## Query Model

A search consists of three parts:

* The _search class_ that the caller uses to start the search.
* The _query_ that represents a single search with specific parameters.
* The _query executors_ that find the results.

The following diagram shows these parts, using
[`ReferencesSearch`](%gh-ic%/platform/indexing-api/src/com/intellij/psi/search/searches/ReferencesSearch.java)
as an example of a search class:

```plantuml
@startuml

skinparam DefaultFontName JetBrains Sans
skinparam DefaultFontSize 14
hide empty members
hide circle

class ReferencesSearch
class ExtensibleQueryFactory
class QueryFactory
interface Query
interface QueryExecutor
abstract class QueryExecutorBase
interface Processor

QueryFactory <|-- ExtensibleQueryFactory
ExtensibleQueryFactory <|-- ReferencesSearch
QueryFactory --> Query: creates
QueryFactory o-- "*" QueryExecutor
Query --> QueryExecutor: runs
QueryExecutor <|.. QueryExecutorBase
QueryExecutor --> Processor: passes results to

note bottom of ExtensibleQueryFactory
  takes executors from
  an extension point
end note

@enduml
```

### Search Class

The caller starts a search with a static `search()` method of the search class, for example,
[`ReferencesSearch.search(element)`](%gh-ic%/platform/indexing-api/src/com/intellij/psi/search/searches/ReferencesSearch.java).
The method takes the search target and optional settings, such as the scope to search in,
and stores them in a parameters object, for example, `ReferencesSearch.SearchParameters`.

The search class is a [`QueryFactory`](%gh-ic%/platform/core-api/src/com/intellij/util/QueryFactory.java), which knows the query executors of the search.
Most search classes extend
[`ExtensibleQueryFactory`](%gh-ic%/platform/core-api/src/com/intellij/psi/search/searches/ExtensibleQueryFactory.java),
which takes the executors from an extension point, so that plugins can add executors to the search.
The `search()` method passes the parameters to `QueryFactory.createQuery()`, which creates the query.

### Query

A [`Query`](%gh-ic%/platform/core-api/src/com/intellij/util/Query.kt) holds the parameters and the executors of the search.
Creating a query doesn't start the search.
The search runs each time the caller requests the results from the query, and passes the results to the caller one by one, as they are found.

### Query Executors

A [`QueryExecutor`](%gh-ic%/platform/core-api/src/com/intellij/util/QueryExecutor.java) finds results for the parameters of one search.
Its type parameters are the result type and the parameters class of the search, for example, `QueryExecutor<PsiReference, ReferencesSearch.SearchParameters>`.
The executor passes every result to the [`Processor`](%gh-ic%/platform/util/base/src/com/intellij/util/Processor.java) provided by the caller.
The processor returns `false` when the caller doesn't need more results, and the executor then stops searching.

The query runs its executors in order, and doesn't run the remaining executors once the processor returns `false`.
The following diagram shows a search with two executors, where the caller stops the search after the second result:

```plantuml
@startuml

skinparam DefaultFontName JetBrains Sans
skinparam DefaultFontSize 14

participant "Caller" as Caller
participant "ReferencesSearch" as Search
participant "Query" as Query
participant "Executor 1" as E1
participant "Executor 2" as E2

Caller -> Search: search(element)
Search --> Caller: query

Caller -> Query: forEach(processor)
Query -> E1: execute(parameters, processor)
E1 -> Caller: processor.process(result 1)
Caller --> E1: true
E1 --> Query: true
Query -> E2: execute(parameters, processor)
E2 -> Caller: processor.process(result 2)
Caller --> E2: false
E2 --> Query: false
Query --> Caller: false

@enduml
```

## Built-In Searches

The IntelliJ Platform and bundled plugins provide many searches following this model.
Each of them has its own parameters class and extension point.
The most commonly used searches are:

| Search                                                                                                                       | Finds                                           | Extension Point                                                                                                            |
|------------------------------------------------------------------------------------------------------------------------------|-------------------------------------------------|----------------------------------------------------------------------------------------------------------------------------|
| [`ReferencesSearch`](%gh-ic%/platform/indexing-api/src/com/intellij/psi/search/searches/ReferencesSearch.java)               | References to a PSI element                     | <include from="snippets.topic" element-id="epLink"><var name="ep" value="com.intellij.referencesSearch"/></include>        |
| [`DefinitionsScopedSearch`](%gh-ic%/platform/indexing-api/src/com/intellij/psi/search/searches/DefinitionsScopedSearch.java) | Implementations of an element                   | <include from="snippets.topic" element-id="epLink"><var name="ep" value="com.intellij.definitionsScopedSearch"/></include> |
| [`MethodReferencesSearch`](%gh-ic%/java/java-indexing-api/src/com/intellij/psi/search/searches/MethodReferencesSearch.java)   | References to a Java method                     | <include from="snippets.topic" element-id="epLink"><var name="ep" value="com.intellij.methodReferencesSearch"/></include>  |
| [`ClassInheritorsSearch`](%gh-ic%/java/java-indexing-api/src/com/intellij/psi/search/searches/ClassInheritorsSearch.java)     | Inheritors of a Java class                      | <include from="snippets.topic" element-id="epLink"><var name="ep" value="com.intellij.classInheritorsSearch"/></include>   |
| [`OverridingMethodsSearch`](%gh-ic%/java/java-indexing-api/src/com/intellij/psi/search/searches/OverridingMethodsSearch.java) | Methods overriding a Java method                | <include from="snippets.topic" element-id="epLink"><var name="ep" value="com.intellij.overridingMethodsSearch"/></include> |
| [`AnnotatedElementsSearch`](%gh-ic%/java/java-indexing-api/src/com/intellij/psi/search/searches/AnnotatedElementsSearch.java) | Java elements annotated with a given annotation | <include from="snippets.topic" element-id="epLink"><var name="ep" value="com.intellij.annotatedElementsSearch"/></include> |

The Java searches require a [dependency](plugin_compatibility.md#java) on the Java plugin.
To find other searches, browse the inheritors of
[`ExtensibleQueryFactory`](%gh-ic%/platform/core-api/src/com/intellij/psi/search/searches/ExtensibleQueryFactory.java)
in the IntelliJ Platform sources.

A plugin uses these searches in two ways:

* It runs them to find code elements, as described in [](#running-queries).
* It extends them with query executors, as described in [](#implementing-query-executors).

## Running Queries

To run a search, call its `search()` method,
and request the results from the returned [`Query`](%gh-ic%/platform/core-api/src/com/intellij/util/Query.kt) with one of the following methods:

* `findFirst()`: returns the first result or `null`, and stops the search.
* `anyMatch()` and `allMatch()`: check a predicate against the results, and stop the search as soon as the answer is known.
* `forEach()`: passes every result to a [`Processor`](%gh-ic%/platform/util/base/src/com/intellij/util/Processor.java), which returns `false` to stop the search.
  The method returns `false` if the processor stopped the search.
* `findAll()`: collects all results in a collection.

Each call runs the search again.
Prefer `findFirst()`, `anyMatch()`, `allMatch()`, or `forEach()` over `findAll()`, because they stop searching once the result is known and don't keep all results in memory.

> Don't iterate over a `Query` as an `Iterable`, for example, in a `for` loop.
> This computes all results before returning the first one.
>
{style="warning"}

### Examples

The following example checks whether an element is used in the project:

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

```kotlin
val scope = GlobalSearchScope.projectScope(project)
val isUsed =
  ReferencesSearch.search(element, scope).findFirst() != null
```

</tab>
<tab title="Java" group-key="java">

```java
GlobalSearchScope scope = GlobalSearchScope.projectScope(project);
boolean isUsed =
    ReferencesSearch.search(element, scope).findFirst() != null;
```

</tab>
</tabs>

The following example collects at most 100 references:

<tabs group="languages">
<tab title="Kotlin" group-key="kotlin">

```kotlin
val references = mutableListOf<PsiReference>()
ReferencesSearch.search(element).forEach(Processor { reference ->
  references.add(reference)
  // return false to stop the search
  references.size < 100
})
```

</tab>
<tab title="Java" group-key="java">

```java
List<PsiReference> references = new ArrayList<>();
ReferencesSearch.search(element).forEach(reference -> {
  references.add(reference);
  // return false to stop the search
  return references.size() < 100;
});
```

</tab>
</tabs>

### Rules

Searches can use indexes and parse many files, which takes time:

* Run searches on a background thread, for example, in a [background process](background_processes.md), and never on the EDT.
  See [](threading_model.md) for details.
* Don't rely on the order of results.
  To detect such reliance, the IntelliJ Platform randomizes the results of `findAll()` in tests and in [internal mode](enabling_internal.md).
* The search checks for [cancellation](background_processes.md#handling-cancellation) between query executors.
  Call [`ProgressManager.checkCanceled()`](%gh-ic%/platform/core-api/src/com/intellij/openapi/progress/ProgressManager.java) in long-running processors.
* The search can call the processor passed to `forEach()` on a thread other than the one that called `forEach()`,
  so the processor must not depend on the calling thread, for example, on thread-local values.
  The search never calls the processor on several threads at the same time, so the processor doesn't need synchronization.

## Implementing Query Executors

The results of a search are the results of all its query executors.
To make a search find results in more places, implement a query executor with the result type and parameters class of the search,
and register it in the extension point of the search listed in [](#built-in-searches).
The search calls the executor every time it runs, so the executor must check quickly whether the parameters are relevant, and return immediately otherwise.

Extend [`QueryExecutorBase`](%gh-ic%/platform/core-api/src/com/intellij/openapi/application/QueryExecutorBase.java)
instead of implementing [`QueryExecutor`](%gh-ic%/platform/core-api/src/com/intellij/util/QueryExecutor.java) directly, and implement `processQuery()`:

* Pass `true` to the constructor to run `processQuery()` in a [read action](threading_model.md#read-actions).
  If the search doesn't run in a read action already, `QueryExecutorBase` starts one and does the following:
  * If the executor doesn't implement [`DumbAware`](%gh-ic%/platform/core-api/src/com/intellij/openapi/project/DumbAware.java)
    and the search parameters return a project from
    [`QueryParameters.getProject()`](%gh-ic%/platform/core-api/src/com/intellij/util/QueryParameters.java),
    it waits until [indexing](indexing_and_psi_stubs.md#dumb-mode) is complete.
  * It skips the executor if `QueryParameters.isQueryValid()` returns `false`, for example, because the searched element became invalid.
* Unlike `QueryExecutor.execute()`, `processQuery()` doesn't return a value.
  Instead, `QueryExecutorBase` tracks whether the processor stopped the search, so the executor can't stop the whole search by accidentally returning `false`.

Implement `QueryExecutor` directly only if the executor manages read actions itself, for example, to avoid holding the read lock for the whole search.

What an executor does depends on the parameters of the search.
The following section shows it for the references search.

### Contributing References

[`ReferencesSearch`](%gh-ic%/platform/indexing-api/src/com/intellij/psi/search/searches/ReferencesSearch.java) is the most commonly extended search.
Its executors extend `QueryExecutorBase<PsiReference, ReferencesSearch.SearchParameters>` and are registered in the <include from="snippets.topic" element-id="ep"><var name="ep" value="com.intellij.referencesSearch"/></include>.
`ReferencesSearch.SearchParameters` provides the following data:

* `getElementToSearch()` returns the element whose references are searched.
* `getEffectiveSearchScope()` returns the scope to search in.
  It is the scope selected by the user, restricted to the [use scope](find_usages.md) of the element, so use it instead of `getScopeDeterminedByUser()` in most cases.
* `getOptimizer()` returns the [`SearchRequestCollector`](%gh-ic%/platform/indexing-api/src/com/intellij/psi/search/SearchRequestCollector.java) of the search.
  Instead of searching for text occurrences on its own, an executor can request a word search with `searchWord()`.
  The IntelliJ Platform processes the requests of all executors together, which avoids scanning the same files repeatedly.
  By default, the word search reports the references at the found occurrences that resolve to the searched element.

The following executor finds references to a plugin alias declared in a <path>plugin.xml</path> file by requesting a search for the alias text:

```kotlin
internal class PluginAliasReferencesQueryExecutor :
  QueryExecutorBase<PsiReference, ReferencesSearch.SearchParameters>(true) {

  override fun processQuery(
    params: SearchParameters,
    consumer: Processor<in PsiReference>
  ) {
    val target = params.elementToSearch as? XmlTag ?: return
    val plugin = DomUtil.getDomElement(target) as? IdeaPlugin
      ?: return
    val scope = params.effectiveSearchScope
    plugin.modules
      .mapNotNull { it.value.stringValue }
      .forEach { alias ->
        params.optimizer.searchWord(alias, scope, true, target)
      }
  }
}
```

Register the executor in the <path>[plugin.xml](plugin_configuration_file.md)</path>:

```xml
<extensions defaultExtensionNs="com.intellij">
  <referencesSearch
    implementation="com.example.PluginAliasReferencesQueryExecutor"/>
</extensions>
```

**Examples:**
- [`PluginAliasReferencesQueryExecutor`](%gh-ic%/plugins/devkit/devkit-core/src/references/PluginAliasReferencesQueryExecutor.kt) requesting a word search for plugin aliases
- [`GradlePropertyReferencesSearcher`](%gh-ic%/plugins/gradle/java/properties/src/findUsages/GradlePropertyReferencesSearcher.java) requesting a word search with a custom result processor
- [`JavaFxControllerFieldSearcher`](%gh-ic%/plugins/javaFX/src/org/jetbrains/plugins/javaFX/fxml/refs/JavaFxControllerFieldSearcher.java) implementing `QueryExecutor` directly and managing read actions itself

## Providing Custom Searches

The same model allows a plugin to provide its own search that other plugins can extend with query executors.
Create a search class extending
[`ExtensibleQueryFactory`](%gh-ic%/platform/core-api/src/com/intellij/psi/search/searches/ExtensibleQueryFactory.java),
and pass the name of a dedicated [extension point](plugin_extension_points.md) to the constructor.
Register the extension point with the [`QueryExecutor`](%gh-ic%/platform/core-api/src/com/intellij/util/QueryExecutor.java) interface:

```xml
<extensionPoints>
  <extensionPoint
      name="mySearch"
      interface="com.intellij.util.QueryExecutor"
      dynamic="true"/>
</extensionPoints>
```

Provide static `search()` methods that create the parameters and return the result of `createQuery()`, or `createUniqueResultsQuery()` to remove duplicate results.
Implement [`QueryParameters`](%gh-ic%/platform/core-api/src/com/intellij/util/QueryParameters.java) in the parameters class,
so that
[`QueryExecutorBase`](%gh-ic%/platform/core-api/src/com/intellij/openapi/application/QueryExecutorBase.java)
can wait for indexing and skip invalid queries.
See [`OverridingMethodsSearch`](%gh-ic%/java/java-indexing-api/src/com/intellij/psi/search/searches/OverridingMethodsSearch.java) for an example.

To return a [`Query`](%gh-ic%/platform/core-api/src/com/intellij/util/Query.kt) without running executors, for example, from an API method that returns `Query`,
use [`CollectionQuery`](%gh-ic%/platform/core-api/src/com/intellij/util/CollectionQuery.java)
or [`EmptyQuery`](%gh-ic%/platform/core-api/src/com/intellij/util/EmptyQuery.java).

## Searchers

Besides query executors, the IntelliJ Platform provides the
[`Searcher`](%gh-ic%/platform/indexing-api/src/com/intellij/model/search/Searcher.kt) API for contributing results to searches,
used mainly for searches of [](symbols.md).
Instead of running a search, a searcher returns the queries to run, which are built with
[`SearchService`](%gh-ic%/platform/indexing-api/src/com/intellij/model/search/SearchService.kt), and the IntelliJ Platform runs them.
Register searchers in the <include from="snippets.topic" element-id="ep"><var name="ep" value="com.intellij.searcher"/></include> with the `forClass` attribute set to the parameters class of the search.

[`ReferencesSearch`](%gh-ic%/platform/indexing-api/src/com/intellij/psi/search/searches/ReferencesSearch.java) also runs the searchers registered for `ReferencesSearch.SearchParameters`.
Implement [`ReferenceSearcher`](%gh-ic%/platform/indexing-api/src/com/intellij/psi/search/searches/ReferenceSearcher.java) for such a searcher.
