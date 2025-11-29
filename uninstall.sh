#!/bin/bash
set -e

# Bluetooth Thermal Printer AirPrint Server Uninstaller

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_FILE="$SCRIPT_DIR/config.sh"

echo "=========================================="
echo "Bluetooth Thermal AirPrint Server Uninstaller"
echo "=========================================="
echo ""

# Load configuration if available
if [ -f "$CONFIG_FILE" ]; then
    source "$CONFIG_FILE"
else
    # Use defaults if config not found
    PRINTER_NAME="ThermalPrinter"
    echo "Warning: config.sh not found, using default printer name: $PRINTER_NAME"
fi

echo "This will remove:"
echo "  - CUPS printer queue: $PRINTER_NAME"
echo "  - Bluetooth CUPS backend"
echo "  - AirPrint Avahi service"
echo ""
echo "Note: CUPS, Avahi, and Bluetooth packages will NOT be removed."
echo ""

read -p "Continue with uninstallation? (y/N) " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "Uninstallation cancelled."
    exit 0
fi

echo ""
echo "Step 1: Removing printer queue..."
sudo lpadmin -x "$PRINTER_NAME" 2>/dev/null || echo "Printer queue not found or already removed"

echo ""
echo "Step 2: Removing Bluetooth backend..."
sudo rm -f /usr/lib/cups/backend/bluetooth

echo ""
echo "Step 3: Removing AirPrint service..."
sudo rm -f /etc/avahi/services/airprint-thermal.service

echo ""
echo "Step 4: Restarting services..."
sudo systemctl restart cups
sudo systemctl restart avahi-daemon

echo ""
echo "=========================================="
echo "Uninstallation Complete!"
echo "=========================================="
echo ""
echo "The AirPrint server has been removed."
echo ""
