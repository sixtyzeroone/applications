#!/usr/bin/env bash
# =============================================================
# LeakOS Tool Installer - Full Version (7-Column Support)
# =============================================================

set -euo pipefail

# Konfigurasi Folder
INSTALL_DIR="${HOME}/tools"
DESKTOP_DIR="${HOME}/.local/share/applications/leakos"
GO_BIN_PATH="$(go env GOPATH 2>/dev/null || echo "$HOME/go/bin")/bin"
CONFIG_FILE="$(dirname "$0")/tools.conf"

# Pastikan folder ada [cite: 1]
mkdir -p "$INSTALL_DIR"
mkdir -p "$DESKTOP_DIR"

RED='\033[0;31m' GREEN='\033[0;32m' YELLOW='\033[1;33m' BLUE='\033[0;34m' NC='\033[0m'

# ────────────────────────────────────────────────
# Load Konfigurasi Tools (7 Kolom) [cite: 2, 5]
# ────────────────────────────────────────────────
declare -A TOOL_REPO TOOL_TYPE TOOL_EXTRA TOOL_DESC TOOL_CAT TOOL_TERMINAL
declare -A TOOLS_BY_CATEGORY

load_tools_config() {
    local config_file="$1"
    
    if [[ ! -f "$config_file" ]]; then
        echo -e "${RED}[ERROR] File konfigurasi $config_file tidak ditemukan!${NC}"
        exit 1
    fi
    
    echo -e "${GREEN}[+] Loading tools from $config_file...${NC}"
    
    # Membaca: name, tipe, repo, extra, desc, cat, terminal [cite: 2, 5]
    while IFS=: read -r name tipe repo extra desc cat terminal; do
        [[ -z "$name" || "$name" =~ ^#.*$ ]] && continue
        
        name=$(echo "$name" | xargs)
        tipe=$(echo "$tipe" | xargs)
        repo=$(echo "$repo" | xargs)
        extra=$(echo "$extra" | xargs)
        desc=$(echo "$desc" | xargs)
        cat=$(echo "$cat" | xargs)
        terminal=$(echo "$terminal" | xargs)
        
        TOOL_REPO["$name"]="$repo"
        TOOL_TYPE["$name"]="$tipe"
        TOOL_EXTRA["$name"]="$extra"
        TOOL_DESC["$name"]="$desc"
        TOOL_CAT["$name"]="$cat"
        TOOL_TERMINAL["$name"]="${terminal:-true}" # Default true jika kolom terminal kosong [cite: 5]
        
        if [[ -n "$cat" ]]; then
            TOOLS_BY_CATEGORY["$cat"]+="$name "
        fi
    done < "$config_file"
}

# ────────────────────────────────────────────────
# Mapping Kategori & Submenu [cite: 6, 11]
# ────────────────────────────────────────────────
declare -A CATEGORY_TO_NUMBER
CATEGORY_TO_NUMBER=(
    ["intelligent"]="1" ["vuln"]="2" ["web"]="3" ["database"]="4" ["password"]="5"
    ["drone"]="6" ["privesc"]="7" ["mitm"]="8" ["dos"]="9" ["social"]="10"
    ["crypto"]="11" ["lateral"]="12" ["maintain"]="13" ["mobile"]="14" ["c2"]="15"
    ["ad"]="16" ["evasion"]="17" ["payload"]="18" ["network"]="19" ["wordlist"]="20"
)

declare -A SUBMENUS
SUBMENUS=(
    ["1"]="Intelligent Gathering" ["2"]="Vulnerability Analysis" ["3"]="Web Applications"
    ["4"]="Database Attacks" ["5"]="Password Attack" ["6"]="Drone Exploitation"
    ["7"]="Privilege Escalation" ["8"]="Man in The Middle" ["9"]="Stress Testing & DoS"
    ["10"]="Social Engineering" ["11"]="Cryptography" ["12"]="Lateral Movement"
    ["13"]="Maintaining Access" ["14"]="Mobile Security" ["15"]="C2 Framework"
    ["16"]="Active Directory" ["17"]="Evasion & Obfuscation" ["18"]="Payloads & Shells"
    ["19"]="Network Analysis" ["20"]="Wordlists & Payloads"
)

# ────────────────────────────────────────────────
# UI Helpers [cite: 7, 10]
# ────────────────────────────────────────────────
print_center() {
    local text="$1"
    local width=$(tput cols)
    local len=${#text}
    local padding=$(( (width - len) / 2 ))
    [[ $padding -lt 0 ]] && padding=0
    printf "%${padding}s%s\n" "" "$text"
}

show_banner() {
    clear
    local width=$(tput cols)
    echo -e "${BLUE}"
    printf '%.0s─' $(seq 1 "$width"); echo ""
    print_center "  _                _     T   ____   ____  "
    print_center " | |    ___   __ _| | __/ \ / ___| / ___| "
    print_center " | |   / _ \ / _\` | |/ / _ \ \___ \ \___ \ "
    print_center " | |__|  __/| (_| |   < (_) | ___) | ___) |"
    print_center " |_____\___| \__,_|_|\_\___/ |____/ |____/ "
    print_center "       [ LEAKOS - TOOL INSTALLER ]          "
    printf '%.0s─' $(seq 1 "$width"); echo ""
    echo -e "${NC}"
}

log()  { echo -e "${GREEN}[+] $1${NC}"; }
warn() { echo -e "${YELLOW}[!] $1${NC}"; }

something_installed=false

# ────────────────────────────────────────────────
# Fungsi Install Tool [cite: 12, 47]
# ────────────────────────────────────────────────
install_tool() {
    local name="$1"
    local repo="${TOOL_REPO[$name]:-}"
    local tipe="${TOOL_TYPE[$name]:-}"
    local extra="${TOOL_EXTRA[$name]:-}"
    local desc="${TOOL_DESC[$name]:-}"
    local cat="${TOOL_CAT[$name]:-}"
    local term="${TOOL_TERMINAL[$name]:-true}"
    local exec_cmd=""
    local install_success=false

    [[ -z "$name" || -z "$repo" ]] && { warn "Data tool $name tidak lengkap"; return 1; }

    log "Memproses $name (Tipe: $tipe, Terminal: $term)"
    cd "$INSTALL_DIR" || return 1

    case "$tipe" in
        go)
            if go install "github.com/$repo@latest" 2>/dev/null; then
                local bin_name=$(basename "$repo")
                ln -sf "$GO_BIN_PATH/$bin_name" "$INSTALL_DIR/$bin_name"
                exec_cmd="$INSTALL_DIR/$bin_name"
                install_success=true
            fi
            ;;
        git-python)
            [[ ! -d "$name" ]] && git clone "https://github.com/$repo" "$name" 2>/dev/null
            cd "$name"
            [[ -f requirements.txt ]] && pip3 install --user -r requirements.txt 2>/dev/null || true
            local py_file=$(ls *.py 2>/dev/null | grep -v setup.py | head -n 1)
            [[ -n "$py_file" ]] && ln -sf "$PWD/$py_file" "$INSTALL_DIR/$name.py"
            exec_cmd="$INSTALL_DIR/$name.py"
            install_success=true
            ;;
        git)
            [[ ! -d "$name" ]] && git clone "https://github.com/$repo" "$name" 2>/dev/null
            cd "$name"
            [[ -n "$extra" ]] && eval "$extra" 2>/dev/null || true
            exec_cmd="$INSTALL_DIR/$name"
            install_success=true
            ;;
        apt)
            if sudo apt update -y >/dev/null 2>&1 && sudo apt install -y "$name" >/dev/null 2>&1; then
                exec_cmd=$(which "$name" 2>/dev/null || echo "")
                [[ -n "$exec_cmd" ]] && install_success=true
            fi
            ;;
     
    esac

    # Shortcut Desktop Logic [cite: 46, 47]
    local cat_menu="LEAKOS-${cat:-General};"
    local exec_line=""
    local icon_line=""

    if [[ "$term" == "false" ]]; then
        exec_line="Exec=$exec_cmd"
        icon_line="Icon=application-x-executable"
    else
        exec_line="Exec=bash -c '$exec_cmd; exec bash'"
        icon_line="Icon=utilities-terminal"
    fi

    cat > "$DESKTOP_DIR/${name}.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=$name
