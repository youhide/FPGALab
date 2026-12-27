#include "../cpp/bounded_word.hpp"
#include "../../062-owner-ipc/cpp/owner.hpp"
#include <cassert>
#include <cstdio>
#include <cstring>
#include <sys/socket.h>
#include <unistd.h>
using namespace lab;
struct Fake {uint64_t generation=1;unsigned reads=0,begin_count=0,end_count=0,writes=0;uint32_t output=0;bool selected=false;};
uint64_t generation(void*p){return static_cast<Fake*>(p)->generation;}
uint64_t now(void*p){return static_cast<Fake*>(p)->reads;}
uint32_t out(void*p){return static_cast<Fake*>(p)->output;}
uint32_t in(void*p){++static_cast<Fake*>(p)->reads;return 0;} // ACK never asserts.
void write_output(void*p,uint32_t v){auto&f=*static_cast<Fake*>(p);f.output=v;++f.writes;}
bool begin(void*p){auto&f=*static_cast<Fake*>(p);assert(!f.selected);f.selected=true;++f.begin_count;return true;}
bool word(void*p,uint16_t v,uint16_t*r){
    auto&f=*static_cast<Fake*>(p);assert(f.selected);
    BoundedWord bounded({p,generation,now,out,in,write_output},8,100);
    auto result=bounded.transfer(v);assert(result.status==WordStatus::timeout&&bounded.poisoned());
    *r=result.value;return false;
}
bool end(void*p){auto&f=*static_cast<Fake*>(p);assert(f.selected&&!(f.output&(1u<<17)));f.selected=false;++f.end_count;return true;}
int main(){
    int fd[2];assert(socketpair(AF_UNIX,SOCK_STREAM,0,fd)==0);Fake f;
    OwnerSession owner(fd[0],{&f,generation,begin,word,end});
    unsigned char req[28]{},reply[28]{};memcpy(req,"FL62",4);req[7]=1;
    assert(write(fd[1],req,28)==28);assert(owner.poll(0));assert(owner.poll(1));
    assert(read(fd[1],reply,28)==28&&reply[16]==0);
    req[7]=2;req[15]=1;req[16]=2;req[20]=0xf6;req[21]=0xa0;
    assert(write(fd[1],req,28)==28);assert(owner.poll(2));assert(!f.selected);
    assert(!owner.poll(3));assert(read(fd[1],reply,28)==28&&reply[16]==3&&reply[17]==0);
    assert(f.reads==8&&f.writes==3&&f.begin_count==1&&f.end_count==1);
    close(fd[1]);printf("PASS: stuck ACK returned broken IPC after 8 reads; one acquisition/release, no selected bus retained\n");
}
