#!/usr/bin/env python3
"""
Unit and integration tests for macOS Gestures Omarchy Plugin.
"""

import io
import json
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

ROOT = Path(__file__).resolve().parent.parent
SCRIPTS_DIR = ROOT / "scripts"
import sys

sys.path.insert(0, str(SCRIPTS_DIR))
import macos_gestures_manager as mgm


def _luac_bin():
    return shutil.which("luac") or shutil.which("luac5.4")


class TestMacOSGestures(unittest.TestCase):
    def _assert_lua_valid(self, lua_text: str) -> None:
        luac = _luac_bin()
        self.assertIsNotNone(luac, "luac compiler must be installed to validate generated Lua")
        with tempfile.NamedTemporaryFile("w", suffix=".lua", delete=False) as tf:
            tf.write(lua_text)
            temp_path = tf.name
        try:
            res = subprocess.run([luac, "-p", temp_path], capture_output=True, text=True)
            self.assertEqual(res.returncode, 0, f"Lua syntax error: {res.stderr}")
        finally:
            os.unlink(temp_path)

    def test_manifest_structure(self):
        manifest_path = ROOT / "manifest.json"
        self.assertTrue(manifest_path.exists())
        with open(manifest_path, "r", encoding="utf-8") as f:
            data = json.load(f)

        self.assertEqual(data.get("schemaVersion"), 1)
        self.assertEqual(data.get("id"), "io.github.devmercenario.macos-gestures")
        self.assertEqual(data.get("version"), "1.2.0")
        self.assertEqual(data.get("kinds"), ["service", "overlay"])
        self.assertEqual(data.get("entryPoints", {}).get("service"), "Service.qml")
        self.assertEqual(data.get("entryPoints", {}).get("overlay"), "Overlay.qml")

    def test_default_config_enables_all_verified_gestures(self):
        """Fresh installs enable all 4 verified macOS gestures with valid Lua."""
        lua = mgm.generate_lua(dict(mgm.DEFAULT_CONFIG))
        self.assertIn('direction = "horizontal"', lua)
        self.assertIn('direction = "pinchin"', lua)
        self.assertIn('direction = "pinchout"', lua)
        self.assertIn('direction = "up"', lua)
        self.assertIn('direction = "down"', lua)
        self._assert_lua_valid(lua)

    def test_generate_lua_standard_mode(self):
        config = {
            "enabled": True,
            "mode": "standard",
            "naturalScroll": True,
            "clickfinger": True,
            "workspaceSwipeFingers": 3,
            "drag3fg": False,
            "scrollFactor": 0.4,
        }
        lua = mgm.generate_lua(config)
        self.assertIn("natural_scroll = true", lua)
        self.assertIn("drag_3fg = 0", lua)
        self.assertIn("fingers = 3", lua)
        self.assertIn('direction = "horizontal"', lua)
        self.assertIn('action = "workspace"', lua)
        self.assertNotIn('direction = "vertical"', lua)
        self.assertNotIn('direction = "pinchin"', lua)
        self.assertNotIn('direction = "pinchout"', lua)
        self._assert_lua_valid(lua)

    def test_generate_lua_drag3fg_mode(self):
        config = {
            "enabled": True,
            "mode": "drag3fg",
            "naturalScroll": True,
            "clickfinger": True,
            "workspaceSwipeFingers": 4,
            "drag3fg": True,
            "scrollFactor": 0.4,
        }
        lua = mgm.generate_lua(config)
        self.assertIn("drag_3fg = 1", lua)
        self.assertIn("fingers = 4", lua)
        self.assertIn('direction = "horizontal"', lua)
        self.assertIn('action = "workspace"', lua)
        self._assert_lua_valid(lua)

    def test_generate_lua_disabled(self):
        config = {"enabled": False}
        lua = mgm.generate_lua(config)
        self.assertIn("DISABLED", lua)
        self.assertNotIn("hl.gesture", lua)

    def test_generate_lua_sanitization_and_workspace_swipe_flag(self):
        """Reject malicious mode injection, clamp scrollFactor/fingers, and honor workspaceSwipe=False."""
        malicious = {
            "enabled": True,
            "mode": "standard\nos.execute('id')",
            "workspaceSwipe": False,
            "workspaceSwipeFingers": 99,
            "scrollFactor": 999.0,
        }
        lua = mgm.generate_lua(malicious)
        self.assertNotIn("os.execute", lua)
        self.assertIn("-- Mode: standard (drag_3fg=0)", lua)
        self.assertIn("scroll_factor = 5.00", lua)
        self.assertNotIn("hl.gesture", lua)
        self._assert_lua_valid(lua)

        low_sf = mgm.generate_lua({"enabled": True, "mode": "standard", "scrollFactor": -10.0, "workspaceSwipe": True})
        self.assertIn("scroll_factor = 0.10", low_sf)
        self.assertIn("fingers = 3", low_sf)
        self._assert_lua_valid(low_sf)

    def test_status_json_cli_and_manager(self):
        """Both 'status --json' and '--json status' must succeed and output valid JSON."""
        with tempfile.TemporaryDirectory() as tmpdir:
            tmp = Path(tmpdir)
            cfg_dir = tmp / ".config" / "omarchy"
            cfg_file = cfg_dir / "macos-gestures.json"
            hypr_dir = tmp / ".config" / "hypr"
            fake_env = os.environ.copy()
            fake_env["HOME"] = tmpdir

            # Write clean config
            with patch.object(mgm, "CONFIG_DIR", cfg_dir), \
                 patch.object(mgm, "CONFIG_FILE", cfg_file), \
                 patch.object(mgm, "HYPR_DIR", hypr_dir), \
                 patch.object(mgm, "HYPR_GESTURES_FILE", hypr_dir / "macos_gestures.lua"), \
                 patch.object(mgm, "HYPRLAND_MAIN_CONF", hypr_dir / "hyprland.lua"):
                mgm.save_config({
                    "enabled": True,
                    "mode": "drag3fg",
                    "missionControlFingers": 3,
                })

            saved = json.loads(cfg_file.read_text(encoding="utf-8"))
            self.assertNotIn("missionControlFingers", saved)

            res = subprocess.run(
                [str(ROOT / "bin" / "omarchy-macos-gestures"), "status", "--json"],
                env=fake_env,
                capture_output=True,
                text=True,
            )
            self.assertEqual(res.returncode, 0, res.stderr)
            parsed = json.loads(res.stdout)
            self.assertEqual(parsed["mode"], "drag3fg")

            res2 = subprocess.run(
                ["python3", str(SCRIPTS_DIR / "macos_gestures_manager.py"), "--json", "status"],
                env=fake_env,
                capture_output=True,
                text=True,
            )
            self.assertEqual(res2.returncode, 0, res2.stderr)
            parsed2 = json.loads(res2.stdout)
            self.assertEqual(parsed2["mode"], "drag3fg")

    def test_hook_install_idempotent_sync_consent_and_uninstall_purge(self):
        """sync without install_hook must not touch hyprland.lua; uninstall-hook removes hook, lua, and optionally config."""
        with tempfile.TemporaryDirectory() as tmpdir:
            tmp = Path(tmpdir)
            cfg_dir = tmp / ".config" / "omarchy"
            cfg_file = cfg_dir / "macos-gestures.json"
            hypr_dir = tmp / ".config" / "hypr"
            hypr_dir.mkdir(parents=True, exist_ok=True)
            gestures_lua = hypr_dir / "macos_gestures.lua"
            main_conf = hypr_dir / "hyprland.lua"
            original_main = '-- User Hyprland config\nrequire("hypr.bindings")\n'
            main_conf.write_text(original_main, encoding="utf-8")

            with patch.object(mgm, "CONFIG_DIR", cfg_dir), \
                 patch.object(mgm, "CONFIG_FILE", cfg_file), \
                 patch.object(mgm, "HYPR_DIR", hypr_dir), \
                 patch.object(mgm, "HYPR_GESTURES_FILE", gestures_lua), \
                 patch.object(mgm, "HYPRLAND_MAIN_CONF", main_conf), \
                 patch("shutil.which", return_value=None):
                mgm.save_config(dict(mgm.DEFAULT_CONFIG))

                # 1. sync without install_hook does NOT modify hyprland.lua and handles missing hyprctl cleanly
                self.assertTrue(mgm.sync_hyprland(mgm.load_config(), install_hook=False))
                self.assertTrue(gestures_lua.exists())
                self.assertEqual(main_conf.read_text(encoding="utf-8"), original_main)

                # 2. ensure_hyprland_hook is idempotent
                self.assertTrue(mgm.ensure_hyprland_hook())
                after_first = main_conf.read_text(encoding="utf-8")
                self.assertIn('pcall(require, "hypr.macos_gestures")', after_first)
                self.assertTrue(mgm.ensure_hyprland_hook())
                self.assertEqual(main_conf.read_text(encoding="utf-8"), after_first)

                # 3. uninstall_hooks(purge=False) cleans hook & gestures_lua, keeps config
                self.assertTrue(mgm.uninstall_hooks(purge=False))
                self.assertFalse(gestures_lua.exists())
                self.assertNotIn("hypr.macos_gestures", main_conf.read_text(encoding="utf-8"))
                self.assertIn('require("hypr.bindings")', main_conf.read_text(encoding="utf-8"))
                self.assertTrue(cfg_file.exists())

                # 4. uninstall_hooks(purge=True) also deletes config
                self.assertTrue(mgm.uninstall_hooks(purge=True))
                self.assertFalse(cfg_file.exists())

    def test_generate_lua_launchpad_and_invert_pinch(self):
        """Launchpad 4-finger pinch supports standard, inverted pinch, and drag3fg modes."""
        cfg = {
            "enabled": True,
            "mode": "standard",
            "workspaceSwipe": True,
            "launchpad": True,
            "invertPinch": False,
        }
        lua = mgm.generate_lua(cfg)
        self.assertIn("fingers = 4", lua)
        self.assertIn('direction = "pinchin"', lua)
        self.assertIn("disable_inhibit = true", lua)
        self.assertIn('hl.dsp.global("omarchy:ipc.omarchy.dock.apps")', lua)
        self._assert_lua_valid(lua)

        cfg_inv = dict(cfg, invertPinch=True)
        lua_inv = mgm.generate_lua(cfg_inv)
        self.assertIn('direction = "pinchout"', lua_inv)
        self.assertNotIn('direction = "pinchin"', lua_inv)
        self._assert_lua_valid(lua_inv)

        cfg_drag = dict(cfg, mode="drag3fg", drag3fg=True, workspaceSwipeFingers=4)
        lua_drag = mgm.generate_lua(cfg_drag)
        self.assertIn("drag_3fg = 1", lua_drag)
        self.assertEqual(lua_drag.count("fingers = 4"), 2)
        self.assertIn('direction = "horizontal"', lua_drag)
        self.assertIn('direction = "pinchin"', lua_drag)
        self._assert_lua_valid(lua_drag)

    def test_generate_lua_show_desktop_and_invert_pinch(self):
        """Show Desktop 4-finger pinch out supports standard, inverted pinch, and coexists with Launchpad."""
        cfg = {
            "enabled": True,
            "mode": "standard",
            "workspaceSwipe": True,
            "showDesktop": True,
            "invertPinch": False,
        }
        lua = mgm.generate_lua(cfg)
        self.assertIn("fingers = 4", lua)
        self.assertIn('direction = "pinchout"', lua)
        self.assertIn("disable_inhibit = true", lua)
        self.assertIn("_G._macos_gestures_prev_ws", lua)
        self.assertIn('"name:" .. desktop_name', lua)
        self._assert_lua_valid(lua)

        cfg_inv = dict(cfg, invertPinch=True)
        lua_inv = mgm.generate_lua(cfg_inv)
        self.assertIn('direction = "pinchin"', lua_inv)
        self.assertNotIn('direction = "pinchout"', lua_inv)
        self._assert_lua_valid(lua_inv)

        cfg_both = dict(cfg, launchpad=True, showDesktop=True, invertPinch=False)
        lua_both = mgm.generate_lua(cfg_both)
        self.assertIn('direction = "pinchin"', lua_both)
        self.assertIn('direction = "pinchout"', lua_both)
        self._assert_lua_valid(lua_both)

        cfg_both_inv = dict(cfg_both, invertPinch=True)
        lua_both_inv = mgm.generate_lua(cfg_both_inv)
        self.assertIn('direction = "pinchout"', lua_both_inv)
        self.assertIn('direction = "pinchin"', lua_both_inv)
        self._assert_lua_valid(lua_both_inv)

    def test_generate_lua_mission_control(self):
        """Mission Control swipe up toggles and swipe down closes (3 fingers in standard, 4 in drag3fg)."""
        cfg = {
            "enabled": True,
            "mode": "standard",
            "workspaceSwipe": True,
            "missionControl": True,
        }
        lua = mgm.generate_lua(cfg)
        self.assertIn("fingers = 3", lua)
        self.assertIn('direction = "up"', lua)
        self.assertIn('direction = "down"', lua)
        self.assertIn("disable_inhibit = true", lua)
        self.assertIn('hl.exec_cmd("omarchy-shell -q io.github.devmercenario.macos-gestures missionControl")', lua)
        self.assertIn('hl.exec_cmd("omarchy-shell -q io.github.devmercenario.macos-gestures closeMissionControl")', lua)
        self._assert_lua_valid(lua)

        cfg_drag = dict(cfg, mode="drag3fg", drag3fg=True, workspaceSwipeFingers=4)
        lua_drag = mgm.generate_lua(cfg_drag)
        self.assertIn("drag_3fg = 1", lua_drag)
        self.assertEqual(lua_drag.count("fingers = 4"), 3)
        self.assertIn('direction = "up"', lua_drag)
        self.assertIn('direction = "down"', lua_drag)
        self._assert_lua_valid(lua_drag)

    def test_overlay_qml_contracts(self):
        """Overlay.qml must follow Omarchy Quattro overlay contracts safely."""
        overlay_path = ROOT / "Overlay.qml"
        self.assertTrue(overlay_path.exists())
        qml = overlay_path.read_text(encoding="utf-8")
        self.assertIn("OverlayWindow", qml)
        self.assertIn("function open(", qml)
        self.assertIn("function close(", qml)
        self.assertIn("function dismiss(", qml)
        self.assertIn("Commons.Color.", qml)
        self.assertIn("Text.PlainText", qml)
        self.assertNotIn("String(top.wayland", qml)
        self.assertNotIn("ShellRoot", qml)
        self.assertNotIn("isAppExpose", qml)

    def test_gesture_cli_subcommand(self):
        """'gesture <name> <on|off|toggle>' persists config, updates Lua, and reports status cleanly without reloading live Hyprland."""
        with tempfile.TemporaryDirectory() as tmpdir:
            tmp = Path(tmpdir)
            cfg_dir = tmp / ".config" / "omarchy"
            cfg_file = cfg_dir / "macos-gestures.json"
            hypr_dir = tmp / ".config" / "hypr"
            hypr_dir.mkdir(parents=True, exist_ok=True)
            gestures_lua = hypr_dir / "macos_gestures.lua"
            main_conf = hypr_dir / "hyprland.lua"
            main_conf.write_text('-- base\n', encoding="utf-8")

            # Isolate config/Hyprland paths and stub hyprctl lookup for unit tests.
            with patch.object(mgm, "CONFIG_DIR", cfg_dir), \
                 patch.object(mgm, "CONFIG_FILE", cfg_file), \
                 patch.object(mgm, "HYPR_DIR", hypr_dir), \
                 patch.object(mgm, "HYPR_GESTURES_FILE", gestures_lua), \
                 patch.object(mgm, "HYPRLAND_MAIN_CONF", main_conf), \
                 patch("shutil.which", return_value=None):
                # Enable launchpad via main()
                buf = io.StringIO()
                with patch("sys.argv", ["macos_gestures_manager.py", "gesture", "launchpad", "on"]), \
                     patch("sys.stdout", buf):
                    rc = mgm.main()
                self.assertEqual(rc, 0)
                self.assertIn("enabled", buf.getvalue().lower())
                saved = json.loads(cfg_file.read_text(encoding="utf-8"))
                self.assertTrue(saved["launchpad"])
                self.assertIn('direction = "pinchin"', gestures_lua.read_text(encoding="utf-8"))

                # Toggle invert-pinch via main()
                buf = io.StringIO()
                with patch("sys.argv", ["macos_gestures_manager.py", "gesture", "invert-pinch", "toggle"]), \
                     patch("sys.stdout", buf):
                    rc = mgm.main()
                self.assertEqual(rc, 0)
                saved = json.loads(cfg_file.read_text(encoding="utf-8"))
                self.assertTrue(saved["invertPinch"])
                self.assertIn('direction = "pinchout"', gestures_lua.read_text(encoding="utf-8"))

                # Status reflects launchpad and invert-pinch
                buf = io.StringIO()
                with patch("sys.argv", ["macos_gestures_manager.py", "status"]), \
                     patch("sys.stdout", buf):
                    rc = mgm.main()
                self.assertEqual(rc, 0)
                status_out = buf.getvalue()
                self.assertIn("Launchpad:      Enabled (4 fingers, pinchout)", status_out)
                self.assertIn("Invert Pinch:   Enabled", status_out)

                # Turn launchpad off (showDesktop remains enabled by default)
                buf = io.StringIO()
                with patch("sys.argv", ["macos_gestures_manager.py", "gesture", "launchpad", "off"]), \
                     patch("sys.stdout", buf):
                    rc = mgm.main()
                self.assertEqual(rc, 0)
                saved = json.loads(cfg_file.read_text(encoding="utf-8"))
                self.assertFalse(saved["launchpad"])
                self.assertNotIn("omarchy:ipc.omarchy.dock.apps", gestures_lua.read_text(encoding="utf-8"))

                # Reset invert-pinch, enable show-desktop, verify status, then turn off
                with patch("sys.argv", ["macos_gestures_manager.py", "gesture", "invert-pinch", "off"]), \
                     patch("sys.stdout", io.StringIO()):
                    self.assertEqual(mgm.main(), 0)
                with patch("sys.argv", ["macos_gestures_manager.py", "gesture", "show-desktop", "on"]), \
                     patch("sys.stdout", io.StringIO()):
                    self.assertEqual(mgm.main(), 0)
                saved = json.loads(cfg_file.read_text(encoding="utf-8"))
                self.assertTrue(saved["showDesktop"])
                self.assertIn('direction = "pinchout"', gestures_lua.read_text(encoding="utf-8"))

                buf = io.StringIO()
                with patch("sys.argv", ["macos_gestures_manager.py", "status"]), \
                     patch("sys.stdout", buf):
                    self.assertEqual(mgm.main(), 0)
                self.assertIn("Show Desktop:   Enabled (4 fingers, pinchout)", buf.getvalue())

                with patch("sys.argv", ["macos_gestures_manager.py", "gesture", "show-desktop", "off"]), \
                     patch("sys.stdout", io.StringIO()):
                    self.assertEqual(mgm.main(), 0)
                saved = json.loads(cfg_file.read_text(encoding="utf-8"))
                self.assertFalse(saved["showDesktop"])
                self.assertNotIn("_macos_gestures_prev_ws", gestures_lua.read_text(encoding="utf-8"))
                self.assertNotIn("pinchout", gestures_lua.read_text(encoding="utf-8"))

                # Enable mission-control, verify status, then turn off
                with patch("sys.argv", ["macos_gestures_manager.py", "gesture", "mission-control", "on"]), \
                     patch("sys.stdout", io.StringIO()):
                    self.assertEqual(mgm.main(), 0)
                saved = json.loads(cfg_file.read_text(encoding="utf-8"))
                self.assertTrue(saved["missionControl"])
                lua_on = gestures_lua.read_text(encoding="utf-8")
                self.assertIn('direction = "up"', lua_on)
                self.assertIn('direction = "down"', lua_on)

                buf = io.StringIO()
                with patch("sys.argv", ["macos_gestures_manager.py", "status"]), \
                     patch("sys.stdout", buf):
                    self.assertEqual(mgm.main(), 0)
                self.assertIn("Mission Control: Enabled (3 fingers, up/down)", buf.getvalue())

                with patch("sys.argv", ["macos_gestures_manager.py", "gesture", "mission-control", "off"]), \
                     patch("sys.stdout", io.StringIO()):
                    self.assertEqual(mgm.main(), 0)
                saved = json.loads(cfg_file.read_text(encoding="utf-8"))
                self.assertFalse(saved["missionControl"])
                lua_off = gestures_lua.read_text(encoding="utf-8")
                self.assertNotIn('direction = "up"', lua_off)
                self.assertNotIn('direction = "down"', lua_off)

            # Verify bash wrapper rejects missing args cleanly
            res_missing = subprocess.run(
                [str(ROOT / "bin" / "omarchy-macos-gestures"), "gesture", "launchpad"],
                capture_output=True,
                text=True,
            )
            self.assertNotEqual(res_missing.returncode, 0)
            self.assertIn("Usage:", res_missing.stderr)

            # Verify bash wrapper invokes manager end-to-end with isolated HOME and NO hyprctl in PATH
            no_hypr_bin = tmp / "bin"
            no_hypr_bin.mkdir()
            for tool in ("bash", "python3", "dirname", "pwd", "cd"):
                found = shutil.which(tool)
                if found:
                    os.symlink(found, no_hypr_bin / tool)
            fake_env = os.environ.copy()
            fake_env["HOME"] = tmpdir
            fake_env["PATH"] = str(no_hypr_bin)
            res_wrap = subprocess.run(
                [str(ROOT / "bin" / "omarchy-macos-gestures"), "gesture", "launchpad", "on"],
                env=fake_env,
                capture_output=True,
                text=True,
            )
            self.assertEqual(res_wrap.returncode, 0, res_wrap.stderr)
            self.assertTrue(json.loads(cfg_file.read_text(encoding="utf-8"))["launchpad"])

    def test_service_qml_contracts(self):
        """Service.qml must resolve relative script path, queue concurrent IPC calls, expose setGesture, missionControl & closeMissionControl, and not mutate config onCompleted."""
        qml = (ROOT / "Service.qml").read_text(encoding="utf-8")
        self.assertIn("Qt.resolvedUrl(", qml)
        self.assertIn("commandQueue", qml)
        self.assertIn("_pumpQueue", qml)
        self.assertIn("setGesture", qml)
        self.assertIn("missionControl", qml)
        self.assertIn("closeMissionControl", qml)
        self.assertNotIn("appExpose", qml)
        self.assertNotIn("Component.onCompleted", qml)


if __name__ == "__main__":
    unittest.main()
