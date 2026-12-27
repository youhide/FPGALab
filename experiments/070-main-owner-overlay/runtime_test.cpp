// Native fixture: all platform calls are fakes. It never maps hardware.
#include "runtime.hpp"
#include <cassert>
#include <cstdint>
#include <thread>
#include <cstdio>

namespace {
unsigned reads = 0, writes = 0, gets = 0, selections = 0, releases = 0;
bool invalidate_on_read = false;
}
int is_fpga_ready(int) { ++gets; return 1; }
void EnableIO() { ++selections; }
void DisableIO() { ++releases; }
uint32_t fpgalab_owner_gpo() { return 0; }
uint32_t fpgalab_owner_gpi() {
    ++reads;
    if (invalidate_on_read) fpgalab_owner_invalidate();
    return 0;
}
void fpgalab_owner_write(uint32_t) { ++writes; }

int main() {
    for (unsigned i = 0; i < 1000; ++i) {
        fpgalab_owner_invalidate();
        fpgalab_owner_poll();
    }
    assert(!reads && !writes && !gets && !selections && !releases);
    assert(!fpgalab_owner_activate_explicit(false, "/unused", "/unused"));
    assert(!fpgalab_owner_activate_explicit(true, "relative", "/unused"));
    std::thread other([]{
        assert(!fpgalab_owner_activate_explicit(true, "/unused", "/unused"));
        fpgalab_owner_invalidate();
    });
    other.join();
    assert(!fpgalab_owner_activate_explicit(true, "/unused", "/unused"));
    assert(!reads && !writes && !gets && !selections && !releases);
    fpgalab_owner_poll();
    invalidate_on_read = true;
    // The selected fake port loses its lifecycle on the first read.
    // No stale payload, strobe or select restoration may follow.
    assert(!fpgalab_owner_activate_explicit(true, "/unused", "/unused"));
    assert(reads == 1 && selections == 1 && writes == 0 && releases == 0);
    fpgalab_owner_poll();
    invalidate_on_read = false;
    // An ACK that never arrives must be bounded, not a spin forever.
    assert(!fpgalab_owner_activate_explicit(true, "/unused", "/unused"));
    assert(selections == 2 && releases == 1 && reads <= 257 && writes >= 2);
    const auto prior = reads;
    assert(!fpgalab_owner_activate_explicit(true, "/unused", "/unused"));
    assert(reads == prior);
    std::printf("1000 inactive polls; foreign thread refused; lifecycle fence suppressed stale writes; stalled ACK bounded (%u reads total).\n", reads);
}
