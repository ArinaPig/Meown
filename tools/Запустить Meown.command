#!/bin/bash
set -eu

project=$(cd "$(dirname "$0")/.." && pwd)
emulator="$HOME/Downloads/standalone-emulator-5.2.1.200-macos-arm"
device=emulator-5.2.1.200
build="$project/build/local-aurora"
guest=defaultuser@127.0.0.1
options=(-o BatchMode=yes -o ConnectTimeout=3 -o StrictHostKeyChecking=accept-new
    -o "UserKnownHostsFile=$build/known_hosts" -i "$emulator/ssh/id_rsa")
remote() { ssh "${options[@]}" -p 2223 "$guest" "$@"; }

if [[ ! -x "$emulator/bin/adt" || ! -s "$build/build/game.pck" || ! -s "$build/build/godot-template" ]]; then
    echo "Проверь папку эмулятора в Загрузках и файлы сборки Meown в build/local-aurora/build."
    exit 1
fi

if ! remote true 2>/dev/null; then
    pidfile="$emulator/emulators/5.2.1.200/DefaultEmulator/.pidfile"
    if [[ -s "$pidfile" ]] && ! ps -p "$(cat "$pidfile")" >/dev/null; then
        mv "$pidfile" "$pidfile.stale.$(date +%s)"
    fi
    if [[ ! -s "$pidfile" ]]; then
        echo "Запускаю Аврору…"
        "$emulator/bin/adt" emulator start -d "$device"
    fi
    echo "Жду загрузки Авроры…"
    for ((i=0; i<60; i++)); do
        if remote true 2>/dev/null; then break; fi
        sleep 2
    done
    remote true || { echo "Эмулятор не ответил по SSH."; exit 1; }
fi

echo "Подготавливаю игру…"
remote 'mkdir -p ~/.local/share/meown-launcher'
for file in godot-template game.pck; do
    local_hash=$(shasum -a 256 "$build/build/$file" | cut -d ' ' -f1)
    remote_hash=$(remote "cd ~/.local/share/meown-launcher && if test -s $file; then sha256sum $file; fi")
    if [[ "${remote_hash%% *}" != "$local_hash" ]]; then
        scp -O -q "${options[@]}" -P 2223 "$build/build/$file" "$guest:.local/share/meown-launcher/$file.new"
        remote "cd ~/.local/share/meown-launcher && mv $file.new $file"
    fi
done

remote 'set -e
dir="$HOME/.local/share/meown-launcher"
chmod +x "$dir/godot-template"
if systemctl --user is-active --quiet meown-review-game.service; then
    systemctl --user stop meown-review-game.service
fi
systemd-run --user --collect --unit=meown-review-game "$dir/godot-template" --main-pack "$dir/game.pck"
sleep 2
systemctl --user is-active meown-review-game.service'
echo "Meown запущен. Переключись в окно Авроры."
