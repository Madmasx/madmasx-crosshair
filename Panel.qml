import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "madmasx.crosshair"

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // Soporte horizontal y vertical (Omarchy 4.5+)
  implicitWidth: root.vertical ? root.barSize : barBtn.implicitWidth
  implicitHeight: root.vertical ? Math.max(barBtn.implicitHeight, 26) : root.barSize

  readonly property string home: Quickshell.env("HOME")
  readonly property string stateFile: root.home + "/.local/state/omarchy/plugins/madmasx.crosshair/config.json"
  readonly property var hostShellScreen: QsWindow.window ? QsWindow.window.screen : null
  readonly property string hostScreenName: root.hostShellScreen ? String(root.hostShellScreen.name || "") : ""
  readonly property bool isPrimaryBar: Quickshell.screens.length <= 1
    || (root.hostScreenName !== "" && root.hostScreenName === Quickshell.screens[0].name)

  // Estado del crosshair
  property bool opened: false
  property string activeTab: "reticle" // reticle | game
  property bool enabledOverlay: false
  property bool autoMode: false
  property bool gameDetected: false
  property string gameMonitor: ""
  property string targetMonitor: "auto" // "auto" | "<screenName>"
  property string activePreset: "warzone"
  property string styleKind: "dot"      // dot | dotCross | holo | cross | tCross | chevron | sniper
  property string dotColor: "#ff2233"
  property int dotSize: 5               // 2..16 px
  property int lineThickness: 2         // 1..5 px
  property int crossGap: 5              // 0..16 px
  property real dotOpacity: 0.95        // 0.2..1.0
  property bool outline: true
  property bool glowEnabled: true
  property int offsetX: 0               // -10..10 px
  property int offsetY: 0               // -10..10 px
  property var customGames: []          // lista de clases personalizadas en minúsculas
  property string lastAddedNotice: ""

  property bool _saving: false

  readonly property bool monitorMatches: {
    if (root.targetMonitor !== "auto") {
      return root.hostScreenName === root.targetMonitor
    }
    if (root.autoMode) {
      return root.gameMonitor === "" ? root.isPrimaryBar : (root.gameMonitor === root.hostScreenName)
    }
    const fm = Hyprland.focusedMonitor
    if (fm && fm.name && root.hostScreenName) return fm.name === root.hostScreenName
    return root.isPrimaryBar
  }

  readonly property bool effectiveVisible: {
    if (!root.monitorMatches) return false
    if (root.autoMode) return root.gameDetected
    return root.enabledOverlay
  }

  readonly property color panelBg: Commons.Color.popups ? Commons.Color.popups.background : "#121212"
  readonly property color panelFg: Commons.Color.popups ? Commons.Color.popups.text : "#ffffff"
  readonly property color panelBorder: Commons.Color.popups ? Commons.Color.popups.border : "#333333"
  readonly property color accentCol: Commons.Color.accent || "#ff2233"
  readonly property color mutedCol: Commons.Color.muted || "#888888"

  readonly property var colorPresets: [
    "#ff2233", // Rojo Warzone
    "#00ff66", // Verde neón
    "#00e5ff", // Cian
    "#ffe600", // Amarillo
    "#ffffff", // Blanco
    "#ff2e97"  // Magenta
  ]

  readonly property var quickPresets: [
    { id: "warzone", styleKind: "dot",      dotColor: "#ff2233", dotSize: 5, lineThickness: 2, crossGap: 5, dotOpacity: 0.95, outline: true, glowEnabled: true },
    { id: "smg",     styleKind: "holo",     dotColor: "#00ff66", dotSize: 4, lineThickness: 2, crossGap: 6, dotOpacity: 0.92, outline: true, glowEnabled: true },
    { id: "sniper",  styleKind: "sniper",   dotColor: "#00e5ff", dotSize: 3, lineThickness: 1, crossGap: 4, dotOpacity: 0.95, outline: true, glowEnabled: false },
    { id: "thead",   styleKind: "tCross",   dotColor: "#ffe600", dotSize: 4, lineThickness: 2, crossGap: 5, dotOpacity: 0.95, outline: true, glowEnabled: false }
  ]

  readonly property var styleChoices: [
    { id: "dot",      key: "style.dot" },
    { id: "dotCross", key: "style.dotCross" },
    { id: "holo",     key: "style.holo" },
    { id: "cross",    key: "style.cross" },
    { id: "tCross",   key: "style.tCross" },
    { id: "chevron",  key: "style.chevron" },
    { id: "sniper",   key: "style.sniper" }
  ]

  readonly property var monitorChoices: {
    const out = [{ id: "auto", label: strings.t("monitor.auto") }]
    for (let i = 0; i < Quickshell.screens.length; i++) {
      const s = Quickshell.screens[i]
      if (s && s.name) out.push({ id: String(s.name), label: String(s.name) })
    }
    return out
  }

  function shq(s) {
    return "'" + String(s || "").replace(/'/g, "'\\''") + "'"
  }

  function open() { root.opened = true }
  function close() { root.opened = false }
  function closeForPopoutSwitch() { root.opened = false }
  function toggle() { root.opened ? root.close() : root.open() }

  function applyPreset(presetId) {
    for (let i = 0; i < root.quickPresets.length; i++) {
      const p = root.quickPresets[i]
      if (p.id === presetId) {
        root.activePreset = p.id
        root.styleKind = p.styleKind
        root.dotColor = p.dotColor
        root.dotSize = p.dotSize
        root.lineThickness = p.lineThickness
        root.crossGap = p.crossGap
        root.dotOpacity = p.dotOpacity
        root.outline = p.outline
        root.glowEnabled = p.glowEnabled
        root.saveState()
        return
      }
    }
  }

  function nextPreset() {
    let idx = 0
    for (let i = 0; i < root.quickPresets.length; i++) {
      if (root.quickPresets[i].id === root.activePreset) {
        idx = (i + 1) % root.quickPresets.length
        break
      }
    }
    root.applyPreset(root.quickPresets[idx].id)
  }

  function removeCustomGame(name) {
    const next = []
    for (let i = 0; i < root.customGames.length; i++) {
      if (root.customGames[i] !== name) next.push(root.customGames[i])
    }
    root.customGames = next
    root.saveState()
    if (root.autoMode) checkGameDebounce.restart()
  }

  function loadState(raw) {
    if (root._saving) return
    try {
      const c = JSON.parse(String(raw || "{}"))
      if (!c || typeof c !== "object") return
      if (typeof c.enabledOverlay === "boolean") root.enabledOverlay = c.enabledOverlay
      if (typeof c.autoMode === "boolean") root.autoMode = c.autoMode
      if (typeof c.targetMonitor === "string") root.targetMonitor = c.targetMonitor
      if (typeof c.activePreset === "string") root.activePreset = c.activePreset
      if (typeof c.styleKind === "string") root.styleKind = c.styleKind
      if (typeof c.dotColor === "string") root.dotColor = c.dotColor
      if (typeof c.dotSize === "number") root.dotSize = Math.max(2, Math.min(16, Math.round(c.dotSize)))
      if (typeof c.lineThickness === "number") root.lineThickness = Math.max(1, Math.min(5, Math.round(c.lineThickness)))
      if (typeof c.crossGap === "number") root.crossGap = Math.max(0, Math.min(16, Math.round(c.crossGap)))
      if (typeof c.dotOpacity === "number") root.dotOpacity = Math.max(0.2, Math.min(1.0, c.dotOpacity))
      if (typeof c.outline === "boolean") root.outline = c.outline
      if (typeof c.glowEnabled === "boolean") root.glowEnabled = c.glowEnabled
      if (typeof c.offsetX === "number") root.offsetX = Math.max(-10, Math.min(10, Math.round(c.offsetX)))
      if (typeof c.offsetY === "number") root.offsetY = Math.max(-10, Math.min(10, Math.round(c.offsetY)))
      if (Array.isArray(c.customGames)) root.customGames = c.customGames.map(function(x) { return String(x).toLowerCase() })
    } catch (e) {}
    if (root.autoMode) checkGameDebounce.restart()
  }

  function saveState() {
    root._saving = true
    const payload = JSON.stringify({
      enabledOverlay: root.enabledOverlay,
      autoMode: root.autoMode,
      targetMonitor: root.targetMonitor,
      activePreset: root.activePreset,
      styleKind: root.styleKind,
      dotColor: root.dotColor,
      dotSize: root.dotSize,
      lineThickness: root.lineThickness,
      crossGap: root.crossGap,
      dotOpacity: Number(root.dotOpacity.toFixed(2)),
      outline: root.outline,
      glowEnabled: root.glowEnabled,
      offsetX: root.offsetX,
      offsetY: root.offsetY,
      customGames: root.customGames
    })
    saveProc.command = ["bash", "-c",
      "f=" + root.shq(root.stateFile) + "; mkdir -p \"$(dirname \"$f\")\"; "
      + "printf '%s' " + root.shq(payload) + " > \"$f.tmp\" && mv \"$f.tmp\" \"$f\""]
    saveProc.running = true
  }

  function toggleOverlay() {
    if (root.autoMode) {
      root.autoMode = false
      root.enabledOverlay = false
    } else {
      root.enabledOverlay = !root.enabledOverlay
    }
    root.saveState()
  }

  // ---------- Componente reutilizable de retícula (Canvas 0% CPU en reposo) ----------
  component ReticleCanvas: Canvas {
    id: rCanvas
    property string styleKind: root.styleKind
    property string dotColor: root.dotColor
    property int dotSize: root.dotSize
    property int lineThickness: root.lineThickness
    property int crossGap: root.crossGap
    property bool outline: root.outline
    property bool glowEnabled: root.glowEnabled

    width: 96
    height: 96
    antialiasing: true

    onStyleKindChanged: requestPaint()
    onDotColorChanged: requestPaint()
    onDotSizeChanged: requestPaint()
    onLineThicknessChanged: requestPaint()
    onCrossGapChanged: requestPaint()
    onOutlineChanged: requestPaint()
    onGlowEnabledChanged: requestPaint()
    Component.onCompleted: requestPaint()

    onPaint: {
      const ctx = getContext("2d")
      ctx.reset()
      ctx.clearRect(0, 0, width, height)

      const cx = width / 2
      const cy = height / 2
      const col = rCanvas.dotColor
      const sz = rCanvas.dotSize
      const th = rCanvas.lineThickness
      const gap = rCanvas.crossGap
      const armLen = Math.max(7, Math.round(sz * 1.5 + 4))
      const st = rCanvas.styleKind

      function drawArms(includeTop, sniperTicks) {
        const segs = [
          [cx, cy + gap, cx, cy + gap + armLen],       // abajo
          [cx - gap - armLen, cy, cx - gap, cy],       // izquierda
          [cx + gap, cy, cx + gap + armLen, cy]        // derecha
        ]
        if (includeTop) segs.push([cx, cy - gap - armLen, cx, cy - gap])

        if (rCanvas.glowEnabled) {
          ctx.save()
          ctx.strokeStyle = col
          ctx.globalAlpha = 0.28
          ctx.lineWidth = th + 5
          ctx.lineCap = "round"
          ctx.beginPath()
          for (let i = 0; i < segs.length; i++) {
            ctx.moveTo(segs[i][0], segs[i][1])
            ctx.lineTo(segs[i][2], segs[i][3])
          }
          ctx.stroke()
          ctx.restore()
        }

        if (rCanvas.outline) {
          ctx.save()
          ctx.strokeStyle = "#000000"
          ctx.lineWidth = th + 2
          ctx.lineCap = "square"
          ctx.beginPath()
          for (let i = 0; i < segs.length; i++) {
            ctx.moveTo(segs[i][0], segs[i][1])
            ctx.lineTo(segs[i][2], segs[i][3])
          }
          ctx.stroke()
          ctx.restore()
        }

        ctx.save()
        ctx.strokeStyle = col
        ctx.lineWidth = th
        ctx.lineCap = "square"
        ctx.beginPath()
        for (let i = 0; i < segs.length; i++) {
          ctx.moveTo(segs[i][0], segs[i][1])
          ctx.lineTo(segs[i][2], segs[i][3])
        }
        ctx.stroke()
        ctx.restore()

        // Marcas de caída (mil-dots) para sniper
        if (sniperTicks) {
          const ticks = [
            // caída vertical inferior
            [cx - 4, cy + gap + Math.round(armLen * 0.45), cx + 4, cy + gap + Math.round(armLen * 0.45)],
            [cx - 3, cy + gap + Math.round(armLen * 0.85), cx + 3, cy + gap + Math.round(armLen * 0.85)],
            // viento horizontal
            [cx - gap - Math.round(armLen * 0.55), cy - 3, cx - gap - Math.round(armLen * 0.55), cy + 3],
            [cx + gap + Math.round(armLen * 0.55), cy - 3, cx + gap + Math.round(armLen * 0.55), cy + 3]
          ]
          if (rCanvas.outline) {
            ctx.save()
            ctx.strokeStyle = "#000000"
            ctx.lineWidth = Math.max(1, th) + 2
            ctx.beginPath()
            for (let t = 0; t < ticks.length; t++) {
              ctx.moveTo(ticks[t][0], ticks[t][1])
              ctx.lineTo(ticks[t][2], ticks[t][3])
            }
            ctx.stroke()
            ctx.restore()
          }
          ctx.save()
          ctx.strokeStyle = col
          ctx.lineWidth = Math.max(1, th)
          ctx.beginPath()
          for (let t = 0; t < ticks.length; t++) {
            ctx.moveTo(ticks[t][0], ticks[t][1])
            ctx.lineTo(ticks[t][2], ticks[t][3])
          }
          ctx.stroke()
          ctx.restore()
        }
      }

      // Halo holográfico
      if (st === "holo") {
        const ringR = Math.max(10, sz * 2.1 + gap * 0.6)
        if (rCanvas.glowEnabled) {
          ctx.save()
          ctx.strokeStyle = col
          ctx.globalAlpha = 0.26
          ctx.lineWidth = th + 5
          ctx.beginPath()
          ctx.arc(cx, cy, ringR, 0, Math.PI * 2)
          ctx.stroke()
          ctx.restore()
        }
        if (rCanvas.outline) {
          ctx.save()
          ctx.strokeStyle = "#000000"
          ctx.lineWidth = th + 2
          ctx.beginPath()
          ctx.arc(cx, cy, ringR, 0, Math.PI * 2)
          ctx.stroke()
          ctx.restore()
        }
        ctx.save()
        ctx.strokeStyle = col
        ctx.lineWidth = th
        ctx.beginPath()
        ctx.arc(cx, cy, ringR, 0, Math.PI * 2)
        ctx.stroke()
        ctx.restore()
      }

      // Chevron (^ estilo ACOG)
      if (st === "chevron") {
        const wing = Math.max(7, sz * 1.6 + 3)
        const drop = Math.max(6, Math.round(wing * 0.78))
        if (rCanvas.glowEnabled) {
          ctx.save()
          ctx.strokeStyle = col
          ctx.globalAlpha = 0.30
          ctx.lineWidth = th + 5
          ctx.lineJoin = "miter"
          ctx.lineCap = "round"
          ctx.beginPath()
          ctx.moveTo(cx - wing, cy + drop)
          ctx.lineTo(cx, cy)
          ctx.lineTo(cx + wing, cy + drop)
          ctx.stroke()
          ctx.restore()
        }
        if (rCanvas.outline) {
          ctx.save()
          ctx.strokeStyle = "#000000"
          ctx.lineWidth = th + 2
          ctx.lineJoin = "miter"
          ctx.lineCap = "square"
          ctx.beginPath()
          ctx.moveTo(cx - wing, cy + drop)
          ctx.lineTo(cx, cy)
          ctx.lineTo(cx + wing, cy + drop)
          ctx.stroke()
          ctx.restore()
        }
        ctx.save()
        ctx.strokeStyle = col
        ctx.lineWidth = th
        ctx.lineJoin = "miter"
        ctx.lineCap = "square"
        ctx.beginPath()
        ctx.moveTo(cx - wing, cy + drop)
        ctx.lineTo(cx, cy)
        ctx.lineTo(cx + wing, cy + drop)
        ctx.stroke()
        ctx.restore()
        return
      }

      // Brazos de cruz
      if (st === "dotCross" || st === "cross") drawArms(true, false)
      else if (st === "tCross") drawArms(false, false)
      else if (st === "sniper") drawArms(true, true)

      // Punto central (dot / dotCross / holo / sniper)
      if (st !== "cross" && st !== "tCross") {
        const r = Math.max(1.2, (st === "sniper" ? Math.min(sz, 3) : sz) / 2.0)
        if (rCanvas.glowEnabled) {
          ctx.save()
          ctx.fillStyle = col
          ctx.globalAlpha = 0.22
          ctx.beginPath()
          ctx.arc(cx, cy, r + 5.5, 0, Math.PI * 2)
          ctx.fill()
          ctx.globalAlpha = 0.36
          ctx.beginPath()
          ctx.arc(cx, cy, r + 2.5, 0, Math.PI * 2)
          ctx.fill()
          ctx.restore()
        }
        if (rCanvas.outline) {
          ctx.save()
          ctx.fillStyle = "#000000"
          ctx.beginPath()
          ctx.arc(cx, cy, r + 1.1, 0, Math.PI * 2)
          ctx.fill()
          ctx.restore()
        }
        ctx.save()
        ctx.fillStyle = col
        ctx.beginPath()
        ctx.arc(cx, cy, r, 0, Math.PI * 2)
        ctx.fill()
        ctx.restore()
      }
    }
  }

  FileView {
    id: stateView
    path: root.stateFile
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.loadState(text())
  }

  Process {
    id: saveProc
    onExited: root._saving = false
  }

  // ---------- Auto-detección de Warzone / juegos ----------
  Timer {
    id: checkGameDebounce
    interval: 180
    repeat: false
    onTriggered: {
      if (!root.autoMode) {
        root.gameDetected = false
        return
      }
      if (!gameCheckProc.running) gameCheckProc.running = true
    }
  }

  Connections {
    target: Hyprland
    enabled: root.autoMode
    function onRawEvent(event) {
      const n = event ? String(event.name || "") : ""
      if (n === "activewindow" || n === "activewindowv2" || n === "fullscreen"
          || n === "workspace" || n === "workspacev2" || n === "focusedmon"
          || n === "closewindow") {
        checkGameDebounce.restart()
      }
    }
  }

  Process {
    id: gameCheckProc
    command: ["bash", "-c", "timeout 1 hyprctl activewindow -j 2>/dev/null || echo '{}'"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        try {
          const w = JSON.parse(String(text || "{}"))
          const cls = String(w.class || w.initialClass || "").toLowerCase()
          const title = String(w.title || w.initialTitle || "").toLowerCase()
          const fs = Number(w.fullscreen || 0) > 0 || Number(w.fullscreenClient || 0) > 0
          let isGame = fs
            || cls.indexOf("steam_app_") !== -1
            || cls.indexOf("gamescope") !== -1
            || cls.indexOf("cod") !== -1
            || cls.indexOf("warzone") !== -1
            || cls.indexOf("battle.net") !== -1
            || cls.indexOf("wine") !== -1
            || title.indexOf("warzone") !== -1
            || title.indexOf("call of duty") !== -1
          if (!isGame && root.customGames && root.customGames.length > 0) {
            for (let i = 0; i < root.customGames.length; i++) {
              const g = String(root.customGames[i] || "").toLowerCase()
              if (g && (cls.indexOf(g) !== -1 || title.indexOf(g) !== -1)) {
                isGame = true
                break
              }
            }
          }
          root.gameDetected = isGame
          const fm = Hyprland.focusedMonitor
          root.gameMonitor = (isGame && fm && fm.name) ? String(fm.name) : ""
        } catch (e) {
          root.gameDetected = false
          root.gameMonitor = ""
        }
      }
    }
  }

  Process {
    id: addActiveWinProc
    command: ["bash", "-c", "timeout 1 hyprctl activewindow -j 2>/dev/null || echo '{}'"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        try {
          const w = JSON.parse(String(text || "{}"))
          const cls = String(w.class || w.initialClass || "").trim().toLowerCase()
          if (!cls || cls === "quickshell") return
          const next = root.customGames ? root.customGames.slice() : []
          if (next.indexOf(cls) === -1) {
            next.push(cls)
            root.customGames = next
            root.lastAddedNotice = "+ " + cls
            root.saveState()
            if (root.autoMode) checkGameDebounce.restart()
          }
        } catch (e) {}
      }
    }
  }

  IpcHandler {
    target: "madmasx.crosshair"
    function toggle(): void { root.toggleOverlay() }
    function on(): void { root.autoMode = false; root.enabledOverlay = true; root.saveState() }
    function off(): void { root.autoMode = false; root.enabledOverlay = false; root.saveState() }
    function auto(): void { root.autoMode = !root.autoMode; if (root.autoMode) checkGameDebounce.restart(); root.saveState() }
    function nextPreset(): void { root.nextPreset() }
  }

  Component.onCompleted: stateView.reload()

  // ---------- Botón en la barra ----------
  BarIconButton {
    id: barBtn
    anchors.fill: parent
    bar: root.bar
    text: "󰓾"
    active: root.effectiveVisible || root.opened
    useActiveColor: root.effectiveVisible
    tooltipText: strings.t("tooltip")
    onPressed: function(b) {
      if (b === Qt.RightButton || b === Qt.MiddleButton) {
        root.toggleOverlay()
      } else if (b === Qt.LeftButton) {
        root.toggle()
      }
    }
  }

  // ---------- Overlay 100% click-through sobre el juego ----------
  PanelWindow {
    id: crosshairOverlay
    visible: root.effectiveVisible && !!root.hostShellScreen
    screen: root.hostShellScreen
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    WlrLayershell.namespace: "madmasx-crosshair"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    mask: Region {}

    ReticleCanvas {
      x: Math.round((parent.width - width) / 2) + root.offsetX
      y: Math.round((parent.height - height) / 2) + root.offsetY
      opacity: root.dotOpacity
    }
  }

  // ---------- Panel de configuración rápido ----------
  KeyboardPanel {
    id: panel
    bar: root.bar
    anchorItem: barBtn
    owner: root
    open: root.opened
    contentWidth: panel.fittedContentWidth(328)
    contentHeight: panel.fittedContentHeight(contentCol.implicitHeight + 8)

    ColumnLayout {
      id: contentCol
      anchors.fill: parent
      anchors.margins: 4
      spacing: 10

      // Cabecera + switch ON/OFF
      RowLayout {
        Layout.fillWidth: true
        spacing: 10

        Text {
          text: "󰓾"
          font.pixelSize: 20
          textFormat: Text.PlainText
          color: root.effectiveVisible ? root.dotColor : root.panelFg
        }

        ColumnLayout {
          Layout.fillWidth: true
          spacing: 1
          Text {
            text: strings.t("title")
            font.pixelSize: 14
            font.bold: true
            textFormat: Text.PlainText
            color: root.panelFg
          }
          Text {
            text: root.autoMode
              ? (root.gameDetected ? strings.t("subtitle.autoActive") : strings.t("subtitle.auto"))
              : (root.enabledOverlay ? strings.t("subtitle.on") : strings.t("subtitle.off"))
            font.pixelSize: 9
            font.bold: true
            font.letterSpacing: 1.1
            textFormat: Text.PlainText
            color: root.effectiveVisible ? root.dotColor : root.mutedCol
          }
        }

        ToggleSwitch {
          checked: root.enabledOverlay
          onToggled: {
            root.autoMode = false
            root.enabledOverlay = !root.enabledOverlay
            root.saveState()
          }
        }
      }

      // Tabs: Mira | Juego
      RowLayout {
        Layout.fillWidth: true
        spacing: 6
        Repeater {
          model: [
            { id: "reticle", label: strings.t("tab.reticle") },
            { id: "game",    label: strings.t("tab.game") }
          ]
          delegate: Rectangle {
            id: tabBtn
            required property var modelData
            readonly property bool selected: root.activeTab === tabBtn.modelData.id
            Layout.fillWidth: true
            height: 26
            radius: 7
            color: tabBtn.selected ? Commons.Util.alpha(root.accentCol, 0.22) : Commons.Util.alpha(root.panelFg, 0.05)
            border.color: tabBtn.selected ? root.accentCol : root.panelBorder
            border.width: 1
            Text {
              anchors.centerIn: parent
              text: tabBtn.modelData.label
              font.pixelSize: 11
              font.weight: tabBtn.selected ? Font.Bold : Font.Medium
              textFormat: Text.PlainText
              color: tabBtn.selected ? root.panelFg : root.mutedCol
            }
            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: root.activeTab = tabBtn.modelData.id
            }
          }
        }
      }

      // Vista previa en vivo (siempre visible arriba)
      Rectangle {
        Layout.fillWidth: true
        height: 68
        radius: 10
        color: "#0b0d12"
        border.color: root.panelBorder
        border.width: 1
        clip: true

        Rectangle { anchors.centerIn: parent; width: parent.width - 24; height: 1; color: "#18ffffff" }
        Rectangle { anchors.centerIn: parent; width: 1; height: parent.height - 14; color: "#18ffffff" }

        ReticleCanvas {
          anchors.centerIn: parent
          opacity: root.dotOpacity
        }
      }

      // ======================== TAB 1: MIRA ========================
      ColumnLayout {
        visible: root.activeTab === "reticle"
        Layout.fillWidth: true
        spacing: 10

        // Presets rápidos
        ColumnLayout {
          Layout.fillWidth: true
          spacing: 5
          Text {
            text: strings.t("section.presets")
            font.pixelSize: 9
            font.bold: true
            font.letterSpacing: 1.2
            textFormat: Text.PlainText
            color: root.mutedCol
          }
          RowLayout {
            Layout.fillWidth: true
            spacing: 5
            Repeater {
              model: root.quickPresets
              delegate: Rectangle {
                id: presetChip
                required property var modelData
                readonly property bool active: root.activePreset === presetChip.modelData.id
                Layout.fillWidth: true
                height: 26
                radius: 7
                color: presetChip.active ? Commons.Util.alpha(presetChip.modelData.dotColor, 0.24) : Commons.Util.alpha(root.panelFg, 0.05)
                border.color: presetChip.active ? presetChip.modelData.dotColor : root.panelBorder
                border.width: 1
                Row {
                  anchors.centerIn: parent
                  spacing: 4
                  Rectangle {
                    width: 6; height: 6; radius: 3
                    anchors.verticalCenter: parent.verticalCenter
                    color: presetChip.modelData.dotColor
                  }
                  Text {
                    text: strings.t("preset." + presetChip.modelData.id)
                    font.pixelSize: 10
                    font.weight: presetChip.active ? Font.Bold : Font.Normal
                    textFormat: Text.PlainText
                    color: presetChip.active ? root.panelFg : root.mutedCol
                  }
                }
                MouseArea {
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  onClicked: root.applyPreset(presetChip.modelData.id)
                }
              }
            }
          }
        }

        // Retícula (7 estilos en Flow compacto)
        ColumnLayout {
          Layout.fillWidth: true
          spacing: 5
          Text {
            text: strings.t("section.style")
            font.pixelSize: 9
            font.bold: true
            font.letterSpacing: 1.2
            textFormat: Text.PlainText
            color: root.mutedCol
          }
          Flow {
            Layout.fillWidth: true
            spacing: 5
            Repeater {
              model: root.styleChoices
              delegate: Rectangle {
                id: styleChip
                required property var modelData
                readonly property bool active: root.styleKind === styleChip.modelData.id
                width: Math.max(62, styleLbl.implicitWidth + 16)
                height: 25
                radius: 6
                color: styleChip.active ? Commons.Util.alpha(root.accentCol, 0.22) : Commons.Util.alpha(root.panelFg, 0.05)
                border.color: styleChip.active ? root.accentCol : root.panelBorder
                border.width: 1
                Text {
                  id: styleLbl
                  anchors.centerIn: parent
                  text: strings.t(styleChip.modelData.key)
                  font.pixelSize: 10
                  font.weight: styleChip.active ? Font.Bold : Font.Normal
                  textFormat: Text.PlainText
                  color: styleChip.active ? root.panelFg : root.mutedCol
                }
                MouseArea {
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    root.activePreset = ""
                    root.styleKind = styleChip.modelData.id
                    root.saveState()
                  }
                }
              }
            }
          }
        }

        // Color rápido
        RowLayout {
          Layout.fillWidth: true
          spacing: 8
          Text {
            text: strings.t("section.color")
            font.pixelSize: 9
            font.bold: true
            font.letterSpacing: 1.2
            textFormat: Text.PlainText
            color: root.mutedCol
          }
          Repeater {
            model: root.colorPresets
            delegate: Rectangle {
              id: colDot
              required property string modelData
              readonly property bool selected: root.dotColor.toLowerCase() === colDot.modelData.toLowerCase()
              width: 22
              height: 22
              radius: 11
              color: colDot.modelData
              border.color: colDot.selected ? "#ffffff" : "#44ffffff"
              border.width: colDot.selected ? 2.5 : 1
              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                  root.activePreset = ""
                  root.dotColor = colDot.modelData
                  root.saveState()
                }
              }
            }
          }
          Item { Layout.fillWidth: true }
        }

        // Sliders compactos: Tamaño, Grosor, Separación, Opacidad
        GridLayout {
          Layout.fillWidth: true
          columns: 2
          columnSpacing: 12
          rowSpacing: 8

          // Tamaño
          ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            RowLayout {
              Layout.fillWidth: true
              Text { Layout.fillWidth: true; text: strings.t("size.label"); font.pixelSize: 10; textFormat: Text.PlainText; color: root.panelFg }
              Text { text: root.dotSize + "px"; font.pixelSize: 10; font.bold: true; textFormat: Text.PlainText; color: root.accentCol }
            }
            Item {
              Layout.fillWidth: true; height: 18
              Rectangle {
                anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; radius: 2
                color: Commons.Util.alpha(root.panelFg, 0.14)
                Rectangle { width: parent.width * ((root.dotSize - 2) / 14.0); height: parent.height; radius: 2; color: root.accentCol }
              }
              Rectangle {
                width: 12; height: 12; radius: 6; anchors.verticalCenter: parent.verticalCenter
                x: Math.max(0, Math.min(parent.width - width, parent.width * ((root.dotSize - 2) / 14.0) - width / 2))
                color: root.panelFg; border.color: root.accentCol; border.width: 2
              }
              MouseArea {
                anchors.fill: parent; preventStealing: true; cursorShape: Qt.PointingHandCursor
                function upd(mx) { root.activePreset = ""; root.dotSize = Math.round(2 + Math.max(0, Math.min(1, mx / Math.max(1, width))) * 14) }
                onPressed: function(m) { upd(m.x) }
                onPositionChanged: function(m) { if (pressed) upd(m.x) }
                onReleased: root.saveState()
              }
            }
          }

          // Opacidad
          ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            RowLayout {
              Layout.fillWidth: true
              Text { Layout.fillWidth: true; text: strings.t("opacity.label"); font.pixelSize: 10; textFormat: Text.PlainText; color: root.panelFg }
              Text { text: Math.round(root.dotOpacity * 100) + "%"; font.pixelSize: 10; font.bold: true; textFormat: Text.PlainText; color: root.accentCol }
            }
            Item {
              Layout.fillWidth: true; height: 18
              Rectangle {
                anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; radius: 2
                color: Commons.Util.alpha(root.panelFg, 0.14)
                Rectangle { width: parent.width * ((root.dotOpacity - 0.2) / 0.8); height: parent.height; radius: 2; color: root.accentCol }
              }
              Rectangle {
                width: 12; height: 12; radius: 6; anchors.verticalCenter: parent.verticalCenter
                x: Math.max(0, Math.min(parent.width - width, parent.width * ((root.dotOpacity - 0.2) / 0.8) - width / 2))
                color: root.panelFg; border.color: root.accentCol; border.width: 2
              }
              MouseArea {
                anchors.fill: parent; preventStealing: true; cursorShape: Qt.PointingHandCursor
                function upd(mx) { root.activePreset = ""; root.dotOpacity = 0.2 + Math.max(0, Math.min(1, mx / Math.max(1, width))) * 0.8 }
                onPressed: function(m) { upd(m.x) }
                onPositionChanged: function(m) { if (pressed) upd(m.x) }
                onReleased: root.saveState()
              }
            }
          }

          // Grosor
          ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            RowLayout {
              Layout.fillWidth: true
              Text { Layout.fillWidth: true; text: strings.t("thickness.label"); font.pixelSize: 10; textFormat: Text.PlainText; color: root.panelFg }
              Text { text: root.lineThickness + "px"; font.pixelSize: 10; font.bold: true; textFormat: Text.PlainText; color: root.accentCol }
            }
            Item {
              Layout.fillWidth: true; height: 18
              Rectangle {
                anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; radius: 2
                color: Commons.Util.alpha(root.panelFg, 0.14)
                Rectangle { width: parent.width * ((root.lineThickness - 1) / 4.0); height: parent.height; radius: 2; color: root.accentCol }
              }
              Rectangle {
                width: 12; height: 12; radius: 6; anchors.verticalCenter: parent.verticalCenter
                x: Math.max(0, Math.min(parent.width - width, parent.width * ((root.lineThickness - 1) / 4.0) - width / 2))
                color: root.panelFg; border.color: root.accentCol; border.width: 2
              }
              MouseArea {
                anchors.fill: parent; preventStealing: true; cursorShape: Qt.PointingHandCursor
                function upd(mx) { root.activePreset = ""; root.lineThickness = Math.round(1 + Math.max(0, Math.min(1, mx / Math.max(1, width))) * 4) }
                onPressed: function(m) { upd(m.x) }
                onPositionChanged: function(m) { if (pressed) upd(m.x) }
                onReleased: root.saveState()
              }
            }
          }

          // Separación (gap)
          ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            RowLayout {
              Layout.fillWidth: true
              Text { Layout.fillWidth: true; text: strings.t("gap.label"); font.pixelSize: 10; textFormat: Text.PlainText; color: root.panelFg }
              Text { text: root.crossGap + "px"; font.pixelSize: 10; font.bold: true; textFormat: Text.PlainText; color: root.accentCol }
            }
            Item {
              Layout.fillWidth: true; height: 18
              Rectangle {
                anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; radius: 2
                color: Commons.Util.alpha(root.panelFg, 0.14)
                Rectangle { width: parent.width * (root.crossGap / 16.0); height: parent.height; radius: 2; color: root.accentCol }
              }
              Rectangle {
                width: 12; height: 12; radius: 6; anchors.verticalCenter: parent.verticalCenter
                x: Math.max(0, Math.min(parent.width - width, parent.width * (root.crossGap / 16.0) - width / 2))
                color: root.panelFg; border.color: root.accentCol; border.width: 2
              }
              MouseArea {
                anchors.fill: parent; preventStealing: true; cursorShape: Qt.PointingHandCursor
                function upd(mx) { root.activePreset = ""; root.crossGap = Math.round(Math.max(0, Math.min(1, mx / Math.max(1, width))) * 16) }
                onPressed: function(m) { upd(m.x) }
                onPositionChanged: function(m) { if (pressed) upd(m.x) }
                onReleased: root.saveState()
              }
            }
          }
        }

        // Contorno negro + Glow en una fila compacta
        RowLayout {
          Layout.fillWidth: true
          spacing: 12
          RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Text { Layout.fillWidth: true; text: strings.t("outline.label"); font.pixelSize: 10; textFormat: Text.PlainText; color: root.panelFg }
            ToggleSwitch {
              checked: root.outline
              onToggled: {
                root.activePreset = ""
                root.outline = !root.outline
                root.saveState()
              }
            }
          }
          RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Text { Layout.fillWidth: true; text: strings.t("glow.label"); font.pixelSize: 10; textFormat: Text.PlainText; color: root.panelFg }
            ToggleSwitch {
              checked: root.glowEnabled
              onToggled: {
                root.activePreset = ""
                root.glowEnabled = !root.glowEnabled
                root.saveState()
              }
            }
          }
        }
      }

      // ======================== TAB 2: JUEGO ========================
      ColumnLayout {
        visible: root.activeTab === "game"
        Layout.fillWidth: true
        spacing: 10

        // Selector de monitor fijo
        ColumnLayout {
          Layout.fillWidth: true
          spacing: 5
          Text {
            text: strings.t("section.monitor")
            font.pixelSize: 9
            font.bold: true
            font.letterSpacing: 1.2
            textFormat: Text.PlainText
            color: root.mutedCol
          }
          Flow {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
              model: root.monitorChoices
              delegate: Rectangle {
                id: monChip
                required property var modelData
                readonly property bool active: root.targetMonitor === monChip.modelData.id
                width: Math.max(60, monLbl.implicitWidth + 16)
                height: 25
                radius: 6
                color: monChip.active ? Commons.Util.alpha(root.accentCol, 0.22) : Commons.Util.alpha(root.panelFg, 0.05)
                border.color: monChip.active ? root.accentCol : root.panelBorder
                border.width: 1
                Text {
                  id: monLbl
                  anchors.centerIn: parent
                  text: monChip.modelData.label
                  font.pixelSize: 10
                  font.weight: monChip.active ? Font.Bold : Font.Normal
                  textFormat: Text.PlainText
                  color: monChip.active ? root.panelFg : root.mutedCol
                }
                MouseArea {
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    root.targetMonitor = monChip.modelData.id
                    root.saveState()
                  }
                }
              }
            }
          }
        }

        // Auto-detectar juego
        RowLayout {
          Layout.fillWidth: true
          spacing: 8
          ColumnLayout {
            Layout.fillWidth: true
            spacing: 1
            Text {
              text: strings.t("auto.label")
              font.pixelSize: 11
              font.weight: Font.Medium
              textFormat: Text.PlainText
              color: root.panelFg
            }
            Text {
              text: strings.t("auto.desc")
              font.pixelSize: 9
              textFormat: Text.PlainText
              color: root.mutedCol
            }
          }
          ToggleSwitch {
            checked: root.autoMode
            onToggled: {
              root.autoMode = !root.autoMode
              if (root.autoMode) checkGameDebounce.restart()
              else root.gameDetected = false
              root.saveState()
            }
          }
        }

        // Lista personalizable de juegos
        ColumnLayout {
          Layout.fillWidth: true
          spacing: 6

          Rectangle {
            Layout.fillWidth: true
            height: 28
            radius: 7
            color: Commons.Util.alpha(root.accentCol, 0.16)
            border.color: root.accentCol
            border.width: 1
            Text {
              anchors.centerIn: parent
              text: strings.t("custom.add") + (root.lastAddedNotice ? "  (" + root.lastAddedNotice + ")" : "")
              font.pixelSize: 10
              font.bold: true
              textFormat: Text.PlainText
              color: root.panelFg
            }
            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                if (!addActiveWinProc.running) addActiveWinProc.running = true
              }
            }
          }

          Text {
            visible: !root.customGames || root.customGames.length === 0
            Layout.fillWidth: true
            text: strings.t("custom.empty")
            font.pixelSize: 9
            wrapMode: Text.WordWrap
            textFormat: Text.PlainText
            color: root.mutedCol
          }

          Flow {
            visible: root.customGames && root.customGames.length > 0
            Layout.fillWidth: true
            spacing: 5
            Repeater {
              model: root.customGames
              delegate: Rectangle {
                id: gameChip
                required property string modelData
                width: chipRow.implicitWidth + 14
                height: 22
                radius: 6
                color: Commons.Util.alpha(root.panelFg, 0.08)
                border.color: root.panelBorder
                border.width: 1
                Row {
                  id: chipRow
                  anchors.centerIn: parent
                  spacing: 6
                  Text {
                    text: gameChip.modelData
                    font.pixelSize: 10
                    textFormat: Text.PlainText
                    color: root.panelFg
                  }
                  Text {
                    text: "×"
                    font.pixelSize: 11
                    font.bold: true
                    textFormat: Text.PlainText
                    color: root.mutedCol
                  }
                }
                MouseArea {
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  onClicked: root.removeCustomGame(gameChip.modelData)
                }
              }
            }
          }
        }

        // Ajuste fino de centro (X / Y)
        RowLayout {
          Layout.fillWidth: true
          spacing: 5
          Text {
            Layout.fillWidth: true
            text: strings.t("offset.label") + ": " + root.offsetX + ", " + root.offsetY
            font.pixelSize: 10
            textFormat: Text.PlainText
            color: root.mutedCol
          }
          Repeater {
            model: [
              { txt: "←", dx: -1, dy: 0 },
              { txt: "→", dx: 1, dy: 0 },
              { txt: "↑", dx: 0, dy: -1 },
              { txt: "↓", dx: 0, dy: 1 }
            ]
            delegate: Rectangle {
              id: arrowBtn
              required property var modelData
              Layout.preferredWidth: 22
              Layout.preferredHeight: 22
              radius: 5
              color: Commons.Util.alpha(root.panelFg, 0.08)
              border.color: root.panelBorder
              border.width: 1
              Text {
                anchors.centerIn: parent
                text: arrowBtn.modelData.txt
                font.pixelSize: 10
                textFormat: Text.PlainText
                color: root.panelFg
              }
              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                  root.offsetX = Math.max(-10, Math.min(10, root.offsetX + arrowBtn.modelData.dx))
                  root.offsetY = Math.max(-10, Math.min(10, root.offsetY + arrowBtn.modelData.dy))
                  root.saveState()
                }
              }
            }
          }
          Rectangle {
            Layout.preferredWidth: 46
            Layout.preferredHeight: 22
            radius: 5
            color: Commons.Util.alpha(root.panelFg, 0.08)
            border.color: root.panelBorder
            border.width: 1
            Text {
              anchors.centerIn: parent
              text: strings.t("reset")
              font.pixelSize: 9
              textFormat: Text.PlainText
              color: root.mutedCol
            }
            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                root.offsetX = 0
                root.offsetY = 0
                root.saveState()
              }
            }
          }
        }

        // Recordatorio de atajos globales
        Text {
          Layout.fillWidth: true
          text: strings.t("hotkeys.hint")
          font.pixelSize: 9
          wrapMode: Text.WordWrap
          textFormat: Text.PlainText
          color: root.mutedCol
        }
      }
    }
  }
}
