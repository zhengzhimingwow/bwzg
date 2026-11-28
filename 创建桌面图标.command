#!/bin/bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_NAME="保卫主公·长坂坡"
APP_DIR="$HOME/Desktop/${APP_NAME}.app"
ICON_PNG="$PROJECT_DIR/icon.png"

# 1. 自动查找本机 Godot 4 可执行文件
find_godot() {
    local candidates=(
        "/Applications/Godot.app/Contents/MacOS/Godot"
        "$HOME/Applications/Godot.app/Contents/MacOS/Godot"
        "/opt/homebrew/bin/godot"
        "/usr/local/bin/godot"
    )
    for c in "${candidates[@]}"; do
        if [[ -x "$c" ]]; then
            echo "$c"
            return 0
        fi
    done

    # 搜索 /Applications 和 ~/Applications 下带版本号的 Godot*.app（如 Godot_v4.7.2.app）
    local found_app=""
    for dir in "/Applications" "$HOME/Applications"; do
        if [[ -d "$dir" ]]; then
            found_app=$(find "$dir" -maxdepth 2 -iname "Godot*.app" 2>/dev/null | sort -r | head -n 1 || true)
            if [[ -n "$found_app" && -x "$found_app/Contents/MacOS/Godot" ]]; then
                echo "$found_app/Contents/MacOS/Godot"
                return 0
            fi
        fi
    done

    # 检查 PATH 中的 godot / godot4
    for cmd in godot godot4; do
        if command -v "$cmd" >/dev/null 2>&1; then
            command -v "$cmd"
            return 0
        fi
    done

    return 1
}

GODOT_BIN=""
if ! GODOT_BIN="$(find_godot)"; then
    echo "未在常见位置找到 Godot，请在弹窗中选择你的 Godot.app ..."
    CHOSEN_APP="$(osascript -e 'try
        POSIX path of (choose file with prompt "请选择本机安装的 Godot.app：" of type {"com.apple.application-bundle"} default location (POSIX file "/Applications"))
    on error
        return ""
    end try' 2>/dev/null || true)"
    CHOSEN_APP="${CHOSEN_APP%/}"
    if [[ -n "$CHOSEN_APP" && -x "$CHOSEN_APP/Contents/MacOS/Godot" ]]; then
        GODOT_BIN="$CHOSEN_APP/Contents/MacOS/Godot"
    else
        osascript -e 'display alert "未找到 Godot" message "请先安装 Godot 4.2+（放入「应用程序」文件夹），然后重新双击本脚本。"' >/dev/null 2>&1 || true
        exit 1
    fi
fi

echo "已定位 Godot: $GODOT_BIN"
echo "项目路径: $PROJECT_DIR"

# 2. 创建桌面 .app 包结构
rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"

# 3. 写入启动脚本（双击直接拉起游戏，不留终端黑框）
cat > "$APP_DIR/Contents/MacOS/launch" <<EOF
#!/bin/bash
exec "$GODOT_BIN" --path "$PROJECT_DIR"
EOF
chmod +x "$APP_DIR/Contents/MacOS/launch"

# 4. 利用 macOS 内置 sips + iconutil 将 icon.png 转换为 AppIcon.icns
ICON_KEY=""
if [[ -f "$ICON_PNG" ]] && command -v sips >/dev/null 2>&1 && command -v iconutil >/dev/null 2>&1; then
    TMP_ICONSET="$(mktemp -d)/AppIcon.iconset"
    mkdir -p "$TMP_ICONSET"
    for sz in 16 32 128 256 512; do
        sips -z "$sz" "$sz" "$ICON_PNG" --out "$TMP_ICONSET/icon_${sz}x${sz}.png" >/dev/null 2>&1 || true
        sz2=$((sz * 2))
        sips -z "$sz2" "$sz2" "$ICON_PNG" --out "$TMP_ICONSET/icon_${sz}x${sz}@2x.png" >/dev/null 2>&1 || true
    done
    if iconutil -c icns "$TMP_ICONSET" -o "$APP_DIR/Contents/Resources/AppIcon.icns" >/dev/null 2>&1; then
        ICON_KEY="	<key>CFBundleIconFile</key>
	<string>AppIcon</string>"
    fi
    rm -rf "$(dirname "$TMP_ICONSET")"
fi

# 5. 写入 Info.plist
cat > "$APP_DIR/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleName</key>
	<string>${APP_NAME}</string>
	<key>CFBundleDisplayName</key>
	<string>${APP_NAME}</string>
	<key>CFBundleIdentifier</key>
	<string>com.sanguo.bwzg.launcher</string>
	<key>CFBundleVersion</key>
	<string>1.0</string>
	<key>CFBundleExecutable</key>
	<string>launch</string>
	<key>CFBundlePackageType</key>
	<string>APPL</string>
${ICON_KEY}
</dict>
</plist>
EOF

# 刷新桌面图标缓存
touch "$APP_DIR"
echo "桌面图标已创建：$APP_DIR"

# 6. 弹窗提示并询问是否立即开始游戏
ACTION="$(osascript -e "button returned of (display dialog \"桌面图标「${APP_NAME}.app」已创建完成！\n以后直接双击桌面图标就能玩游戏。\" buttons {\"完成\", \"立即开始游戏\"} default button \"立即开始游戏\" with title \"${APP_NAME}\")" 2>/dev/null || true)"
if [[ "$ACTION" == "立即开始游戏" ]]; then
    open "$APP_DIR"
fi
