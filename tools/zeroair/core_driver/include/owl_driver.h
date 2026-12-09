#ifndef OWL_DRIVER_H
#define OWL_DRIVER_H

#ifdef _WIN32
  #define EXPORT __declspec(dllexport)
#else
  #define EXPORT
#endif

#include <stdint.h>
#include <stddef.h>

// Initialize the driver interface
EXPORT int awdl_init(const char* interface_name);

// Transmit a frame
// Returns 0 on success, < 0 on error
EXPORT int awdl_tx(const uint8_t* frame_data, size_t length);

// Cleanup
EXPORT void awdl_close();

#endif // OWL_DRIVER_H
