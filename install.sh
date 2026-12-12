#!/usr/bin/env bash
# Instalador do tema GRUB Nocturne (3440x1440, PT-BR)
# Copyright (c) 2026 Renato da Silva — licença MIT
set -euo pipefail

THEME_NAME="nocturne"
SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/theme"
GRUB_DEFAULT_FILE="${GRUB_DEFAULT_FILE:-/etc/default/grub}"
# Diretórios onde o tema pode estar instalado (THEMES_DIR sobrescreve, p/ testes)
THEMES_DIR="${THEMES_DIR:-}"
SEARCH_DIRS=(${THEMES_DIR:+"$THEMES_DIR"} /usr/share/grub/themes /usr/share/grub2/themes /boot/grub/themes /boot/grub2/themes)
STATE_FILE_NAME=".install-state"
GRUB_D_DIR="${GRUB_D_DIR:-/etc/grub.d}"
SUBMENU_ICON=1
SUBMENU_MARK="nocturne: --class submenu"

GFXMODE="3440x1440,auto"
TARGET_BASE=""
SHOW_MENU=0
TIMEOUT=""
ACTION="install"
DRY_RUN=0

c_ok=$'\e[32m'; c_warn=$'\e[33m'; c_err=$'\e[31m'; c_off=$'\e[0m'
info() { printf '%s==>%s %s\n' "$c_ok" "$c_off" "$*"; }
warn() { printf '%s[aviso]%s %s\n' "$c_warn" "$c_off" "$*" >&2; }
die()  { printf '%s[erro]%s %s\n' "$c_err" "$c_off" "$*" >&2; exit 1; }

usage() {
  cat <<EOF
Uso: sudo ./install.sh [OPÇÕES]

  -r, --resolution WxH   Resolução do GRUB (GRUB_GFXMODE). Padrão: 3440x1440
  -b, --boot             Instala em /boot/grub/themes (útil com /usr criptografado)
  -m, --show-menu        Define GRUB_TIMEOUT_STYLE=menu (sem isso o menu pode ficar oculto)
  -t, --timeout SEG      Define GRUB_TIMEOUT
  -S, --no-submenu-icon  Não altera os scripts do GRUB para dar ícone às "Opções avançadas"
  -u, --uninstall        Remove o tema e restaura a configuração anterior
  -n, --dry-run          Mostra o que seria feito, sem alterar nada
  -h, --help             Mostra esta ajuda
EOF
}

ORIG_ARGS=("$@")
while [[ $# -gt 0 ]]; do
  case "$1" in
    -r|--resolution) [[ $# -ge 2 ]] || die "$1 precisa de um valor"
                     [[ "$2" =~ ^[0-9]+x[0-9]+$ ]] || die "Resolução inválida: $2 (use LARGURAxALTURA)"
                     GFXMODE="$2,auto"; shift ;;
    -b|--boot)       TARGET_BASE="boot" ;;
    -m|--show-menu)  SHOW_MENU=1 ;;
    -t|--timeout)    [[ $# -ge 2 && "$2" =~ ^-?[0-9]+$ ]] || die "$1 precisa de um número"
                     TIMEOUT="$2"; shift ;;
    -S|--no-submenu-icon) SUBMENU_ICON=0 ;;
    -u|--uninstall)  ACTION="uninstall" ;;
    -n|--dry-run)    DRY_RUN=1 ;;
    -h|--help)       usage; exit 0 ;;
    *)               usage; die "Opção desconhecida: $1" ;;
  esac
  shift
done

run() {
  if (( DRY_RUN )); then printf '  [dry-run] %s\n' "$*"; else "$@"; fi
}

# --- Detecção do ambiente --------------------------------------------------

detect_grub_dir() {
  for d in /boot/grub /boot/grub2; do
    [[ -d "$d" ]] && { echo "$d"; return; }
  done
  die "Não encontrei /boot/grub nem /boot/grub2."
}