Comment=$desc
$exec_line
$icon_line
Terminal=$term
Categories=$cat_menu
EOF

    chmod +x "$DESKTOP_DIR/${name}.desktop"
    something_installed=true
    log "✓ Shortcut $name dibuat (Terminal=$term)"
}

# ────────────────────────────────────────────────
# Menu Logic [cite: 48, 65]
# ────────────────────────────────────────────────
show_submenu_tools() {
    local num="$1"
    local category=""
    for cat in "${!CATEGORY_TO_NUMBER[@]}"; do
        [[ "${CATEGORY_TO_NUMBER[$cat]}" == "$num" ]] && category="$cat" && break
    done
    
    while true; do
        show_banner
        print_center "CATEGORY: ${SUBMENUS[$num]}"
        echo ""
        local tools=(${TOOLS_BY_CATEGORY[$category]:-})
        [[ ${#tools[@]} -eq 0 ]] && echo "  Kosong" && sleep 1 && break
        
        local i=1
        for tool in "${tools[@]}"; do
            echo "  $i) $tool - ${TOOL_DESC[$tool]:-}"
            ((i++))
        done
        echo "  a) Install SEMUA"
        echo "  0) Kembali"
        echo ""
        read -p "  Pilih: " choice
        [[ "$choice" == "0" ]] && break
        if [[ "$choice" == "a" ]]; then
            for t in "${tools[@]}"; do install_tool "$t"; done
        elif [[ "$choice" =~ ^[0-9]+$ ]] && [ "$choice" -le "${#tools[@]}" ]; then
            install_tool "${tools[$((choice-1))]}"
        fi
    done
}

show_main_menu() {
    show_banner
    print_center "MAIN MENU"
    echo ""
    local keys=($(for k in "${!SUBMENUS[@]}"; do echo "$k"; done | sort -n))
    local total=${#keys[@]}
    local rows=$(( (total + 1) / 2 ))
    
    for (( i=0; i<rows; i++ )); do
        local k1="${keys[$i]}"
        local k2="${keys[$((i + rows))]:-}"
        printf "  %2s) %-25s" "$k1" "${SUBMENUS[$k1]}"
        [[ -n "$k2" ]] && printf "  %2s) %-25s" "$k2" "${SUBMENUS[$k2]}"
        echo ""
    done
    echo -e "\n  0) Keluar\n"
}

# ────────────────────────────────────────────────
# Main Program [cite: 66, 70]
# ────────────────────────────────────────────────
load_tools_config "$CONFIG_FILE"

while true; do
    show_main_menu
    read -p "  Masukkan pilihan: " sub_choice
    [[ "$sub_choice" == "0" ]] && break
    [[ -n "${SUBMENUS[$sub_choice]:-}" ]] && show_submenu_tools "$sub_choice"
done

if $something_installed; then
    update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
    log "✨ Selesai! Cek menu LeakOS."
fi
