#!/usr/bin/env bash
set -e

echo "===================================================="
echo "  Instalando Aorus Minimal Center para Linux..."
echo "===================================================="

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_DIR="$HOME/.local/share/aorus-minimal-center"
BIN_DIR="$HOME/.local/bin"
DESK_DIR="$HOME/.local/share/applications"

mkdir -p "$APP_DIR" "$BIN_DIR" "$DESK_DIR"
cp "$SCRIPT_DIR/aorus_minimal_center.py" "$APP_DIR/aorus_minimal_center.py"
chmod +x "$APP_DIR/aorus_minimal_center.py"

cat > "$BIN_DIR/aorus-minimal-center" <<EOF
#!/usr/bin/env bash
exec python3 "$APP_DIR/aorus_minimal_center.py" "\$@"
EOF
chmod +x "$BIN_DIR/aorus-minimal-center"

cat > "$DESK_DIR/aorus-minimal-center.desktop" <<EOF
[Desktop Entry]
Name=Aorus Minimal Center
Comment=Control ligero de ventiladores, CPU Boost y energia para laptops AORUS
Exec=$BIN_DIR/aorus-minimal-center
Type=Application
Terminal=false
Categories=System;Utility;
EOF

echo ""
echo "[OK] Aorus Minimal Center instalado correctamente."
echo "Puedes abrirlo desde el menu de aplicaciones o ejecutando: aorus-minimal-center"
