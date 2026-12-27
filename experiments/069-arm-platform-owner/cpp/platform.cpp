#include "platform.hpp"
#include <limits>
namespace lab {
PlatformOwner::PlatformOwner(PlatformOps hw,const std::string& launcher):hw_(hw),guest_({this,generation_cb,begin_cb,word_cb,end_cb},launcher){}
uint64_t PlatformOwner::generation_cb(void*p){return static_cast<PlatformOwner*>(p)->generation_;}
uint64_t PlatformOwner::monotonic_cb(void*p){auto&s=*static_cast<PlatformOwner*>(p);return s.hw_.monotonic_us(s.hw_.context);}
uint32_t PlatformOwner::output_cb(void*p){auto&s=*static_cast<PlatformOwner*>(p);return s.hw_.current_output(s.hw_.context);}
uint32_t PlatformOwner::input_cb(void*p){auto&s=*static_cast<PlatformOwner*>(p);return s.hw_.read_input(s.hw_.context);}
void PlatformOwner::write_cb(void*p,uint32_t v){auto&s=*static_cast<PlatformOwner*>(p);s.hw_.write_output(s.hw_.context,v);}
void PlatformOwner::fault(){enabled_=false;faulted_=true;}
bool PlatformOwner::begin_cb(void*p){
    auto&s=*static_cast<PlatformOwner*>(p);
    if(!s.enabled_||s.faulted_||s.selected_||!s.hw_.ready(s.hw_.context)){s.fault();return false;}
    if(!s.hw_.select_io(s.hw_.context)){s.fault();return false;}
    s.selected_=true;s.selected_generation_=s.generation_;return true;
}
bool PlatformOwner::word_cb(void*p,uint16_t v,uint16_t*r){
    auto&s=*static_cast<PlatformOwner*>(p);
    if(!s.selected_||!s.bounded_||s.selected_generation_!=s.generation_){s.fault();return false;}
    WordResult result=s.bounded_->transfer(v);
    if(result.status!=WordStatus::ok){s.fault();return false;}
    *r=result.value;return true;
}
bool PlatformOwner::end_cb(void*p){
    auto&s=*static_cast<PlatformOwner*>(p);
    if(!s.selected_){s.fault();return false;}
    s.selected_=false;
    // If the owner has observed a different/reset epoch or unready
    // hardware, do not blindly write its previous select state.
    if(s.selected_generation_!=s.generation_||!s.hw_.ready(s.hw_.context)){s.fault();return false;}
    if(!s.hw_.release_io(s.hw_.context)){s.fault();return false;}
    return true;
}
void PlatformOwner::reset_observed(uint64_t now){
    // Only call from the serialized platform boundary, not reentrantly
    // from an active selected transaction.
    if(selected_){fault();return;}
    enabled_=false;bounded_.reset();guest_.cancel(now);
    if(generation_==std::numeric_limits<uint64_t>::max()){exhausted_=true;fault();return;}
    ++generation_;faulted_=false;
}
bool PlatformOwner::activate(bool recognized){
    if(!recognized||exhausted_||faulted_||enabled_||selected_||guest_.running()||!hw_.ready(hw_.context))return false;
    bounded_.reset(new BoundedWord({this,generation_cb,monotonic_cb,output_cb,input_cb,write_cb},256,1000));
    enabled_=true;
    if(!begin_cb(this))return false;
    uint16_t marker=0,version=0;
    bool ok=word_cb(this,0xf6a0,&marker)&&word_cb(this,0,&version);
    bool released=end_cb(this);
    if(!ok||!released||marker!=0x464c||version!=3){fault();return false;}
    return true;
}
bool PlatformOwner::start_guest(const std::string& executable){
    return enabled_&&!faulted_&&!selected_&&guest_.start(executable);
}
void PlatformOwner::poll(uint64_t now){
    if(enabled_&&!hw_.ready(hw_.context)){reset_observed(now);fault();}
    guest_.poll(now);
    if(faulted_)guest_.cancel(now);
}
}
