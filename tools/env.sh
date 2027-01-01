# общее для скриптов: корень проекта и рабочая папка (build/ не попадает ни в git, ни в игру)
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd); W=${W:-$ROOT/build/work}; mkdir -p "$W"; touch "$ROOT/build/.gdignore"; cd "$ROOT"
