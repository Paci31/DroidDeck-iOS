// clang++ -O2 -std=c++20 -I fexwasm fexwasm/runtime.cpp fexwasm/test/trim.cpp -o trim
#include "runtime.h"
#include <cassert>
#include <cstdio>
using namespace fexwasm;
int main() {
    Hooks h{};
    h.lock = [](bool) {};
    h.protect = [](uint32_t, bool) {};
    constexpr unsigned count = 1024;
    auto pages = std::make_unique<uint8_t[]>(count * kUnit);
    auto runtime = std::make_unique<Runtime>(pages.get(), h);
    auto &m = runtime->memory();
    uint8_t wire[kMaxChunk];
    auto scan = [&] { return m.collect(wire, sizeof wire); };
    unsigned peak = 0;
    for (int cycle = 0; cycle < 3; ++cycle) {
        for (unsigned u = 0; u < count; ++u) assert(m.touch(u));
        peak = m.slabs.size();
        assert(peak == 16);
        for (unsigned u = 0; u + 1 < count; ++u) m.drop(u);
        for (unsigned n = 0; n < Native::kQuiet + 2; ++n) {
            assert(m.touch(count - 1));
            assert(!scan().length && m.slabs.size() == peak);
        }
        ++pages[count * kUnit - 1];
        assert(scan().length);
        for (unsigned n = 0; n < 2 * Native::kQuiet + 2; ++n) assert(!scan().length);
        assert(!m.slotOf[count - 1]);
    }
    printf("peak=%u retained=%zu slots=%u\n", peak, m.slabs.size(), m.used);
    // A new burst one crossing before reclamation must get a full grace period.
    for (unsigned u = 0; u < count; ++u) assert(m.touch(u));
    for (unsigned u = 0; u < count; ++u) m.drop(u);
    for (unsigned n = 0; n < Native::kQuiet; ++n) assert(!scan().length);
    const bool warm = m.slabs.size() == peak;
    assert(m.touch(0));
    ++pages[0];
    assert(scan().length);
    m.drop(0);
    for (unsigned n = 0; n < Native::kQuiet; ++n) assert(!scan().length);
    const bool reused = m.slabs.size() == peak;
    assert(!scan().length);
    printf("warm=%d reused=%d retained=%zu\n", warm, reused, m.slabs.size());
    return !warm || !reused || m.slabs.size() > 1 || m.used != 0;
}
