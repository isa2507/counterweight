#!/bin/bash
# release.sh "что нового" : выложить собранное pc/build.sh в ветку pc, итог в build/work/release.txt («выпуск 0»)
. "$(dirname "$0")/env.sh"; export GIT_AUTHOR_NAME=Claude GIT_AUTHOR_EMAIL=noreply@anthropic.com GIT_COMMITTER_NAME=Claude GIT_COMMITTER_EMAIL=noreply@anthropic.com
pc/release.sh "$1" > "$W/release.txt" 2>&1; echo "выпуск $?" >> "$W/release.txt"; tail -3 "$W/release.txt"
