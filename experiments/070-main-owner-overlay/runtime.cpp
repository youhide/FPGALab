#include "runtime.hpp"
#ifdef FPGALAB_OWNER_ENABLED
#include "platform.hpp"
#include "fpga_io.h"
#include "spi.h"
#include <atomic>
#include <chrono>
#include <limits>
#include <memory>
#include <thread>

// These callbacks are implemented next to the platform's existing GPO/GPI
// helpers. No additional mapping or independent SPI owner is introduced.
uint32_t fpgalab_owner_gpo();
uint32_t fpgalab_owner_gpi();
void fpgalab_owner_write(uint32_t);

namespace {
using Clock = std::chrono::steady_clock;
constexpr uint32_t exhausted = std::numeric_limits<uint32_t>::max();
std::atomic<uint32_t> lifecycle{1};
uint32_t observed = 1;
std::unique_ptr<lab::PlatformOwner> owner;
std::thread::id owner_thread;
bool owner_thread_known = false;

uint64_t micros(void*) {
    return std::chrono::duration_cast<std::chrono::microseconds>(
        Clock::now().time_since_epoch()).count();
}
bool current() {
    const auto epoch = lifecycle.load(std::memory_order_acquire);
    return epoch != exhausted && epoch == observed;
}
bool ready(void*) { return current() && is_fpga_ready(1); }
bool select_io(void*) {
    if (!ready(nullptr)) return false;
    EnableIO();
    return current();
}
bool release_io(void*) {
    if (!ready(nullptr)) return false;
    DisableIO();
    return current();
}
uint32_t output(void*) { return current() ? fpgalab_owner_gpo() : 0; }
uint32_t input(void*) {
    return current() ? fpgalab_owner_gpi() : (1u << 31);
}
void write(void*, uint32_t value) {
    if (current()) fpgalab_owner_write(value);
}
bool on_owner_thread() {
    return owner_thread_known && owner_thread == std::this_thread::get_id();
}
void observe() {
    const auto next = lifecycle.load(std::memory_order_acquire);
    if (next != observed) {
        if (owner) owner->reset_observed(micros(nullptr) / 1000);
        observed = next;
    }
}
}

void fpgalab_owner_invalidate() {
    auto old = lifecycle.load(std::memory_order_relaxed);
    while (old != exhausted &&
           !lifecycle.compare_exchange_weak(old, old + 1,
               std::memory_order_release, std::memory_order_relaxed)) {}
}

void fpgalab_owner_poll() {
    if (!owner_thread_known) {
        owner_thread = std::this_thread::get_id();
        owner_thread_known = true;
    }
    if (!on_owner_thread()) return;
    observe();
    if (owner) owner->poll(micros(nullptr) / 1000);
}

// There is deliberately no upstream call site for this entry point.
// A future activation policy must prove recognized-core identity and
// exclusive serialized platform access before it can call this.
bool fpgalab_owner_activate_explicit(bool recognized, const char* launcher,
                                    const char* guest) {
    if (!recognized || !launcher || !guest || launcher[0] != '/' ||
        guest[0] != '/' || !on_owner_thread() || !current()) return false;
    if (!owner) owner.reset(new lab::PlatformOwner(
        {nullptr, ready, select_io, release_io, micros, output, input, write},
        launcher));
    return owner->activate(true) && owner->start_guest(guest);
}
#endif
