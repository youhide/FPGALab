#include "../cpp/bounded_word.hpp"
#include <cassert>
#include <cstdio>
#include <vector>
using namespace lab;
constexpr uint32_t STROBE=1u<<17,UNREADY=1u<<31;
struct Mock {
    uint32_t out=0x812c0000;
    uint64_t epoch=9,time=0;
    unsigned reads=0,change_at_read=0,change_at_write=0,step_us=1;
    bool backwards=false;
    std::vector<uint32_t> inputs,writes;
};
uint64_t gen(void*p){return static_cast<Mock*>(p)->epoch;}
uint64_t now(void*p){auto&m=*static_cast<Mock*>(p);if(m.backwards&&m.reads>=2)return 0;return m.time;}
uint32_t out(void*p){return static_cast<Mock*>(p)->out;}
uint32_t in(void*p){auto&m=*static_cast<Mock*>(p);++m.reads;m.time+=m.step_us;if(m.reads==m.change_at_read)++m.epoch;
    return m.inputs.empty()?0:m.inputs[(m.reads<=m.inputs.size()?m.reads:m.inputs.size())-1];}
void write(void*p,uint32_t v){auto&m=*static_cast<Mock*>(p);m.out=v;m.writes.push_back(v);if(m.writes.size()==m.change_at_write)++m.epoch;}
WordOps ops(Mock&m){return {&m,gen,now,out,in,write};}
int main(){
    {Mock m;m.inputs={0,0,STROBE,STROBE,0xabcd};BoundedWord w(ops(m),10,100);
     auto r=w.transfer(0x1234);assert(r.status==WordStatus::ok&&r.value==0xabcd&&r.reads==5&&!w.poisoned());
     assert((m.writes==std::vector<uint32_t>{0x812c1234,0x812e1234,0x812c1234}));}
    {Mock m;m.inputs={0};BoundedWord w(ops(m),8,100);auto r=w.transfer(1);
     assert(r.status==WordStatus::timeout&&r.reads==8&&w.poisoned()&&m.writes.size()==3&&!(m.out&STROBE));
     auto writes=m.writes.size();assert(w.transfer(2).status==WordStatus::broken&&m.writes.size()==writes);}
    {Mock m;m.inputs={0,STROBE};BoundedWord w(ops(m),8,100);auto r=w.transfer(1);
     assert(r.status==WordStatus::timeout&&r.reads==8&&m.writes.size()==3&&!(m.out&STROBE));}
    {Mock m;m.inputs={STROBE};BoundedWord w(ops(m),8,100);assert(w.transfer(0).status==WordStatus::broken&&m.writes.empty());}
    {Mock m;m.out|=STROBE;BoundedWord w(ops(m),8,100);assert(w.transfer(0).status==WordStatus::broken&&m.writes.empty());}
    for(unsigned n=1;n<=5;++n){
        Mock m;m.inputs={0,0,STROBE,STROBE,0x1234};m.change_at_read=n;BoundedWord w(ops(m),10,100);
        auto r=w.transfer(0);assert(r.status==WordStatus::reset&&r.reads==n&&w.poisoned());
        unsigned expected=n==1?0:n<=3?2:3;
        assert(m.writes.size()==expected); // no stale cleanup after reset
    }
    for(unsigned n=1;n<=3;++n){
        Mock m;m.inputs={0,STROBE,0};m.change_at_write=n;BoundedWord w(ops(m),10,100);
        assert(w.transfer(0).status==WordStatus::reset&&m.writes.size()==n);
    }
    for(unsigned n=1;n<=5;++n){
        Mock m;m.inputs={0,0,STROBE,STROBE,0};m.inputs[n-1]|=UNREADY;BoundedWord w(ops(m),10,100);
        assert(w.transfer(0).status==WordStatus::reset&&m.reads==n);
        unsigned expected=n==1?0:n<=3?2:3;assert(m.writes.size()==expected);
    }
    {Mock m;m.step_us=10;BoundedWord w(ops(m),100,25);auto r=w.transfer(1);assert(r.status==WordStatus::timeout&&r.reads==3);}
    {Mock m;m.backwards=true;BoundedWord w(ops(m),100,100);auto r=w.transfer(1);assert(r.status==WordStatus::timeout&&r.reads==2);}
    {Mock m;BoundedWord w(ops(m),0,100);assert(w.transfer(0).status==WordStatus::broken&&m.writes.empty());}
    printf("PASS: bounded ACK assertion/deassertion, stale strobe/ACK, 8 generation changes, 5 readiness losses, time/read budget and terminal poison\n");
}
