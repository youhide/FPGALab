#pragma once
#include <cstdint>

// Report a terminal busy boundary exactly once until the next lifecycle
// transition. An idle observation never clears an already expired gate.
class DeferGate {
    static constexpr uint64_t limit_ms = 1000;
    uint64_t since_ = 0;
    bool deferred_ = false;
    bool expired_ = false;
public:
    void reset() { since_ = 0; deferred_ = expired_ = false; }
    bool observe(uint64_t now, bool idle) {
        if (expired_) return false;
        if (idle) { deferred_ = false; return false; }
        if (!deferred_) { deferred_ = true; since_ = now; return false; }
        if (now < since_ || now - since_ >= limit_ms) {
            expired_ = true;
            return true;
        }
        return false;
    }
};