detect_themes_dir() {
  if [[ -n "$THEMES_DIR" ]]; then
    echo "$THEMES_DIR"
  elif [[ "$TARGET_BASE" == "boot" ]]; then
    echo "$(detect_grub_dir)/themes"
  elif [[ -d /usr/share/grub ]]; then
    echo "/usr/share/grub/themes"
  elif [[ -d /usr/share/grub2 ]]; then
    echo "/usr/share/grub2/themes"
  else
    echo "$(detect_grub_dir)/themes"
  fi
}

regenerate_grub() {
  if [[ -n "${NO_GRUB_UPDATE:-}" ]]; then
    info "NO_GRUB_UPDATE definido: pulando a geração do grub.cfg"
    return
  fi
  local grub_dir
  grub_dir="$(detect_grub_dir)"
  if command -v update-grub >/dev/null 2>&1; then
    run update-grub
  elif command -v grub-mkconfig >/dev/null 2>&1; then
    run grub-mkconfig -o "$grub_dir/grub.cfg"
  elif command -v grub2-mkconfig >/dev/null 2>&1; then
    run grub2-mkconfig -o "$grub_dir/grub.cfg"
  else
    die "Não encontrei update-grub, grub-mkconfig nem grub2-mkconfig."
  fi
}

# Lê o valor atual de uma variável em /etc/default/grub (vazio se não existir)
get_var() {
  sed -nE "s/^[[:space:]]*$1=(.*)$/\1/p" "$GRUB_DEFAULT_FILE" | tail -n1
}

# Define VAR=valor, substituindo (inclusive se comentada) ou acrescentando
set_var() {
  local key="$1" value="$2"
  if (( DRY_RUN )); then printf '  [dry-run] %s=%s\n' "$key" "$value"; return; fi
  if grep -qE "^[[:space:]]*#?[[:space:]]*${key}=" "$GRUB_DEFAULT_FILE"; then
    # troca só a última ocorrência (é a que vale)
    local line
    line="$(grep -nE "^[[:space:]]*#?[[:space:]]*${key}=" "$GRUB_DEFAULT_FILE" | tail -n1 | cut -d: -f1)"
    sed -i "${line}s|.*|${key}=${value}|" "$GRUB_DEFAULT_FILE"
  else
    printf '%s=%s\n' "$key" "$value" >> "$GRUB_DEFAULT_FILE"
  fi
}

unset_var() {
  local key="$1"
  if (( DRY_RUN )); then printf '  [dry-run] remover %s\n' "$key"; return; fi
  sed -i -E "/^[[:space:]]*${key}=/d" "$GRUB_DEFAULT_FILE"
}

# --- Ícone do submenu "Opções avançadas" -----------------------------------
# O GRUB escolhe o ícone pelas classes (--class) da entrada, e o Ubuntu gera o
# submenu sem nenhuma. Damos a ele a classe "submenu" (icons/submenu.png):
#  - nos scripts geradores (10_linux, 30_os-prober e as cópias do grub-customizer);
#  - na saída do proxy do grub-customizer, que reescreve o submenu sem classes.

SUBMENU_SCRIPTS=(10_linux 30_os-prober proxifiedScripts/linux proxifiedScripts/os-prober)
PROXY_REL="bin/grubcfg_proxy"

add_submenu_class() {
  local f
  for f in "${SUBMENU_SCRIPTS[@]}"; do
    f="$GRUB_D_DIR/$f"
    [[ -f "$f" ]] && grep -qE '^[[:space:]]*echo "submenu ' "$f" || continue
    grep -qE '^[[:space:]]*echo "submenu .*--class submenu' "$f" && continue
    info "Adicionando --class submenu em $f"
    (( DRY_RUN )) || sed -i -E '/^[[:space:]]*echo "submenu /s/ (\\\$menuentry_id_option)/ --class submenu \1/' "$f"
  done

  local proxy="$GRUB_D_DIR/$PROXY_REL"
  [[ -f "$proxy" ]] || return 0
  grep -q "$SUBMENU_MARK" "$proxy" && return 0
  info "grub-customizer detectado: ajustando $proxy"
  (( DRY_RUN )) && return 0
  # Se o grub-customizer recriou o proxy, a cópia nova é a original
  mv -f "$proxy" "$proxy.nocturne-orig"
  cat > "$proxy" <<'SH'
#!/bin/sh
# nocturne: --class submenu (ícone das "Opções avançadas"); original em grubcfg_proxy.nocturne-orig
"$0.nocturne-orig" "$@" | sed -E "s/^([[:space:]]*submenu[[:space:]]+(\"[^\"]*\"|'[^']*'))[[:space:]]*\{/\1 --class submenu {/"
SH
  chmod 755 "$proxy"
}

