# Windows to iPhone/Android AirDrop-like Application

## About

This project implements a Windows to iPhone and Android (via Quick Share) AirDrop-like application that runs in the background and enables file transfers between Windows, iPhone, and Android devices. It builds upon the OpenDrop open source AirDrop implementation to provide cross-platform file sharing capabilities.

## Android Support

This application supports file transfers with Android devices using Google's Quick Share with AirDrop interoperability.
- **Requirements**: Android device with Quick Share and AirDrop support (Pixel 10 family or newer).
- **Visibility**: Ensure the Android device is set to "Everyone" visibility mode for discovery.
- **Compatibility**: The application mimics a standard AirDrop peer, ensuring seamless discovery and transfer.

The solution includes:
- A background service that runs continuously to handle file transfers
- Device discovery using mDNS (multicast DNS) 
- Secure file transmission using the AirDrop protocol
- Support for both sending files from Windows to iPhone and receiving files
- Command-line interface for easy integration and automation

## Research Summary

AirDrop uses a combination of Wi-Fi and Bluetooth to wirelessly share files between Apple devices. The protocol involves:
1. **Discovery**: Using mDNS to discover nearby devices advertising `_airdrop._tcp.local.` services
2. **Transport**: Using HTTPS over IPv6 link-local addresses with custom certificates
3. **Authentication**: Using device-specific certificates for authentication
4. **File Transfer**: Transferring files using multipart HTTP POST requests with cpio/gzip archives

## Installation

```bash
pip install -e protocol_layer/
```

## Usage

### Run as a background service:
```bash
python airdrop_service.py --daemon
```

### List discovered devices:
```bash
python airdrop_service.py --list-devices
```

### Send a file to an iPhone:
```bash
python airdrop_service.py --send-file /path/to/file --target-device iPhoneName
```

### Run with custom settings:
```bash
python airdrop_service.py --interface wlan0 --port 8772 --received-dir /path/to/receive/dir
```

## Components

- `RESEARCH.md` - Detailed research on AirDrop protocol and implementation strategy
- `background_airdrop.py` - Basic background application implementation
- `airdrop_service.py` - Advanced service with enhanced features and better device management
- `protocol_layer/` - Core OpenDrop implementation providing the underlying AirDrop protocol support
- Linux AWDL reference implementation: [t4t5/owly](https://github.com/t4t5/owly)

## Notes

- The application requires both Windows and iPhone to be on the same Wi-Fi network
- IPv6 support is required for proper operation
- For best results, ensure firewall settings allow mDNS and HTTPS traffic
- The service creates self-signed certificates for secure communication

## Disclaimer

This project is an open-source implementation inspired by Apple's AirDrop. It may not work with all iOS versions due to Apple's proprietary implementation details. Use at your own risk.
