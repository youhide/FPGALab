#include "supervisor.hpp"
#include <cerrno>
#include <fcntl.h>
#include <signal.h>
#include <spawn.h>
#include <sys/socket.h>
#include <sys/wait.h>
#include <unistd.h>
namespace lab {
GuestSupervisor::~GuestSupervisor(){
    session_.reset();
    // Destructor is eventual process teardown, not an owner-loop poll.
    // Reap only this exact unreaped child PID.
    if(child_>0){kill(child_,SIGKILL);while(waitpid(child_,nullptr,0)<0&&errno==EINTR){}}
}
bool GuestSupervisor::start(const std::string& program){
    uint64_t current=ops_.generation(ops_.context);
    if(child_>0||program.empty()||program[0]!='/'||launcher_.empty()||launcher_[0]!='/'||(started_&&current<=last_started_))return false;
    int fd[2];if(socketpair(AF_UNIX,SOCK_STREAM|SOCK_CLOEXEC,0,fd))return false;
    // Move the child endpoint away from descriptor 3, then dup it there.
    int source=fcntl(fd[1],F_DUPFD_CLOEXEC,64);close(fd[1]);
    if(source<0){close(fd[0]);return false;}
    posix_spawn_file_actions_t actions;
    if(posix_spawn_file_actions_init(&actions)){close(fd[0]);close(source);return false;}
    int error=posix_spawn_file_actions_adddup2(&actions,source,3);
    // Standard POSIX spawn actions only. The trusted launcher sanitizes
    // its inherited descriptor table before executing the actual guest.
    if(!error)error=posix_spawn_file_actions_addclose(&actions,source);
    char arg0[2]={'3',0};
    char *argv[]={const_cast<char*>(launcher_.c_str()),const_cast<char*>(program.c_str()),arg0,nullptr};
    char locale[]="LANG=C";char *environment[]={locale,nullptr};
    pid_t new_child=-1;
    if(!error)error=posix_spawn(&new_child,launcher_.c_str(),&actions,nullptr,argv,environment);
    posix_spawn_file_actions_destroy(&actions);close(source);
    if(error){close(fd[0]);return false;}
    child_=new_child;epoch_=current;last_started_=current;started_=true;++launches_;
    stopping_=term_sent_=kill_sent_=false;
    session_.reset(new OwnerSession(fd[0],ops_));
    return true;
}
void GuestSupervisor::stop(uint64_t now_ms){
    session_.reset();
    if(child_>0&&!stopping_){stopping_=true;stop_at_=now_ms;}
}
void GuestSupervisor::poll(uint64_t now_ms){
    if(child_<=0)return;
    int status=0;pid_t done=waitpid(child_,&status,WNOHANG);
    if(done==child_){last_status_=status;session_.reset();child_=-1;++reaped_;stopping_=false;return;}
    if(done<0&&errno==ECHILD){session_.reset();child_=-1;stopping_=false;return;}
    if(ops_.generation(ops_.context)!=epoch_)stop(now_ms);
    if(session_&&!session_->poll(now_ms))stop(now_ms);
    if(stopping_){
        const uint64_t elapsed=now_ms>=stop_at_?now_ms-stop_at_:2000;
        if(elapsed>=1000&&!term_sent_){kill(child_,SIGTERM);term_sent_=true;}
        if(elapsed>=2000&&!kill_sent_){kill(child_,SIGKILL);kill_sent_=true;}
    }
}
}
