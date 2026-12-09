import ctypes
import os
import sys
from ctypes import POINTER, c_char_p, c_int, c_size_t, c_uint8


class AetherDriver:
    """
    Bridge to the C-based Aether Core Driver (OWL).
    """

    def __init__(self, lib_path=None):
        if not lib_path:
            # Attempt to locate the shared library relative to this script for development
            # In production, this should be installed in a standard location.
            lib_name = "libaether_driver.so"
            if sys.platform == "win32":
                lib_name = "aether_driver.dll"
            elif sys.platform == "darwin":
                lib_name = "libaether_driver.dylib"

            # This path assumes the project root structure:
            # root/
            #   core_driver/build/libaether_driver.so
            #   protocol_layer/opendrop/driver_bridge.py
            # Go up two levels: opendrop -> protocol_layer -> root
            repo_root = os.path.abspath(
                os.path.join(os.path.dirname(__file__), "../../")
            )
            lib_path = os.path.join(repo_root, "core_driver", "build", lib_name)

            if not os.path.exists(lib_path):
                # Fallback to system search
                lib_path = lib_name

        try:
            self._lib = ctypes.CDLL(lib_path)
        except OSError as e:
            raise RuntimeError(
                f"Could not load Aether Driver library at '{lib_path}'. Make sure it is compiled."
            ) from e

        # Setup function signatures

        # int awdl_init(const char* interface_name);
        self._lib.awdl_init.argtypes = [c_char_p]
        self._lib.awdl_init.restype = c_int

        # int awdl_tx(const uint8_t* frame_data, size_t length);
        self._lib.awdl_tx.argtypes = [POINTER(c_uint8), c_size_t]
        self._lib.awdl_tx.restype = c_int

        # void awdl_close();
        self._lib.awdl_close.argtypes = []
        self._lib.awdl_close.restype = None

    def init_interface(self, interface_name: str):
        """Initialize the AWDL interface."""
        res = self._lib.awdl_init(interface_name.encode("utf-8"))
        if res != 0:
            raise RuntimeError(f"Failed to initialize interface {interface_name}")

    def send_frame(self, data: bytes):
        """Transmit a raw frame."""
        # Convert bytes to C array
        data_len = len(data)
        c_data = (c_uint8 * data_len).from_buffer_copy(data)

        res = self._lib.awdl_tx(c_data, data_len)
        if res != 0:
            raise RuntimeError("Failed to transmit frame")

    def close(self):
        """Cleanup driver resources."""
        self._lib.awdl_close()


# Example usage (for testing)
if __name__ == "__main__":
    try:
        print("Loading Aether Driver...")
        driver = AetherDriver()
        driver.init_interface("wlan0")
        driver.send_frame(b"\xde\xad\xbe\xef" * 10)
        driver.close()
        print("Success.")
    except Exception as e:
        print(f"Error: {e}")
