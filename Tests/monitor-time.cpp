#include "../Sources/MonitorTime.hpp"
#include <cassert>
int main() {
    auto t = MonitorTime::decode(0x23595969); // 23:59:59;29, drop-frame flag
    assert(t && t->seconds() == 86399 && t->frame == 29);
    assert(MonitorTime::decode(0)->seconds() == 0);
    assert(!MonitorTime::decode(0x24000000));
    assert(!MonitorTime::decode(0x001a0000));
    assert(!MonitorTime::decode(0x00000039));
}
