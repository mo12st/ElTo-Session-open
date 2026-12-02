// Bridge between the manager UI and the data-only backends:
//   store.py --cli ...   (catalog, KDE listings, registry, imports)
//   elto-world ...       (status, apply, reset of worlds)
// One Process, serialized queue: the UI is user-paced, and a single process
// keeps callbacks unambiguous. Every reply is one JSON object on stdout.
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: bridge

    // Qt.resolvedUrl inside a QtObject returns the qrc:/qs-blackhole
    // placeholder, not the real file; Quickshell.shellPath resolves
    // against the shell root (the ui/ dir ManagerWindow.qml launches from).
    readonly property string storePath: (Quickshell.env("ELTO_WORLDS_DIR") || Quickshell.shellPath("../..")) + "/manager/store.py"
    readonly property string eltoWorld: (Quickshell.env("ELTO_WORLDS_DIR") || Quickshell.shellPath("../..")) + "/elto-world"
    readonly property string worldsDir: (Quickshell.env("ELTO_WORLDS_DIR") || Quickshell.shellPath("../..")) + "/worlds"

    property var queue: []
    property bool busy: false
    // session download log for the Downloads page: {title, state, detail}
    property ListModel history: ListModel {}

    signal statusChanged

    function run(args, cb) {
        queue.push({ args: args, cb: cb })
        if (!busy) _next()
    }
    function _next() {
        if (queue.length === 0) { busy = false; return }
        busy = true
        const job = queue.shift()
        proc._cb = job.cb
        proc.command = job.args
        proc.running = true
    }
    function _store(args, cb) { run(["python3", storePath, "--cli"].concat(args), cb) }

    function worlds(cb) { _store(["worlds"], cb) }
    function kde(category, search, cb) {
        const args = ["kde", category]
        if (search && search !== "") args.push(search)
        _store(args, cb)
    }
    function functions(cb) { _store(["functions"], cb) }
    function rices(cb) { _store(["rices"], cb) }
    function installed(cb) { _store(["installed"], cb) }
    function worldUpdates(cb) { _store(["updates"], cb) }
    function setEnabled(key, on, cb) { _store([on ? "enable" : "disable", key], cb) }
    function remove(key, cb) { _store(["remove", key], function (o) { cb(o); statusChanged() }) }
    function setOption(key, value, cb) { run([eltoWorld, "setoption", key, JSON.stringify(value)], function (o) { if (cb) cb(o); statusChanged() }) }
    function status(cb) { run([eltoWorld, "status"], cb) }
    function reset(cb) { run([eltoWorld, "reset"], function (o) { cb(o); statusChanged() }) }

    function installKde(entry, cb) {
        history.append({ title: entry.title || "KDE item", state: "running", detail: "downloading and verifying" })
        _store(["installarg", JSON.stringify(entry)], function (o) {
            const i = history.count - 1
            if (o.ok) history.setProperty(i, "state", "done")
            else { history.setProperty(i, "state", "failed"); history.setProperty(i, "detail", o.error || "failed") }
            statusChanged()
            if (cb) cb(o)
        })
    }
    // Install, then apply the item's default data part of every format it
    // ships (first variant; fonts: the Sans role only). cb gets {ok, applied,
    // failed, note}. A failed apply never undoes the install.
    function installAndApply(entry, cb) {
        installKde(entry, function (o) {
            if (!o.ok) { cb(o); return }
            run([eltoWorld, "kdeparts", o.path, entry.category || ""], function (po) {
                const p = (po && po.parts) || {}
                const queue = []
                for (const fmt in p)
                    if ((p[fmt] || []).length > 0 && (fmt.indexOf("font-") !== 0 || fmt === "font-sans"))
                        queue.push({ fmt: fmt, name: p[fmt][0] })
                const applied = [], failed = []
                const step = function () {
                    if (queue.length === 0) {
                        cb({ ok: true, applied: applied, failed: failed,
                             note: applied.length === 0 && failed.length === 0 ? "installed, nothing to apply automatically" : "" })
                        return
                    }
                    const q = queue.shift()
                    history.append({ title: (entry.title || "item") + " " + q.fmt + " " + q.name, state: "running", detail: "applying data part" })
                    run([eltoWorld, "applypart", o.path, q.fmt, q.name], function (ao) {
                        _applyPartDone(ao)
                        if (ao.ok) applied.push(q.name); else failed.push(q.name + ": " + (ao.error || "failed"))
                        step()
                    })
                }
                step()
            })
        })
    }
    function installRice(id) {
        history.append({ title: "Rice " + id, state: "running", detail: "fetching pinned commit, verifying byte-exact subset" })
        _store(["installrice", id], function (o) {
            const i = history.count - 1
            if (o.ok) history.setProperty(i, "state", "done")
            else { history.setProperty(i, "state", "failed"); history.setProperty(i, "detail", o.error || "failed") }
            statusChanged()
        })
    }
    function riceParts(key, cb) {
        _store(["ricedir", key], function (o) {
            if (!o.ok) { cb(o); return }
            run([eltoWorld, "parts", o.path], cb)
        })
    }
    function applyRicePart(key, fmt, name, cb) {
        history.append({ title: key + " " + fmt + " " + name, state: "running", detail: "applying data part" })
        _store(["ricedir", key], function (o) {
            if (!o.ok) { _applyPartDone(o); cb(o); return }
            run([eltoWorld, "applypart", o.path, fmt, name], function (ao) { _applyPartDone(ao); cb(ao) })
        })
    }
    function riceProfile(key, cb) { _store(["riceprofile", key], cb) }
    function applyRiceVariant(key, variant, cb) {
        history.append({ title: key + " full look " + variant, state: "running", detail: "applying the reviewed data profile" })
        _store(["ricedir", key], function (o) {
            if (!o.ok) { _applyPartDone(o); cb(o); return }
            _store(["riceprofile", key], function (po) {
                if (!po.ok || !po.profile) { _applyPartDone(po.ok ? { ok: false, error: "no reviewed profile" } : po); cb(po); return }
                run([eltoWorld, "applyrice", o.path, po.path, variant], function (ao) { _applyPartDone(ao); cb(ao) })
            })
        })
    }
    function kdeParts(key, category, cb) {
        _store(["kdedir", key], function (o) {
            if (!o.ok) { cb(o); return }
            run([eltoWorld, "kdeparts", o.path, category], cb)
        })
    }
    function applyKdePart(key, fmt, name, cb) {
        history.append({ title: key + " " + fmt + " " + name, state: "running", detail: "applying data part" })
        _store(["kdedir", key], function (o) {
            if (!o.ok) { _applyPartDone(o); cb(o); return }
            run([eltoWorld, "applypart", o.path, fmt, name], function (ao) { _applyPartDone(ao); cb(ao) })
        })
    }
    function splashReset(key, cb) {
        history.append({ title: key + " default splash", state: "running", detail: "clearing ksplashrc, removing the installed splash" })
        _store(["kdedir", key], function (o) {
            if (!o.ok) { _applyPartDone(o); cb(o); return }
            run([eltoWorld, "kdeparts", o.path, "boot"], function (po) {
                const ids = (po.parts && po.parts.splash) || []
                run(ids.length ? [eltoWorld, "splashreset", ids[0]] : [eltoWorld, "splashreset"],
                    function (ao) { _applyPartDone(ao); cb(ao) })
            })
        })
    }
    function kdeDetail(id, cb) { _store(["kdedetail", id], cb) }
    function _applyPartDone(o) {
        const i = history.count - 1
        if (o.ok) history.setProperty(i, "state", "done")
        else { history.setProperty(i, "state", "failed"); history.setProperty(i, "detail", o.error || "apply failed") }
        statusChanged()
    }
    function installWorld(id, cb) {
        history.append({ title: "World " + id, state: "running", detail: "installing into the user worlds dir" })
        _store(["installworld", id], function (o) {
            const i = history.count - 1
            if (o.ok) history.setProperty(i, "state", "done")
            else { history.setProperty(i, "state", "failed"); history.setProperty(i, "detail", o.error || "failed") }
            statusChanged()
            if (cb) cb(o)
        })
    }
    function applyWorld(id) {
        // apply from the INSTALLED copy; the repo worlds dir is not the
        // user's world library
        history.append({ title: "World " + id, state: "running", detail: "applying overlay" })
        _store(["worlddir", id], function (o) {
            if (!o.ok) {
                const i = history.count - 1
                history.setProperty(i, "state", "failed")
                history.setProperty(i, "detail", o.error || "not installed")
                statusChanged()
                return
            }
            run([eltoWorld, "apply", o.path], function (ao) {
                const i = history.count - 1
                if (ao.ok) history.setProperty(i, "state", "done")
                else { history.setProperty(i, "state", "failed"); history.setProperty(i, "detail", ao.error || "apply failed") }
                statusChanged()
            })
        })
    }

    property Process proc: Process {
        property var _cb: null
        stdout: StdioCollector {
            onStreamFinished: {
                let out
                try { out = JSON.parse(text) } catch (e) { out = { ok: false, error: "bad bridge output" } }
                const cb = proc._cb
                proc._cb = null
                if (cb) cb(out)
                bridge._next()
            }
        }
    }
}
