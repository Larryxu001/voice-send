set -euo pipefail
cd "$(dirname "$0")"
out=$(mktemp -d)
trap 'for f in "$out"/*;do if test -f "$f";then unlink "$f";fi;done;rmdir "$out"' EXIT
bash compile.sh ../src/VoiceSend.m -o "$out/VoiceSend"
for name in test Timing Matrix; do
 bash compile.sh "$name.m" -o "$out/$name"
 "$out/$name"
done
