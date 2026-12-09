#!/usr/bin/env python3
"""
ZeroAir Background Service for NeOS
Enables AirDrop / Quick Share compatible wireless file transfers.
"""

import argparse
import logging
import os
import socket
import sys
import threading
import time
from datetime import datetime

# Add the bundled protocol_layer to the Python path
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "protocol_layer"))

from opendrop import client, config, server

logger = logging.getLogger(__name__)


def _configure_logging(log_file=None):
    handlers = [logging.StreamHandler(sys.stdout)]
    if log_file:
        log_parent = os.path.dirname(os.path.abspath(log_file))
        if log_parent:
            os.makedirs(log_parent, exist_ok=True)
        handlers.append(logging.FileHandler(log_file))
    logging.basicConfig(
        level=logging.INFO,
        format="%(asctime)s - %(levelname)s - %(message)s",
        handlers=handlers,
        force=True,
    )


class AirDropService:
    """
    ZeroAir service supporting both sending and receiving via OpenDrop/AirDrop.
    """

    def __init__(self, config_params=None):
        if config_params is None:
            config_params = {}

        default_host = socket.gethostname() or "NeOS"
        default_received = os.environ.get(
            "NEOS_ZEROAIR_RECEIVED_DIR",
            os.path.expanduser("~/Downloads/ZeroAir"),
        )
        default_state = os.environ.get("NEOS_ZEROAIR_STATE_DIR", "~/.opendrop")

        self.config = config.AirDropConfig(
            host_name=config_params.get("host_name", default_host),
            computer_name=config_params.get("computer_name", default_host),
            computer_model=config_params.get("computer_model", "NeOS"),
            server_port=config_params.get("port", 8771),
            airdrop_dir=config_params.get("state_dir", default_state),
            interface=config_params.get("interface", "awdl0"),
        )

        self.server = None
        self.server_thread = None
        self.browser = None
        self.discovered_devices = {}
        self.running = False
        self.received_files_dir = config_params.get("received_files_dir", default_received)

        # Create directory for received files
        os.makedirs(self.received_files_dir, exist_ok=True)

    def start_server(self):
        """Start the AirDrop server to receive files"""
        try:
            self.server = server.AirDropServer(self.config)
            self.server.start_service()
            self.server_thread = threading.Thread(
                target=self.server.start_server, daemon=True
            )
            self.server_thread.start()
            logger.info(f"AirDrop server started on port {self.config.port}")
            return True
        except Exception as e:
            logger.error(f"Failed to start server: {e}")
            return False
    
    def start_browser(self):
        """Start the browser to discover other AirDrop devices"""
        try:
            self.browser = client.AirDropBrowser(self.config)
            
            def on_device_found(info):
                """Callback when a device is discovered"""
                device_name = info.name.split('.')[0]  # Extract device name from service name
                device_info = {
                    'name': device_name,
                    'address': info.server.replace('.local.', ''),
                    'port': info.port,
                    'last_seen': datetime.now().isoformat(),
                    'discovered_at': datetime.now().isoformat()
                }
                self.discovered_devices[device_name] = device_info
                logger.info(f"Discovered device: {device_name} at {info.server}:{info.port}")
                
            def on_device_lost(info):
                """Callback when a device is lost"""
                if info:
                    device_name = info.name.split('.')[0]
                    if device_name in self.discovered_devices:
                        del self.discovered_devices[device_name]
                        logger.info(f"Device lost: {device_name}")
                        
            self.browser.start(callback_add=on_device_found, callback_remove=on_device_lost)
            logger.info("AirDrop browser started successfully")
            return True
        except Exception as e:
            logger.error(f"Failed to start browser: {e}")
            return False
    
    def get_discovered_devices(self):
        """Get a list of currently discovered devices"""
        # Refresh the list by removing stale entries
        current_time = datetime.now()
        stale_devices = []
        for device_name, device_info in self.discovered_devices.items():
            last_seen = datetime.fromisoformat(device_info['last_seen'])
            # Remove devices not seen in the last 5 minutes
            if (current_time - last_seen).seconds > 300:
                stale_devices.append(device_name)
        
        for device in stale_devices:
            del self.discovered_devices[device]
            
        return list(self.discovered_devices.keys())
    
    def send_file_to_device(self, file_path, device_name):
        """Send a file to a specific device"""
        if device_name not in self.discovered_devices:
            logger.error(f"Device {device_name} not found in discovered devices")
            return False
            
        try:
            device_info = self.discovered_devices[device_name]
            receiver = (device_info['address'], device_info['port'])
            client_instance = client.AirDropClient(self.config, receiver)
            
            # First, discover if the device is willing to receive
            device_name_response = client_instance.send_discover()
            if not device_name_response:
                logger.error(f"Device {device_name} did not respond to discovery")
                return False
                
            logger.info(f"Successfully discovered {device_name_response}")
            
            # Ask if the device wants to receive the file
            success = client_instance.send_ask(file_path)
            if not success:
                logger.error(f"Device {device_name} rejected the file request")
                return False
                
            logger.info(f"Device {device_name} accepted the file request")
            
            # Upload the actual file
            success = client_instance.send_upload(file_path)
            if not success:
                logger.error(f"Failed to upload file to {device_name}")
                return False
                
            logger.info(f"File successfully sent to {device_name}")
            return True
            
        except Exception as e:
            logger.error(f"Error sending file to {device_name}: {e}")
            return False
    
    def scan_network_for_devices(self):
        """Scan network for AirDrop-compatible devices"""
        logger.info("Scanning for AirDrop-compatible devices...")
        # The browser is already doing this, but we can trigger a refresh
        return self.get_discovered_devices()
    
    def start_service(self):
        """Start the complete AirDrop service"""
        logger.info("Starting AirDrop service...")
        
        # Start server to receive files
        if not self.start_server():
            logger.error("Could not start AirDrop server")
            return False
            
        # Start browser to discover devices
        if not self.start_browser():
            logger.error("Could not start AirDrop browser")
            return False
            
        self.running = True
        logger.info("AirDrop service started successfully")
        return True
    
    def stop_service(self):
        """Stop the AirDrop service"""
        logger.info("Stopping AirDrop service...")
        self.running = False
        
        if self.server:
            self.server.stop()
            logger.info("Server stopped")
            
        if self.browser:
            self.browser.stop()
            logger.info("Browser stopped")
    
    def monitor_loop(self):
        """Main monitoring loop for the service"""
        while self.running:
            try:
                # Log discovered devices periodically
                devices = self.get_discovered_devices()
                if devices:
                    logger.info(f"Currently discovered devices: {', '.join(devices)}")
                else:
                    logger.info("No devices currently discovered")
                    
                # Sleep for a while before next check
                time.sleep(30)
                
            except KeyboardInterrupt:
                logger.info("Interrupt received, stopping service...")
                break
            except Exception as e:
                logger.error(f"Error in monitor loop: {e}")
                time.sleep(10)  # Wait before retrying