remove_submenu_class() {
  local f
  for f in "${SUBMENU_SCRIPTS[@]}"; do
    f="$GRUB_D_DIR/$f"
    [[ -f "$f" ]] && grep -qE '^[[:space:]]*echo "submenu .*--class submenu' "$f" || continue
    info "Removendo --class submenu de $f"
    (( DRY_RUN )) || sed -i -E '/^[[:space:]]*echo "submenu /s/ --class submenu / /' "$f"
  done
  local proxy="$GRUB_D_DIR/$PROXY_REL"
  if [[ -f "$proxy.nocturne-orig" ]]; then
    info "Restaurando $proxy"
    if grep -q "$SUBMENU_MARK" "$proxy" 2>/dev/null; then
      run mv -f "$proxy.nocturne-orig" "$proxy"
    else
      run rm -f "$proxy.nocturne-orig"   # o grub-customizer já recriou o proxy
    fi
  fi
}

# --- Ações -----------------------------------------------------------------

install_theme() {
  [[ -f "$SRC_DIR/theme.txt" ]] || die "Arquivos do tema não encontrados em $SRC_DIR"

  local themes_dir dest backup
  themes_dir="$(detect_themes_dir)"
  dest="$themes_dir/$THEME_NAME"
  backup="$GRUB_DEFAULT_FILE.bak-$THEME_NAME-$(date +%Y%m%d-%H%M%S)"

  # Estado de uma instalação anterior (guardado antes de apagar a cópia antiga),
  # para que o --uninstall restaure sempre a configuração de ANTES do tema
  local prev_state=""
  for d in "${SEARCH_DIRS[@]}"; do
    if [[ -f "$d/$THEME_NAME/$STATE_FILE_NAME" ]]; then
      prev_state="$(cat "$d/$THEME_NAME/$STATE_FILE_NAME")"
    fi
  done

  info "Instalando tema em $dest"
  run mkdir -p "$themes_dir"
  if [[ -d "$dest" ]]; then run rm -rf "$dest"; fi
  run cp -r "$SRC_DIR" "$dest"

  info "Backup de $GRUB_DEFAULT_FILE em $backup"
  run cp -a "$GRUB_DEFAULT_FILE" "$backup"

  if (( ! DRY_RUN )); then
    local state="$dest/$STATE_FILE_NAME"
    if [[ -n "$prev_state" ]]; then
      printf '%s\n' "$prev_state" > "$state"
    elif ! grep -q "$THEME_NAME" <<<"$(get_var GRUB_THEME)"; then
      {
        printf 'PREV_GRUB_THEME=%q\n'         "$(get_var GRUB_THEME)"
        printf 'PREV_GRUB_GFXMODE=%q\n'       "$(get_var GRUB_GFXMODE)"
        printf 'PREV_GRUB_TIMEOUT_STYLE=%q\n' "$(get_var GRUB_TIMEOUT_STYLE)"
        printf 'PREV_GRUB_TIMEOUT=%q\n'       "$(get_var GRUB_TIMEOUT)"
        printf 'BACKUP_FILE=%q\n'             "$backup"
      } > "$state"
    fi
  fi

  info "Aplicando configuração"
  set_var GRUB_THEME "\"$dest/theme.txt\""
  set_var GRUB_GFXMODE "$GFXMODE"
  (( SHOW_MENU )) && set_var GRUB_TIMEOUT_STYLE '"menu"'
  [[ -n "$TIMEOUT" ]] && set_var GRUB_TIMEOUT "\"$TIMEOUT\""

  # Comentar GRUB_TERMINAL=console, que desativa o modo gráfico
  if grep -qE '^[[:space:]]*GRUB_TERMINAL=console' "$GRUB_DEFAULT_FILE"; then
    warn "GRUB_TERMINAL=console desativa temas; comentando a linha."
    (( DRY_RUN )) || sed -i -E 's/^([[:space:]]*GRUB_TERMINAL=console)/#\1/' "$GRUB_DEFAULT_FILE"
  fi

  if (( ! SHOW_MENU )) && [[ "$(get_var GRUB_TIMEOUT_STYLE)" == *hidden* ]]; then
    warn "GRUB_TIMEOUT_STYLE está como 'hidden': o menu só aparece se você segurar Shift/Esc no boot."
    warn "Rode de novo com --show-menu para exibi-lo sempre."
  fi

  if (( SUBMENU_ICON )); then add_submenu_class; else remove_submenu_class; fi

  info "Gerando grub.cfg"
  regenerate_grub
  if (( DRY_RUN )); then
    warn "Modo --dry-run: NADA foi alterado. Rode sem --dry-run (com sudo) para instalar."
  else
    info "Pronto! Reinicie para ver o tema."
  fi
}

