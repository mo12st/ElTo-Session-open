.pragma library
// Umm al-Qura calendar (Saudi civil calendar, years 1365 to 1499 AH, Gregorian 1945-12-05 to 2076-11-26; outside that range fromDate returns null and the line is hidden), generated from the
// hijri-converter package's Umm al-Qura table by theme/gen-hijri.py. Bit i of a year's mask is 1 when month i+1 has 30 days, else 29.
// Egypt's official date (Dar al-Ifta) can differ by a day: the lock screen names the calendar next to the date.
var START_YEAR = 1365, START_UTC = Date.UTC(1945, 11, 5)
var MASKS = [3413, 1365, 1365, 3413, 1749, 1365, 3749, 3370, 2730, 3285, 1621, 1394, 3497, 1365, 2730, 1365, 1325, 2669, 1370, 1365, 1869, 3411, 3412, 1366, 3413, 725, 3413, 3412, 3397, 1621, 1325, 2653, 1370, 2773, 1706, 3403, 1322, 2647, 1198, 2422, 1388, 2901, 2730, 2645, 1197, 2397, 730, 1497, 3506, 2980, 2890, 2645, 693, 1397, 2922, 3026, 3012, 2953, 2709, 1325, 1453, 2922, 1748, 3529, 3474, 2726, 2390, 686, 1389, 874, 2901, 2730, 2381, 1181, 2397, 698, 1461, 1450, 3413, 2714, 2350, 622, 1373, 2778, 1748, 1701, 1355, 2711, 1358, 2734, 1452, 2985, 3474, 2853, 1611, 3243, 1370, 2901, 1746, 3749, 3658, 2709, 1325, 2733, 876, 1881, 1746, 1685, 1325, 2651, 1210, 2490, 948, 2921, 2898, 2726, 1206, 2413, 748, 1753, 3762, 3412, 3370, 2646, 1198, 2413, 3434, 2900, 2857, 2707, 1323, 2647, 1334, 2741, 1706]
var MONTHS_EN = ["Muharram", "Safar", "Rabi al-Awwal", "Rabi al-Thani", "Jumada al-Awwal", "Jumada al-Thani", "Rajab", "Shaban", "Ramadan", "Shawwal", "Dhu al-Qadah", "Dhu al-Hijjah"]
var MONTHS_AR = ["محرم", "صفر", "ربيع الأول", "ربيع الآخر", "جمادى الأولى", "جمادى الآخرة", "رجب", "شعبان", "رمضان", "شوال", "ذو القعدة", "ذو الحجة"]
// returns { day, month (1-12), year } for a JS Date, or null outside the table
function fromDate(d) {
    var days = Math.floor((Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()) - START_UTC) / 86400000)
    if (days < 0) return null
    for (var i = 0; i < MASKS.length; i++) {
        for (var m = 0; m < 12; m++) {
            var len = (MASKS[i] >> m) & 1 ? 30 : 29
            if (days < len) return { day: days + 1, month: m + 1, year: START_YEAR + i }
            days -= len
        }
    }
    return null
}
function format(d, arabic) {
    var h = fromDate(d)
    if (!h) return ""
    return h.day + " " + (arabic ? MONTHS_AR : MONTHS_EN)[h.month - 1] + " " + h.year + (arabic ? " هـ" : " AH")
}
