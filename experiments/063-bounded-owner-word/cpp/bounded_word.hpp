#pragma once
#include <cstdint>
namespace lab {
enum class WordStatus { ok, timeout, reset, broken };
struct WordOps {
    void *context;
    uint64_t (*generation)(void *);
    uint64_t (*monotonic_us)(void *);
    uint32_t (*current_output)(void *);
    uint32_t (*read_input)(void *);
    void (*write_output)(void *,uint32_t);
};
struct WordResult { WordStatus status;uint16_t value;unsigned reads; };
// Owner-thread use only; callbacks are supplied by the existing bus owner.
// No register addresses, mapping, physical clock or hardware access here.
class BoundedWord {
    WordOps ops_;
    uint64_t epoch_;
    unsigned max_reads_;
    uint64_t deadline_us_;
    bool poisoned_=false;
public:
    BoundedWord(WordOps ops,unsigned max_reads,uint64_t deadline_us)
        :ops_(ops),epoch_(ops.generation(ops.context)),max_reads_(max_reads),deadline_us_(deadline_us){}
    WordResult transfer(uint16_t word);
    bool poisoned()const{return poisoned_;}
};
}
