#include "../cpp/owner.hpp"
#include <cassert>
#include <chrono>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <sys/socket.h>
#include <sys/wait.h>
#include <unistd.h>
#include <thread>

using lab::OwnerSession;
struct Fake {
    uint64_t epoch=7;
    unsigned begins=0,ends=0,word_count=0,stage=0;
    uint16_t command=0;
    bool selected=false;
};
uint64_t generation(void *p){return static_cast<Fake*>(p)->epoch;}
bool begin(void *p){
    Fake &f=*static_cast<Fake*>(p);assert(!f.selected);f.selected=true;f.stage=0;++f.begins;return true;
}
bool word(void *p,uint16_t value,uint16_t *reply){
    Fake &f=*static_cast<Fake*>(p);assert(f.selected);++f.word_count;
    if(f.stage==0){
        f.command=value;
        *reply=value==0xf6a0?0x464c:value==0xf6a1?0x4c57:0x4c52;
    }else if(f.command==0xf6a0){*reply=2;}
    else if(f.command==0xf6a1){*reply=f.stage==3?0x434d:0;}
    else {*reply=f.stage==1?0x4567:f.stage==2?0x8123:0x434d;}
    ++f.stage;
    // Reset observed after the first word of the fourth selected frame.
    if(f.begins==4&&f.stage==1)++f.epoch;
    return true;
}
bool end(void *p){
    Fake &f=*static_cast<Fake*>(p);assert(f.selected);f.selected=false;++f.ends;return true;
}
lab::Ops ops(Fake &f){return {&f,generation,begin,word,end};}
int main(int argc,char **argv){
    assert(argc==2);
    int fd[2];assert(socketpair(AF_UNIX,SOCK_STREAM,0,fd)==0);
    pid_t child=fork();assert(child>=0);
    if(child==0){close(fd[0]);char n[32];snprintf(n,sizeof(n),"%d",fd[1]);execl(argv[1],argv[1],n,nullptr);_exit(127);}
    close(fd[1]);Fake f;OwnerSession session(fd[0],ops(f));
    auto start=std::chrono::steady_clock::now();
    while(session.poll(std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now()-start).count())){
        // An ordinary-owner tick can run here with select released.
        assert(!f.selected);
        std::this_thread::sleep_for(std::chrono::microseconds(100));
    }
    int status=0;assert(waitpid(child,&status,0)==child&&WIFEXITED(status)&&WEXITSTATUS(status)==0);
    assert(f.begins==4&&f.ends==4&&f.word_count==11&&!f.selected&&f.epoch==8);
    // A partial stalled request cannot block or access the owner.
    int partial[2];assert(socketpair(AF_UNIX,SOCK_STREAM,0,partial)==0);Fake p;OwnerSession slow(partial[0],ops(p));
    assert(write(partial[1],"FL",2)==2);assert(slow.poll(0));assert(slow.poll(999));assert(!slow.poll(1000));assert(p.begins==0);close(partial[1]);
    // Malformed messages never acquire/select the bus.
    int bad[2];assert(socketpair(AF_UNIX,SOCK_STREAM,0,bad)==0);Fake b;OwnerSession invalid(bad[0],ops(b));
    char data[28]{};memcpy(data,"NOPE",4);assert(write(bad[1],data,sizeof(data))==28);assert(invalid.poll(0));assert(!invalid.poll(1));assert(b.begins==0);close(bad[1]);
    // A split HELLO is reconstructed without choosing the bus.
    int split[2];assert(socketpair(AF_UNIX,SOCK_STREAM,0,split)==0);Fake g;OwnerSession split_session(split[0],ops(g));
    unsigned char hello[28]{};memcpy(hello,"FL62",4);hello[7]=1;
    assert(write(split[1],hello,9)==9);assert(split_session.poll(0));assert(g.begins==0);
    assert(write(split[1],hello+9,19)==19);assert(split_session.poll(1));assert(split_session.poll(2));
    unsigned char reply[28]{};assert(read(split[1],reply,28)==28&&reply[16]==0&&reply[15]==7);
    // Stale generation, otherwise valid ID request: no owner acquisition.
    unsigned char stale[28]{};memcpy(stale,"FL62",4);stale[7]=2;stale[15]=6;stale[16]=2;stale[20]=0xf6;stale[21]=0xa0;
    assert(write(split[1],stale,28)==28);assert(split_session.poll(3));assert(!split_session.poll(4));
    assert(read(split[1],reply,28)==28&&reply[16]==2&&g.begins==0);close(split[1]);
    // A completed transaction's queued success is invalidated if the
    // owner observes reset before returning it over IPC.
    int queued[2];assert(socketpair(AF_UNIX,SOCK_STREAM,0,queued)==0);Fake e;OwnerSession pending(queued[0],ops(e));
    assert(write(queued[1],hello,28)==28);assert(pending.poll(0));assert(pending.poll(1));
    assert(read(queued[1],reply,28)==28&&reply[16]==0);
    stale[15]=7;assert(write(queued[1],stale,28)==28);assert(pending.poll(2));
    assert(e.begins==1&&e.ends==1);++e.epoch;
    assert(!pending.poll(3));assert(read(queued[1],reply,28)==28&&reply[16]==2&&reply[17]==0&&reply[15]==8);
    close(queued[1]);
    // A blocked response cannot monopolize the owner indefinitely.
    int blocked[2];assert(socketpair(AF_UNIX,SOCK_STREAM,0,blocked)==0);Fake q;OwnerSession waiting(blocked[0],ops(q));
    char fill[4096]{};while(send(blocked[0],fill,sizeof(fill),MSG_DONTWAIT|MSG_NOSIGNAL)>0){}
    assert(write(blocked[1],hello,28)==28);assert(waiting.poll(0));assert(waiting.poll(1));
    assert(!waiting.poll(1000)&&q.begins==0);close(blocked[1]);
    printf("PASS: 4 selected transactions / 4 releases, 11 word calls, reset rejection, partial/response timeout, malformed, split, queued reset and stale envelope isolation\n");
}
