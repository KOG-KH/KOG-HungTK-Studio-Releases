#!/usr/bin/env bash
# ====================================================================
#         KOG HUNGTK STUDIO PRO - 1-CLICK INSTALLER FOR MACOS
#   Tự động cài đặt, cấp quyền, vượt Gatekeeper, Auto-Update & Native macOS App (.app)
# ====================================================================

set -e

echo ""
echo "=========================================================="
echo "   🚀 ĐANG CÀI ĐẶT KOG HUNGTK STUDIO PRO CHO MACOS..."
echo "=========================================================="
echo ""

INSTALL_DIR="$HOME/KOG_HungTK_Studio"
LATEST_TAG=$(curl -s --max-time 10 "https://api.github.com/repos/KOG-KH/KOG-HungTK-Studio-Releases/releases/latest" | grep '"tag_name":' | head -n 1 | sed -E 's/.*"([^"]+)".*/\1/')
if [ -z "$LATEST_TAG" ]; then
    LATEST_TAG="v2.4.3"
fi
RELEASE_URL="https://github.com/KOG-KH/KOG-HungTK-Studio-Releases/releases/download/${LATEST_TAG}/KOG_Studio_macOS.zip"
ZIP_FILE="$INSTALL_DIR/KOG_Studio_macOS.zip"
DESKTOP_DIR="$HOME/Desktop"
DESKTOP_OLD_COMMAND="$DESKTOP_DIR/KOG HungTK Studio.command"
DESKTOP_APP="$DESKTOP_DIR/KOG HungTK Studio.app"

# 0. Đảm bảo tắt tiến trình cũ nếu đang chạy ngầm
killall -9 KOG_Studio 2>/dev/null || true

# 1. Tạo thư mục làm việc riêng biệt
mkdir -p "$INSTALL_DIR"
cd "$INSTALL_DIR"

# 2. Tải bản phát hành độc lập trực tiếp từ GitHub Releases chính thức (Bảo mật Supply Chain)
echo "[1/4] 📥 Đang tải KOG HungTK Studio ($LATEST_TAG ~18 MB)..."
curl -fSL --progress-bar "$RELEASE_URL" -o "$ZIP_FILE"

# Xác thực SHA-256 nếu máy chủ có phát hành checksums.sha256
CHECKSUM_URL="https://github.com/KOG-KH/KOG-HungTK-Studio-Releases/releases/download/${LATEST_TAG}/checksums.sha256"
CHECKSUM_FILE="$INSTALL_DIR/checksums.sha256"
if curl -s -fSL --max-time 5 "$CHECKSUM_URL" -o "$CHECKSUM_FILE" 2>/dev/null && [ -f "$CHECKSUM_FILE" ]; then
    EXPECTED_SHA=$(grep "KOG_Studio_macOS.zip" "$CHECKSUM_FILE" 2>/dev/null | awk '{print $1}')
    if [ -n "$EXPECTED_SHA" ]; then
        ACTUAL_SHA=$(shasum -a 256 "$ZIP_FILE" 2>/dev/null | awk '{print $1}')
        if [ "$EXPECTED_SHA" != "$ACTUAL_SHA" ]; then
            echo "   ❌ Lỗi toàn vẹn: Gói KOG_Studio_macOS.zip không khớp mã băm SHA-256!"
            rm -f "$ZIP_FILE" "$CHECKSUM_FILE"
            exit 1
        else
            echo "   ✅ Đã xác thực mã băm SHA-256 toàn vẹn cho gói cài đặt macOS!"
        fi
    fi
    rm -f "$CHECKSUM_FILE" 2>/dev/null || true
fi

# 3. Tự động giải nén & lưu phiên bản
echo "[2/4] 📦 Đang giải nén bộ cài đặt..."
unzip -q -o "$ZIP_FILE" -d "$INSTALL_DIR"
rm -f "$ZIP_FILE"
echo "$LATEST_TAG" > "$INSTALL_DIR/version.txt"

