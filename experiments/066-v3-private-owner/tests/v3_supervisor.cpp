#include "../../064-supervised-guest/cpp/supervisor.hpp"
#include <cassert>
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <cstdint>
#include <string>
#include <sstream>
#include <vector>
#include <sys/socket.h>
#include <sys/wait.h>
#include <unistd.h>
#include <thread>

struct Rtl {
    FILE *input=nullptr,*output=nullptr;
    pid_t sim=-1;
    char *line=nullptr;size_t capacity=0;
    bool selected=false;
    unsigned begins=0,ends=0,words=0;uint64_t epoch=1;bool inject_reset=true;
    std::string read_line(){
        auto n=getline(&line,&capacity,output);assert(n>0);
        std::string s(line,size_t(n));if(!s.empty()&&s.back()=='\n')s.pop_back();
        if(s.rfind("FATAL",0)==0){fprintf(stderr,"%s\n",s.c_str());abort();}
        return s;
    }
    std::string ask(const std::string &s){assert(fprintf(input,"%s\n",s.c_str())>0);assert(fflush(input)==0);return read_line();}
    explicit Rtl(const char *image){
        int a[2],b[2];assert(pipe(a)==0&&pipe(b)==0);sim=fork();assert(sim>=0);
        if(sim==0){
            assert(dup2(a[0],STDIN_FILENO)>=0&&dup2(b[1],STDOUT_FILENO)>=0);
            close(a[0]);close(a[1]);close(b[0]);close(b[1]);
            const char *vvp=getenv("VVP");if(!vvp)vvp="vvp";
            std::vector<std::string> values{vvp};std::istringstream flags(getenv("VVP_FLAGS")?getenv("VVP_FLAGS"):"");
            std::string word;while(flags>>word)values.push_back(word);values.emplace_back(image);
            std::vector<char*> args;for(auto &v:values)args.push_back(v.data());args.push_back(nullptr);
            execvp(vvp,args.data());_exit(127);
        }
        close(a[0]);close(b[1]);input=fdopen(a[1],"w");output=fdopen(b[0],"r");
        assert(input&&output&&read_line()=="READY");
    }
    void finish(){
        auto s=ask("Q");unsigned sessions=0,reads=0,writes=0;
        assert(sscanf(s.c_str(),"BYE %u %u %u",&sessions,&reads,&writes)==3);
        assert(sessions==begins&&begins==ends&&!selected);
        fclose(input);fclose(output);free(line);
        int status=0;assert(waitpid(sim,&status,0)==sim&&WIFEXITED(status)&&WEXITSTATUS(status)==0);
        printf("PASS: C++ owner through actual RTL, %u sessions released, %u words, %u reads, %u writes\n",sessions,words,reads,writes);
    }
};
uint64_t generation(void *p){return static_cast<Rtl*>(p)->epoch;}
bool begin(void *p){Rtl &r=*static_cast<Rtl*>(p);assert(!r.selected&&r.ask("B")=="OK");r.selected=true;++r.begins;return true;}
bool word(void *p,uint16_t w,uint16_t *v){
    Rtl &r=*static_cast<Rtl*>(p);assert(r.selected);char text[16];snprintf(text,sizeof(text),"W %04x",w);
    unsigned x=0;auto s=r.ask(text);if(sscanf(s.c_str(),"OK %x",&x)!=1||x>65535)return false;*v=uint16_t(x);++r.words;return true;
}
bool end(void *p){Rtl &r=*static_cast<Rtl*>(p);assert(r.selected&&r.ask("E")=="OK");r.selected=false;++r.ends;
    // The FPGA would advance independently of Main in reality. Advance
    // a bounded simulator-only interval while the software bus is idle.
    if(r.inject_reset&&r.ends==3){
        // V3 arming just completed. Force RTL soft reset without changing
        // the observed owner generation or notifying the guest.
        assert(r.ask("R")=="OK");r.inject_reset=false;
    }
    assert(r.ask("I 256")=="OK");return true;
}
int main(int argc,char **argv){
    assert(argc==4);Rtl rtl(argv[3]);lab::GuestSupervisor supervisor({&rtl,generation,begin,word,end});
    auto start=std::chrono::steady_clock::now();
    auto poll=[&](){
        while(supervisor.running()){
            supervisor.poll(std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now()-start).count());
            assert(!rtl.selected);std::this_thread::sleep_for(std::chrono::microseconds(50));
        }
        assert(WIFEXITED(supervisor.last_status())&&WEXITSTATUS(supervisor.last_status())==0);
    };
    assert(supervisor.start(argv[1]));poll();
    assert(rtl.epoch==1&&!rtl.inject_reset);
    assert(!supervisor.start(argv[2])); // same owner generation cannot be reused
    ++rtl.epoch;
    assert(supervisor.start(argv[2]));poll();
    assert(supervisor.launches()==2&&supervisor.reaped()==2&&rtl.begins==rtl.ends);
    rtl.finish();
}
