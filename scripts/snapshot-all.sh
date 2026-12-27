#!/bin/bash
#
# 一次渲染 docs/ 下的全部预览图，并把额外的状态检查图写到 /tmp/wattmeter-shots。
#
# 用法：
#   SNAP=.build/bin/wattmeter-snapshot ./scripts/snapshot-all.sh
#   SNAP=.build-panel/bin/wattmeter-snapshot OUT=/tmp/preview ./scripts/snapshot-all.sh
#
set -euo pipefail

cd "$(dirname "$0")/.."

SNAP="${SNAP:-.build/bin/wattmeter-snapshot}"
OUT="${OUT:-docs}"
EXTRA="${EXTRA:-/tmp/wattmeter-shots}"
SCALE="${SCALE:-2}"

if [ ! -x "$SNAP" ]; then
    echo "找不到 snapshot 工具：${SNAP}（先运行 ./scripts/build.sh release）" >&2
    exit 1
fi

mkdir -p "$OUT" "$EXTRA"

shot() {
    local name="$1"; shift
    local out="$1"; shift
    "$SNAP" --out "$out" "$@" >/dev/null
    echo "  $name -> $out"
}

echo "==> docs 预览图（英文为主；zh 版本单独存 *-zh.png）"
shot "panel (en)"              "$OUT/preview-panel.png"              --view dashboard --state charging --lang en --width 400 --scale "$SCALE"
shot "panel battery (en)"      "$OUT/preview-panel-battery.png"      --view dashboard --state battery  --lang en --width 400 --scale "$SCALE"
shot "panel hybrid (en)"       "$OUT/preview-panel-hybrid.png"       --view dashboard --state hybrid   --lang en --width 400 --scale "$SCALE"
shot "panel collapsed (en)"    "$OUT/preview-panel-collapsed.png"    --view dashboard --state charging --lang en --width 400 --scale "$SCALE" --collapsed
shot "panel desktop (en)"      "$OUT/preview-panel-desktop.png"      --view dashboard --state desktop  --lang en --width 400 --scale "$SCALE"
shot "panel internal (en)"     "$OUT/preview-panel-internal.png"     --view dashboard --state internal --lang en --width 400 --scale "$SCALE"
shot "panel internal (zh)"     "$OUT/preview-panel-internal-zh.png"  --view dashboard --state internal --lang zh --width 400 --scale "$SCALE"
shot "main window (en)"        "$OUT/preview-window.png"             --view main --state charging --lang en --width 1020 --scale "$SCALE"
shot "panel (zh)"              "$OUT/preview-panel-zh.png"           --view dashboard --state charging --lang zh --width 400 --scale "$SCALE"
shot "panel battery (zh)"      "$OUT/preview-panel-battery-zh.png"   --view dashboard --state battery  --lang zh --width 400 --scale "$SCALE"
shot "panel hybrid (zh)"       "$OUT/preview-panel-hybrid-zh.png"    --view dashboard --state hybrid   --lang zh --width 400 --scale "$SCALE"
shot "main window (zh)"        "$OUT/preview-window-zh.png"          --view main --state charging --lang zh --width 1020 --scale "$SCALE"
shot "about (en)"              "$OUT/preview-about.png"              --view about --lang en --width 420 --scale "$SCALE"
shot "about (zh)"              "$OUT/preview-about-zh.png"           --view about --lang zh --width 420 --scale "$SCALE"

echo "==> 状态检查图（${EXTRA}）"
for state in charging battery hybrid ac nochip desktop internal; do
    for lang in zh en; do
        shot "dashboard/$state/$lang" "$EXTRA/panel-$state-$lang.png" --view dashboard --state "$state" --lang "$lang" --width 400 --scale 1
    done
    shot "dashboard/$state/collapsed-zh" "$EXTRA/panel-$state-collapsed-zh.png" --view dashboard --state "$state" --lang zh --width 400 --scale 1 --collapsed
    shot "main/$state/zh" "$EXTRA/window-$state-zh.png" --view main --state "$state" --lang zh --width 1020 --scale 1
    shot "main/$state/en" "$EXTRA/window-$state-en.png" --view main --state "$state" --lang en --width 1020 --scale 1
done

echo "完成。docs 预览图：${OUT}/ ；状态检查图：${EXTRA}/"
