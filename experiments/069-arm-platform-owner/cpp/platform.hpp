#pragma once
#include "../../063-bounded-owner-word/cpp/bounded_word.hpp"
#include "../../068-portable-guest-launcher/cpp/supervisor.hpp"
#include <memory>
namespace lab {
struct PlatformOps {
    void *context;
    bool (*ready)(void *);
    bool (*select_io)(void *);
    bool (*release_io)(void *);
    uint64_t (*monotonic_us)(void *);
    uint32_t (*current_output)(void *);
    uint32_t (*read_input)(void *);
    void (*write_output)(void *,uint32_t);
};
// Same owner thread as ordinary platform operations. Lifecycle hooks
// are explicit; never infer a recognized core from an arbitrary response.
class PlatformOwner {
    PlatformOps hw_;
    uint64_t generation_=1, selected_generation_=0;
    bool enabled_=false,selected_=false,faulted_=false,exhausted_=false;
    std::unique_ptr<BoundedWord> bounded_;
    GuestSupervisor guest_;
    static uint64_t generation_cb(void*);
    static bool begin_cb(void*);
    static bool word_cb(void*,uint16_t,uint16_t*);
    static bool end_cb(void*);
    static uint64_t monotonic_cb(void*);
    static uint32_t output_cb(void*);
    static uint32_t input_cb(void*);
    static void write_cb(void*,uint32_t);
    void fault();
public:
    PlatformOwner(PlatformOps hw,const std::string& launcher);
    // Call from serialized platform lifecycle path (before reset/reload).
    void reset_observed(uint64_t now_ms);
    // Explicitly recognized and quiescent core only; ID is read-only
    // confirmation, not a discovery scan of unrelated cores.
    bool activate(bool recognized_v3);
    bool start_guest(const std::string& executable);
    void poll(uint64_t now_ms);
    bool faulted()const{return faulted_;}
    bool selected()const{return selected_;}
    bool guest_running()const{return guest_.running();}
    uint64_t generation()const{return generation_;}
    unsigned reaped()const{return guest_.reaped();}
    int guest_status()const{return guest_.last_status();}
};
}
