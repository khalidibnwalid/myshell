pragma Singleton

import "../config"
import QtQuick
import Quickshell
import Quickshell.Io

// Prayer times worked out on this computer from the sun's position (the formulas of praytimes.org), for the
// city of the time zone, another city, or typed coordinates. Nothing is asked online. While
// `prayer.enabled` is on it also tells you at each prayer, and some minutes before when asked to.
Singleton {
    id: root

    readonly property bool enabled: Config.prayer.enabled
    readonly property string home: Quickshell.env("HOME")
    readonly property var names: ({
            "fajr": "Fajr",
            "sunrise": "Sunrise",
            "dhuhr": "Dhuhr",
            "asr": "Asr",
            "maghrib": "Maghrib",
            "isha": "Isha"
        })
    readonly property var prayers: ["fajr", "dhuhr", "asr", "maghrib", "isha"]

    // --- where ---
    // the system's own list of time zones: zone -> { country, lat, lng }
    property var zones: ({})
    property string systemZone: ""
    readonly property string zone: Config.prayer.city || systemZone
    readonly property var typedPlace: parseCoordinates(Config.prayer.coordinates)
    readonly property var place: typedPlace ?? zones[zone] ?? null
    readonly property string placeName: typedPlace ? typedPlace.lat.toFixed(2) + ", " + typedPlace.lng.toFixed(2) : cityName(zone)

    function cityName(id) {
        return id.split("/").pop().replace(/_/g, " ");
    }

    // "31.95, 35.93" -> { lat, lng }, or null
    function parseCoordinates(text) {
        const m = String(text || "").trim().match(/^(-?\d+(?:\.\d+)?)\s*[,; ]\s*(-?\d+(?:\.\d+)?)$/);
        if (!m || Math.abs(m[1]) > 90 || Math.abs(m[2]) > 180)
            return null;
        return {
            "country": "",
            "lat": Number(m[1]),
            "lng": Number(m[2])
        };
    }

    // --- how: the angle of the sun below the horizon at Fajr and Isha, or minutes after Maghrib for Isha;
    // `after` = minutes a country adds to a time ---
    readonly property var methods: ({
            "jordan": { "name": "Jordan (Ministry of Awqaf)", "fajr": 18, "isha": 18, "after": { "maghrib": 5 } },
            "mwl": { "name": "Muslim World League", "fajr": 18, "isha": 17 },
            "egypt": { "name": "Egyptian Survey Authority", "fajr": 19.5, "isha": 17.5 },
            "makkah": { "name": "Umm al-Qura, Makkah", "fajr": 18.5, "ishaMinutes": 90 },
            "gulf": { "name": "Dubai", "fajr": 18.2, "isha": 18.2, "after": { "sunrise": -3, "dhuhr": 3, "asr": 3, "maghrib": 3 } },
            "kuwait": { "name": "Kuwait", "fajr": 18, "isha": 17.5 },
            "qatar": { "name": "Qatar", "fajr": 18, "ishaMinutes": 90 },
            "turkey": { "name": "Türkiye (Diyanet)", "fajr": 18, "isha": 17, "after": { "sunrise": -7, "dhuhr": 5, "asr": 4, "maghrib": 7 } },
            "karachi": { "name": "University of Islamic Sciences, Karachi", "fajr": 18, "isha": 18 },
            "singapore": { "name": "Singapore, Malaysia, Indonesia", "fajr": 20, "isha": 18 },
            "isna": { "name": "North America (ISNA)", "fajr": 15, "isha": 15 },
            "france": { "name": "France (UOIF)", "fajr": 12, "isha": 12 },
            "tehran": { "name": "University of Tehran", "fajr": 17.7, "maghrib": 4.5, "isha": 14 }
        })
    readonly property var countryMethods: ({
            "JO": "jordan", "SA": "makkah", "YE": "makkah", "BH": "makkah", "EG": "egypt", "SD": "egypt", "LY": "egypt",
            "AE": "gulf", "OM": "gulf", "KW": "kuwait", "QA": "qatar", "TR": "turkey", "PK": "karachi", "IN": "karachi",
            "BD": "karachi", "AF": "karachi", "SG": "singapore", "MY": "singapore", "ID": "singapore", "BN": "singapore",
            "US": "isna", "CA": "isna", "FR": "france", "IR": "tehran"
        })
    // the usual one of the country the place, or else the time zone, is in
    readonly property string autoMethod: countryMethods[place?.country || zones[systemZone]?.country || ""] ?? "mwl"
    readonly property string method: methods[Config.prayer.method] ? Config.prayer.method : autoMethod

    // minutes added by hand, in the order of `prayers`
    readonly property var adjust: {
        const given = String(Config.prayer.adjust || "").split("|");
        return prayers.map((p, i) => parseInt(given[i]) || 0);
    }

    function setAdjust(prayer, minutes) {
        const next = adjust.slice();
        next[prayers.indexOf(prayer)] = minutes;
        Config.prayer.adjust = next.join("|");
    }

    // { fajr: Date, sunrise, dhuhr, asr, maghrib, isha } of the day `date` is in
    function timesFor(date, at, methodId, hanafi, extra) {
        const rad = Math.PI / 180;
        const sin = d => Math.sin(d * rad);
        const cos = d => Math.cos(d * rad);
        const fix = (v, m) => ((v % m) + m) % m;
        const m = methods[methodId];
        const day = Date.UTC(date.getFullYear(), date.getMonth(), date.getDate());
        // days since 2000-01-01 12:00 UTC at the place's own midnight
        const start = day / 86400000 - 10957.5 - at.lng / 360;
        const sun = hour => {
            const d = start + hour / 24;
            const g = fix(357.529 + 0.98560028 * d, 360);
            const q = fix(280.459 + 0.98564736 * d, 360);
            const l = fix(q + 1.915 * sin(g) + 0.02 * sin(2 * g), 360);
            const e = 23.439 - 0.00000036 * d;
            const ra = Math.atan2(cos(e) * sin(l), cos(l)) / rad / 15;
            return {
                "noon": fix(12 - (q / 15 - fix(ra, 24)), 24),
                "decl": Math.asin(sin(e) * sin(l)) / rad
            };
        };
        // hour at which the sun is `angle` below the horizon, before (-1) or after (1) noon; NaN when it never is
        const below = (angle, guess, side) => {
            const s = sun(guess);
            return s.noon + side * Math.acos((-sin(angle) - sin(s.decl) * sin(at.lat)) / (cos(s.decl) * cos(at.lat))) / rad / 15;
        };
        const shadow = hanafi ? 2 : 1;
        const asrAngle = -Math.atan(1 / (shadow + Math.tan(Math.abs(at.lat - sun(13).decl) * rad))) / rad;
        const t = {
            "fajr": below(m.fajr, 5, -1),
            "sunrise": below(0.833, 6, -1),
            "dhuhr": sun(12).noon,
            "asr": below(asrAngle, 13, 1),
            "maghrib": below(m.maghrib ?? 0.833, 18, 1)
        };
        const sunset = below(0.833, 18, 1);
        t.isha = m.ishaMinutes ? t.maghrib + m.ishaMinutes / 60 : below(m.isha, 18, 1);
        // far north the sky does not get dark in summer: a part of the night by the angle is used instead
        const night = 24 - (sunset - t.sunrise);
        const limitFajr = m.fajr / 60 * night;
        if (isNaN(t.fajr) || t.sunrise - t.fajr > limitFajr)
            t.fajr = t.sunrise - limitFajr;
        if (!m.ishaMinutes) {
            const limitIsha = m.isha / 60 * night;
            if (isNaN(t.isha) || t.isha - sunset > limitIsha)
                t.isha = sunset + limitIsha;
        }
        const out = {};
        for (const name in t) {
            const minutes = Math.round((t[name] - at.lng / 15) * 60) + (m.after?.[name] ?? 0) + (extra[prayers.indexOf(name)] ?? 0);
            out[name] = new Date(day + minutes * 60000);
        }
        return out;
    }

    // --- today ---
    readonly property date now: clock.date
    readonly property string today: Qt.formatDate(now, "yyyy-MM-dd")
    readonly property var times: ready ? timesFor(dayOf(today, 0), place, method, Config.prayer.asr === "hanafi", adjust) : null
    // tomorrow's, for the first prayer after Isha
    readonly property var tomorrow: ready ? timesFor(dayOf(today, 1), place, method, Config.prayer.asr === "hanafi", adjust) : null
    readonly property bool ready: enabled && place !== null
    // { id, name, time }
    readonly property var next: {
        if (!times)
            return null;
        const id = prayers.find(p => times[p] > now);
        return {
            "id": id ?? "fajr",
            "name": names[id ?? "fajr"],
            "time": id ? times[id] : tomorrow.fajr
        };
    }
    readonly property int minutesLeft: next ? Math.ceil((next.time - now) / 60000) : 0

    // noon of a day, so a change to summer time cannot move the date
    function dayOf(text, plus) {
        const [y, m, d] = text.split("-").map(Number);
        return new Date(y, m - 1, d + plus, 12);
    }

    function timeText(date) {
        return Qt.formatTime(date, Config.bar.clock24h ? "HH:mm" : "h:mm AP");
    }

    // "in 2 h 5 min"
    readonly property string leftText: {
        const h = Math.floor(minutesLeft / 60);
        const m = minutesLeft % 60;
        return "in " + (h > 0 ? h + " h" + (m > 0 ? " " + m + " min" : "") : m + " min");
    }

    SystemClock {
        id: clock

        enabled: root.enabled
        precision: SystemClock.Minutes
    }

    // --- telling you ---
    // what was told last, so a reload of the shell in the same minute does not repeat it
    PersistentProperties {
        id: told

        property string last: ""

        reloadableId: "prayerTold"
    }

    onNowChanged: check()

    function check() {
        if (!times || !Config.prayer.notify)
            return;
        const before = Config.prayer.remindMinutes;
        for (const p of prayers) {
            const since = now - times[p];
            // not hours later, when the computer wakes up
            if (since >= 0 && since < 120000)
                tell(today + p, names[p], "It is time for " + names[p] + " in " + placeName + ".", true);
            else if (before > 0 && since < 0 && since >= -before * 60000 && since < -before * 60000 + 120000)
                tell(today + p + "-soon", names[p] + " in " + Math.ceil(-since / 60000) + " min", "At " + timeText(times[p]) + ".", false);
        }
    }

    function tell(key, title, text, call) {
        if (told.last === key)
            return;
        told.last = key;
        const sound = call ? Config.prayer.sound.replace(/^~(?=\/)/, home) : "";
        if (sound === "") {
            Quickshell.execDetached(["notify-send", "-a", "Prayer times", title, text]);
            return;
        }
        playAdhan(title, text, sound);
    }

    // the sound plays until it ends or its notification is closed
    function playAdhan(title, text, sound) {
        adhan.running = false;
        adhan.command = ["sh", "-c", 'mpv --no-video --no-terminal --no-config -- "$3" & player=$!; trap "kill $player 2>/dev/null" EXIT TERM; notify-send -a "Prayer times" --wait -A stop=Stop "$1" "$2" >/dev/null', "sh", title, text, sound];
        adhan.running = true;
    }

    Process {
        id: adhan
    }

    Process {
        running: root.enabled
        command: ["sh", "-c", "readlink -f /etc/localtime | sed 's|.*/zoneinfo/||'; grep -v '^#' /usr/share/zoneinfo/zone.tab"]

        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.trim().split("\n");
                const angle = (sign, deg, min, sec) => (sign === "-" ? -1 : 1) * (Number(deg) + Number(min) / 60 + Number(sec || 0) / 3600);
                const out = {};
                for (const line of lines.slice(1)) {
                    const [country, at, name] = line.split("\t");
                    const m = (at || "").match(/^([+-])(\d\d)(\d\d)(\d\d)?([+-])(\d\d\d)(\d\d)(\d\d)?$/);
                    if (m)
                        out[name] = {
                            "country": country,
                            "lat": angle(m[1], m[2], m[3], m[4]),
                            "lng": angle(m[5], m[6], m[7], m[8])
                        };
                }
                root.zones = out;
                root.systemZone = lines[0];
            }
        }
    }
}
