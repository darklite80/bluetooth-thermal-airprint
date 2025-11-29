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

# Read configuration from environment variables (set by install script)
PRINTER_MAC = os.environ.get('BT_PRINTER_MAC', 'DC:0D:30:DF:89:35')
PRINTER_CHANNEL = int(os.environ.get('BT_PRINTER_CHANNEL', '1'))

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
