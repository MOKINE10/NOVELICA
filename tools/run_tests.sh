#!/bin/bash
# テストをまとめて走らせる。今の作業ツリーのコピーで動かすので、作品は変わらない。
#   tools/run_tests.sh                 全部（画面なし、画面あり、Androidの描画方式、書き出し）
#   tools/run_tests.sh --quick         画面なしだけ。窓は開かない
#   tools/run_tests.sh --quick game log_ test_wait   名前に当てはまるものだけ
# GODOT=実行ファイル、JOBS=同時に走らせる数（既定は4）、LIMIT=1本の制限秒数（既定は100）
set -uo pipefail
if [[ ${1:-} == --one ]]; then
  # 中から呼ばれる。種類と名前を受け取り、テスト1本を専用のコピーで走らせる
  kind=${2%%:*}; name=${2#*:}; dir="$WORK/run/$kind-$name"; log="$LOGS/$kind-$name.log"
  cp -cR "$WORK/base" "$dir" 2>/dev/null || cp -R "$WORK/base" "$dir"
  args=(--path "$dir")
  # 保存、設定、描画用のキャッシュを、普段のNOVELICAともほかのテストとも分ける
  own="$USER_DIR/$kind-$name"
  for data in "$HOME/Library/Application Support" "${XDG_DATA_HOME:-$HOME/.local/share}"; do [[ ! -d "$data" ]] || mkdir -p "$data/$own"; done
  perl -pi -e 's#^\[application\]$#[application]\nconfig/use_custom_user_dir=true\nconfig/custom_user_dir_name="'"$own"'"#' "$dir/project.godot"
  case $kind in
    headless) args+=(--headless) ;;
    window) ;;
    android) args+=(--rendering-method gl_compatibility) ;;
  esac
  if [[ $name == editor_* ]]; then
    mkdir -p "$dir/addons/_review"
    printf '[plugin]\nname="Review"\ndescription=""\nauthor=""\nversion="1"\nscript="../../tests/%s.gd"\n' "$name" >"$dir/addons/_review/plugin.cfg"
    perl -pi -e 's#^enabled=PackedStringArray\(#enabled=PackedStringArray("res://addons/_review/plugin.cfg", #' "$dir/project.godot"
    args+=(--editor)
  else
    [[ $kind == headless ]] || args+=(--resolution 1152x648)
    args+=(--script "tests/$name.gd")
  fi
  from=$SECONDS
  perl -e 'alarm shift; exec @ARGV' "$LIMIT" "$GODOT" "${args[@]}" >"$log" 2>&1 </dev/null
  code=$?
  result=ok
  [[ $code == 0 ]] || result="終了コード$code"
  [[ $code != 142 ]] || result=時間切れ
  [[ $code != 134 && $code != 139 ]] || result=Godotが落ちた
  ! grep -qE 'SCRIPT ERROR|Parse Error|Failed to load script' "$log" || result=スクリプトエラー
  printf '%s\t%s\t%s\t%s\n' "$result" "$kind" "$name" "$((SECONDS - from))" >>"$LOGS/result"
  rm -rf "$dir"
  exit 0
