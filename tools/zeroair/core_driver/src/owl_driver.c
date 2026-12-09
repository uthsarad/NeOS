#include "owl_driver.h"
#include <limits.h>
#include <stdio.h>
#include <string.h>

#if OWL_HAVE_PCAP
#ifdef _WIN32
#include <pcap.h>
#else
#include <pcap/pcap.h>
#endif
#endif

static char current_interface[64];

#if OWL_HAVE_PCAP
static pcap_t *capture_handle;
#else
static int initialized;
#endif

int awdl_init(const char* interface_name) {
    if (interface_name == NULL) return -1;
    strncpy(current_interface, interface_name, sizeof(current_interface) - 1);
    current_interface[sizeof(current_interface) - 1] = '\0';

#if OWL_HAVE_PCAP
    if (capture_handle != NULL) awdl_close();

    char errbuf[PCAP_ERRBUF_SIZE];
    errbuf[0] = '\0';
    capture_handle = pcap_open_live(
        current_interface,
        65535,
        1,
        100,
        errbuf
    );
    if (capture_handle == NULL) {
        fprintf(stderr, "[OWL] Could not open interface %s: %s\n",
                current_interface, errbuf);
        return -1;
    }

    printf("[OWL] Initialized packet interface: %s\n", current_interface);
#else
    fprintf(stderr,
            "[OWL] libpcap/Npcap is required for AWDL packet transmission\n");
    return -1;
#endif

    return 0;
}

int awdl_tx(const uint8_t* frame_data, size_t length) {
#if OWL_HAVE_PCAP
    if (capture_handle == NULL) {
        fprintf(stderr, "[OWL] Driver is not initialized.\n");
        return -1;
    }

    if (frame_data == NULL || length == 0) return -1;
    if (length > (size_t)INT_MAX) return -1;

    if (pcap_sendpacket(capture_handle, frame_data, (int)length) != 0) {
        fprintf(stderr, "[OWL] Packet transmission failed: %s\n",
                pcap_geterr(capture_handle));
        return -1;
    }
    return 0;
#else
    (void)frame_data;
    (void)length;
    return -1;
#endif
}

void awdl_close() {
#if OWL_HAVE_PCAP
    if (capture_handle != NULL) {
        pcap_close(capture_handle);
        capture_handle = NULL;
        printf("[OWL] Closed packet interface: %s\n", current_interface);
    }
#else
    initialized = 0;
#endif
}
