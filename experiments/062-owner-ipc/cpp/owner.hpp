#pragma once
#include <array>
#include <cstddef>
#include <cstdint>

namespace lab {
struct Ops {
    void *context;
    uint64_t (*generation)(void *);
    bool (*begin)(void *);
    bool (*word)(void *,uint16_t,uint16_t *);
    bool (*end)(void *);
};

// Service exactly one connected local stream from the existing platform
// owner thread. No background MMIO thread, no device mapping.
class OwnerSession {
    static constexpr size_t Size=28;
    int fd_;
    Ops ops_;
    std::array<uint8_t,Size> rx_{}, tx_{};
    size_t rx_used_=0, tx_used_=Size;
    uint32_t next_id_=1;
    uint64_t epoch_=0, partial_since_=0, reply_since_=0, last_poll_=0;
    bool attached_=false, closed_=false, close_after_reply_=false, clock_seen_=false;
    void process(uint64_t now_ms);
    void close_session();
public:
    OwnerSession(int connected_fd,Ops ops):fd_(connected_fd),ops_(ops){}
    ~OwnerSession();
    OwnerSession(const OwnerSession&)=delete;
    OwnerSession& operator=(const OwnerSession&)=delete;
    // Nonblocking socket access, at most one fixed-size request and one
    // four-word transaction per call. now_ms must be monotonic.
    bool poll(uint64_t now_ms);
};
}