uninstall_theme() {
  local dest="" state
  for d in "${SEARCH_DIRS[@]}"; do
    if [[ -d "$d/$THEME_NAME" ]]; then dest="$d/$THEME_NAME"; fi
  done
  [[ -n "$dest" ]] || die "Tema $THEME_NAME não está instalado."
  state="$dest/$STATE_FILE_NAME"

  run cp -a "$GRUB_DEFAULT_FILE" "$GRUB_DEFAULT_FILE.bak-$THEME_NAME-uninstall-$(date +%Y%m%d-%H%M%S)"

  if [[ -f "$state" ]]; then
    # shellcheck disable=SC1090
    source "$state"
    info "Restaurando valores anteriores"
    if [[ -n "${PREV_GRUB_THEME:-}" ]]; then set_var GRUB_THEME "$PREV_GRUB_THEME"; else unset_var GRUB_THEME; fi
    if [[ -n "${PREV_GRUB_GFXMODE:-}" ]]; then set_var GRUB_GFXMODE "$PREV_GRUB_GFXMODE"; else unset_var GRUB_GFXMODE; fi
    [[ -n "${PREV_GRUB_TIMEOUT_STYLE:-}" ]] && set_var GRUB_TIMEOUT_STYLE "$PREV_GRUB_TIMEOUT_STYLE"
    [[ -n "${PREV_GRUB_TIMEOUT:-}" ]] && set_var GRUB_TIMEOUT "$PREV_GRUB_TIMEOUT"
  else
    warn "Estado da instalação não encontrado; removendo só GRUB_THEME."
    unset_var GRUB_THEME
  fi

  remove_submenu_class

  info "Removendo $dest"
  # Remove todas as cópias (pode haver em /usr/share e /boot)
  for d in "${SEARCH_DIRS[@]}"; do
    if [[ -d "$d/$THEME_NAME" ]]; then run rm -rf "$d/$THEME_NAME"; fi
  done

  regenerate_grub
  if (( DRY_RUN )); then
    warn "Modo --dry-run: NADA foi alterado."
  else
    info "Tema removido."
  fi
}

# --- Main ------------------------------------------------------------------

if (( ! DRY_RUN )) && [[ $EUID -ne 0 && ! -w "$GRUB_DEFAULT_FILE" ]]; then
  die "Rode como root: sudo $0 ${ORIG_ARGS[*]}"
fi
[[ -f "$GRUB_DEFAULT_FILE" ]] || die "$GRUB_DEFAULT_FILE não existe."

case "$ACTION" in
  install)   install_theme ;;
  uninstall) uninstall_theme ;;
esac
