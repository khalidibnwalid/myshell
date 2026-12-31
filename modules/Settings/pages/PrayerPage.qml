import "../../../components"
import "../../../config"
import "../../../services"
import QtQuick
import QtQuick.Layouts

SettingsPage {
    id: page

    readonly property bool on: Config.prayer.enabled

    title: "Prayer times"
    subtitle: PrayerTimes.next ? PrayerTimes.next.name + " " + PrayerTimes.leftText + ", at " + PrayerTimes.timeText(PrayerTimes.next.time) : ""

    SettingGroup {
        SettingRow {
            icon: "mosque"
            title: "Prayer times"
            description: "The next prayer in the bar, and a notification when it is time · worked out on this computer"

            ToggleSwitch {
                checked: page.on
                onToggled: on => Config.prayer.enabled = on
            }
        }
    }

    SettingGroup {
        title: "Place and method"
        visible: page.on

        SettingRow {
            icon: "location_on"
            title: "City"
            description: PrayerTimes.typedPlace ? "The coordinates below are used instead" : (PrayerTimes.place ? "Pick the nearest one, or type your coordinates below for exact times" : "Your time zone names no city: pick one, or type your coordinates below")

            Dropdown {
                enabled: !PrayerTimes.typedPlace
                model: [
                    {
                        "label": "From the time zone" + (PrayerTimes.systemZone !== "" ? " (" + PrayerTimes.cityName(PrayerTimes.systemZone) + ")" : ""),
                        "value": ""
                    }
                ].concat(Object.keys(PrayerTimes.zones).sort((a, b) => PrayerTimes.cityName(a).localeCompare(PrayerTimes.cityName(b))).map(z => ({
                            "label": PrayerTimes.cityName(z),
                            "value": z,
                            "description": z.split("/")[0]
                        })))
                value: Config.prayer.city
                searchable: true
                popupWidth: 300
                onSelected: v => Config.prayer.city = v
            }
        }

        SettingRow {
            icon: "my_location"
            title: "Coordinates"
            description: Config.prayer.coordinates !== "" && !PrayerTimes.typedPlace ? "Not understood: write latitude, longitude, like 31.95, 35.93" : "Latitude, longitude, as a map shows them; empty = the city"

            FieldInput {
                value: Config.prayer.coordinates
                placeholder: "31.95, 35.93"
                onCommitted: text => Config.prayer.coordinates = text.trim()
            }
        }

        SettingRow {
            icon: "wb_twilight"
            title: "Method"
            description: (Config.prayer.method === "auto" ? PrayerTimes.methods[PrayerTimes.autoMethod].name + " · " : "") + "how Fajr and Isha are worked out; follow what your mosque uses"

            Dropdown {
                model: [
                    {
                        "label": "Automatic",
                        "value": "auto",
                        "description": PrayerTimes.methods[PrayerTimes.autoMethod].name
                    }
                ].concat(Object.keys(PrayerTimes.methods).map(id => ({
                            "label": PrayerTimes.methods[id].name,
                            "value": id
                        })))
                value: Config.prayer.method
                popupWidth: 340
                onSelected: v => Config.prayer.method = v
            }
        }

        SettingRow {
            icon: "sunny"
            title: "Asr"
            description: "Later in the Hanafi school"

            Segmented {
                model: [
                    {
                        "label": "Standard",
                        "value": "standard"
                    },
                    {
                        "label": "Hanafi",
                        "value": "hanafi"
                    }
                ]
                value: Config.prayer.asr
                onSelected: v => Config.prayer.asr = v
            }
        }
    }

    SettingGroup {
        title: "Today"
        visible: page.on && PrayerTimes.times !== null

        Repeater {
            model: PrayerTimes.prayers

            SettingRow {
                id: line

                required property string modelData
                required property int index
                readonly property int moved: PrayerTimes.adjust[index]

                title: PrayerTimes.names[modelData]
                description: (PrayerTimes.times ? PrayerTimes.timeText(PrayerTimes.times[modelData]) : "") + (moved !== 0 ? " · moved by " + moved + " min" : "")

                NumberStepper {
                    value: line.moved
                    from: -60
                    to: 60
                    suffix: " min"
                    onChanged: v => PrayerTimes.setAdjust(line.modelData, v)
                }
            }
        }
    }

    SettingGroup {
        title: "Notifications"
        visible: page.on

        SettingRow {
            icon: "notifications"
            title: "Tell me when it is time"
            description: "Do Not Disturb keeps it out of the way like any other notification"

            ToggleSwitch {
                checked: Config.prayer.notify
                onToggled: on => Config.prayer.notify = on
            }
        }

        SettingRow {
            visible: Config.prayer.notify
            icon: "alarm"
            title: "Also before"

            Dropdown {
                model: [0, 5, 10, 15, 20, 30].map(m => ({
                            "label": m === 0 ? "No" : m + " min before",
                            "value": m
                        }))
                value: Config.prayer.remindMinutes
                onSelected: v => Config.prayer.remindMinutes = v
            }
        }

        SettingRow {
            visible: Config.prayer.notify
            icon: "volume_up"
            title: "Adhan"
            description: "A sound file of yours to play at each prayer; empty = silent. Closing the notification stops it"

            FieldInput {
                value: Config.prayer.sound
                placeholder: "~/Music/adhan.mp3"
                onCommitted: text => Config.prayer.sound = text.trim()
            }

            PillButton {
                visible: Config.prayer.sound !== ""
                text: "Try"
                onClicked: PrayerTimes.playAdhan("Adhan", "Close this to stop it.", Config.prayer.sound.replace(/^~(?=\/)/, PrayerTimes.home))
            }
        }
    }
}
