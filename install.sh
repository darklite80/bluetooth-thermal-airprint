#!/bin/bash
set -e

# Bluetooth Thermal Printer AirPrint Server Installation Script
# Compatible with Raspberry Pi Zero, 3, 4, 5, CM5

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_FILE="$SCRIPT_DIR/config.sh"

echo "=========================================="
echo "Bluetooth Thermal AirPrint Server Installer"
echo "=========================================="
echo ""

# Check if running as root
if [ "$EUID" -eq 0 ]; then
    echo "Error: Please do not run this script as root or with sudo."
    echo "The script will request sudo access when needed."
    exit 1
fi

# Load configuration
if [ ! -f "$CONFIG_FILE" ]; then
    echo "Error: Configuration file not found: $CONFIG_FILE"
    echo "Please copy config.example.sh to config.sh and customize it."
    echo ""
    echo "  cp config.example.sh config.sh"
    echo "  nano config.sh"
    echo ""
    exit 1
fi

source "$CONFIG_FILE"

echo "Configuration loaded:"
echo "  Printer MAC: $PRINTER_MAC"
echo "  Printer Name: $PRINTER_NAME"
echo "  Display Name: $PRINTER_DISPLAY_NAME"
echo ""

# Confirm installation
read -p "Continue with installation? (y/N) " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "Installation cancelled."
    exit 0
fi

echo ""
echo "Step 1: Updating system packages..."
sudo apt update

echo ""
echo "Step 2: Installing required packages..."
sudo apt install -y cups avahi-daemon avahi-utils python3-cups bluetooth bluez

echo ""
echo "Step 3: Starting and enabling services..."
sudo systemctl start bluetooth
sudo systemctl enable bluetooth
sudo systemctl start cups
sudo systemctl enable cups
sudo systemctl start avahi-daemon
sudo systemctl enable avahi-daemon

echo ""
echo "Step 4: Installing Bluetooth backend..."
# Create backend with environment variables embedded
cat > /tmp/bluetooth_backend.py << 'EOFBACKEND'
#!/usr/bin/env python3
"""
CUPS Bluetooth backend for thermal printer
This script acts as a CUPS backend to send print jobs to the Bluetooth thermal printer
"""

import sys
import socket
import subprocess
import time
import os

# Configuration - will be set during installation
PRINTER_MAC = "{{PRINTER_MAC}}"
PRINTER_CHANNEL = {{PRINTER_CHANNEL}}

def log(message):
    """Log to stderr (CUPS reads stderr for logging)"""
    sys.stderr.write(f"INFO: {message}\n")
    sys.stderr.flush()

def error(message):
    """Log error to stderr"""
    sys.stderr.write(f"ERROR: {message}\n")
    sys.stderr.flush()

def connect_printer():
    """Connect to Bluetooth printer"""
    log(f"Connecting to printer at {PRINTER_MAC}...")

    # Trust the device
    try:
        subprocess.run(['bluetoothctl', 'trust', PRINTER_MAC],
                     capture_output=True, timeout=5)
    except:
        pass

    # Create Bluetooth socket
    sock = socket.socket(socket.AF_BLUETOOTH, socket.SOCK_STREAM, socket.BTPROTO_RFCOMM)

    try:
        sock.connect((PRINTER_MAC, PRINTER_CHANNEL))
        log("Connected to printer")
        time.sleep(0.5)
        return sock
    except Exception as e:
        error(f"Connection failed: {e}")
        return None

def main():
    """
    CUPS backend interface

    When run with no arguments, outputs device URIs
    When run with 6-7 arguments, processes a print job
    """

    # Discovery mode - list available devices
    if len(sys.argv) == 1:
        # Output format: device-class device-uri "device-make-and-model" "device-info" "device-id"
        print('direct bluetooth://%s "Bluetooth Thermal Printer" "Thermal Printer" "MFG:Generic;MDL:Thermal Printer;DES:Bluetooth Thermal Printer;"' % PRINTER_MAC.replace(':', ''))
        sys.exit(0)

    # Print job mode
    if len(sys.argv) not in [6, 7]:
        error("Usage: bluetooth job user title copies options [filename]")
        sys.exit(1)

    job_id = sys.argv[1]
    user = sys.argv[2]
    title = sys.argv[3]
    copies = int(sys.argv[4])
    options = sys.argv[5]
    filename = sys.argv[6] if len(sys.argv) == 7 else None

    log(f"Print job {job_id}: user={user}, title={title}, copies={copies}")

    # Read print data
    if filename and filename != "-":
        with open(filename, 'rb') as f:
            data = f.read()
    else:
        # Read from stdin
        data = sys.stdin.buffer.read()

    if not data:
        error("No data to print")
        sys.exit(1)

    log(f"Received {len(data)} bytes of print data")

    # Connect to printer
    sock = connect_printer()
    if not sock:
        error("Failed to connect to printer")
        sys.exit(1)

    try:
        # Send data to printer
        for copy_num in range(copies):
            log(f"Printing copy {copy_num + 1} of {copies}")
            sock.sendall(data)
            time.sleep(1)  # Wait between copies

        log("Print job completed successfully")
        sock.close()
        sys.exit(0)

    except Exception as e:
        error(f"Print failed: {e}")
        if sock:
            sock.close()
        sys.exit(1)

