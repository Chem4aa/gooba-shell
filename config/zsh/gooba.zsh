# Keep other desktop sessions' prompt themes intact.
[[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} || ${GOOBA_SHELL_THEME:-0} == 1 ]] || return 0
_gooba_prompt_palette() {
    local palette_file="${XDG_CONFIG_HOME:-$HOME/.config}/gooba-shell/cache/theme/zsh-colors.zsh"
    [[ -r $palette_file ]] || return 0
    # zsh reads this small file internally: no external commands per prompt.
    local palette_text="$(<$palette_file)"
    if [[ $palette_text != ${_gooba_palette_text:-} ]]; then
        source "$palette_file" || return
        typeset -g _gooba_palette_text="$palette_text"
    fi
    return 0
}
autoload -Uz add-zsh-hook
add-zsh-hook -d precmd _gooba_prompt_palette
add-zsh-hook precmd _gooba_prompt_palette
_gooba_prompt_palette
