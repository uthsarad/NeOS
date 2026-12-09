cmake_minimum_required(VERSION 3.10)
project(aether_driver C)

set(CMAKE_C_STANDARD 11)

include_directories(include)

add_library(aether_driver SHARED src/owl_driver.c)

find_library(PCAP_LIBRARY
    NAMES pcap wpcap
)
find_path(PCAP_INCLUDE_DIR
    NAMES pcap/pcap.h pcap.h
)

if (PCAP_LIBRARY AND PCAP_INCLUDE_DIR)
    target_include_directories(aether_driver PRIVATE ${PCAP_INCLUDE_DIR})
    target_link_libraries(aether_driver PRIVATE ${PCAP_LIBRARY})
    target_compile_definitions(aether_driver PRIVATE OWL_HAVE_PCAP=1)
    message(STATUS "OWL packet backend: libpcap/Npcap")
else()
    target_compile_definitions(aether_driver PRIVATE OWL_HAVE_PCAP=0)
    message(WARNING "libpcap/Npcap was not found; build with OWL packet backend disabled")
endif()
