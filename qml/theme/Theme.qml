pragma Singleton
import QtQuick

QtObject {
    id: theme

    // 0 = System Auto, 1 = Force Light, 2 = Force Dark
    property int themeMode: 0

    readonly property bool isDark: {
        if (themeMode === 1) return false
        if (themeMode === 2) return true
        return Application.styleHints.colorScheme === Qt.ColorScheme.Dark
    }

    readonly property string modeLabel: {
        if (themeMode === 1) return "Light"
        if (themeMode === 2) return "Dark"
        return "System"
    }

    function cycleMode() {
        themeMode = (themeMode + 1) % 3
    }

    // Core Surfaces
    readonly property color bg:             isDark ? "#0D0F12" : "#F4F6F9"
    readonly property color surface:        isDark ? "#161A20" : "#FFFFFF"
    readonly property color surfacePressed: isDark ? "#1E242D" : "#E2E8F0"
    readonly property color border:         isDark ? "#262C36" : "#CBD5E1"

    // Brand Accents
    readonly property color accent:         isDark ? "#00E5FF" : "#0284C7"
    readonly property color accentSubtle:   isDark ? "#16323B" : "#E0F2FE"
    readonly property color accentText:     isDark ? "#0D0F12" : "#FFFFFF"

    // Typography
    readonly property color textPrimary:    isDark ? "#F1F5F9" : "#0F172A"
    readonly property color textSecondary:  isDark ? "#94A3B8" : "#475569"
    readonly property color textMuted:      isDark ? "#64748B" : "#94A3B8"

    // Semantic Status
    readonly property color success:        isDark ? "#10B981" : "#059669"
    readonly property color warning:        isDark ? "#F59E0B" : "#D97706"
    readonly property color danger:         isDark ? "#EF4444" : "#DC2626"

    // OLED Hardware Preview
    readonly property color oledBg:         "#050709"
    readonly property color oledPixel:      "#38BDF8"

    // connection bg
    readonly property color connectedBg: "#260FB880"
    readonly property color disconnectedBg: "#2694A3B8"
}