# 4. Kiểm tra & tự động tích hợp FFmpeg độc lập (Zero-Dependency - Không cần Homebrew)
BIN_DIR="$INSTALL_DIR/bin"
mkdir -p "$BIN_DIR"
if ! command -v ffmpeg &> /dev/null && [ ! -f "$INSTALL_DIR/ffmpeg" ] && [ ! -f "$BIN_DIR/ffmpeg" ] && [ ! -f "/opt/homebrew/bin/ffmpeg" ] && [ ! -f "/usr/local/bin/ffmpeg" ]; then
    echo "[3/5] 🎥 Đang thiết lập FFmpeg độc lập cho macOS (Không cần cài Homebrew)..."
    ARCH=$(uname -m)
    if [ "$ARCH" = "arm64" ]; then
        FFMPEG_URL="https://github.com/Tyrrrz/FFmpegBin/releases/download/9.0.2/ffmpeg-osx-arm64.zip"
        EXPECTED_SHA="7d22a2893ccd761c3b4214165975e306d6c85c1de188f79f7e2723070c0006e4"
    else
        FFMPEG_URL="https://github.com/Tyrrrz/FFmpegBin/releases/download/9.0.2/ffmpeg-osx-x64.zip"
        EXPECTED_SHA="e1938c2df4024c13eeef068f5561e7782ec4003b3f40b428065147e40b92e9a0"
    fi
    FFMPEG_ZIP="$INSTALL_DIR/ffmpeg_temp.zip"
    if curl -fSL --progress-bar "$FFMPEG_URL" -o "$FFMPEG_ZIP"; then
        CALC_SHA=$(shasum -a 256 "$FFMPEG_ZIP" | awk '{print $1}')
        if [ "$CALC_SHA" != "$EXPECTED_SHA" ]; then
            echo "      ❌ Lỗi toàn vẹn: Mã băm SHA-256 của FFmpeg không khớp với bản phát hành được chứng thực!"
            rm -f "$FFMPEG_ZIP"
        else
            unzip -q -o "$FFMPEG_ZIP" -d "$BIN_DIR" 2>/dev/null || unzip -q -o "$FFMPEG_ZIP" -d "$INSTALL_DIR" 2>/dev/null
            rm -f "$FFMPEG_ZIP"
            chmod +x "$BIN_DIR/ffmpeg" "$BIN_DIR/ffprobe" 2>/dev/null || true
            chmod +x "$INSTALL_DIR/ffmpeg" "$INSTALL_DIR/ffprobe" 2>/dev/null || true
            xattr -cr "$BIN_DIR" 2>/dev/null || true
            echo "      ✅ Đã xác thực SHA-256 và tích hợp FFmpeg & FFprobe độc lập thành công!"
        fi
    else
        echo "      ⚠️ Không thể tải tự động FFmpeg. Bạn có thể cài qua: brew install ffmpeg"
        rm -f "$FFMPEG_ZIP"
    fi
else
    echo "[3/5] 🎥 FFmpeg đã sẵn sàng trên hệ thống."
fi

# 5. Cấp quyền thực thi và gỡ bỏ kiểm duyệt macOS Gatekeeper (Quarantine)
echo "[4/5] 🔑 Đang cấp quyền thực thi & vượt bảo mật macOS Gatekeeper..."
chmod +x "$INSTALL_DIR/KOG_Studio"
xattr -cr "$INSTALL_DIR/KOG_Studio" 2>/dev/null || true

# 6. Đóng gói Native macOS App Bundle (.app) & Đè lên file .command cũ
echo "[5/5] 🍏 Đang đóng gói ứng dụng Native 'KOG HungTK Studio.app' ngoài Desktop..."
HAD_OLD_COMMAND=false
if [ -f "$DESKTOP_OLD_COMMAND" ]; then
    HAD_OLD_COMMAND=true
    rm -f "$DESKTOP_OLD_COMMAND" 2>/dev/null || true
    echo "      🔄 Đã phát hiện và dọn dẹp file cũ: KOG HungTK Studio.command"
fi

