#!/bin/sh
# usage: project.sh RATTLE OUT [INLINE.antt..] ; makes an AnTT project OUT,
# named Rattle, with copies of the specs of core, alloc and std, laid out as
# Bazel does for a crate
#
# usage: project.sh name FILE ; prints the module that an inline contract gets,
# from the folder that it is in
name() { echo "Inline_$(basename "$(dirname "$1")" | tr -c 'A-Za-z0-9\n' '_')"; }
[ "$1" = name ] && { name "$2"; exit; }
R=$1; out=$2; shift 2; rm -rf "$out"; mkdir -p "$out/src"; m=
for p in $(find "$R/rattle/logic" "$R/antt/lib" "$R/antt/port" "$R/antt/third_party" "$R/rattle/third_party" -name antt-project.json 2>/dev/null | sort); do
  n=$(sed -n 's/^{* *"name": *"\([^"]*\)".*/\1/p' "$p" | head -1); case $n in Rattle*|reals) m="$m\"$n\": \"$(dirname "$p")\", ";; esac; done
echo "{\"name\": \"Rattle\", \"mounts\": {$m\"std\": \"$R/antt/lib\", \"native\": \"$R/antt/lib/native\"}, \"native-extensions\": [\"nat\", \"char\", \"string\"]}" > "$out/antt-project.json"
for c in core alloc std; do
  echo "pub mod $c"; mkdir "$out/src/$c"; echo 'pub mod specs' > "$out/src/$c.antt"; cp -rL "$R/rattle/library/$c/specs" "$out/src/$c/specs"; mv "$out/src/$c/specs/Lib.antt" "$out/src/$c/specs.antt"
done > "$out/src/Lib.antt"
for f; do [ -e "$f" ] || continue; n=$(name "$f"); cp "$f" "$out/src/$n.antt"; echo "pub mod $n" >> "$out/src/Lib.antt"; done
