#pragma once
#include <cstdint>
#include <optional>

struct MonitorTime {
    int hour, minute, second, frame;
    int seconds() const { return (hour * 60 + minute) * 60 + second; }

    static std::optional<MonitorTime> decode(uint32_t value) {
        auto digits = [](unsigned byte, unsigned mask) {
            unsigned ones = byte & 15;
            return ones > 9 ? -1 : int(((byte >> 4) & mask) * 10 + ones);
        };
        MonitorTime t{digits(value >> 24, 3), digits(value >> 16, 7),
                      digits(value >> 8, 7), digits(value, 3)};
        if (t.hour < 0 || t.hour > 23 || t.minute < 0 || t.minute > 59 ||
            t.second < 0 || t.second > 59 || t.frame < 0 || t.frame > 29) return {};
        return t;
    }
};