if [ -d "$DESKTOP_DIR" ]; then
    rm -rf "$DESKTOP_APP" 2>/dev/null || true
    mkdir -p "$DESKTOP_APP/Contents/MacOS"
    mkdir -p "$DESKTOP_APP/Contents/Resources"

    # Sao chép biểu tượng Native AppIcon nếu có
    if [ -f "$INSTALL_DIR/static/AppIcon.icns" ]; then
        cp "$INSTALL_DIR/static/AppIcon.icns" "$DESKTOP_APP/Contents/Resources/AppIcon.icns"
    fi

    # Tạo Info.plist chuẩn macOS Application
    # Chuẩn hóa số phiên bản cho macOS App Bundle
    CLEAN_VERSION="${LATEST_TAG#v}"
    [ -z "$CLEAN_VERSION" ] && CLEAN_VERSION="2.4.3"

    # Tạo Info.plist chuẩn macOS Application
    cat << EOF > "$DESKTOP_APP/Contents/Info.plist"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>launcher</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.kog.hungtkstudio</string>
    <key>CFBundleName</key>
    <string>KOG HungTK Studio</string>
    <key>CFBundleDisplayName</key>
    <string>KOG HungTK Studio</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${CLEAN_VERSION}</string>
    <key>CFBundleVersion</key>
    <string>${CLEAN_VERSION}</string>
    <key>LSMinimumSystemVersion</key>
    <string>10.15</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>LSUIElement</key>
    <false/>
    <key>NSDocumentsFolderUsageDescription</key>
    <string>KOG HungTK Studio cần quyền truy cập thư mục Documents để lưu và xử lý video/dữ liệu người dùng chọn.</string>
    <key>NSDesktopFolderUsageDescription</key>
    <string>KOG HungTK Studio cần quyền truy cập thư mục Desktop để lưu và xử lý video/dữ liệu người dùng chọn.</string>
    <key>NSDownloadsFolderUsageDescription</key>
    <string>KOG HungTK Studio cần quyền truy cập thư mục Downloads để lưu và xử lý video/dữ liệu người dùng chọn.</string>
</dict>
</plist>
EOF

    # Tạo launcher thực thi ngầm 100% No-Console kèm Auto-Update & SHA-256 Verification
    cat << 'EOF' > "$DESKTOP_APP/Contents/MacOS/launcher"
#!/usr/bin/env bash
# ====================================================================
#     KOG HUNGTK STUDIO PRO - NATIVE MACOS APP LAUNCHER (AUTO-UPDATE)
# ====================================================================

INSTALL_DIR="$HOME/KOG_HungTK_Studio"
VERSION_FILE="$INSTALL_DIR/version.txt"
export PATH="$INSTALL_DIR/bin:$INSTALL_DIR:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:$PATH"

cd "$INSTALL_DIR" || exit 1

# Tự động dọn dẹp file .command cũ nếu còn sót lại ngoài Desktop
rm -f "$HOME/Desktop/KOG HungTK Studio.command" 2>/dev/null || true

# Kiểm tra cập nhật ngầm từ GitHub Release (timeout 3 giây tránh treo nếu mạng lag)
LATEST_TAG=$(curl -s --max-time 3 "https://api.github.com/repos/KOG-KH/KOG-HungTK-Studio-Releases/releases/latest" 2>/dev/null | grep '"tag_name":' | head -n 1 | sed -E 's/.*"([^"]+)".*/\1/')
CURRENT_TAG=""
[ -f "$VERSION_FILE" ] && CURRENT_TAG=$(cat "$VERSION_FILE" 2>/dev/null | tr -d '[:space:]')

