#!/bin/bash
# 卸载隐阅：退出进程，删除 /Applications 里的 App、用户数据与偏好设置
set -euo pipefail

echo "==> 退出隐阅（如果正在运行）"
pkill -f '/Applications/隐阅.app/Contents/MacOS/HiddenReader' 2>/dev/null || true

for target in "/Applications/隐阅.app" "$HOME/Library/Application Support/HiddenReader"; do
    if [ -e "$target" ]; then
        echo "删除: $target"
        rm -rf "$target"
    fi
done

echo "==> 删除偏好设置"
defaults delete com.moyu.hiddenreader 2>/dev/null || true

echo "✔ 已卸载隐阅。"