fi
cd "$(dirname "$0")/.." || exit 1
export GODOT=${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot} LIMIT=${LIMIT:-100}
jobs=${JOBS:-4}
quick=
[[ ${1:-} != --quick ]] || { quick=1; shift; }
case ${1:-} in -*) sed -n '2,7s/^# \{0,1\}//p' "$0"; exit 1 ;; esac
command -v "$GODOT" >/dev/null || { echo "Godotがありません: $GODOT"; exit 1; }
WORK=$(mktemp -d "${TMPDIR:-/tmp}/novelica_tests.XXXXXXXX")
export WORK LOGS="$WORK/logs"
export USER_DIR="novelica_tests_$$"
# このスクリプトが作ったものだけを消す
clean() { rm -rf "$WORK/base" "$WORK/run" "$HOME/Library/Application Support/$USER_DIR" "${XDG_DATA_HOME:-$HOME/.local/share}/$USER_DIR"; }
trap clean EXIT
mkdir -p "$WORK/run" "$LOGS"
# 開いていたタブや画面の配置で結果が変わらないよう、エディタの状態は写さない。
# スクリプトの説明のキャッシュだけは写す。ないとGodotが裏で作り直し、まれに落ちる
rsync -a --exclude .git --include '/.godot/editor/editor_script_doc_cache.res' --exclude '/.godot/editor/*' --exclude /build --exclude /android --exclude /PreviousText --exclude /.local-archive ./ "$WORK/base/" || exit 1
from=$SECONDS
perl -e 'alarm 300; exec @ARGV' "$GODOT" --headless --path "$WORK/base" --import >"$LOGS/import.log" 2>&1 || { echo "素材を読み込めません: $LOGS/import.log"; exit 1; }
find tests -maxdepth 1 \( -name 'editor_*.gd' -o -name 'test_*.gd' \) ! -name test_export_files.gd | sed 's#.*/##; s#\.gd$##' | sort >"$WORK/names"
if [[ $# -gt 0 ]]; then
  for word in "$@"; do grep -F -- "$word" "$WORK/names"; done | sort -u >"$WORK/chosen"
  mv "$WORK/chosen" "$WORK/names"
  [[ -s "$WORK/names" ]] || { echo "当てはまるテストがありません: $*"; exit 1; }
fi
# 画面があるときだけ確かめる部分を持つテスト
while read -r name; do ! grep -q '"headless"' "tests/$name.gd" || echo "$name"; done <"$WORK/names" >"$WORK/shown"
run() { xargs -P "$1" -n 1 "$0" --one; }
echo "画面なし: $(grep -c . "$WORK/names")本"
sed 's/^/headless:/' "$WORK/names" | run "$jobs"
if [[ -z $quick ]]; then
  echo "画面あり: $(grep -c . "$WORK/shown")本、Androidの描画方式: $(grep -c '^test_' "$WORK/shown")本（窓が開きます。触らずに待ってください）"
  sed 's/^/window:/' "$WORK/shown" | run $(((jobs + 1) / 2))
  grep '^test_' "$WORK/shown" | sed 's/^/android:/' | run $(((jobs + 1) / 2))
  if [[ $# == 0 ]]; then
    echo '書き出し: 1本'
    pack="$WORK/export.pck"
    preset=$(sed -n 's/^name="\(.*\)"$/\1/p' export_presets.cfg | head -1)
    result=ok
    "$GODOT" --headless --path "$WORK/base" --export-pack "$preset" "$pack" >"$LOGS/export-test_export_files.log" 2>&1 &&
      # パックに入らない動画の拡張だけを隣に置いた、別のフォルダで開く
      mkdir -p "$WORK/run/export" && rsync -a --exclude /addons/novelica_block "$WORK/base/addons" "$WORK/run/export/" &&
      (cd "$WORK/run/export" && "$GODOT" --headless --main-pack "$pack" --script "$WORK/base/tests/test_export_files.gd" -- "$WORK/base") >>"$LOGS/export-test_export_files.log" 2>&1 || result=失敗
    printf '%s\texport\ttest_export_files\t0\n' "$result" >>"$LOGS/result"
    rm -f "$pack"
  fi
fi
# 混んでいて時間が切れたものと、Godotそのものが落ちたものだけ、1本ずつ走らせ直す
grep -E '^(時間切れ|Godotが落ちた)' "$LOGS/result" >"$WORK/again"
if [[ -s "$WORK/again" ]]; then
  echo '走らせ直す:'
  sed 's/^/    /' "$WORK/again"
  grep -vE '^(時間切れ|Godotが落ちた)' "$LOGS/result" >"$WORK/rest"; mv "$WORK/rest" "$LOGS/result"
  while IFS=$'\t' read -r _ kind name _; do
    mv "$LOGS/$kind-$name.log" "$LOGS/$kind-$name.first.log"
    echo "$kind:$name"
  done <"$WORK/again" | run 1
fi
echo
bad=$(grep -vc '^ok' "$LOGS/result")
while IFS=$'\t' read -r result kind name time; do
  echo "✗ $name（$kind、${time}秒）: $result"
  grep -E '^(ERROR|USER ERROR|SCRIPT ERROR|   *at: .*tests/)' "$LOGS/$kind-$name.log" | grep -v 'Parameter "t" is null\|leaked\|still in use' | head -6 | sed 's/^/    /'
done < <(grep -v '^ok' "$LOGS/result")
echo "通過 $(grep -c '^ok' "$LOGS/result") / $(grep -c . "$LOGS/result")（$((SECONDS - from))秒）"
[[ -z $quick || ! -s "$WORK/shown" ]] || echo "省いた確認: 画面が要る部分を持つ$(grep -c . "$WORK/shown")本、Androidの描画方式、書き出し。--quick を外すと走ります"
[[ $bad != 0 ]] || { rm -rf "$WORK"; exit 0; }
echo "ログ: $LOGS"
exit 1
