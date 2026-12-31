pragma Singleton

import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io

Scope {
    id: root

    property bool available: true
    property bool enabled: wifiEnabled // add ethernet check later
    property bool connected: active !== null

    // TODO: add ethernet support
    property string statusIcon: {
        if (!enabled || !available)
            return "signal_wifi_off";

        if (connected)
            return getStatusIcon(active.strength);

        return "signal_wifi_0_bar";
    }

    // Wi-Fi networks NetworkManager already has a password for
    property var savedSsids: []

    function isSaved(ssid: string): bool {
        return savedSsids.indexOf(ssid) >= 0;
    }

    function getStatusIcon(strength) {
        if (strength > 75)
            return "signal_wifi_4_bar";
        if (strength > 50)
            return "network_wifi_3_bar";
        if (strength > 25)
            return "network_wifi_2_bar";
        if (strength > 10)
            return "network_wifi_1_bar";

        return "signal_wifi_0_bar";
    }

    // too lazy to Implement this, just copy-paste from caelestia-dots
    property var networks: []
    readonly property AccessPoint active: networks.find(n => n.active) ?? null
    property bool wifiEnabled: true
    readonly property bool scanning: rescanProc.running
    readonly property bool connecting: connectProc.running
    property string connectingSsid: ""
    property string connectionError: ""
    signal connectionFinished(bool success, string ssid)

    function enableWifi(enabled: bool): void {
        const cmd = enabled ? "on" : "off";
        enableWifiProc.exec(["nmcli", "radio", "wifi", cmd]);
    }

    function toggleWifi(): void {
        const cmd = wifiEnabled ? "off" : "on";
        enableWifiProc.exec(["nmcli", "radio", "wifi", cmd]);
    }

    function rescanWifi(): void {
        rescanProc.running = true;
    }

    function connectToNetwork(ssid: string, password: string): void {
        connectingSsid = ssid;
        connectionError = "";
        // the password goes in through stdin: arguments can be read by every program. A saved network with an
        // old password is tried with that one first, so it gets more time.
        connectProc.secret = password;
        connectProc.stdinEnabled = password.length > 0;
        const command = password.length > 0
            ? ["nmcli", "--ask", "--wait", "45", "device", "wifi", "connect", ssid]
            : ["nmcli", "--wait", "20", "device", "wifi", "connect", ssid];
        connectProc.exec(command);
    }

    function disconnectFromNetwork(): void {
        if (active) {
            disconnectProc.exec(["nmcli", "connection", "down", active.ssid]);
        }
    }

    // disconnect and drop the saved password
    function forgetNetwork(ssid: string): void {
        const name = ssid || (active ? active.ssid : "");
        if (name !== "")
            forgetProc.exec(["nmcli", "connection", "delete", "id", name]);
    }

    function getWifiStatus(): void {
        wifiStatusProc.running = true;
    }

    Process {
        running: true
        command: ["nmcli", "m"]
        stdout: SplitParser {
            onRead: getNetworks.running = true
        }
    }

    Process {
        id: wifiStatusProc

        running: true
        command: ["nmcli", "radio", "wifi"]
        environment: ({
                LANG: "C.UTF-8",
                LC_ALL: "C.UTF-8"
            })
        stdout: StdioCollector {
            onStreamFinished: {
                root.wifiEnabled = text.trim() === "enabled";
            }
        }
    }

    Process {
        id: enableWifiProc

        onExited: {
            root.getWifiStatus();
            getNetworks.running = true;
        }
    }

    Process {
        id: rescanProc

        command: ["nmcli", "dev", "wifi", "list", "--rescan", "yes"]
        onExited: {
            getNetworks.running = true;
        }
    }

    Process {
        id: connectProc

        property string secret: ""

        command: ["nmcli"]
        onStarted: {
            if (secret === "")
                return;
            write(secret + "\n");
            secret = "";
            // closed, so a refused password ends the try instead of waiting for another one
            stdinEnabled = false;
        }
        stdout: SplitParser {
            onRead: getNetworks.running = true
        }
        stderr: StdioCollector {
            id: connectError
        }
        onExited: (exitCode, exitStatus) => {
            const ssid = root.connectingSsid;
            root.connectingSsid = "";
            root.connectionError = exitCode === 0 ? "" : (connectError.text.trim() || "Couldn't connect to this network.");
            getNetworks.running = true;
            savedProc.running = true;
            root.connectionFinished(exitCode === 0, ssid);
            connectProc.command = ["nmcli"];
        }
    }

    Process {
        id: disconnectProc

        stdout: SplitParser {
            onRead: getNetworks.running = true
        }
    }

    Process {
        id: forgetProc

        onExited: {
            savedProc.running = true;
            getNetworks.running = true;
        }
    }

    Process {
        id: savedProc

        running: true
        command: ["nmcli", "-t", "-f", "NAME,TYPE", "connection", "show"]
        environment: ({
                LANG: "C.UTF-8",
                LC_ALL: "C.UTF-8"
            })
        stdout: StdioCollector {
            onStreamFinished: {
                const PLACEHOLDER = "STRINGWHICHHOPEFULLYWONTBEUSED";
                root.savedSsids = text.trim().split("\n").map(l => l.replace(/\\:/g, PLACEHOLDER).split(":")).filter(f => f[1] === "802-11-wireless").map(f => f[0].replace(new RegExp(PLACEHOLDER, "g"), ":"));
            }
        }
    }

    Process {
        id: getNetworks

        running: true
        command: ["nmcli", "-g", "ACTIVE,SIGNAL,FREQ,SSID,BSSID,SECURITY", "d", "w"]
        environment: ({
                LANG: "C.UTF-8",
                LC_ALL: "C.UTF-8"
            })
        stdout: StdioCollector {
            onStreamFinished: {
                const PLACEHOLDER = "STRINGWHICHHOPEFULLYWONTBEUSED";
                const rep = new RegExp("\\\\:", "g");
                const rep2 = new RegExp(PLACEHOLDER, "g");

                const allNetworks = text.trim().split("\n").map(n => {
                    const net = n.replace(rep, PLACEHOLDER).split(":");
                    return {
                        active: net[0] === "yes",
                        strength: parseInt(net[1]),
                        frequency: parseInt(net[2]),
                        ssid: net[3]?.replace(rep2, ":") ?? "",
                        bssid: net[4]?.replace(rep2, ":") ?? "",
                        security: net[5] ?? ""
                    };
                }).filter(n => n.ssid && n.ssid.length > 0);

                // Group networks by SSID and prioritize connected ones
                const networkMap = new Map();
                for (const network of allNetworks) {
                    const existing = networkMap.get(network.ssid);
                    if (!existing) {
                        networkMap.set(network.ssid, network);
                    } else {
                        // Prioritize active/connected networks
                        if (network.active && !existing.active) {
                            networkMap.set(network.ssid, network);
                        } else if (!network.active && !existing.active) {
                            // If both are inactive, keep the one with better signal
                            if (network.strength > existing.strength) {
                                networkMap.set(network.ssid, network);
                            }
                        }
                        // If existing is active and new is not, keep existing
                    }
                }

                const networks = Array.from(networkMap.values()).sort((a, b) => {
                    if (a.active !== b.active) return (b.active ? 1 : 0) - (a.active ? 1 : 0);
                    return b.strength - a.strength;
                });

                const rNetworks = root.networks;
                const newRNetworks = [];

                for (const network of networks) {
                    const match = rNetworks.find(n => n.ssid === network.ssid && n.bssid === network.bssid);
                    if (match) {
                        match.lastIpcObject = network;
                        newRNetworks.push(match);
                    } else {
                        newRNetworks.push(apComp.createObject(root, {
                            lastIpcObject: network
                        }));
                    }
                }

                // Destroy orphans
                for (const rn of rNetworks) {
                    if (!newRNetworks.includes(rn)) {
                        rn.destroy();
                    }
                }

                root.networks = newRNetworks;
            }
        }
    }

    component AccessPoint: QtObject {
        required property var lastIpcObject
        readonly property string ssid: lastIpcObject.ssid
        readonly property string bssid: lastIpcObject.bssid
        readonly property int strength: lastIpcObject.strength
        readonly property int frequency: lastIpcObject.frequency
        readonly property bool active: lastIpcObject.active
        readonly property string security: lastIpcObject.security
        readonly property bool isSecure: security.length > 0
    }

    Component {
        id: apComp

        AccessPoint {}
    }
}