if __name__ == "__main__":
    main()
EOFBACKEND

# Substitute configuration values
sed -i "s/{{PRINTER_MAC}}/$PRINTER_MAC/g" /tmp/bluetooth_backend.py
sed -i "s/{{PRINTER_CHANNEL}}/$PRINTER_CHANNEL/g" /tmp/bluetooth_backend.py

# Install backend
sudo cp /tmp/bluetooth_backend.py /usr/lib/cups/backend/bluetooth
sudo chown root:root /usr/lib/cups/backend/bluetooth
sudo chmod 700 /usr/lib/cups/backend/bluetooth
rm /tmp/bluetooth_backend.py

echo ""
echo "Step 5: Restarting CUPS to load backend..."
sudo systemctl restart cups
sleep 2

echo ""
echo "Step 6: Creating printer queue..."
PRINTER_URI="bluetooth://$(echo $PRINTER_MAC | tr -d ':')"
sudo lpadmin -p "$PRINTER_NAME" \
    -v "$PRINTER_URI" \
    -m drv:///sample.drv/generic.ppd \
    -E \
    -o printer-is-shared=true \
    -L "$PRINTER_LOCATION" \
    -D "$PRINTER_DESCRIPTION" 2>/dev/null || echo "Printer queue created (warnings are normal)"

echo ""
echo "Step 7: Configuring AirPrint service..."
# Create Avahi service file
cat > /tmp/airprint-thermal.service << EOFAVAHI
<?xml version="1.0" standalone='no'?>
<!DOCTYPE service-group SYSTEM "avahi-service.dtd">
<service-group>
  <name replace-wildcards="yes">$PRINTER_DISPLAY_NAME @ %h</name>
  <service>
    <type>_ipp._tcp</type>
    <subtype>_universal._sub._ipp._tcp</subtype>
    <port>631</port>
    <txt-record>txtver=1</txt-record>
    <txt-record>qtotal=1</txt-record>
    <txt-record>Transparent=T</txt-record>
    <txt-record>URF=none</txt-record>
    <txt-record>rp=printers/$PRINTER_NAME</txt-record>
    <txt-record>note=$PRINTER_LOCATION</txt-record>
    <txt-record>product=($PRINTER_DISPLAY_NAME)</txt-record>
    <txt-record>printer-state=3</txt-record>
    <txt-record>printer-type=0x809046</txt-record>
    <txt-record>pdl=application/octet-stream,image/urf,image/jpeg,image/png,application/pdf</txt-record>
    <txt-record>Color=F</txt-record>
    <txt-record>Duplex=F</txt-record>
    <txt-record>Staple=F</txt-record>
    <txt-record>Copies=T</txt-record>
    <txt-record>Collate=F</txt-record>
    <txt-record>Punch=F</txt-record>
    <txt-record>Bind=F</txt-record>
    <txt-record>Sort=F</txt-record>
    <txt-record>Scan=F</txt-record>
    <txt-record>Fax=F</txt-record>
  </service>
  <service>
    <type>_printer._tcp</type>
    <subtype>_universal._sub._printer._tcp</subtype>
    <port>515</port>
    <txt-record>txtver=1</txt-record>
    <txt-record>qtotal=1</txt-record>
    <txt-record>rp=printers/$PRINTER_NAME</txt-record>
    <txt-record>ty=$PRINTER_DISPLAY_NAME</txt-record>
    <txt-record>note=$PRINTER_LOCATION</txt-record>
    <txt-record>product=($PRINTER_DISPLAY_NAME)</txt-record>
    <txt-record>priority=50</txt-record>
    <txt-record>pdl=application/octet-stream,image/urf,image/jpeg,image/png,application/pdf</txt-record>
  </service>
</service-group>
EOFAVAHI

sudo cp /tmp/airprint-thermal.service /etc/avahi/services/
sudo chown root:root /etc/avahi/services/airprint-thermal.service
rm /tmp/airprint-thermal.service

echo ""
echo "Step 8: Enabling network printing..."
sudo cupsctl --remote-any --share-printers

echo ""
echo "Step 9: Restarting services..."
sudo systemctl restart cups
sudo systemctl restart avahi-daemon

echo ""
echo "=========================================="
echo "Installation Complete!"
echo "=========================================="
echo ""
echo "Your AirPrint server is now running!"
echo ""
echo "Printer Information:"
echo "  Name: $PRINTER_DISPLAY_NAME"
echo "  Network Name: $(hostname).local"
echo "  Bluetooth Device: $PRINTER_MAC"
echo ""
echo "To print from iOS:"
echo "  1. Open any app with print support"
echo "  2. Tap Share → Print"
echo "  3. Tap 'Select Printer'"
echo "  4. Look for '$PRINTER_DISPLAY_NAME @ $(hostname)'"
echo "  5. Print!"
echo ""
echo "To verify the printer is broadcasting:"
echo "  avahi-browse -rt _ipp._tcp"
echo ""
echo "To check printer status:"
echo "  lpstat -p $PRINTER_NAME"
echo ""
