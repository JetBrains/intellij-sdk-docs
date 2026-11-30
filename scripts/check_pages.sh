#!/usr/bin/env bash
# Copyright 2000-2026 JetBrains s.r.o. and contributors. Use of this source code is governed by the Apache 2.0 license.
#
# Checks structural facts of documentation pages that the Writerside build does not report reliably:
# required page elements, registration in ijs.tree, and existence of link targets, labels,
# code sample files, and %gh-ic% link targets.
# It complements, and does not replace, the problems reported in the editor by the Writerside
# inspections and the checks of the documentation build on the server.
# Style rules are not checked here; they are described in topics/intro/sdk_style.md.
#
# Usage (from anywhere in the repository; on Windows, use Git Bash or WSL):
#   bash scripts/check_pages.sh [--offline] [page...]
#
# Without page arguments, checks the pages changed or added in the working tree compared to HEAD.
# --offline skips the %gh-ic% link checks, which send requests to GitHub.
# Exits with status 1 if any problem is found.

set -uo pipefail

cd "$(git rev-parse --show-toplevel)" || exit 2

offline=false
pages=()
for arg in "$@"; do
  case "$arg" in
    --offline) offline=true ;;
    -h|--help) sed -n '4,16p' "$0" | sed -E 's/^# ?//'; exit 0 ;;
    *) pages+=("$arg") ;;
  esac
done

if [ ${#pages[@]} -eq 0 ]; then
  while IFS= read -r p; do pages+=("$p"); done < <(
    { git diff --name-only --diff-filter=AMR HEAD; git ls-files --others --exclude-standard; } |
      grep -E '^(topics|reference_guide)/.*\.(md|topic)$' | sort -u
  )
fi

if [ ${#pages[@]} -eq 0 ]; then
  echo "No changed pages to check."
  exit 0
fi

results=$(mktemp)
text=$(mktemp)
trap 'rm -f "$results" "$text"' EXIT

tag=$(sed -nE 's/.*name="ijPlatformReleaseTag" value="([^"]+)".*/\1/p' v.list)

for page in "${pages[@]}"; do
  if [ ! -f "$page" ]; then
    echo "$page: file not found" >> "$results"
    continue
  fi
  # Generated content is overwritten by scripts in .github/scripts/: CONTRIBUTING, "Generated Content".
  case "$page" in */_generated/*) continue ;; esac
  name=$(basename "$page")

  # Page text without code blocks and inline code, which can contain example links,
  # and without CR characters from Windows line endings. Line numbers are preserved.
  awk '{ sub(/\r$/, "") }
       /^[[:space:]]*```/ { fence = !fence; print ""; next }
       fence { print ""; next }
       { gsub(/`[^`]*`/, ""); print }' "$page" > "$text"

  {
    # Copyright notice: CONTRIBUTING, "Page Types".
    # Markdown pages start with it; topic files have it after the XML declaration and DOCTYPE.
    if [[ "$page" == *.md ]]; then lines=1; else lines=10; fi
    head -n "$lines" "$page" | grep -q '^[[:space:]]*<!-- Copyright 2000-20[0-9][0-9] JetBrains' ||
      echo "$page:1: missing copyright notice"

    # Pages in directories starting with "_" are include-only fragments, not standalone pages.
    case "$page" in
      */_*/*) ;;
      *)
        # Page title and summary: CONTRIBUTING, "Page Types".
        if [[ "$page" == *.md ]]; then
          grep -q '^# ' "$page" || echo "$page: missing H1 title"
        else
          sed -n '/<topic/,/>/p' "$page" | grep -q ' title="' || echo "$page: missing topic title"
        fi
        grep -q '<link-summary>' "$page" || echo "$page: missing <link-summary>"

        # Registration in the table of contents: CONTRIBUTING, "Updating Related Files".
        grep -q "topic=\"$name\"" ijs.tree || echo "$page: not registered in ijs.tree"
        ;;
    esac

    # Links to other pages, as Markdown links or XML href attributes.
    grep -noE '\]\([A-Za-z0-9_.-]+\.(md|topic)|href="[A-Za-z0-9_.-]+\.(md|topic)' "$text" |
      sed -E 's/^([0-9]+):(\]\(|href=")/\1 /' |
      while read -r line target; do
        [ -n "$(find topics reference_guide -name "$target" -print -quit)" ] ||
          echo "$page:$line: link target not found: $target"
      done

    # Version labels: sdk_style.md, "Version Label"; IDs are defined in labels.list.
    grep -noE '(primary|secondary)-label ref="[^"]+"' "$text" |
      sed -E 's/^([0-9]+):.*ref="([^"]+)"/\1 \2/' |
      while read -r line label; do
        grep -q "id=\"$label\"" labels.list || echo "$page:$line: unknown label: $label"
      done

    # Code samples included with {src="..."}: paths are relative to code_samples/,
    # or to the repository root with the $WRS_MODULE$/ prefix.
    grep -noE '\{src="[^"]+"' "$text" |
      sed -E 's/^([0-9]+):\{src="([^"]+)"/\1 \2/' |
      while read -r line src; do
        case "$src" in
          '$WRS_MODULE$/'*) file="${src#'$WRS_MODULE$/'}" ;;
          *) file="code_samples/$src" ;;
        esac
        [ -f "$file" ] || echo "$page:$line: code sample file not found: $file"
      done

    # Links to IntelliJ Platform sources: sdk_style.md, "Links to IntelliJ Platform Source".
    # They must point to files or directories that exist at %ijPlatformReleaseTag%.
    if ! $offline; then
      grep -noE '%gh-ic%/[^)" #]+' "$text" |
        sed -E 's/^([0-9]+):%gh-ic%\//\1 /' | sort -u -k2,2 |
        while read -r line path; do
          code=$(curl -s -o /dev/null -w '%{http_code}' -I \
            "https://raw.githubusercontent.com/JetBrains/intellij-community/$tag/$path")
          if [ "$code" != "200" ]; then
            # Directories have no raw content; check the repository browser instead.
            code=$(curl -s -o /dev/null -w '%{http_code}' -I -L \
              "https://github.com/JetBrains/intellij-community/tree/$tag/$path")
          fi
          [ "$code" = "200" ] || echo "$page:$line: %gh-ic% link target not found at $tag (HTTP $code): $path"
        done
    fi
  } >> "$results"
done

sort -u -o "$results" "$results"
cat "$results"
problems=$(wc -l < "$results" | tr -d ' ')
if [ "$problems" -gt 0 ]; then
  echo "Found $problems problem(s) in ${#pages[@]} page(s)."
  exit 1
fi
echo "Checked ${#pages[@]} page(s), no problems found."
