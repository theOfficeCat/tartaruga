#include <svdpi.h>
#include <iostream>
#include <iomanip>
#include <fstream>

std::ofstream commit_file;

extern "C" bool init_commit(const std::string &path) {
    commit_file.open(path);
    if (!commit_file)
        std::cerr << "Could not open commit log: " << path << '\n';
    return static_cast<bool>(commit_file);
}

extern "C" void print_commit(int pc, int instr, int result) {
    commit_file << std::hex << std::setfill('0')
              << "PC: 0x" << std::setw(8) << pc
              << " : 0x" << std::setw(8) << instr << std::endl
              << "\tresult: 0x" << std::setw(8) << result << std::endl;
}

extern "C" bool close_commit() {
    commit_file.close();
    return static_cast<bool>(commit_file);
}
