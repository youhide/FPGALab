#include "bus_gate.hpp"
namespace lab {
BusGate& platform_bus_gate() {
    static BusGate gate;
    return gate;
}
}
