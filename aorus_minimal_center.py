#!/usr/bin/env python3
"""
Aorus Minimal Center (Linux)
Panel ligero para laptops Gigabyte/AORUS sin dependencia de GPU NVIDIA.
"""
import glob
import os
import shutil
import subprocess
import tkinter as tk
from tkinter import ttk

BG_BLACK = "#000000"
BG_TAB   = "#141416"
BG_CARD  = "#16181E"
BG_BTN   = "#1E2028"
ORANGE   = "#FF6600"
FG_WHITE = "#F5F5F5"
FG_MUTED = "#919198"


def read_text(path, default=""):
    try:
        with open(path, "r", encoding="utf-8") as f:
            return f.read().strip()
    except Exception:
        return default


def write_sysfs(path, value):
    try:
        with open(path, "w", encoding="utf-8") as f:
            f.write(str(value))
        return True
    except PermissionError:
        try:
            subprocess.run(
                ["pkexec", "sh", "-c", f"echo {value} > '{path}'"],
                check=True,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
            return True
        except Exception:
            return False
    except Exception:
        return False


def get_cpu_temp():
    for path in glob.glob("/sys/class/thermal/thermal_zone*/temp"):
        val = read_text(path)
        if val.isdigit():
            t = int(val) // 1000
            if 10 < t < 115:
                return t
    return 0


def get_ram_usage():
    info = {}
    try:
        with open("/proc/meminfo", "r", encoding="utf-8") as f:
            for line in f:
                parts = line.split()
                if len(parts) >= 2:
                    info[parts[0].rstrip(":")] = int(parts[1])
        total = info.get("MemTotal", 1)
        avail = info.get("MemAvailable", total)
        used_pct = int(round(((total - avail) / total) * 100))
        return used_pct, round(total / (1024 * 1024))
    except Exception:
        return 0, 0


def get_disk_usage():
    try:
        du = shutil.disk_usage("/")
        return int(round((du.used / du.total) * 100))
    except Exception:
        return 0


def get_battery():
    for bat in glob.glob("/sys/class/power_supply/BAT*"):
        cap = read_text(os.path.join(bat, "capacity"))
        st = read_text(os.path.join(bat, "status"), "OK")
        if cap.isdigit():
            return f"{cap}% ({st})"
    return "Sin bateria"


def get_fan_rpms():
    rpms = []
    for path in sorted(glob.glob("/sys/class/hwmon/hwmon*/fan*_input")):
        val = read_text(path)
        if val.isdigit():
            rpms.append(int(val))
    while len(rpms) < 2:
        rpms.append(0)
    return rpms[0], rpms[1]


def set_fan_percent(pct):
    pwm_val = max(0, min(255, int(round(pct * 255 / 100))))
    pwms = sorted(glob.glob("/sys/class/hwmon/hwmon*/pwm[12]"))
    if not pwms:
        return False
    ok = False
    for p in pwms:
        enable = p + "_enable"
        if os.path.exists(enable):
            write_sysfs(enable, 1)
        if write_sysfs(p, pwm_val):
            ok = True
    return ok


def set_fan_auto():
    enables = sorted(glob.glob("/sys/class/hwmon/hwmon*/pwm[12]_enable"))
    ok = False
    for e in enables:
        if write_sysfs(e, 2):
            ok = True
    return ok


def set_cpu_boost(enabled: bool):
    path = "/sys/devices/system/cpu/intel_pstate/no_turbo"
    if os.path.exists(path):
        return write_sysfs(path, 0 if enabled else 1)
    amd = "/sys/devices/system/cpu/cpufreq/boost"
    if os.path.exists(amd):
        return write_sysfs(amd, 1 if enabled else 0)
    return False


def set_power_profile(name: str):
    if shutil.which("powerprofilesctl"):
        try:
            subprocess.run(["powerprofilesctl", "set", name], check=True)
            return True
        except Exception:
            return False
    return False


class AorusMinimalCenter(tk.Tk):
    def __init__(self):
        super().__init__()
        self.title("Aorus Minimal Center")
        self.geometry("820x500")
        self.resizable(False, False)
        self.configure(bg=BG_BLACK)

        # Header
        header = tk.Frame(self, bg="#0C0C0E", height=38)
        header.pack(fill="x")
        tk.Label(
            header, text="Aorus Minimal Center  (Linux)", fg=ORANGE, bg="#0C0C0E",
            font=("Segoe UI", 12, "bold")
        ).pack(side="left", padx=18, pady=6)
        tk.Frame(self, bg=ORANGE, height=2).pack(fill="x")

        # Notebook tabs
        style = ttk.Style(self)
        style.theme_use("clam")
        style.configure("TNotebook", background=BG_TAB, borderwidth=0)
        style.configure("TNotebook.Tab", background=BG_TAB, foreground=FG_MUTED, padding=[18, 10], font=("Segoe UI", 10, "bold"))
        style.map("TNotebook.Tab", background=[("selected", BG_BLACK)], foreground=[("selected", ORANGE)])

        nb = ttk.Notebook(self)
        nb.pack(fill="both", expand=True)

        self.tab_dash = tk.Frame(nb, bg=BG_BLACK)
        self.tab_fan  = tk.Frame(nb, bg=BG_BLACK)
        self.tab_mgr  = tk.Frame(nb, bg=BG_BLACK)
        nb.add(self.tab_dash, text="Smart Dashboard")
        nb.add(self.tab_fan,  text="Fan Control")
        nb.add(self.tab_mgr,  text="Manager")

        self._build_dashboard()
        self._build_fan()
        self._build_manager()

        self.lbl_status = tk.Label(self, text="Listo", fg=FG_MUTED, bg=BG_BLACK, anchor="w", font=("Segoe UI", 9))
        self.lbl_status.pack(fill="x", padx=18, pady=6)

        self._refresh()

    def _card(self, parent, title, col):
        f = tk.Frame(parent, bg=BG_CARD, width=180, height=110)
        f.grid(row=0, column=col, padx=10, pady=18)
        f.pack_propagate(False)
        tk.Frame(f, bg=ORANGE, height=3).pack(fill="x")
        tk.Label(f, text=title, fg=ORANGE, bg=BG_CARD, font=("Segoe UI", 9, "bold")).pack(pady=(12, 4))
        lbl = tk.Label(f, text="--", fg=FG_WHITE, bg=BG_CARD, font=("Segoe UI", 22, "bold"))
        lbl.pack()
        return lbl

    def _btn(self, parent, text, cmd, primary=False):
        return tk.Button(
            parent, text=text, command=cmd,
            bg=ORANGE if primary else BG_BTN, fg=FG_WHITE,
            activebackground=ORANGE, activeforeground=FG_WHITE,
            relief="flat", bd=0, padx=16, pady=10, font=("Segoe UI", 10, "bold"), cursor="hand2"
        )

    def _build_dashboard(self):
        row = tk.Frame(self.tab_dash, bg=BG_BLACK)
        row.pack(pady=10)
        self.lbl_temp = self._card(row, "CPU TEMP", 0)
        self.lbl_ram  = self._card(row, "MEMORY", 1)
        self.lbl_disk = self._card(row, "DISK (/)", 2)
        self.lbl_bat  = self._card(row, "BATTERY", 3)

        self.lbl_fans_dash = tk.Label(
            self.tab_dash, text="Fan 1: -- RPM   |   Fan 2: -- RPM",
            fg=FG_WHITE, bg=BG_BLACK, font=("Segoe UI", 13, "bold")
        )
        self.lbl_fans_dash.pack(pady=16)

    def _build_fan(self):
        tk.Label(self.tab_fan, text="CONTROL DE VENTILADORES", fg=ORANGE, bg=BG_BLACK, font=("Segoe UI", 11, "bold")).pack(anchor="w", padx=28, pady=(20, 10))
        row = tk.Frame(self.tab_fan, bg=BG_BLACK)
        row.pack(anchor="w", padx=28, pady=8)
        self._btn(row, "Silencioso (20%)", lambda: self._set_fan(20, "Silencioso 20%")).pack(side="left", padx=(0, 12))
        self._btn(row, "Normal (Auto)", self._set_auto).pack(side="left", padx=(0, 12))
        self._btn(row, "Maximo (100%)", lambda: self._set_fan(100, "Maximo 100%")).pack(side="left")

        tk.Label(self.tab_fan, text="Velocidad manual fija (%):", fg=FG_MUTED, bg=BG_BLACK, font=("Segoe UI", 10)).pack(anchor="w", padx=28, pady=(24, 4))
        srow = tk.Frame(self.tab_fan, bg=BG_BLACK)
        srow.pack(anchor="w", padx=28)
        self.fan_slider = tk.Scale(srow, from_=20, to=100, orient="horizontal", length=420, bg=BG_BLACK, fg=FG_WHITE, troughcolor=BG_CARD, highlightthickness=0)
        self.fan_slider.set(60)
        self.fan_slider.pack(side="left", padx=(0, 16))
        self._btn(srow, "Aplicar %", lambda: self._set_fan(self.fan_slider.get(), f"Fijo {self.fan_slider.get()}%"), primary=True).pack(side="left")

    def _build_manager(self):
        tk.Label(self.tab_mgr, text="PROCESADOR (TURBO BOOST)", fg=ORANGE, bg=BG_BLACK, font=("Segoe UI", 10, "bold")).pack(anchor="w", padx=28, pady=(20, 8))
        r1 = tk.Frame(self.tab_mgr, bg=BG_BLACK); r1.pack(anchor="w", padx=28)
        self._btn(r1, "Boost OFF (Frio)", lambda: self._set_boost(False)).pack(side="left", padx=(0, 12))
        self._btn(r1, "Boost ON (Maximo)", lambda: self._set_boost(True)).pack(side="left")

        tk.Label(self.tab_mgr, text="PLAN DE ENERGIA (Linux)", fg=ORANGE, bg=BG_BLACK, font=("Segoe UI", 10, "bold")).pack(anchor="w", padx=28, pady=(24, 8))
        r2 = tk.Frame(self.tab_mgr, bg=BG_BLACK); r2.pack(anchor="w", padx=28)
        self._btn(r2, "Ahorro", lambda: self._set_plan("power-saver")).pack(side="left", padx=(0, 12))
        self._btn(r2, "Equilibrado", lambda: self._set_plan("balanced")).pack(side="left", padx=(0, 12))
        self._btn(r2, "Alto Rendimiento", lambda: self._set_plan("performance")).pack(side="left")

    def _set_fan(self, pct, label):
        ok = set_fan_percent(pct)
        self.lbl_status.config(text=f"Ventiladores: {label}" if ok else "No se encontro control PWM en /sys/class/hwmon")

    def _set_auto(self):
        ok = set_fan_auto()
        self.lbl_status.config(text="Ventiladores: Normal (Auto)" if ok else "No se encontro control PWM en /sys/class/hwmon")

    def _set_boost(self, enabled):
        ok = set_cpu_boost(enabled)
        self.lbl_status.config(text=f"CPU Boost: {'ON' if enabled else 'OFF'}" if ok else "No se pudo cambiar CPU Boost")

    def _set_plan(self, name):
        ok = set_power_profile(name)
        self.lbl_status.config(text=f"Plan de energia: {name}" if ok else "Instala power-profiles-daemon para cambiar el plan")

    def _refresh(self):
        self.lbl_temp.config(text=f"{get_cpu_temp()} °C")
        ram_pct, _ = get_ram_usage()
        self.lbl_ram.config(text=f"{ram_pct}%")
        self.lbl_disk.config(text=f"{get_disk_usage()}%")
        self.lbl_bat.config(text=get_battery().split()[0])
        r1, r2 = get_fan_rpms()
        self.lbl_fans_dash.config(text=f"Fan 1: {r1} RPM   |   Fan 2: {r2} RPM")
        self.after(2000, self._refresh)


if __name__ == "__main__":
    app = AorusMinimalCenter()
    app.mainloop()
