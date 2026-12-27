#pragma once
#include "../../062-owner-ipc/cpp/owner.hpp"
#include <cstdint>
#include <memory>
#include <string>
#include <sys/types.h>
namespace lab {
// No listening socket: the owner explicitly starts one known executable
// and hands it the other end of a private inherited Unix socketpair.
class GuestSupervisor {
    Ops ops_;
    std::string launcher_;
    std::unique_ptr<OwnerSession> session_;
    pid_t child_=-1;
    uint64_t epoch_=0,last_started_=0,stop_at_=0;
    bool started_=false,stopping_=false,term_sent_=false,kill_sent_=false;
    unsigned launches_=0,reaped_=0;int last_status_=0;
    void stop(uint64_t now_ms);
public:
    GuestSupervisor(Ops ops,const std::string& launcher):ops_(ops),launcher_(launcher){}
    ~GuestSupervisor();
    GuestSupervisor(const GuestSupervisor&)=delete;
    GuestSupervisor&operator=(const GuestSupervisor&)=delete;
    // Only an explicit owner action may start a new process. Same or old
    // generations cannot be adopted by a freshly spawned guest.
    bool start(const std::string& absolute_program);
    void poll(uint64_t now_ms);
    void cancel(uint64_t now_ms){stop(now_ms);}
    bool running()const{return child_>0;}
    unsigned launches()const{return launches_;}
    unsigned reaped()const{return reaped_;}
    int last_status()const{return last_status_;}
};
}
