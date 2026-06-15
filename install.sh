#!/usr/bin/env bash
# intelligent-ghostty 安装脚本（macOS + zsh）
# 做的事：
#   1) 把 bin/ig 软链到 ~/.local/bin/ig
#   2) 把 shell/integration.zsh、config/agents.conf 拷到 ~/.config/intelligent-ghostty/
#   3) 在 ~/.zshrc 里加一行 source（已存在则跳过）
#   4) 打印 ghostty 键位片段提示
# 不改动 ghostty 配置本身——键位由你手动粘贴，避免动你不想动的文件。

set -euo pipefail

SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONF_DIR="$HOME/.config/intelligent-ghostty"
BIN_DIR="$HOME/.local/bin"
ZSHRC="$HOME/.zshrc"
SOURCE_LINE="source $CONF_DIR/integration.zsh"

echo "==> 安装 intelligent-ghostty"

mkdir -p "$CONF_DIR" "$BIN_DIR"

# 1) ig helper
chmod +x "$SRC_DIR/bin/ig"
ln -sf "$SRC_DIR/bin/ig" "$BIN_DIR/ig"
echo "    ig → $BIN_DIR/ig"

# 2) 集成脚本 + 后端配置（agents.conf 已存在则不覆盖用户改动）
cp "$SRC_DIR/shell/integration.zsh" "$CONF_DIR/integration.zsh"
if [[ -f "$CONF_DIR/agents.conf" ]]; then
  echo "    保留已存在的 agents.conf（未覆盖）"
else
  cp "$SRC_DIR/config/agents.conf" "$CONF_DIR/agents.conf"
fi
echo "    config → $CONF_DIR"

# 3) ~/.zshrc 接入
if grep -qF "$SOURCE_LINE" "$ZSHRC" 2>/dev/null; then
  echo "    .zshrc 已接入（跳过）"
else
  printf '\n# intelligent-ghostty\n%s\n' "$SOURCE_LINE" >> "$ZSHRC"
  echo "    已写入 .zshrc"
fi

# 4) PATH 提示
case ":$PATH:" in
  *":$BIN_DIR:"*) ;;
  *) echo "    ⚠️ $BIN_DIR 不在 PATH，integration.zsh 会自动补上（重开 shell 后生效）" ;;
esac

cat <<EOF

==> 完成。接下来：
    1) 重开一个 ghostty 标签 / 或执行: source ~/.zshrc
    2) 确认后端 CLI 已装（默认 claude）: ig backend
    3) 试试：
         ai "如何在 macOS 上列出占用 8080 端口的进程"
         <故意敲一条会失败的命令>，然后  ig fix
    4) 面板：先用 ghostty 分屏，再在新 pane 里跑  ig panel
    5) 键位：把下面文件内容粘到 ghostty config（可选）
         $SRC_DIR/config/ghostty-keybinds.conf
EOF
