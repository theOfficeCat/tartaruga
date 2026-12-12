#include <svdpi.h>
#include <fstream>
#include <iostream>
#include <iomanip>
#include <string>
#include <cstdint>


static uint32_t mem[1024*1024*256]; // 1 GiB, zero-initialized at startup.

std::size_t memory_size() {
    return sizeof(mem);
}

extern "C" int read_mem(int addr) {
    int index = (addr >> 2);

    //std::cout << "[DPI] read_mem called with addr: 0x"
    //          << std::hex << addr << std::dec << " (index: " << index << ")\n";

    if (index >= 0 && index < (1024*1024*256)) {
        return static_cast<int>(mem[index]);
    } else {
        std::cerr << "[DPI] Error: read_mem address out of bounds: 0x"
                  << std::hex << addr << std::dec << std::endl;
        return 0;
    }
}

extern "C" void write_mem(int addr, int data) {
    int index = (addr >> 2);

    std::cout << "[DPI] write_mem called with addr: 0x"
              << std::hex << addr << std::dec << " (index: " << index
              << "), data: 0x" << std::hex << data << std::dec << "\n";

    if (index >= 0 && index < (1024*1024*256)) {
        mem[index] = static_cast<uint32_t>(data);
    } else {
        std::cerr << "[DPI] Error: write_mem address out of bounds: 0x"
                  << std::hex << addr << std::dec << std::endl;
    }
}

bool write_mem_dump(const char* path) {
    std::ofstream file(path);

    if (!file.is_open()) {
        std::cerr << "[DPI] Error: could not open file for writing memory dump: " << path << "\n";
        return false;
    }

    // Dump entire memory in blocks of 4 words (16 bytes) showing address
    for (size_t i = 0; i < (1024*256); i += 4) {
        file << std::setfill('0') << std::setw(8) << std::hex << (i * 4) << ": "
             << std::setw(8) << std::hex << mem[i] << " "
             << std::setw(8) << std::hex << mem[i + 1] << " "
             << std::setw(8) << std::hex << mem[i + 2] << " "
             << std::setw(8) << std::hex << mem[i + 3] << "\n";
    }
    file.close();
    if (!file) {
        std::cerr << "[DPI] Error: could not write memory dump: " << path << "\n";
        return false;
    }
    std::cout << "[DPI] Memory dump written to " << path << "\n";
    return true;
}
