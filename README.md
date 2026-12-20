# Aorus Minimal Center

![Platform](https://img.shields.io/badge/Platform-Windows%20%7C%20Linux-ff6600?style=for-the-badge)
![License](https://img.shields.io/badge/License-MIT-blue?style=for-the-badge)
![No GPU Required](https://img.shields.io/badge/NVIDIA%20GPU-Not%20Required-brightgreen?style=for-the-badge)

**Aorus Minimal Center** es un panel de control ligero, rápido y de código abierto para laptops **Gigabyte / AORUS**, diseñado como alternativa al *AORUS Control Center* oficial cuando la tarjeta gráfica dedicada (RTX) presenta fallos, está deshabilitada o simplemente buscas una herramienta sin sobrecarga ni procesos pesados en segundo plano.

![Aorus Minimal Center - Smart Dashboard](dashboard.png)

![Aorus Minimal Center - Fan Control](fan_control.png)

---

## Características Principales

| Módulo | Funciones |
| :--- | :--- |
| **Smart Dashboard** | Medidores circulares en vivo de uso de CPU (`%`), temperatura del CPU (`°C`), uso de memoria RAM (`%`), espacio en disco (`%`), estado de batería, plan de energía activo y RPM reales de ambos ventiladores. |
| **Fan Control** | Control directo por WMI ACPI (`GB_WMIACPI`) en Windows y `hwmon` en Linux: **Silencioso (20%)**, **Normal (Auto)**, **Máximo (Turbo / réplica exacta de `Fn + Esc`)** y **velocidad manual fija sincronizada (`20%–100%`)** para ambos ventiladores. |
| **Manager** | Control de **CPU Turbo Boost** (`OFF / Eficiente / Máximo`), **Planes de Energía**, **Límite de Carga de Batería** (`60% / 80% / 100% / Smart Charge`), brillo de pantalla, apagado rápido de pantalla y controles de hardware EC (**Wi-Fi, Bluetooth, Cámara, Touchpad, Audio, Carga USB, Smart Cool y Bloqueo de tecla Windows**). |
| **Utilities** | Accesos rápidos a herramientas del sistema, **Windows Update**, soporte oficial de drivers, actualización de apps con **Winget** y gestión de perfiles de color **Pantone (ICC)**. |

---

## Instalación Rápida

### Windows (10 / 11)
1. Descarga el repositorio (**Code → Download ZIP**) y descomprímelo.
2. Haz doble clic en **`install_windows.bat`**.
3. El instalador copiará los archivos en `%LOCALAPPDATA%\AorusMinimalCenter` y creará accesos directos en tu **Escritorio** y **Menú Inicio**.
4. Para desinstalar en cualquier momento, ejecuta **`uninstall_windows.bat`**.

> **Nota:** En Windows, el programa solicita permisos de Administrador al abrirse para poder comunicarse con el controlador ACPI/WMI (`root\WMI:GB_WMIACPI`).

### Linux
Requisitos: `python3` y `python3-tk` (en Ubuntu/Debian: `sudo apt install python3-tk`).
```bash
bash install_linux.sh
```
Luego ábrelo desde tu menú de aplicaciones como **Aorus Minimal Center** o desde la terminal con:
```bash
aorus-minimal-center
```

---

## Compatibilidad Probada
* **Laptop:** GIGABYTE AORUS 17G (Intel Core i7-10870H, BIOS FB08) — funcionando incluso con la GPU dedicada RTX 3070 desconectada/dañada.
* **Compatible con:** Laptops Gigabyte AORUS / AERO que expongan la interfaz WMI `GB_WMIACPI` en Windows o `hwmon` PWM en Linux.

---

## Licencia y Aviso Legal
Distribuido bajo la **Licencia MIT**. Consulta el archivo [LICENSE](LICENSE) para más detalles.

> *Proyecto comunitario de código abierto. No está afiliado, patrocinado ni respaldado por GIGABYTE ni AORUS. Todas las marcas mencionadas pertenecen a sus respectivos propietarios.*
