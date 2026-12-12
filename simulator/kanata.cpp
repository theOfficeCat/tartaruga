#include "Vtop__Dpi.h"
#include <iomanip>
#include <fstream>
#include <iostream>
#include <map>
#include <string>

std::ofstream kanata_file;
std::ofstream kanata_dbg_file;

enum Kanata_Stages {
    FETCH,
    DECODE,
    EXECUTE,
    MEMORY,
    WRITEBACK,
    NONE
};

std::map<int, std::string> stage_to_str = {
    {FETCH, "Fetch"},
    {DECODE, "Decode"},
    {EXECUTE, "Execute"},
    {MEMORY, "Memory"},
    {WRITEBACK, "Writeback"},
    {NONE, "None"}
};

static const char stage_names[] = {'F', 'D', 'E', 'M', 'W'};
std::map <int, Kanata_Stages> instruction_stage;
static int next_retire_id;

static Kanata_Stages current_stage(int id) {
    const auto entry = instruction_stage.find(id);
    return entry == instruction_stage.end() ? NONE : entry->second;
}

static bool advance_stage(int id, bool valid, Kanata_Stages stage) {
    auto entry = instruction_stage.find(id);
    if (!valid || entry == instruction_stage.end() || entry->second >= stage)
        return false;

    kanata_file << "E\t" << id << "\t0\t" << stage_names[entry->second] << '\n';
    kanata_file << "S\t" << id << "\t0\t" << stage_names[stage] << '\n';
    entry->second = stage;
    return true;
}

static void end_instruction(int id, Kanata_Stages stage, bool flushed) {
    kanata_file << "E\t" << id << "\t0\t" << stage_names[stage] << '\n';
    kanata_file << "R\t" << id << '\t' << (flushed ? 0 : next_retire_id++)
                << '\t' << (flushed ? 1 : 0) << '\n';
}

static void flush_instructions() {
    for (const auto& [id, stage] : instruction_stage)
        end_instruction(id, stage, true);
    instruction_stage.clear();
}

extern "C" bool init_kanata(const std::string &path) {
    kanata_file.open(path);
    if (!kanata_file) {
        std::cerr << "Could not open Kanata log: " << path << '\n';
        return false;
    }

    kanata_dbg_file.open("kanata_dbg.log");
    if (!kanata_dbg_file) {
        std::cerr << "Could not open Kanata debug log: kanata_dbg.log\n";
        return false;
    }

    kanata_file << "Kanata\t0004" << std::endl;
    kanata_file << "C=\t0" << std::endl;

    instruction_stage.clear();
    next_retire_id = 0;

    kanata_dbg_file << "Kanata Debug Log" << std::endl;
    if (!kanata_file)
        std::cerr << "Could not write Kanata log: " << path << '\n';
    if (!kanata_dbg_file)
        std::cerr << "Could not write Kanata debug log: kanata_dbg.log\n";
    return kanata_file && kanata_dbg_file;
}

extern "C" void print_kanata(
    svLogic valid_fetch,
    svLogic valid_decode,
    svLogic valid_execute,
    svLogic valid_memory,
    svLogic valid_writeback,
    svLogic valid_commit,

    int id_fetch,
    int id_decode,
    int id_execute,
    int id_memory,
    int id_writeback,
    int id_commit,

    int pc_decode,
    int instr_decode,

    svLogic flush
) {
    kanata_file << "C\t1" << std::endl;

    kanata_dbg_file << "----------------------------------------" << std::endl;

    kanata_dbg_file << "Cycle Update:" << std::endl;

    const auto prev_curr_fetch = current_stage(id_fetch);
    const auto prev_curr_decode = current_stage(id_decode);
    const auto prev_curr_execute = current_stage(id_execute);
    const auto prev_curr_memory = current_stage(id_memory);
    const auto prev_curr_writeback = current_stage(id_writeback);
    const auto prev_curr_commit = current_stage(id_commit);

    kanata_dbg_file << "  Fetch ID: " << id_fetch << " Prev Stage: " << stage_to_str[prev_curr_fetch] << " Valid: " << (valid_fetch == sv_1) << std::endl;
    kanata_dbg_file << "  Decode ID: " << id_decode << " Prev Stage: " << stage_to_str[prev_curr_decode] << " Valid: " << (valid_decode == sv_1) << std::endl;
    kanata_dbg_file << "  \t PC: " << std::hex << std::setfill('0')
                   << "0x" << std::setw(8) << pc_decode
                   << " Instr: "
                   << "0x" << std::setw(8) << instr_decode << std::dec << std::endl;
    kanata_dbg_file << "  Execute ID: " << id_execute << " Prev Stage: " << stage_to_str[prev_curr_execute] << " Valid: " << (valid_execute == sv_1) << std::endl;
    kanata_dbg_file << "  Memory ID: " << id_memory << " Prev Stage: " << stage_to_str[prev_curr_memory] << " Valid: " << (valid_memory == sv_1) << std::endl;
    kanata_dbg_file << "  Writeback ID: " << id_writeback << " Prev Stage: " << stage_to_str[prev_curr_writeback] << " Valid: " << (valid_writeback == sv_1) << std::endl;
    kanata_dbg_file << "  Commit ID: " << id_commit << " Prev Stage: " << stage_to_str[prev_curr_commit] << " Valid: " << (valid_commit == sv_1) << std::endl;

    kanata_dbg_file << std::endl;

    kanata_dbg_file << "  Flush: " << (flush == sv_1) << std::endl;

    if (valid_commit == sv_1 && prev_curr_commit != NONE) {
        end_instruction(id_commit, prev_curr_commit, false);
        instruction_stage.erase(id_commit);
    }

    if (flush == sv_1) {
        flush_instructions();
        return;
    }

    if (valid_fetch == sv_1 && prev_curr_fetch == NONE) {
        instruction_stage.emplace(id_fetch, FETCH);
        kanata_file << "I\t" << id_fetch << '\t' << id_fetch << "\t0\n";
        kanata_file << "S\t" << id_fetch << "\t0\tF\n";
    }

    if (advance_stage(id_decode, valid_decode == sv_1, DECODE)) {
        kanata_file << "L\t" << id_decode << "\t0\t"
                    << std::hex << std::setfill('0')
                    << "0x" << std::setw(8) << pc_decode << " "
                    << "0x" << std::setw(8) << instr_decode << std::dec << '\n';
    }

    advance_stage(id_execute, valid_execute == sv_1, EXECUTE);
    advance_stage(id_memory, valid_memory == sv_1, MEMORY);
    advance_stage(id_writeback, valid_writeback == sv_1, WRITEBACK);
}

extern "C" bool close_kanata(const std::string &path) {
    flush_instructions();
    kanata_file.close();
    kanata_dbg_file.close();
    if (!kanata_file)
        std::cerr << "Could not write Kanata log: " << path << '\n';
    if (!kanata_dbg_file)
        std::cerr << "Could not write Kanata debug log: kanata_dbg.log\n";
    return kanata_file && kanata_dbg_file;
}
