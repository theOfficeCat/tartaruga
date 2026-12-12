#include "Vtop.h"
#include "verilated.h"
#include "verilated_fst_c.h"
#include <cstdint>
#include <iostream>
#include <cstdlib>
#include <memory>
#include <string>

extern "C" bool load_data(const char* path);
extern "C" bool init_commit(const std::string &path);
extern "C" bool close_commit();

extern "C" bool init_kanata(const std::string &path);
extern "C" bool close_kanata(const std::string &path);

extern bool load_elf(const char *path, uint32_t &entry);
extern bool write_mem_dump(const char* path);

vluint64_t main_time = 0;
double sc_time_stamp() { return main_time; }

int main(int argc, char **argv) {
    Verilated::commandArgs(argc, argv);

    if (argc < 2) {
        std::cerr << "No program to execute" << std::endl;
        return 1;
    }

    std::cerr << argv[1] << std::endl;

    //load_data(argv[1]);
    uint32_t entry;
    if (!load_elf(argv[1], entry)) {
        std::cerr << "Failed to load ELF file: " << argv[1] << std::endl;
        return 1;
    }
    const std::string commit_path = std::string(argv[1]) + ".commit";
    const std::string kanata_path = std::string(argv[1]) + ".kanata";
    if (!init_commit(commit_path) || !init_kanata(kanata_path))
        return EXIT_FAILURE;

    Verilated::traceEverOn(true); // activa trazas globales antes del eval

    auto top = std::make_unique<Vtop>();
    std::unique_ptr<VerilatedFstC> tfp;

    const char* env_trace = std::getenv("GEN_TRACE");
    bool gen_trace = (env_trace && std::string(env_trace) == "1");

    if (gen_trace) {
        tfp = std::make_unique<VerilatedFstC>();
        top->trace(tfp.get(), 99);   // profundidad alta
        tfp->open("trace.fst");
        if (!tfp->isOpen()) {
            std::cerr << "Could not open waveform trace: trace.fst\n";
            return EXIT_FAILURE;
        }
        std::cout << "[sim] Trazas FST habilitadas (trace.fst)\n";
    }

    // Inicializa señales
    top->clk_i   = 0;
    top->reset_pc_i = entry;
    top->rstn_i = 0; // suponiendo reset activo bajo

    // Ciclos de reset
    for (int i = 0; i < 11; i++) {
        top->clk_i = !top->clk_i;
        top->eval();
        if (gen_trace) tfp->dump(main_time);
        main_time++;
    }
    top->rstn_i = 1; // libera reset

    // Bucle principal de simulación
    //const uint64_t max_cycles = 10000; // límite de seguridad
    //for (uint64_t cycle = 0; cycle < max_cycles && !Verilated::gotFinish(); ++cycle) {
    // A cold load can wait for four older stores, each with a fill and a
    // write-through, before fetching its own line. Allow for that latency.
    constexpr uint32_t max_cycles_without_commit = 256;
    uint32_t cycles_without_commit = 0;
    uint32_t total_cycles = 0;
    uint32_t commited_instructions = 0;
    while (!Verilated::gotFinish() && cycles_without_commit <= max_cycles_without_commit) {
        // clock negativo
        top->clk_i = 0;
        top->eval();
        if (gen_trace) tfp->dump(main_time);
        main_time++;

        total_cycles++;
        if (top->commit_valid_o == 1) {
            cycles_without_commit = 0;
            commited_instructions++;
        } else {
            cycles_without_commit++;
        }

        // clock positivo
        top->clk_i = 1;
        top->eval();
        if (gen_trace) tfp->dump(main_time);
        main_time++;


        // condición de parada opcional (por ejemplo, una señal done)
        // if (top->done) break;
    }

    std::cout << "[sim] Finished at cycle " << main_time/2 << std::endl;

    std::cout << "[sim] Total cycles: " << total_cycles << std::endl;
    std::cout << "[sim] Committed instructions: " << commited_instructions << std::endl;
    std::cout << "[sim] IPC: " << (double)commited_instructions / total_cycles << std::endl;
    std::cout << "[sim] CPI: " << (double)total_cycles / commited_instructions << std::endl;

    const bool success = Verilated::gotFinish() && top->execution_succeeded_o;
    if (!Verilated::gotFinish()) {
        std::cout << "[sim] Execution killed after more than " << max_cycles_without_commit
                  << " cycles without committing instructions\n";
    }

    const bool memory_dump_written = write_mem_dump("memory_dump.txt");

    // Cierra traza y limpia
    if (gen_trace)
        tfp->close();
    top->final();

    const bool commit_written = close_commit();
    if (!commit_written)
        std::cerr << "Could not write commit log: " << commit_path << '\n';
    const bool kanata_written = close_kanata(kanata_path);

    return success && memory_dump_written && commit_written && kanata_written
        ? EXIT_SUCCESS : EXIT_FAILURE;
}
