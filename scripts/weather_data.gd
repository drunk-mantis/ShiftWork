extends RefCounted

# 每日天氣與溫度
const DAILY_WEATHER := [
    ["SUNNY", 9],   # D01
    ["CLOUDY", 8],  # D02
    ["RAIN", 7],    # D03
    ["RAIN", 6],    # D04
    ["FOG", 5],     # D05
    ["CLOUDY", 6],  # D06
    ["SUNNY", 8],   # D07
    ["CLOUDY", 7],  # D08
    ["RAIN", 6],    # D09
    ["FOG", 5],     # D10
    ["CLOUDY", 5],  # D11
    ["RAIN", 4],    # D12
    ["FOG", 3],     # D13
    ["CLOUDY", 4]   # D14
]

static func for_day(workday: int, _month: int = 11) -> Dictionary:
    var index: int = clampi(
        workday - 1, 0, DAILY_WEATHER.size() - 1
    )
    var condition: String = str(DAILY_WEATHER[index][0])
    var temperature: int = int(DAILY_WEATHER[index][1])

    return {
        "title": condition,
        "temp": "%d C" % temperature,
        "icon": condition.to_lower()
    }
