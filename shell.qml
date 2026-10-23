import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import "DockLayout.js" as DockLayout

ShellRoot {
    id: root
    property var pins: ["google-chrome", "discord", "claude-web", "chatgpt", "spotify", "t3code", "com.microsoft.VSCode", "obsidian", "foot", "localsend"]
    property var busy: ({})
    property var panels: []
    property bool review: false
    // Toggled with Alt+Z (IPC target "dock"). Not revealed by hovering.
    property bool dockOpen: false
    property int slotWidth: 45
    property int dockHeight: 64
    readonly property int bodyHeight: dockHeight
    property int iconBase: 34
    property int iconPeak: 58
    property int padding: 12
    property int radius: 18
    property int bottomGap: 8
    property int topGap: 8
    property bool showTooltips: true
    // Running-app indicator under the icons. Configurable from Hyprland
    // Settings → Dock (persisted in settings.json).
    property bool showIndicator: true
    property string indicatorStyle: "dot"   // "dot" | "bar"
    property int indicatorSize: 6
    property string indicatorColor: "#ffffff"
    readonly property int iconBaseline: Math.round((bodyHeight + iconBase) / 2)
    // Room above the glass for magnified icons and their hover labels.
    readonly property int windowHeight: Math.round(bodyHeight + bottomGap + 6 + Math.max(0, iconPeak + 36 - iconBaseline))
    property var iconIndex: ({})
    // Cached presentation artwork preserves existing app frames and original logos.
    property var preparedIcons: ({})
    readonly property string artworkRequest: JSON.stringify(apps.map(e => ({id:e.id,source:originalIcon(e)})))
    onArtworkRequestChanged: artworkRefresh.restart()
    Process {
        id: artworkScan
        property string request: "[]"
        command: ["python3", Qt.resolvedUrl("prepare-icons.py").toString().replace("file://", ""), request]
        stdout: StdioCollector { onStreamFinished: {
            try { root.preparedIcons = JSON.parse(text); } catch(e) { console.warn("Dock artwork:", e); }
        } }
        onRunningChanged: if (!running && request !== root.artworkRequest) artworkRefresh.restart()
    }
    Timer {
        id: artworkRefresh; interval: 120
        onTriggered: {
            if (artworkScan.running) return;
            artworkScan.request = root.artworkRequest;
            artworkScan.running = true;
        }
    }
    Process {
        id: iconScan
        command: ["python3", Qt.resolvedUrl("icon-index.py").toString().replace("file://", "")]
        stdout: StdioCollector { onStreamFinished: { try { root.iconIndex = JSON.parse(text); } catch(e) { console.warn("Icon index:",e); } } }
    }
    Timer { id: iconRefresh; interval: 500; onTriggered: iconScan.running = true }
    Connections { target: DesktopEntries.applications; function onValuesChanged() { iconRefresh.restart(); } }
    Component.onCompleted: iconScan.running = true
    readonly property var entries: DesktopEntries.applications.values
    readonly property var apps: pins.map(id => entries.find(e => e.id === id)).filter(e => !!e)
    function norm(s) { return String(s || "").toLowerCase().replace(/\.desktop$/, ""); }
    function matches(e, t) {
        const app = norm(t.appId), id = norm(e.id), cls = norm(e.startupClass);
        if (id === "claude-web") return app === "claude-web" || app.indexOf("claude.ai") >= 0;
        if (id === "google-chrome") return app === "google-chrome" || app === "google-chrome-stable";
        return app === id || (!!cls && app === cls) || app === norm(e.name) ||
            (id === "com.microsoft.vscode" && app === "code") || (id === "obsidian" && app === "obsidian");
    }
    function windows(e) { return ToplevelManager.toplevels.values.filter(t => matches(e,t)); }
    function originalIcon(e) {
        if (!e) return "";
        const v = e.icon || "application-x-executable";
        return v.startsWith("/") ? "file://" + v : (root.iconIndex[v] ? "file://" + root.iconIndex[v] : (Quickshell.iconPath(v, true) || Quickshell.iconPath("application-x-executable")));
    }
    function icon(e) {
        const original = originalIcon(e);
        return preparedIcons[original] ? preparedIcons[original].source : original;
    }
    function activate(e, newWindow) {
        const ws = windows(e);
        if (ws.length && !newWindow) {
            const active = ws.findIndex(w => w.activated);
            ws[(active + 1) % ws.length].activate();
            return false;
        }
        if (busy[e.id]) return false;
        busy = Object.assign({}, busy, { [e.id]: Date.now() });
        Quickshell.execDetached(["uwsm-app", "--", "gtk-launch", e.id + ".desktop"]);
        return true;
    }
    function saveSettings() {
        settings.setText(JSON.stringify({
            pins: pins,
            iconBase: iconBase,
            iconPeak: iconPeak,
            slotWidth: slotWidth,
            dockHeight: dockHeight,
            padding: padding,
            radius: radius,
            bottomGap: bottomGap,
            topGap: topGap,
            showTooltips: showTooltips,
            showIndicator: showIndicator,
            indicatorStyle: indicatorStyle,
            indicatorSize: indicatorSize,
            indicatorColor: indicatorColor
        }, null, 2));
    }
    function applySettings(raw) {
        try {
            const s = JSON.parse(raw);
            if (Array.isArray(s.pins)) pins = s.pins;
            if (s.iconBase !== undefined) iconBase = Math.max(16, Math.min(80, Math.round(Number(s.iconBase))));
            if (s.iconPeak !== undefined) iconPeak = Math.max(16, Math.min(120, Math.round(Number(s.iconPeak))));
            if (s.slotWidth !== undefined) slotWidth = Math.max(20, Math.min(140, Math.round(Number(s.slotWidth))));
            if (s.dockHeight !== undefined) dockHeight = Math.max(32, Math.min(180, Math.round(Number(s.dockHeight))));
            if (s.padding !== undefined) padding = Math.max(0, Math.min(60, Math.round(Number(s.padding))));
            if (s.radius !== undefined) radius = Math.max(0, Math.min(90, Math.round(Number(s.radius))));
            if (s.bottomGap !== undefined) bottomGap = Math.max(0, Math.min(80, Math.round(Number(s.bottomGap))));
            if (s.topGap !== undefined) topGap = Math.max(0, Math.min(80, Math.round(Number(s.topGap))));
            if (s.showTooltips !== undefined) showTooltips = !!s.showTooltips;
            if (s.showIndicator !== undefined) showIndicator = !!s.showIndicator;
            if (s.indicatorStyle === "dot" || s.indicatorStyle === "bar") indicatorStyle = s.indicatorStyle;
            if (s.indicatorSize !== undefined) indicatorSize = Math.max(2, Math.min(16, Math.round(Number(s.indicatorSize))));
            if (typeof s.indicatorColor === "string" && /^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/.test(s.indicatorColor)) indicatorColor = s.indicatorColor;
        } catch (e) { console.warn("Dock settings:", e); }
    }
    function savePins(next) { pins = next; saveSettings(); }
    function movePin(id, delta) {
        const p = pins.slice(), i = p.indexOf(id), j = i + delta;
        if (i < 0 || j < 0 || j >= p.length) return;
        p.splice(i, 1); p.splice(j, 0, id); savePins(p);
    }
    function movePinTo(id, index) {
        const p = pins.slice(), i = p.indexOf(id);
        if (i < 0) return;
        const j = Math.max(0, Math.min(p.length - 1, Math.round(Number(index))));
        if (i === j) return;
        p.splice(i, 1); p.splice(j, 0, id); savePins(p);
    }
    FileView {
        id: settings
        path: Quickshell.env("HOME") + "/.config/quickshell/classic-dock/settings.json"
        watchChanges: true
        onLoaded: root.applySettings(text())
        onFileChanged: reload()
    }
    FileView {
        id: themeWatch
        path: Quickshell.env("HOME") + "/.local/state/omarchy/current/theme.name"
        watchChanges: true
        onFileChanged: { reload(); artworkRefresh.restart(); }
    }
    Timer {
        interval: 500; running: Object.keys(root.busy).length > 0; repeat: true
        onTriggered: {
            const next = {};
            for (const id in root.busy) {
                const e = root.apps.find(a => a.id === id);
                if (e && !root.windows(e).length && Date.now() - root.busy[id] < 10000) next[id] = root.busy[id];
            }
            root.busy = next;
        }
    }
    IpcHandler {
        target: "dock"
        function review(show: bool): void { root.review = show; }
        function toggle(): void { root.dockOpen = !root.dockOpen; }
        function reveal(): void { root.dockOpen = true; }
        function conceal(): void { root.dockOpen = false; }
        function reloadSettings(): void { settings.reload(); }
        function status(): string { return JSON.stringify({open:root.dockOpen,pins: root.pins, apps: root.apps.map(e => ({id:e.id,name:e.name,icon:root.icon(e),original:root.originalIcon(e),artwork:root.preparedIcons[root.originalIcon(e)],windows:root.windows(e).length})), panels: root.panels.map(p => p.snapshot())}); }
        function animate(index: int): void { root.panels.forEach(p => p.animate(index)); }
        function add(monitor: string): void { const p=root.panels.find(p=>p.screen.name===monitor); if(p)p.showPicker(); }
    }
    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: dock
            required property var modelData
            screen: modelData
            anchors.bottom: true
            implicitWidth: Math.min(screen.width, root.apps.length * root.slotWidth + 280)
            implicitHeight: root.windowHeight
            color: "transparent"
            // Reserve only the resting dock strip (glass + margins), not
            // the headroom used by magnification and hover labels. A zero zone
            // releases the space while the dock is hidden.
            readonly property bool fullscreenActive: ToplevelManager.toplevels.values.some(t => t.fullscreen && t.activated && Array.from(t.screens).some(s => s.name === screen.name))
            exclusionMode: fullscreenActive ? ExclusionMode.Ignore : ExclusionMode.Normal
            exclusiveZone: (root.dockOpen && !fullscreenActive) ? root.bodyHeight + root.bottomGap + root.topGap : 0
            WlrLayershell.namespace: "classic-dock"
            WlrLayershell.layer: WlrLayer.Top
            visible: !ToplevelManager.toplevels.values.some(t => t.appId === "org.omarchy.screensaver") && (!fullscreenActive || root.dockOpen || dragging || menu.visible || picker.visible)
            onFullscreenActiveChanged: {
                if (fullscreenActive) {
                    root.dockOpen = false;
                    if (dragging) cancelDrag();
                }
            }
            property real pointerX: -1000
            property bool dragging: false
            property string dragId: ""
            property int dragFrom: -1
            property int dragTarget: -1
            property int dragTargetPin: -1
            property real dragPointerX: 0
            property real dragOffset: 0
            property real dragWidth: root.iconBase
            property string dragIcon: ""
            property real lastDragEnd: 0
            readonly property bool magnifying: (pointer.hovered || iconHovered) && shown && !menu.visible && !picker.visible && !dragging
            property real zoom: magnifying ? 1 : 0
            Behavior on zoom { NumberAnimation { duration: dock.dragging ? 0 : (dock.magnifying ? 130 : 180); easing.type: Easing.OutCubic } }
            readonly property var lens: DockLayout.layout(root.apps.length, root.slotWidth, root.iconBase, root.iconPeak, pointerX, dock.width/2, zoom)
            readonly property bool iconHovered: Array.from({length:slots.count}, (_,i) => slots.itemAt(i)).some(s => s && s.hovered)
            readonly property bool shown: root.dockOpen || menu.visible || picker.visible || root.review || dragging
            property real slide: shown ? 0 : 100
            Behavior on slide { NumberAnimation { duration: dock.shown ? 200 : 180; easing.type: Easing.OutCubic } }
            Component.onCompleted: root.panels = root.panels.concat([dock])
            Component.onDestruction: root.panels = root.panels.filter(p => p !== dock)
            function animate(i) { const s = slots.itemAt(i); if (s) s.bounce(); }
            function showPicker() { menu.visible=false; picker.visible=true; }
            function hidePicker() { picker.visible=false; }
            function startDrag(index, px, width) {
                const app = root.apps[index];
                if (!app) return;
                const item = lens.items[index];
                dragOffset = item ? px - item.center : 0;
                dragWidth = Math.max(16, Number(width) || root.iconBase);
                dragPointerX = px;
                dragId = app.id;
                dragFrom = index;
                dragTarget = index;
                dragTargetPin = root.pins.indexOf(app.id);
                dragIcon = root.icon(app);
                dragging = true;
            }
            function updateDrag(px) {
                dragPointerX = px;
                const items = lens.items;
                if (!items.length) return;
                let best = 0, dist = Infinity;
                for (let i = 0; i < items.length; i++) {
                    const d = Math.abs(items[i].center - px);
                    if (d < dist) { dist = d; best = i; }
                }
                dragTarget = Math.max(0, Math.min(root.apps.length - 1, best));
                const targetApp = root.apps[dragTarget];
                dragTargetPin = targetApp ? root.pins.indexOf(targetApp.id) : -1;
            }
            function finishDrag() {
                if (!dragging) return;
                const id = dragId, target = dragTargetPin;
                lastDragEnd = Date.now();
                if (id && target >= 0) root.movePinTo(id, target);
                dragging = false;
                dragId = "";
                dragFrom = -1;
                dragTarget = -1;
                dragTargetPin = -1;
            }
            function cancelDrag() {
                if (!dragging) return;
                lastDragEnd = Date.now();
                dragging = false;
                dragId = "";
                dragFrom = -1;
                dragTarget = -1;
                dragTargetPin = -1;
            }
            function snapshot() { return {screen:screen.name,shown:shown,menu:menu.visible,picker:picker.visible,query:search.text,slide:slide,body:{x:glass.x,y:body.y,width:glass.width,height:glass.height,radius:glass.radius},hitHeight:hit.height,slots:Array.from({length:slots.count}, (_,i) => {const s=slots.itemAt(i);return {id:s.modelData.id,x:s.x,width:s.width,height:s.height,iconSize:s.iconSize,center:s.x+s.width/2,indicator:{show:root.showIndicator,style:root.indicatorStyle,size:root.indicatorSize,color:root.indicatorColor},scale:s.visualScale,lift:s.lift};})}; }
            Item {
                id: hit
                x: glass.x; width: glass.width
                y: dock.slide < 99 ? body.y + Math.min(-2, root.iconBaseline - root.iconPeak - 4) : dock.height - 2
                height: dock.shown ? dock.height - y : 0
            }
            mask: Region { item: hit }
            // Input and painted extents are independent; only the glass is blurred.
            Item {
                anchors.fill: parent
                HoverHandler { id: pointer; onPointChanged: dock.pointerX = point.position.x }
            }
            Item {
                id: body
                x: 0; y: dock.height - root.bodyHeight - root.bottomGap + dock.slide
                width: dock.width; height: root.bodyHeight
                readonly property var dropItem: (dock.dragging && dock.dragTarget >= 0 && dock.dragTarget < dock.lens.items.length) ? dock.lens.items[dock.dragTarget] : null
                Rectangle {
                    id: glass
                    x: (dock.width - width) / 2; y: 0
                    // The glass never scales with hover, press or launch.
                    width: dock.lens.width + root.padding * 2; height: root.bodyHeight; radius: root.radius
                    color: "#60384048"; border.width: 1; border.color: "#55ffffff"
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        shadowEnabled: true; shadowOpacity: .15; shadowBlur: .4
                        shadowVerticalOffset: 3; shadowColor: "black"
                    }
                }
                MouseArea {
                    anchors.fill: glass; acceptedButtons: Qt.RightButton
                    onClicked: { menu.app = null; menu.slotIndex = -1; menu.visible = true; }
                }
                Rectangle {
                    visible: body.dropItem !== null
                    x: body.dropItem ? body.dropItem.x + 2 : 0
                    y: 4
                    width: body.dropItem ? Math.max(0, body.dropItem.width - 4) : 0
                    height: Math.max(0, root.bodyHeight - 8)
                    radius: Math.min(root.radius, 10)
                    color: "#333478f6"
                    border.width: 1
                    border.color: "#883478f6"
                }
                Item {
                    x: 0; y: 0; width: dock.width; height: root.bodyHeight
                    Repeater {
                        id: slots
                        model: root.apps
                        Item {
                            id: slot
                            required property var modelData
                            required property int index
                            readonly property var geometry: dock.lens.items[index] || ({x:0,width:root.slotWidth,size:root.iconBase})
                            x: geometry.x; width: geometry.width; height: root.bodyHeight
                            property real iconSize: geometry.size
                            property bool hovered: mouse.containsMouse
                            property var appWindows: root.windows(modelData)
                            property real lift: 0
                            property real visualScale: mouse.pressed && mouse.containsMouse && mouse.pressedButtons === Qt.LeftButton ? .96 : 1
                            Behavior on visualScale { NumberAnimation { duration: 80; easing.type: Easing.OutQuad } }
                            function bounce() { launchMotion.restart(); }
                            SequentialAnimation {
                                id: launchMotion
                                NumberAnimation { target: slot; property: "lift"; to: -10; duration: 160; easing.type: Easing.OutQuad }
                                NumberAnimation { target: slot; property: "lift"; to: 1; duration: 140; easing.type: Easing.InQuad }
                                NumberAnimation { target: slot; property: "lift"; to: 0; duration: 100; easing.type: Easing.OutQuad }
                            }
                            Image {
                                id: appImage
                                x: (slot.width-width)/2; y: root.iconBaseline-height+slot.lift; width: slot.iconSize; height: width
                                scale: slot.visualScale; source: root.icon(slot.modelData)
                                opacity: dock.dragging && (dock.dragId === slot.modelData.id || slot.index === dock.dragTarget) ? 0 : 1
                                Behavior on opacity { NumberAnimation { duration: 90 } }
                                fillMode: Image.PreserveAspectFit; smooth: true; mipmap: true; sourceSize: Qt.size(256,256)
                            }
                            Rectangle {
                                readonly property int barHeight: Math.max(3, Math.round(root.indicatorSize * 0.5))
                                readonly property int barWidth: Math.max(10, Math.round(slot.width * 0.42))
                                readonly property bool dragging: dock.dragging && (dock.dragId === slot.modelData.id || slot.index === dock.dragTarget)
                                visible: root.showIndicator && slot.appWindows.length > 0 && !dragging
                                x: (slot.width - width) / 2
                                width: root.indicatorStyle === "bar" ? barWidth : root.indicatorSize
                                height: root.indicatorStyle === "bar" ? barHeight : root.indicatorSize
                                y: Math.min(root.iconBaseline + 3, root.bodyHeight - height - 1)
                                radius: height / 2
                                color: root.indicatorColor
                                antialiasing: true
                            }
                            Rectangle {
                                visible: root.showTooltips && mouse.containsMouse && !mouse.pressed && !menu.visible && !picker.visible && !dock.dragging
                                x: (slot.width - width) / 2; y: appImage.y - 36
                                width: label.implicitWidth + 20; height: 28; radius:6
                                color:"#ed29292b"; border.width:1; border.color:"#405f5f62"
                                Text { id:label; anchors.centerIn:parent; text:slot.modelData.name; font.family:"Inter"; font.pixelSize:12; color:"#f5f5f7" }
                            }
                            MouseArea {
                                id: mouse
                                x: 0; y: Math.min(0,appImage.y); width:slot.width; height:slot.height-y
                                hoverEnabled:true
                                property real pressX: 0
                                property real pressY: 0
                                property bool dragStarted: false
                                cursorShape: dragStarted ? Qt.ClosedHandCursor : Qt.ArrowCursor
                                onPressed: event => {
                                    if (event.button === Qt.LeftButton) {
                                        const p = mapToItem(dock.contentItem, event.x, event.y);
                                        pressX = p.x; pressY = p.y; dragStarted = false;
                                    }
                                }
                                onPositionChanged: event => {
                                    const p = mapToItem(dock.contentItem, event.x, event.y);
                                    dock.pointerX = p.x;
                                    if (!mouse.pressed || !(mouse.pressedButtons & Qt.LeftButton)) return;
                                    if (!dragStarted && Math.abs(p.x - pressX) > 6 && Math.abs(p.x - pressX) > Math.abs(p.y - pressY)) {
                                        dragStarted = true;
                                        dock.startDrag(slot.index, p.x, slot.iconSize);
                                    }
                                    if (dragStarted) dock.updateDrag(p.x);
                                }
                                onReleased: event => {
                                    if (dragStarted) {
                                        dragStarted = false;
                                        dock.finishDrag();
                                    }
                                }
                                onCanceled: {
                                    if (dragStarted) {
                                        dragStarted = false;
                                        dock.cancelDrag();
                                    }
                                }
                                acceptedButtons:Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                onClicked: event => {
                                    if (dragStarted || Date.now() - dock.lastDragEnd < 250) return;
                                    if (event.button === Qt.RightButton) { menu.app = slot.modelData; menu.slotIndex = slot.index; menu.visible = !menu.visible; }
                                    else if (root.activate(slot.modelData, event.button === Qt.MiddleButton)) slot.bounce();
                                }
                            }
                        }
                    }
                }
                Image {
                    id: dragProxy
                    visible: dock.dragging
                    x: dock.dragPointerX - width/2 - dock.dragOffset
                    y: root.iconBaseline - height
                    width: dock.dragWidth; height: width
                    source: dock.dragIcon
                    fillMode: Image.PreserveAspectFit
                    smooth: true; mipmap: true; sourceSize: Qt.size(256,256)
                    scale: 1.06
                    opacity: .96
                    z: 50
                }
            }
            PanelWindow {
                id: menu
                visible: false
                screen: dock.screen
                anchors { top:true; bottom:true; left:true; right:true }
                exclusionMode: ExclusionMode.Ignore
                WlrLayershell.namespace: "classic-dock-popup"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
                onVisibleChanged: if (visible) Qt.callLater(() => menuCard.forceActiveFocus())
                property var app: null
                property int slotIndex: -1
                readonly property var actions: app ? [root.windows(app).length ? "Bring to Front" : "Open", "Reopen", "Move Left", "Move Right", "Remove from Dock", "Add Application…"] : ["Add Application…"]
                color:"transparent"
                MouseArea { anchors.fill:parent; onClicked:menu.visible=false }
                Rectangle {
                    id:menuCard
                    x: Math.max(8,Math.min(menu.screen.width-width-8,(menu.screen.width-dock.width)/2+(menu.slotIndex < 0 ? dock.width/2 : dock.lens.items[menu.slotIndex].center)-width/2))
                    y:menu.height-root.bodyHeight-38-height; width:216; height:menu.actions.length*31+12
                    radius:10; color:"#f02a2a2c"; border.width:1; border.color:"#775f5f62"
                    focus:true; Keys.onEscapePressed:menu.visible=false
                    MouseArea { anchors.fill:parent }
                    Column { x:6; y:6
                        Repeater { model:menu.actions
                            Rectangle {
                                required property string modelData
                                required property int index
                                width:204; height:31; radius:5
                                color:actionMouse.containsMouse ? "#3478f6" : "transparent"
                                Text { x:10; anchors.verticalCenter:parent.verticalCenter; text:modelData; font.family:"Inter"; font.pixelSize:13; color:"#f5f5f7" }
                                MouseArea { id:actionMouse; anchors.fill:parent; hoverEnabled:true
                                    onClicked: {
                                        const a=menu.app, i=index;
                                        menu.visible=false;
                                        if (!a || i===5) { dock.showPicker(); return; }
                                        if (i===0 || i===1) { if(root.activate(a,i===1)) dock.animate(root.apps.findIndex(e=>e.id===a.id)); }
                                        else if (i===2 || i===3) root.movePin(a.id,i===2 ? -1 : 1);
                                        else if (i===4) root.savePins(root.pins.filter(id=>id!==a.id));
                                    }
                                }
                            }
                        }
                    }
                }
            }
            PanelWindow {
                id: picker
                visible:false
                screen:dock.screen
                anchors { top:true; bottom:true; left:true; right:true }
                color:"transparent"
                exclusionMode:ExclusionMode.Ignore
                WlrLayershell.namespace:"classic-dock-popup"
                WlrLayershell.layer:WlrLayer.Overlay
                WlrLayershell.keyboardFocus:visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
                onVisibleChanged: if(visible) { search.text=""; Qt.callLater(() => search.forceActiveFocus()); }
                MouseArea { anchors.fill:parent; onClicked:dock.hidePicker() }
                Rectangle {
                    x:(picker.width-width)/2; y:picker.height-root.bodyHeight-38-height; width:340; height:420
                    radius:12; color:"#f229292b"; border.width:1; border.color:"#775f5f62"
                    Keys.onEscapePressed:dock.hidePicker()
                    MouseArea { anchors.fill:parent }
                    Text { x:16; y:14; text:"Add Application to Dock"; color:"white"; font.family:"Inter"; font.pixelSize:14; font.weight:Font.DemiBold }
                    TextField {
                        id:search; x:12; y:43; width:316; height:34; placeholderText:"Search applications…"; color:"white"; font.family:"Inter"
                        background:Rectangle { radius:6; color:"#303034"; border.color:"#55555b" }
                        Keys.onEscapePressed:dock.hidePicker()
                    }
                    ListView {
                        x:8; y:85; width:324; height:327; clip:true
                        model:root.entries.filter(e=>!e.noDisplay && root.pins.indexOf(e.id)<0 && e.name.toLowerCase().indexOf(search.text.toLowerCase())>=0).sort((a,b)=>a.name.localeCompare(b.name))
                        ScrollBar.vertical:ScrollBar {}
                        delegate:Rectangle {
                            required property var modelData
                            width:324; height:40; radius:6; color:addMouse.containsMouse ? "#3478f6" : "transparent"
                            Image { x:8; y:8; width:24; height:24; source:root.icon(modelData); fillMode:Image.PreserveAspectFit }
                            Text { x:42; anchors.verticalCenter:parent.verticalCenter; width:270; elide:Text.ElideRight; text:modelData.name; color:"white"; font.family:"Inter"; font.pixelSize:13 }
                            MouseArea { id:addMouse; anchors.fill:parent; hoverEnabled:true; onClicked:{root.savePins(root.pins.concat([modelData.id]));dock.hidePicker();} }
                        }
                    }
                }
            }
        }
    }
}
