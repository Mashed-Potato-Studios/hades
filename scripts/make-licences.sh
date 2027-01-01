#!/bin/sh
# Writes site/licences.md from the licence files in the repository and the ones Blood brings.
# Run it from the repository after a new Blood, typeface or library.
set -eu
blood="$HOME/.blood/default"
out=site/licences.md
verbatim() { printf '\n## %s\n\n%s\n\n```text\n' "$1" "$2"; cat "$3"; printf '\n```\n'; }
{
    printf '# Licences\n\nHades is built with the work of others. These are their licences.\n'
    verbatim Barlow "The typeface of the headings." pkg/app/fonts/Barlow-OFL.txt
    verbatim Inter "The typeface of the text." pkg/app/fonts/Inter-OFL.txt
    verbatim "JetBrains Mono" "The typeface of code and the terminal." pkg/app/fonts/JetBrainsMono-OFL.txt
    verbatim Lucide "The icons, where the system brings none." pkg/app/fonts/Lucide-LICENSE.txt
    verbatim Pi "The agent loop whose behaviour Hades's built-in engine follows." pkg/engine/licences/Pi-LICENSE.txt
    verbatim Blood "The language Hades is written in, with its libraries." "$blood/LICENSE"
    printf '\n## What Blood contains\n\n'
    tail -n +2 "$blood/THIRD-PARTY-NOTICES.md" | sed 's/^##* /### /'
} > "$out.new"
mv "$out.new" "$out"
