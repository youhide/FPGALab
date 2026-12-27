#include "bounded_word.hpp"
namespace lab {
namespace {
constexpr uint32_t Strobe=1u<<17;
constexpr uint32_t Unready=1u<<31;
constexpr uint32_t Payload=0xffffu;
}
WordResult BoundedWord::transfer(uint16_t word){
    unsigned reads=0;
    const auto failed=[&](WordStatus status){poisoned_=true;return WordResult{status,0,reads};};
    const auto same_epoch=[&](){return ops_.generation(ops_.context)==epoch_;};
    if(poisoned_||!max_reads_||!deadline_us_)return failed(WordStatus::broken);
    if(!same_epoch())return failed(WordStatus::reset);
    uint64_t start=ops_.monotonic_us(ops_.context),last=start;
    auto budget=[&](){
        uint64_t now=ops_.monotonic_us(ops_.context);
        if(now<last)return false;
        last=now;
        return reads<max_reads_&&now-start<deadline_us_;
    };
    uint32_t input=0;
    auto sample=[&](){
        if(!same_epoch())return WordStatus::reset;
        if(!budget())return WordStatus::timeout;
        input=ops_.read_input(ops_.context);++reads;
        if(!same_epoch()||(input&Unready))return WordStatus::reset;
        return WordStatus::ok;
    };
    auto status=sample();
    if(status!=WordStatus::ok)return failed(status);
    uint32_t previous=ops_.current_output(ops_.context);
    if(!same_epoch())return failed(WordStatus::reset);
    // Do not adopt an already-active strobe or an old asserted ACK.
    if((previous&Strobe)||(input&Strobe))return failed(WordStatus::broken);
    uint32_t base=(previous&~(Payload|Strobe))|word;
    ops_.write_output(ops_.context,base);
    if(!same_epoch())return failed(WordStatus::reset);
    ops_.write_output(ops_.context,base|Strobe);
    if(!same_epoch())return failed(WordStatus::reset);
    do{
        status=sample();
        if(status!=WordStatus::ok){
            // Never write old output bits after owner generation/readiness
            // is lost. In the same ready epoch, lower our stalled strobe.
            if(status==WordStatus::timeout&&same_epoch()){
                ops_.write_output(ops_.context,base);
                if(!same_epoch())return failed(WordStatus::reset);
            }
            return failed(status);
        }
    }while(!(input&Strobe));
    if(!same_epoch())return failed(WordStatus::reset);
    ops_.write_output(ops_.context,base);
    if(!same_epoch())return failed(WordStatus::reset);
    do{
        status=sample();
        if(status!=WordStatus::ok)return failed(status);
    }while(input&Strobe);
    return {WordStatus::ok,uint16_t(input),reads};
}
}
