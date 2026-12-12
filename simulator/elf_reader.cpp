#include <algorithm>
#include <array>
#include <cstdint>
#include <elf.h>
#include <fstream>
#include <iostream>
#include <vector>

extern "C" void write_mem(int addr, int data);
extern "C" int read_mem(int addr);
extern std::size_t memory_size();

static bool load_segment(std::ifstream &elf, const Elf32_Phdr &segment)
{
    std::array<unsigned char, 4096> data;
    elf.seekg(segment.p_offset);

    // Guest RAM starts zeroed, including the fileless tail of each segment.
    for (uint32_t loaded = 0; loaded < segment.p_filesz;) {
        const auto count = std::min<std::size_t>(data.size(), segment.p_filesz - loaded);
        if (!elf.read(reinterpret_cast<char *>(data.data()), count)) {
            std::cerr << "Could not read ELF segment data\n";
            return false;
        }

        for (std::size_t offset = 0; offset < count;) {
            const uint32_t addr = segment.p_vaddr + loaded + offset;
            const uint32_t word_addr = addr & ~3u;
            const unsigned first_byte = addr - word_addr;
            const auto bytes = std::min<std::size_t>(4 - first_byte, count - offset);
            uint32_t word = bytes == 4 ? 0 : read_mem(word_addr);
            for (std::size_t i = 0; i < bytes; ++i) {
                const unsigned shift = 8 * (first_byte + i);
                word = (word & ~(0xffu << shift)) | (uint32_t{data[offset + i]} << shift);
            }
            write_mem(word_addr, word);
            offset += bytes;
        }
        loaded += count;
    }

    return true;
}

bool load_elf(const char *path, uint32_t &entry)
{
    std::ifstream elf(path, std::ios::binary | std::ios::ate);
    if (!elf) {
        std::cerr << "Not able to open the file\n";
        return false;
    }

    const std::streamoff file_size = elf.tellg();
    elf.seekg(0);

    Elf32_Ehdr header;
    if (!elf.read(reinterpret_cast<char *>(&header), sizeof(header))) {
        std::cerr << "Could not read ELF header\n";
        return false;
    }

    const auto *ident = header.e_ident;
    if (ident[EI_MAG0] != ELFMAG0 || ident[EI_MAG1] != ELFMAG1 ||
        ident[EI_MAG2] != ELFMAG2 || ident[EI_MAG3] != ELFMAG3) {
        std::cerr << "Not a valid ELF\n";
        return false;
    }

    if (ident[EI_CLASS] != ELFCLASS32 || ident[EI_DATA] != ELFDATA2LSB ||
        header.e_machine != EM_RISCV || header.e_type != ET_EXEC) {
        std::cerr << "Expected a little-endian RV32 ELF executable\n";
        return false;
    }

    if (header.e_entry % 4 != 0 || header.e_entry >= memory_size()) {
        std::cerr << "ELF entry is not a word-aligned address in guest RAM\n";
        return false;
    }

    const auto table_end = uint64_t{header.e_phoff} + sizeof(Elf32_Phdr) * header.e_phnum;
    if (header.e_phnum == 0 || header.e_phentsize != sizeof(Elf32_Phdr) ||
        file_size < 0 || table_end > static_cast<uint64_t>(file_size)) {
        std::cerr << "Invalid ELF program header table\n";
        return false;
    }

    std::vector<Elf32_Phdr> segments(header.e_phnum);
    elf.seekg(header.e_phoff);
    if (!elf.read(reinterpret_cast<char *>(segments.data()), sizeof(Elf32_Phdr) * segments.size())) {
        std::cerr << "Could not read ELF program headers\n";
        return false;
    }

    bool has_load_segment = false;
    bool has_executable_entry = false;
    for (const auto &segment : segments) {
        if (segment.p_type != PT_LOAD)
            continue;
        has_load_segment |= segment.p_memsz != 0;
        if (segment.p_filesz > segment.p_memsz ||
            (segment.p_filesz != 0 &&
             uint64_t{segment.p_offset} + segment.p_filesz > static_cast<uint64_t>(file_size)) ||
            uint64_t{segment.p_vaddr} + segment.p_memsz > memory_size()) {
            std::cerr << "ELF load segment exceeds the file or guest RAM\n";
            return false;
        }
        if ((segment.p_flags & PF_X) && header.e_entry >= segment.p_vaddr &&
            uint64_t{header.e_entry} + 4 <= uint64_t{segment.p_vaddr} + segment.p_filesz) {
            has_executable_entry = true;
        }
    }

    if (!has_load_segment) {
        std::cerr << "ELF has no loadable segments\n";
        return false;
    }
    if (!has_executable_entry) {
        std::cerr << "ELF entry is not in executable segment data\n";
        return false;
    }

    for (const auto &segment : segments) {
        if (segment.p_type == PT_LOAD && segment.p_filesz != 0 && !load_segment(elf, segment))
            return false;
    }

    entry = header.e_entry;
    return true;
}
