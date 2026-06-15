# intelligent-ghostty — zsh integration
# 在 ghostty 自带 shell integration 之上再叠一层：
#   - 捕获 上一条命令 / 退出码 / cwd（通过环境变量传给 ig helper）
#   - 命令失败时打印一条轻量行内提示
#
# 安装：在 ~/.zshrc 末尾加一行
#   source ~/.config/intelligent-ghostty/integration.zsh
#
# 关闭行内提示：export IG_HINTS=0
# 改唤起词：    export IG_ASK_WORD=ai   （默认提供 `ai`，并尝试提供 `?`）

# 只在交互式 shell 启用
[[ -o interactive ]] || return

autoload -Uz add-zsh-hook
zmodload zsh/datetime 2>/dev/null

# 找不到 ig 就把默认安装目录补进 PATH
command -v ig >/dev/null 2>&1 || export PATH="$HOME/.local/bin:$PATH"

# --- preexec：命令即将执行 ---------------------------------------------------
# 关键：在覆盖 IG_LAST_* 之前先快照成 IG_PREV_*。
# 因为 `ig fix` / `ai ...` 这条命令本身也会触发 preexec，会把 IG_LAST_CMD
# 覆盖成 "ig fix"。helper 真正要诊断的是「上上条」命令，即 IG_PREV_*。
_ig_preexec() {
  export IG_PREV_CMD="${IG_LAST_CMD-}"
  export IG_PREV_EXIT="${IG_LAST_EXIT-}"
  export IG_PREV_CWD="${IG_LAST_CWD-$PWD}"
  export IG_LAST_CMD="$1"
  export IG_CMD_START="${EPOCHSECONDS:-0}"
}
add-zsh-hook preexec _ig_preexec

# --- precmd：上一条命令已结束，提示符即将重绘 --------------------------------
_ig_precmd() {
  local ec=$?                       # 必须是函数第一行，捕获真实退出码
  export IG_LAST_EXIT=$ec
  export IG_LAST_CWD="$PWD"

  [[ -n "${IG_LAST_CMD-}" ]] || return   # 只按了回车 → 不提示

  if [[ "${IG_HINTS:-1}" != "0" && $ec -ne 0 ]]; then
    case $ec in
      130|131) ;;                   # 用户主动中断（Ctrl-C / Ctrl-\）不打扰
      *)
        local word="${IG_ASK_WORD:-ai}"
        local key="${IG_FIX_KEY:-^G}"
        print -P -- "%F{8}  ✗ exit ${ec} · %F{4}${key/\^/⌃}%f%F{8} 一键修复 · %F{4}${word}%f%F{8} 提问 · %F{4}ig fix%f%F{8} 详解%f"
        ;;
    esac
  fi
}
add-zsh-hook precmd _ig_precmd

# --- 唤起入口 ---------------------------------------------------------------
# `ai 你的问题`  → 带终端上下文向 agent 提问
ig_ask_word="${IG_ASK_WORD:-ai}"
functions[$ig_ask_word]='ig ask "$@"'

# 同时尝试提供 `?` 入口（对齐 intelligent-terminal）。`?` 作为命令名在 zsh 下
# 偶有解析歧义，失败也不影响 `ai`。
functions['?']='ig ask "$@"' 2>/dev/null

unset ig_ask_word

# --- 一键修复 ---------------------------------------------------------------
# `igfix`：拿到修复命令 → 确认 → 执行（y 直接跑 / 其它键放到命令行让你改再跑）。
# 注意：执行 AI 生成的命令前一定会让你看到并确认，绝不静默运行。
igfix() {
  emulate -L zsh
  local cmd
  print -P -- "%F{8}正在生成修复命令…%f"
  # 显式把「失败的那条」作为目标，避免拿成上上条
  cmd="$(IG_TARGET_CMD="${IG_LAST_CMD-}" IG_TARGET_EXIT="${IG_LAST_EXIT-}" \
         IG_TARGET_CWD="$PWD" ig fixcmd)"
  if [[ -z "$cmd" ]]; then
    print -u2 -- "igfix: 没拿到修复命令"
    return 1
  fi
  print -P -- "%F{4}建议:%f $cmd"
  if read -q "?直接执行? [y/N] "; then
    print ""
    eval "$cmd"
  else
    print ""
    print -z -- "$cmd"        # 放到命令行，你改完再回车
  fi
}

# Ctrl-G widget：命令失败后直接按一下，把修复命令填进命令行，回车即跑。
# 改键：export IG_FIX_KEY='^F'   关闭：export IG_FIX_KEY=''
_ig_fix_widget() {
  zle -M "intelligent-ghostty: 正在生成修复命令…"
  local cmd
  cmd="$(IG_TARGET_CMD="${IG_LAST_CMD-}" IG_TARGET_EXIT="${IG_LAST_EXIT-}" \
         IG_TARGET_CWD="$PWD" ig fixcmd 2>/dev/null)"
  zle -M ""
  if [[ -n "$cmd" ]]; then
    BUFFER="$cmd"
    CURSOR=${#BUFFER}
  else
    zle -M "intelligent-ghostty: 没拿到修复命令"
  fi
}
if [[ -n "${IG_FIX_KEY:-^G}" ]]; then
  zle -N _ig_fix_widget
  bindkey "${IG_FIX_KEY:-^G}" _ig_fix_widget
fi
