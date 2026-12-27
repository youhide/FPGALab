#include "runtime.hpp"
#include "defer_gate.hpp"
#include <cassert>
#include <cstdint>
#include <cstdio>
#include <thread>
namespace {
constexpr uint32_t strobe = 1u << 17, io = 1u << 20;
uint32_t gpo = 0;
unsigned reads = 0, writes = 0, gets = 0, selections = 0, releases = 0;
bool invalidate_on_read = false;
}
int is_fpga_ready(int) { ++gets; return 1; }
void EnableIO() { ++selections; gpo |= io; }
void DisableIO() { ++releases; gpo &= ~io; }
uint32_t fpgalab_owner_gpo() { return gpo; }
uint32_t fpgalab_owner_gpi() {
    ++reads;
    if (invalidate_on_read) fpgalab_owner_invalidate();
    return 0;
}
void fpgalab_owner_write(uint32_t x) { ++writes; gpo = x; }

int main() {
    DeferGate gate;
    assert(!gate.observe(10, false));
    assert(!gate.observe(1009, false));
    assert(gate.observe(1010, false));
    assert(!gate.observe(1011, false));
    assert(!gate.observe(1012, true));
    assert(!gate.observe(2000, false));
    gate.reset();
    assert(!gate.observe(3000, false));
    assert(!gate.observe(3500, true));
    assert(!gate.observe(4000, false));
    assert(gate.observe(3999, false));
    puts("PASS one-shot 1000ms defer limit, idle recovery and regressed clock");
    for (unsigned i = 0; i < 1000; ++i) fpgalab_owner_poll();
    assert(!reads && !writes && !gets && !selections && !releases);
    // All nonzero combinations of select/strobe bits must be refused.
    for (uint32_t mask = 1; mask < 16; ++mask) {
        gpo = mask << 17;
        const auto prior = gpo;
        assert(!fpgalab_owner_activate_explicit(true, "/unused", "/unused"));
        assert(gpo == prior);
    }
    assert(!reads && !writes && !gets && !selections && !releases);
    gpo = 0;
    std::thread other([]{
        fpgalab_owner_poll();
        assert(!fpgalab_owner_activate_explicit(true, "/unused", "/unused"));
    });
    other.join();
    assert(!reads && !writes && !gets && !selections && !releases);
    invalidate_on_read = true;
    assert(!fpgalab_owner_activate_explicit(true, "/unused", "/unused"));
    assert(reads == 1 && selections == 1 && writes == 0 && releases == 0);
    // The simulated platform performs the reset; the owner cannot restore
    // select or payload bits from the invalidated generation.
    gpo = 0;
    fpgalab_owner_poll();
    invalidate_on_read = false;
    assert(!fpgalab_owner_activate_explicit(true, "/unused", "/unused"));
    assert(selections == 2 && releases == 1 && reads <= 257 && writes >= 2);
    assert((gpo & (io | strobe)) == 0);
    auto before = reads;
    assert(!fpgalab_owner_activate_explicit(true, "/unused", "/unused"));
    assert(reads == before);
    puts("PASS inactive owner, 15 occupied/strobed masks refused without any transfer; foreign thread and stale lifecycle fenced; ACK bounded");
}
