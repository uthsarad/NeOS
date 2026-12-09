import socket
import threading
import time

from opendrop.config import AirDropConfig
from opendrop.server import AirDropServer


def get_loopback():
    import ifaddr

    for adapter in ifaddr.get_adapters():
        if adapter.name.startswith("lo"):
            return adapter.name
    return None


def test_server_setup():
    loopback = get_loopback()
    assert loopback is not None, "Could not find loopback interface"
    config = AirDropConfig(interface=loopback)
    server = AirDropServer(config)
    server.start_service()

    server_thread = threading.Thread(target=server.start_server)
    server_thread.daemon = True
    server_thread.start()

    # Poll until server is ready
    start_time = time.time()
    while time.time() - start_time < 5:  # 5 seconds timeout
        try:
            with socket.socket(socket.AF_INET6, socket.SOCK_STREAM) as s:
                s.settimeout(1)
                s.connect((str(server.ip_addr), server.config.port))
            break
        except OSError:
            time.sleep(0.1)
    else:
        # If the loop completes without break, server didn't start
        server.stop()
        server_thread.join()
        raise RuntimeError("Server failed to start within timeout")

    server.stop()
    server_thread.join()
