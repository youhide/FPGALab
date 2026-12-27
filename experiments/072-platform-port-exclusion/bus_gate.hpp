#pragma once
#include <mutex>

namespace lab {
// A gate for the one platform port. Legacy calls preserve their nested
// call graph. An owner grant is nonblocking and cannot reenter a
// suspended legacy scope even on the same cooperative OS thread.
class BusGate {
    std::recursive_mutex mutex_;
    unsigned legacy_depth_ = 0;
    unsigned suspended_ = 0;
    bool owner_granted_ = false;
public:
    class Legacy {
        BusGate& gate_;
        std::lock_guard<std::recursive_mutex> lock_;
    public:
        explicit Legacy(BusGate& gate):gate_(gate),lock_(gate.mutex_) {
            ++gate_.legacy_depth_;
        }
        ~Legacy(){ --gate_.legacy_depth_; }
        Legacy(const Legacy&) = delete;
        Legacy& operator=(const Legacy&) = delete;
    };
    // Quiesce owner admission across long lifecycle paths without
    // holding a mutex over worker joins, file I/O, or process restart.
    class Suspend {
        BusGate& gate_;
    public:
        explicit Suspend(BusGate& gate):gate_(gate) {
            std::lock_guard<std::recursive_mutex> lock(gate_.mutex_);
            ++gate_.suspended_;
        }
        ~Suspend() {
            std::lock_guard<std::recursive_mutex> lock(gate_.mutex_);
            --gate_.suspended_;
        }
        Suspend(const Suspend&) = delete;
        Suspend& operator=(const Suspend&) = delete;
    };
    class Owner {
        BusGate& gate_;
        std::unique_lock<std::recursive_mutex> lock_;
    public:
        explicit Owner(BusGate& gate):gate_(gate),lock_(gate.mutex_,std::try_to_lock) {
            if (lock_.owns_lock()) {
                if (gate.legacy_depth_ || gate.suspended_ || gate.owner_granted_) lock_.unlock();
                else gate.owner_granted_ = true;
            }
        }
        ~Owner() { if (lock_.owns_lock()) gate_.owner_granted_ = false; }
        bool granted() const { return lock_.owns_lock(); }
        Owner(const Owner&) = delete;
        Owner& operator=(const Owner&) = delete;
    };
};
BusGate& platform_bus_gate();
}
#ifdef FPGALAB_OWNER_ENABLED
#define FPGALAB_LEGACY_SCOPE() lab::BusGate::Legacy fpgalab_legacy_scope(lab::platform_bus_gate())
#define FPGALAB_SUSPEND_SCOPE() lab::BusGate::Suspend fpgalab_suspend_scope(lab::platform_bus_gate())
#else
#define FPGALAB_SUSPEND_SCOPE() ((void)0)
#define FPGALAB_LEGACY_SCOPE() ((void)0)
#endif
