// Compile-only integration boundary for an adapter built inside Main_MiSTer.
// The actual owner must supply its lifecycle generation and invoke its
// OwnerSession::poll from a quiescent serialized main/scheduler task.
// Never call from an independent process or MMIO worker.
#include "owner.hpp"
#include "spi.h"
struct MainOwnerContext { uint64_t generation; };
static uint64_t generation(void *p){return static_cast<MainOwnerContext*>(p)->generation;}
static bool begin(void *){if(!is_fpga_ready(1))return false;EnableIO();return true;}
static bool word(void *,uint16_t v,uint16_t *reply){*reply=spi_w(v);return true;}
static bool end(void *){DisableIO();return true;}
lab::Ops main_owner_ops(MainOwnerContext &ctx){return {&ctx,generation,begin,word,end};}