def main():
    parser = argparse.ArgumentParser(
        description='ZeroAir wireless file transfer service (AirDrop / Quick Share compatible)'
    )
    parser.add_argument(
        '--interface',
        default='awdl0',
        help='Network interface to use (default: awdl0)'
    )
    parser.add_argument(
        '--port',
        type=int,
        default=8771,
        help='Port to listen on (default: 8771)'
    )
    parser.add_argument(
        '--name',
        default=None,
        help='Device name advertised to nearby peers (default: system hostname)'
    )
    parser.add_argument(
        '--model',
        default='NeOS',
        help='Device model advertised to nearby peers (default: NeOS)'
    )
    parser.add_argument(
        '--received-dir',
        default=os.environ.get(
            'NEOS_ZEROAIR_RECEIVED_DIR',
            os.path.expanduser('~/Downloads/ZeroAir'),
        ),
        help='Directory to store received files (default: ~/Downloads/ZeroAir)'
    )
    parser.add_argument(
        '--state-dir',
        default=os.environ.get('NEOS_ZEROAIR_STATE_DIR', '~/.opendrop'),
        help='Directory for ZeroAir keys and discovery state (default: ~/.opendrop)'
    )
    parser.add_argument(
        '--log-file',
        default=os.environ.get('NEOS_ZEROAIR_LOG'),
        help='Optional log file path (default: stdout/journald only)'
    )
    parser.add_argument(
        '--send-file',
        help='Send a file to a discovered device'
    )
    parser.add_argument(
        '--target-device',
        help='Target device name when sending a file'
    )
    parser.add_argument(
        '--list-devices',
        action='store_true',
        help='List discovered devices and exit'
    )
    parser.add_argument(
        '--daemon',
        action='store_true',
        help='Run as a background daemon service'
    )

    args = parser.parse_args()
    _configure_logging(args.log_file)

    # Configuration for the service
    service_config = {
        'interface': args.interface,
        'port': args.port,
        'computer_model': args.model,
        'received_files_dir': args.received_dir,
        'state_dir': args.state_dir,
    }
    if args.name:
        service_config['host_name'] = args.name
        service_config['computer_name'] = args.name

    service = AirDropService(config_params=service_config)
    os.chdir(service.received_files_dir)

    try:
        # Start the service components
        if not service.start_service():
            logger.error("Failed to start AirDrop service")
            return 1

        if args.list_devices:
            # List devices and exit
            print("Scanning for devices...")
            time.sleep(5)  # Wait for some discoveries
            devices = service.get_discovered_devices()
            if devices:
                print("Discovered devices:")
                for device in devices:
                    info = service.discovered_devices[device]
                    print(f"  - {device} ({info['address']}:{info['port']})")
            else:
                print("No devices discovered")
            service.stop_service()
            return 0

        elif args.send_file and args.target_device:
            # Send a file to a specific device
            if not os.path.exists(args.send_file):
                print(f"File does not exist: {args.send_file}")
                service.stop_service()
                return 1

            print(f"Looking for device: {args.target_device}")
            print("Scanning for devices...")
            time.sleep(10)  # Wait for device discovery

            devices = service.get_discovered_devices()
            print(f"Currently discovered devices: {devices}")

            success = False
            if args.target_device in devices:
                print(f"Sending {args.send_file} to {args.target_device}...")
                success = service.send_file_to_device(args.send_file, args.target_device)
                if success:
                    print(f"File {args.send_file} successfully sent to {args.target_device}")
                else:
                    print(f"Failed to send file to {args.target_device}")
            else:
                print(f"Target device {args.target_device} not found. Available devices: {devices}")

            service.stop_service()
            return 0 if success else 1

        elif args.daemon:
            # Run as daemon service
            print("Running AirDrop service as daemon...")
            print(f"Service listening on port {args.port}")
            print("Press Ctrl+C to stop the service")
            service.monitor_loop()
            return 0

        else:
            # Default: run interactive mode
            print("AirDrop service started.")
            print(f"Listening on port {args.port}")
            print("Use --list-devices to see available devices")
            print("Use --send-file and --target-device to send a file")
            print("Press Ctrl+C to stop the service")

            service.monitor_loop()
            return 0

    except KeyboardInterrupt:
        print("\nShutting down AirDrop service...")
        return 0
    finally:
        service.stop_service()
        print("AirDrop service stopped.")


if __name__ == "__main__":
    sys.exit(main() or 0)