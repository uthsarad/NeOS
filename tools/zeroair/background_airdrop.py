#!/usr/bin/env python3
"""
Windows to iPhone AirDrop-like Application
Runs in the background and enables file transfers from Windows to iPhone
"""

import os
import sys
import time
import threading
import logging
import argparse
from pathlib import Path

# Add the protocol_layer to the Python path
sys.path.insert(0, os.path.join(os.path.dirname(__file__), 'protocol_layer'))

from opendrop import client, server, config, util

# Set up logging
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(levelname)s - %(message)s',
    handlers=[
        logging.FileHandler('airdrop_background.log'),
        logging.StreamHandler()
    ]
)
logger = logging.getLogger(__name__)

class BackgroundAirDropApp:
    """
    Background application that handles AirDrop-like functionality
    """
    
    def __init__(self, interface="awdl0", port=8771):
        self.interface = interface
        self.port = port
        self.running = False
        
        # Configuration for our AirDrop service
        self.config = config.AirDropConfig(
            host_name="WindowsAirDrop",
            computer_name="WindowsPC",
            computer_model="Windows-PC",
            server_port=port,
            interface=interface
        )
        
        # Initialize server and client components
        self.server = None
        self.browser = None
        self.discovered_devices = {}
        
    def start_server(self):
        """Start the AirDrop server to receive files"""
        try:
            self.server = server.AirDropServer(self.config)
            self.server.start_service()
            logger.info("AirDrop server started successfully")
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
                self.discovered_devices[device_name] = (info.server.replace('.local.', ''), info.port)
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
    
    def send_file_to_device(self, file_path, device_name):
        """Send a file to a specific device"""
        if device_name not in self.discovered_devices:
            logger.error(f"Device {device_name} not found")
            return False
            
        try:
            receiver = self.discovered_devices[device_name]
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
    
    def list_discovered_devices(self):
        """Return a list of currently discovered devices"""
        return list(self.discovered_devices.keys())
    
    def run(self):
        """Main run loop for the background application"""
        logger.info("Starting Background AirDrop Application...")
        
        # Start the server to receive files
        if not self.start_server():
            logger.error("Could not start AirDrop server, exiting...")
            return
            
        # Start the browser to discover devices
        if not self.start_browser():
            logger.error("Could not start AirDrop browser, exiting...")
            return
            
        self.running = True
        logger.info("Background AirDrop Application is now running")
        
        try:
            # Keep the server running
            self.server.start_server()
        except KeyboardInterrupt:
            logger.info("Received interrupt signal, shutting down...")
        finally:
            self.stop()
    
    def stop(self):
        """Stop the application and clean up resources"""
        logger.info("Stopping Background AirDrop Application...")
        self.running = False
        
        if self.server:
            self.server.stop()
            logger.info("Server stopped")
            
        if self.browser:
            self.browser.stop()
            logger.info("Browser stopped")

def main():
    parser = argparse.ArgumentParser(description='Background AirDrop-like application for Windows to iPhone')
    parser.add_argument('--interface', default='awdl0', help='Network interface to use (default: awdl0)')
    parser.add_argument('--port', type=int, default=8771, help='Port to listen on (default: 8771)')
    parser.add_argument('--send-file', help='Send a file to a discovered device')
    parser.add_argument('--target-device', help='Target device name when sending a file')
    parser.add_argument('--mode', choices=['server', 'client'], default='server', 
                       help='Run in server mode (receive) or client mode (send)')
    
    args = parser.parse_args()
    
    app = BackgroundAirDropApp(interface=args.interface, port=args.port)
    
    if args.mode == 'server':
        # Run in server mode - receive files
        app.run()
    elif args.mode == 'client' and args.send_file and args.target_device:
        # Run in client mode - send a file
        if not os.path.exists(args.send_file):
            print(f"File does not exist: {args.send_file}")
            return 1
            
        # Start browser to discover devices
        if not app.start_browser():
            print("Could not start browser to discover devices")
            return 1
            
        # Wait a bit for device discovery
        print("Discovering devices...")
        time.sleep(5)
        
        # Show discovered devices
        devices = app.list_discovered_devices()
        print(f"Discovered devices: {devices}")
        
        if args.target_device in devices:
            success = app.send_file_to_device(args.send_file, args.target_device)
            if success:
                print(f"File {args.send_file} successfully sent to {args.target_device}")
            else:
                print(f"Failed to send file to {args.target_device}")
        else:
            print(f"Target device {args.target_device} not found among discovered devices: {devices}")
            
        app.stop()
    else:
        print("For sending files, please specify --send-file and --target-device")
        parser.print_help()
        return 1

if __name__ == "__main__":
    main()