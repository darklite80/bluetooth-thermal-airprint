# Bluetooth Thermal Printer AirPrint Server

Turn your Raspberry Pi into an AirPrint server for Bluetooth thermal printers! Print shipping labels and receipts directly from your iPhone, iPad, or Mac to any Bluetooth thermal printer.

## Features

- ✅ **AirPrint Support** - Print from iOS, iPadOS, and macOS using the native print dialog
- ✅ **Bluetooth Connectivity** - Wireless printing via Bluetooth to any SPP-compatible thermal printer
- ✅ **Zero Configuration** - Automatic network discovery on all Apple devices
- ✅ **Universal Compatibility** - Works with Raspberry Pi Zero, 3, 4, 5, and Compute Module variants
- ✅ **Easy Installation** - Simple one-command setup
- ✅ **Multi-copy Support** - Print multiple copies from iOS

## Supported Hardware

### Raspberry Pi Models
- Raspberry Pi Zero / Zero W / Zero 2 W
- Raspberry Pi 3 (Model A+, B, B+)
- Raspberry Pi 4 (Model B)
- Raspberry Pi 5
- Raspberry Pi Compute Module 3, 4, 5

### Thermal Printers
Any Bluetooth thermal printer that supports:
- Bluetooth Classic (SPP - Serial Port Profile)
- ESC/POS commands (standard for most thermal printers)
- Common models: 4B-2054L, Phomemo M02, Peripage, MUNBYN, and many others

## Prerequisites

- Raspberry Pi with Bluetooth (built-in or USB adapter)
- Raspberry Pi OS (Bookworm, Bullseye, or Buster)
- Internet connection for initial setup
- Bluetooth thermal printer (already paired is optional, script can pair it)

## Quick Start

### 1. Clone the Repository

```bash
cd ~
git clone https://github.com/YOUR_USERNAME/bluetooth-thermal-airprint.git
cd bluetooth-thermal-airprint
```

### 2. Configure Your Printer

```bash
# Copy the example configuration
cp config.example.sh config.sh

# Edit the configuration with your printer's details
nano config.sh
```

Update these values in `config.sh`:
```bash
PRINTER_MAC="DC:0D:30:DF:89:35"  # Your printer's Bluetooth MAC address
PRINTER_CHANNEL=1                 # Usually 1 for SPP
PRINTER_NAME="ThermalPrinter"     # Internal CUPS name (no spaces)
PRINTER_DISPLAY_NAME="Thermal Printer"  # Name shown in AirPrint
PRINTER_DESCRIPTION="Shipping Label Printer"
PRINTER_LOCATION="Bluetooth Thermal Printer"
```

**How to find your printer's MAC address:**
```bash
# Scan for Bluetooth devices
bluetoothctl scan on
# Wait a few seconds, then look for your printer's name
# Press Ctrl+C to stop scanning
# The MAC address looks like: DC:0D:30:DF:89:35
```

### 3. Run the Installer

```bash
chmod +x install.sh
./install.sh
```

The installer will:
1. Update system packages
2. Install CUPS, Avahi, and Bluetooth tools
3. Configure the Bluetooth backend
4. Create the printer queue
5. Set up AirPrint broadcasting
6. Enable network printing

### 4. Print from iOS!

1. Open any app on your iPhone/iPad (Safari, Notes, Photos, Mail, etc.)
2. Tap the **Share** button
3. Select **Print**
4. Tap **Select Printer**
5. Your printer will appear as "**Thermal Printer @ raspberrypi**" (or your hostname)
6. Tap it to select, then tap **Print**

## Usage

### Printing from iOS/iPadOS
The standard iOS print dialog works with any app that supports printing:
- Safari (web pages)
- Photos (images)
- Notes (documents)
- Mail (emails)
- Files (PDFs, documents)
- Third-party apps (shipping labels, etc.)

### Printing from macOS
1. Open **System Settings** → **Printers & Scanners**
2. Click **Add Printer**
3. Your thermal printer should appear in the list
4. Select it and click **Add**

### Printing from Command Line (Raspberry Pi)
```bash
# Print a text file
lp -d ThermalPrinter myfile.txt

# Print an image
lp -d ThermalPrinter -o fit-to-page photo.jpg

# Check printer status
lpstat -p ThermalPrinter

# View print queue
lpstat -o
```

## Troubleshooting

### Printer Not Appearing in AirPrint

1. **Check if services are running:**
```bash
sudo systemctl status cups
sudo systemctl status avahi-daemon
```

2. **Verify AirPrint is broadcasting:**
```bash
avahi-browse -rt _ipp._tcp
```
You should see your printer listed.

3. **Check CUPS printer status:**
```bash
lpstat -p ThermalPrinter
```

4. **Restart services:**
```bash
sudo systemctl restart cups
sudo systemctl restart avahi-daemon
```

### Bluetooth Connection Issues

1. **Check Bluetooth is enabled:**
```bash
sudo systemctl status bluetooth
bluetoothctl show
```

2. **Trust and pair the printer manually:**
```bash
bluetoothctl
> power on
> scan on
# Wait to see your printer
> trust DC:0D:30:DF:89:35
> pair DC:0D:30:DF:89:35
> quit
```

3. **Check Bluetooth connection:**
```bash
hcitool con
```

### Print Jobs Stuck in Queue

1. **Check printer connection:**
```bash
lpstat -p ThermalPrinter -l
```

2. **Clear the queue:**
```bash
cancel -a ThermalPrinter
```

3. **Check CUPS error logs:**
```bash
sudo tail -f /var/log/cups/error_log
```

### Printer Prints Garbled Text

This usually means the printer expects raw ESC/POS data. The printer queue is configured for raw passthrough, so make sure your application is sending properly formatted thermal printer data.

## Uninstallation

To remove the AirPrint server:

```bash
chmod +x uninstall.sh
./uninstall.sh
```

This removes the printer queue, backend, and Avahi service. CUPS and Bluetooth packages remain installed.

## Advanced Configuration

### Custom Paper Size (Shipping Labels)

Edit the printer settings in CUPS:
```bash
lpoptions -p ThermalPrinter -l
# Shows available options

# Example: Set 4x6 label size
lpadmin -p ThermalPrinter -o media=Custom.4x6in
```

### Multiple Printers

You can install multiple thermal printers:
1. Run the installer again with different config values
2. Use a different `PRINTER_NAME` for each printer
3. Each will appear separately in AirPrint

### Firewall Configuration

If you have a firewall, open these ports:
```bash
sudo ufw allow 631/tcp   # IPP (CUPS)
sudo ufw allow 5353/udp  # mDNS (Avahi)
```

## How It Works

1. **CUPS Backend** - A custom Python backend (`bluetooth`) connects to the thermal printer via Bluetooth RFCOMM/SPP
2. **CUPS Print Queue** - A printer queue routes print jobs to the Bluetooth backend
3. **Avahi Service** - Broadcasts the printer on the network using mDNS (Bonjour)
4. **AirPrint Protocol** - iOS/macOS devices discover the printer via IPP over the network
5. **Print Flow** - iOS → CUPS (via network) → Bluetooth Backend → Thermal Printer

## Contributing

Contributions are welcome! Please feel free to submit issues or pull requests.

## License

MIT License - feel free to use this in your projects!

## Credits

Created to enable easy wireless printing to Bluetooth thermal printers from iOS devices.

## Support

If you find this useful, please star the repository!

For issues or questions, please open an issue on GitHub.

---

**Happy Printing!** 🖨️📱
