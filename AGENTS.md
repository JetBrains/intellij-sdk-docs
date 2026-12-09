# AGENTS.md

Instructions for AI coding agents working on the IntelliJ Platform SDK Documentation, published at https://plugins.jetbrains.com/docs/intellij/.

## Sources of Truth

The rules for humans and agents are the same and are maintained only in the following pages.
**Read them before writing or changing content**; they take precedence over anything copied from existing pages:

| File | Covers |
|------|--------|
| `topics/intellij-sdk-docs-original_CONTRIBUTING.md` | Workflow: repository structure, generated content, research, scope, page types and skeleton, related files to update, commit messages, checklist before submitting. |
| `topics/intro/sdk_style.md` | Markup, text formatting, voice, links, code, callouts, images, TOC, redirects. |
| `topics/intro/sdk_code_guidelines.md` | Code samples in `code_samples/`. |
| HTML comment at the top of `reference_guide/api_changes_list_20XX.md` | Exact syntax for incompatible API change entries (validated by CI). |

Do not duplicate these rules here; when a rule changes, update the page above.

## Agent-Specific Notes

- The pages above are Writerside sources: `%\gh-ic%` in them is an escaped `%gh-ic%`, and `<include>` tags render snippets from `topics/_shared/snippets.topic`.
- There is no local build. Run all checks below before finishing.
- Many older pages do not follow the style guide, for example, "your" in prose, "we" that does not mean JetBrains, or "you can use X" instead of "use X".
  Do not copy these patterns from neighboring pages.

## Local IntelliJ Platform Sources

Verify API claims in a local checkout of the IntelliJ Platform sources if available; searching it is faster and more reliable than browsing GitHub.

- The gitignored `.sources.local` file in the repository root defines the checkout location:
  ```
  INTELLIJ_COMMUNITY_PATH=/path/to/intellij-community
  ```
  If the file does not exist, ask the user once for the path to an `intellij-community` checkout or to the `community` directory of the IntelliJ monorepo, and create the file.
  If the user has no checkout, write `INTELLIJ_COMMUNITY_PATH=none` and use GitHub instead.
- `%gh-ic%` link paths are relative to this directory.
- Read the code at the release tag defined by `ijPlatformReleaseTag` in `v.list` without switching branches.
  The `./` prefix and `git -C` keep paths relative to the configured directory, also in the monorepo:
  ```bash
  . ./.sources.local
  git -C "$INTELLIJ_COMMUNITY_PATH" show <tag>:./platform/core-api/src/com/intellij/openapi/application/ReadAction.java
  git -C "$INTELLIJ_COMMUNITY_PATH" grep -n 'ReadAction' <tag>
  ```
  The local git configuration can store tags under a different name, so find the tag with `git tag -l '*<tag>'`.
  If the tag is not available locally, use the major version branch, for example, `263` or `origin/263`, or the current checkout, and tell the user which one was used.
- The checkout is read-only: do not check out, fetch, pull, or modify anything in it without asking the user.
- In the IntelliJ monorepo, only the `community` directory is public.
  Never link to, quote, or describe code outside it.

## Checks

No single check is sufficient. Before finishing, do all of the following for the changed pages:

1. Run `bash scripts/check_pages.sh` from the repository root.
   Without arguments, it checks the pages changed or added in the working tree; pass page paths to check other pages.
   It checks structural facts only: the copyright notice, title, and `<link-summary>`, registration in `ijs.tree`, and that linked pages, labels, code sample files, and `%gh-ic%` link targets exist.
2. Check the problems that the IDE reports in the editor for each changed file, including the Writerside inspections, which also cover section anchors, `%var%` names, includes, and markup.
   If IDE tools are available (for example, `get_file_problems` or `lint_files`), use them and fix all problems caused by the change.
   Ignore `WrsUnresolvedReferenceInspection` errors for `{src="..."}` paths that contain a `/`: the IDE plugin does not resolve such paths against the `code_samples` snippets folder, while the documentation build does, and the script verifies that these files exist.
   If no IDE tools are available, tell the user that the editor checks were not run.
3. Review the changed text against `sdk_style.md`.
   For new or rewritten pages, also reread the page from top to bottom and check it against the "Page Flow" recommendations in `topics/intellij-sdk-docs-original_CONTRIBUTING.md`.

The documentation build on the server runs additional checks. Problems it reports must be fixed too.
