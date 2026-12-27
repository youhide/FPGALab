#include "../cpp/platform.hpp"
#include <cassert>
#include <chrono>
#include <cstdio>
#include <cstring>
#include <sys/socket.h>
#include <sys/wait.h>
#include <unistd.h>
#include <thread>
using namespace lab;
constexpr uint32_t STROBE=1u<<17;
struct Fake{
    bool ready=true,selected=false,stuck=false,wrong_core=false,arm_fault=false;
    unsigned begins=0,ends=0,reads=0,words=0,stage=0;
    uint64_t now=0;
    uint32_t out=0;uint16_t reply=0;
};
bool ready(void*p){return static_cast<Fake*>(p)->ready;}
bool select(void*p){auto&f=*static_cast<Fake*>(p);assert(!f.selected);f.selected=true;++f.begins;f.stage=0;return true;}
bool release(void*p){auto&f=*static_cast<Fake*>(p);assert(f.selected&&!(f.out&STROBE));f.selected=false;++f.ends;return true;}
uint64_t clock_us(void*p){return static_cast<Fake*>(p)->now;}
uint32_t out(void*p){return static_cast<Fake*>(p)->out;}
uint32_t in(void*p){auto&f=*static_cast<Fake*>(p);++f.now;++f.reads;
    if(!f.ready)return 1u<<31;
    return ((f.out&STROBE)&&!f.stuck?STROBE:0)|f.reply;
}
void write_output(void*p,uint32_t v){auto&f=*static_cast<Fake*>(p);assert(f.selected);
    if((v&STROBE)&&!(f.out&STROBE)){
        ++f.words;
        if(f.arm_fault)f.stuck=true;
        f.reply=f.stage++==0?0x464c:uint16_t(f.wrong_core?2:3);
    }
    f.out=v;
}
PlatformOps ops(Fake&f){return {&f,ready,select,release,clock_us,out,in,write_output};}
int child(){
    unsigned char req[28]{},reply[28]{};memcpy(req,"FL62",4);req[7]=1;
    if(send(3,req,28,MSG_NOSIGNAL)!=28||read(3,reply,28)!=28||reply[16]!=0)return 42;
    req[7]=2;memcpy(req+8,reply+8,8);req[16]=2;req[20]=0xf6;req[21]=0xa0;
    if(send(3,req,28,MSG_NOSIGNAL)!=28||read(3,reply,28)!=28)return 42;
    if(reply[16]!=0)return 43;
    assert(reply[20]==0x46&&reply[21]==0x4c&&reply[22]==0&&reply[23]==3);return 0;
}
int main(int argc,char**argv){
    if(argc==2&&!strcmp(argv[1],"3"))return child();
    assert(argc==1);
    char self[4096];ssize_t n=readlink("/proc/self/exe",self,sizeof(self)-1);assert(n>0);self[n]=0;
    Fake f;PlatformOwner platform(ops(f));auto start=std::chrono::steady_clock::now();
    auto now=[&](){return uint64_t(std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now()-start).count());};
    auto run=[&](){while(platform.guest_running()){platform.poll(now());assert(!platform.selected());assert(now()<5000);std::this_thread::sleep_for(std::chrono::microseconds(100));}};
    assert(!platform.activate(false)&&f.begins==0);
    f.wrong_core=true;assert(!platform.activate(true)&&platform.faulted()&&f.begins==1&&f.ends==1);
    assert(!platform.start_guest(self));
    platform.reset_observed(now());f.wrong_core=false;
    assert(platform.activate(true));assert(platform.start_guest(self));run();
    assert(WIFEXITED(platform.guest_status())&&WEXITSTATUS(platform.guest_status())==0);
    assert(!platform.start_guest(self)); // explicit reset generation required
    platform.reset_observed(now());assert(platform.activate(true));
    unsigned before=f.reads,old_begins=f.begins;
    f.arm_fault=true;assert(platform.start_guest(self));run();
    assert(platform.faulted()&&!platform.selected()&&!f.selected&&f.begins==old_begins+1&&f.begins==f.ends);
    assert(f.reads-before<=256);assert(!platform.activate(true)&&!platform.start_guest(self));
    f.arm_fault=false;f.stuck=false;platform.reset_observed(now());assert(platform.activate(true));
    assert(platform.start_guest(self));run();assert(WIFEXITED(platform.guest_status())&&WEXITSTATUS(platform.guest_status())==0);
    f.ready=false;platform.poll(now());assert(platform.faulted()&&!platform.start_guest(self));
    assert(platform.reaped()==3&&f.begins==f.ends&&!f.selected);
    printf("PASS: explicit recognized core, wrong version rejected, two good supervised guests, one stuck ACK fault isolated, readiness loss blocks restart; %u acquisitions and %u releases\n",f.begins,f.ends);
}
