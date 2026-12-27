#include "supervisor.hpp"
#include <cassert>
#include <chrono>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <fcntl.h>
#include <sys/socket.h>
#include <sys/wait.h>
#include <signal.h>
#include <unistd.h>
#include <thread>
using namespace lab;
struct Fake{uint64_t epoch=1;unsigned begins=0,ends=0;bool selected=false;};
uint64_t generation(void*p){return static_cast<Fake*>(p)->epoch;}
bool begin(void*p){auto&f=*static_cast<Fake*>(p);assert(!f.selected);f.selected=true;++f.begins;return true;}
bool word(void*,uint16_t w,uint16_t*v){*v=w;return true;}
bool end(void*p){auto&f=*static_cast<Fake*>(p);assert(f.selected);f.selected=false;++f.ends;return true;}
int child(){
    // Only ordinary stdio and explicitly inherited endpoint can be open.
    for(int fd=4;fd<256;++fd)assert(fcntl(fd,F_GETFD)==-1);
    unsigned char req[28]{},reply[28]{};memcpy(req,"FL62",4);req[7]=1;
    if(send(3,req,28,MSG_NOSIGNAL)!=28||read(3,reply,28)!=28||reply[16]!=0)return 42;
    req[7]=2;memcpy(req+8,reply+8,8);req[16]=2;req[20]=0xf6;req[21]=0xa0;
    if(send(3,req,28,MSG_NOSIGNAL)!=28||read(3,reply,28)!=28||reply[16]!=0)return 42;
    assert(reply[20]==0xf6&&reply[21]==0xa0);
    close(3);return 0;
}
int main(int argc,char **argv){
    if(argc==2&&!strcmp(argv[1],"3"))return child();
    assert(argc==3);std::string stuck=argv[1],launcher=argv[2];
    char self[4096];ssize_t n=readlink("/proc/self/exe",self,sizeof(self)-1);assert(n>0);self[n]=0;
    // Deliberately non-CLOEXEC parent descriptor must not leak.
    int base=open("/dev/null",O_RDONLY);assert(base>=3);int sentinel=fcntl(base,F_DUPFD,200);assert(sentinel>=200);close(base);
    Fake f;GuestSupervisor supervisor({&f,generation,begin,word,end},launcher);
    assert(!supervisor.start("relative"));
    assert(supervisor.start(self));assert(!supervisor.start(self));
    auto t=std::chrono::steady_clock::now();
    auto now=[&](){return uint64_t(std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now()-t).count());};
    for(int i=0;i<100;++i){supervisor.poll(now(),false);assert(!f.selected&&f.begins==0);std::this_thread::sleep_for(std::chrono::microseconds(100));}
    assert(supervisor.running());
    while(supervisor.running()){supervisor.poll(now());assert(!f.selected);assert(now()<4000);std::this_thread::sleep_for(std::chrono::microseconds(100));}
    assert(supervisor.launches()==1&&supervisor.reaped()==1&&f.begins==1&&f.ends==1);assert(WIFEXITED(supervisor.last_status())&&WEXITSTATUS(supervisor.last_status())==0);
    assert(!supervisor.start(self)); // never adopt old state after guest quit
    ++f.epoch;assert(supervisor.start(self));
    while(supervisor.running()){supervisor.poll(now());assert(!f.selected);assert(now()<4000);std::this_thread::sleep_for(std::chrono::microseconds(100));}
    assert(supervisor.launches()==2&&supervisor.reaped()==2&&f.begins==2&&f.ends==2);assert(WIFEXITED(supervisor.last_status())&&WEXITSTATUS(supervisor.last_status())==0);
    // Owner generation change closes the already-spawned old endpoint;
    // no automatic replacement and no old-generation restart.
    ++f.epoch;assert(supervisor.start(self));++f.epoch;supervisor.poll(now(),false);
    while(supervisor.running()){supervisor.poll(now());assert(!f.selected);assert(now()<4000);std::this_thread::sleep_for(std::chrono::microseconds(100));}
    assert(supervisor.launches()==3&&supervisor.reaped()==3&&f.begins==2);
    assert(WIFEXITED(supervisor.last_status())&&WEXITSTATUS(supervisor.last_status())==42);
    // A deliberately non-cooperative child is terminated after bounded
    // shutdown intervals. This process is owned exclusively by this fixture.
    assert(supervisor.start(stuck));
    std::this_thread::sleep_for(std::chrono::milliseconds(150));
    uint64_t cancel_at=now();supervisor.cancel(cancel_at);
    supervisor.poll(cancel_at+1000,false);supervisor.poll(cancel_at+2000,false);
    while(supervisor.running()){supervisor.poll(cancel_at+2001,false);assert(now()<4000);std::this_thread::sleep_for(std::chrono::microseconds(100));}
    assert(supervisor.launches()==4&&supervisor.reaped()==4);
    assert(WIFSIGNALED(supervisor.last_status())&&WTERMSIG(supervisor.last_status())==SIGKILL);
    close(sentinel);
    puts("PASS: 100 reap-only polls deferred all requests; two fresh guest transactions released; third old generation invalidated/reaped; non-cooperative fourth child terminated; no automatic restart");
}