if [ -n "$LATEST_TAG" ] && [ "$LATEST_TAG" != "$CURRENT_TAG" ]; then
    osascript -e "display notification \"Đang tự động nâng cấp lên $LATEST_TAG...\" with title \"KOG HungTK Studio\" subtitle \"Tự động cập nhật ngầm\"" 2>/dev/null || true
    
    ZIP_URL="https://github.com/KOG-KH/KOG-HungTK-Studio-Releases/releases/download/${LATEST_TAG}/KOG_Studio_macOS.zip"
    CHECKSUM_URL="https://github.com/KOG-KH/KOG-HungTK-Studio-Releases/releases/download/${LATEST_TAG}/checksums.sha256"
    ZIP_FILE="$INSTALL_DIR/update_temp.zip"
    CHECKSUM_FILE="$INSTALL_DIR/update_checksums.sha256"
    
    if curl -fSL "$ZIP_URL" -o "$ZIP_FILE" 2>/dev/null; then
        VERIFY_OK=true
        if curl -s -fSL --max-time 4 "$CHECKSUM_URL" -o "$CHECKSUM_FILE" 2>/dev/null && [ -f "$CHECKSUM_FILE" ]; then
            EXPECTED_SHA=$(grep "KOG_Studio_macOS.zip" "$CHECKSUM_FILE" 2>/dev/null | awk '{print $1}')
            if [ -n "$EXPECTED_SHA" ]; then
                ACTUAL_SHA=$(shasum -a 256 "$ZIP_FILE" 2>/dev/null | awk '{print $1}')
                if [ "$EXPECTED_SHA" != "$ACTUAL_SHA" ]; then
                    VERIFY_OK=false
                    rm -f "$ZIP_FILE" "$CHECKSUM_FILE"
                fi
            fi
        fi

        if [ "$VERIFY_OK" = true ]; then
            killall -9 KOG_Studio 2>/dev/null || true
            unzip -q -o "$ZIP_FILE" -d "$INSTALL_DIR"
            rm -f "$ZIP_FILE" "$CHECKSUM_FILE" 2>/dev/null || true
            chmod +x "$INSTALL_DIR/KOG_Studio"
            xattr -cr "$INSTALL_DIR/KOG_Studio" 2>/dev/null || true
            echo "$LATEST_TAG" > "$VERSION_FILE"
            osascript -e "display notification \"Đã cập nhật thành công lên $LATEST_TAG!\" with title \"KOG HungTK Studio\"" 2>/dev/null || true
        fi
    else
        rm -f "$ZIP_FILE" "$CHECKSUM_FILE" 2>/dev/null || true
    fi
fi

exec "$INSTALL_DIR/KOG_Studio"
EOF

    chmod +x "$DESKTOP_APP/Contents/MacOS/launcher"
    xattr -cr "$DESKTOP_APP" 2>/dev/null || true
    touch "$DESKTOP_APP" 2>/dev/null || true
fi

echo ""
echo "=========================================================="
echo "   🎉 CÀI ĐẶT THÀNH CÔNG KOG HUNGTK STUDIO PRO!"
echo "   📁 Thư mục cài đặt: $INSTALL_DIR"
if [ -d "$DESKTOP_DIR" ]; then
    echo "   🍏 Đã tạo ứng dụng: $DESKTOP_APP"
    echo "   ✨ 100% Native App: Double click mở ngay, không còn cửa sổ Terminal đen!"
    echo "   🔄 Đã tích hợp Silent Auto-Update mỗi khi khởi chạy!"
fi
echo "   💡 XÁC THỰC THIẾT BỊ: Liên hệ HungTK qua Discord, cung cấp"
echo "      User Name và Device ID để được cấp quyền sử dụng."
echo "=========================================================="
echo ""

# Hiển thị thông báo Toast / Dialog macOS cho người dùng
if [ "$HAD_OLD_COMMAND" = true ]; then
    osascript -e 'display dialog "🎉 KOG HungTK Studio đã được nâng cấp thành công sang file .app ngoài Desktop!\n\nFile cũ (.command) đã được gỡ bỏ. Từ bây giờ bạn chỉ cần Double Click vào biểu tượng .app để mở Studio mà không còn bị hiện cửa sổ Terminal đen." with title "KOG HungTK Studio Pro" buttons {"Bắt đầu sử dụng"} default button "Bắt đầu sử dụng"' 2>/dev/null || true
fi

echo "👉 Đang khởi động KOG HungTK Studio ngay bây giờ..."
echo ""

exec "$INSTALL_DIR/KOG_Studio"
