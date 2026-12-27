#include "bus_gate.hpp"
#include <atomic>
#include <cassert>
#include <chrono>
#include <cstdio>
#include <thread>

using lab::BusGate;
int main() {
    BusGate gate;
    // A suspended legacy coroutine and its nested helper run on the same
    // thread. A recursive mutex alone would incorrectly grant the owner.
    {
        BusGate::Legacy outer(gate), inner(gate);
        BusGate::Owner denied(gate);
        assert(!denied.granted());
    }
    {
        BusGate::Owner owner(gate);
        assert(owner.granted());
        BusGate::Owner recursive(gate);
        assert(!recursive.granted());
        BusGate::Legacy helper(gate);
        // The owner calls the existing legacy helper under its grant.
        BusGate::Owner nested(gate);
        assert(!nested.granted());
    }

    {
        BusGate::Suspend suspend(gate);
        BusGate::Suspend nested_suspend(gate);
        BusGate::Owner blocked(gate);
        assert(!blocked.granted());
        std::atomic<bool> worker_completed{false};
        std::thread worker([&] {
            BusGate::Legacy allowed(gate);
            worker_completed.store(true,std::memory_order_release);
        });
        worker.join(); // lifecycle scope must not hold the mutex across joins
        assert(worker_completed.load(std::memory_order_acquire));
    }
    { BusGate::Owner restored(gate); assert(restored.granted()); }
    std::atomic<bool> ready{false}, release{false};
    std::thread legacy([&] {
        BusGate::Legacy scope(gate);
        ready.store(true,std::memory_order_release);
        while (!release.load(std::memory_order_acquire)) std::this_thread::yield();
    });
    while (!ready.load(std::memory_order_acquire)) std::this_thread::yield();
    const auto begin=std::chrono::steady_clock::now();
    for(unsigned i=0;i<10000;++i) {
        BusGate::Owner denied(gate);
        assert(!denied.granted());
    }
    const auto elapsed=std::chrono::duration_cast<std::chrono::milliseconds>(
        std::chrono::steady_clock::now()-begin).count();
    release.store(true,std::memory_order_release); legacy.join();

    std::atomic<bool> attempted{false}, entered{false};
    std::thread contender;
    {
        BusGate::Owner owner(gate); assert(owner.granted());
        contender=std::thread([&]{
            attempted.store(true,std::memory_order_release);
            BusGate::Legacy scope(gate);
            entered.store(true,std::memory_order_release);
        });
        while(!attempted.load(std::memory_order_acquire)) std::this_thread::yield();
        std::this_thread::sleep_for(std::chrono::milliseconds(10));
        assert(!entered.load(std::memory_order_acquire));
    }
    contender.join(); assert(entered.load(std::memory_order_acquire));

    // A pair of synthetic accessors share the same state. The protected
    // transaction has an intermediate invalid state, and the legacy
    // accessor must never observe it; owner grants must not starve forever.
    std::atomic<bool> stop{false};
    unsigned shared=0; unsigned legacy_ops=0, owner_ops=0, misses=0;
    std::thread worker([&]{
        while(!stop.load(std::memory_order_acquire)) {
            { BusGate::Legacy scope(gate); assert(shared==0); ++legacy_ops; }
            std::this_thread::yield();
        }
    });
    while(owner_ops<20000) {
        BusGate::Owner owner(gate);
        if(!owner.granted()) { ++misses; std::this_thread::yield(); continue; }
        assert(shared==0); shared=1; std::this_thread::yield(); shared=0;
        ++owner_ops;
    }
    stop.store(true,std::memory_order_release); worker.join();
    assert(legacy_ops>0 && shared==0);
    std::printf("PASS 10000 nonblocking refusals (%lld ms), %u owner transactions, %u legacy accesses, %u contention deferrals, zero intermediate-state observations\n",
        static_cast<long long>(elapsed),owner_ops,legacy_ops,misses);
}
