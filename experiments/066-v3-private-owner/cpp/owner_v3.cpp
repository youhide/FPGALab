#include "../../062-owner-ipc/cpp/owner.hpp"
#include <cerrno>
#include <cstring>
#include <sys/socket.h>
#include <unistd.h>

namespace {
uint16_t get16(const uint8_t *p){return uint16_t(p[0])<<8|p[1];}
uint32_t get32(const uint8_t *p){return uint32_t(get16(p))<<16|get16(p+2);}
uint64_t get64(const uint8_t *p){return uint64_t(get32(p))<<32|get32(p+4);}
void put16(uint8_t *p,uint16_t v){p[0]=v>>8;p[1]=v;}
void put32(uint8_t *p,uint32_t v){put16(p,v>>16);put16(p+2,v);}
void put64(uint8_t *p,uint64_t v){put32(p,v>>32);put32(p+4,v);}
enum Status:uint8_t {Ok=0,Rejected=1,Reset=2,Broken=3};
bool valid(const uint16_t *w,uint8_t count){
    if(count==2)return w[0]==0xf6a0&&w[1]==0&&w[2]==0&&w[3]==0;
    if(count!=4||w[3]!=0x5aa5)return false;
    return w[0]==0xf6a1||w[0]==0xf6a4||((w[0]==0xf6a2||w[0]==0xf6a3)&&w[1]==0&&w[2]==0);
}
}

namespace lab {
OwnerSession::~OwnerSession(){close_session();}
void OwnerSession::close_session(){
    if(!closed_){closed_=true;::close(fd_);}
}
void OwnerSession::process(uint64_t now_ms){
    uint32_t id=get32(rx_.data()+4);
    uint64_t requested=get64(rx_.data()+8);
    uint8_t count=rx_[16], status=Ok;
    uint16_t words[4]{},replies[4]{};
    for(unsigned i=0;i<4;++i)words[i]=get16(rx_.data()+20+2*i);
    uint64_t now_epoch=ops_.generation(ops_.context);
    if(std::memcmp(rx_.data(),"FL62",4)||id!=next_id_||id==UINT32_MAX||rx_[17]||rx_[18]||rx_[19]){
        status=Rejected;close_after_reply_=true;
    } else if(!attached_){
        if(count||requested||words[0]||words[1]||words[2]||words[3]){
            status=Rejected;close_after_reply_=true;
        }else{attached_=true;epoch_=now_epoch;}
    } else if(requested!=epoch_||now_epoch!=epoch_){
        status=Reset;close_after_reply_=true;
    } else if(!valid(words,count)){
        status=Rejected;close_after_reply_=true;
    }else{
        bool selected=ops_.begin(ops_.context);
        if(!selected)status=Broken;
        if(selected){
            if(ops_.generation(ops_.context)!=epoch_)status=Reset;
            for(unsigned i=0;i<count&&status==Ok;++i){
                if(ops_.generation(ops_.context)!=epoch_){status=Reset;break;}
                if(!ops_.word(ops_.context,words[i],&replies[i]))status=Broken;
                if(ops_.generation(ops_.context)!=epoch_)status=Reset;
            }
            if(!ops_.end(ops_.context))status=Broken;
            else if(ops_.generation(ops_.context)!=epoch_)status=Reset;
        }
        if(status!=Ok)close_after_reply_=true;
        now_epoch=ops_.generation(ops_.context);
    }
    tx_.fill(0);std::memcpy(tx_.data(),"FR62",4);put32(tx_.data()+4,id);
    put64(tx_.data()+8,now_epoch);tx_[16]=status;tx_[17]=status==Ok?count:0;
    if(status==Ok)for(unsigned i=0;i<count;++i)put16(tx_.data()+20+2*i,replies[i]);
    tx_used_=0;rx_used_=0;partial_since_=0;reply_since_=now_ms;
    if(id==next_id_&&id!=UINT32_MAX)++next_id_;
}
bool OwnerSession::poll(uint64_t now_ms){
    if(closed_)return false;
    if(clock_seen_&&now_ms<last_poll_){close_session();return false;}
    clock_seen_=true;last_poll_=now_ms;
    if(tx_used_<Size){
        if(now_ms-reply_since_>=1000){close_session();return false;}
        const uint64_t current=ops_.generation(ops_.context);
        if(tx_[16]==Ok&&attached_&&current!=epoch_){
            // A reset observed after transaction completion but before IPC
            // receipt delivery invalidates even a queued successful result.
            // Never complete a partially transmitted success envelope.
            if(tx_used_!=0){close_session();return false;}
            put64(tx_.data()+8,current);
            tx_[16]=Reset;tx_[17]=0;
            for(size_t i=20;i<Size;++i)tx_[i]=0;
            close_after_reply_=true;
        }
        ssize_t n=::send(fd_,tx_.data()+tx_used_,Size-tx_used_,MSG_DONTWAIT|MSG_NOSIGNAL);
        if(n>0)tx_used_+=size_t(n);
        else if(n==0|| (errno!=EAGAIN&&errno!=EWOULDBLOCK&&errno!=EINTR)){close_session();return false;}
        if(tx_used_==Size&&close_after_reply_){close_session();return false;}
        // No new input handled during the same owner tick as a reply.
        return !closed_;
    }
    if(rx_used_&& (now_ms<partial_since_||now_ms-partial_since_>=1000)){close_session();return false;}
    ssize_t n=::recv(fd_,rx_.data()+rx_used_,Size-rx_used_,MSG_DONTWAIT);
    if(n==0){close_session();return false;}
    if(n<0){
        if(errno!=EAGAIN&&errno!=EWOULDBLOCK&&errno!=EINTR){close_session();return false;}
        return true;
    }
    if(!rx_used_)partial_since_=now_ms;
    rx_used_+=size_t(n);
    if(rx_used_==Size)process(now_ms);
    return !closed_;
}
}
