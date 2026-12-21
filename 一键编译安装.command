#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

if bash ./build.sh --install; then
    echo ""
    echo "🎉 StageShield 已安装并在顶部菜单栏启动（原有配置已自动迁移）！你可以关闭此终端窗口了。"
else
    echo ""
    echo "❌ 编译未通过，请查看上方具体报错信息。"
    exit 1
fi
