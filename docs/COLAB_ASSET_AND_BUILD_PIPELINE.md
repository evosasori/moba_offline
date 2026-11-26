# Pipeline Aset 3D, VFX, dan Cloud Build Google Colab — MOBA Offline (Godot 4.7.2)

Dokumen ini menjadi panduan resmi untuk memproduksi, mengoptimalkan, dan memaketkan aset 3D **clean-room** (Hero, Skin, Animasi, dan VFX) menggunakan **Google Colab** untuk proyek `/home/tyr/Downloads/Moba_offline` yang menargetkan Android ARM64 (`itel_S666LN`, renderer `gl_compatibility` / GLES3).

> [!IMPORTANT]
> **Kebijakan Aset Clean-Room:** Seluruh pipeline ini dirancang khusus untuk aset **original, buatan sendiri, atau berlisensi terbuka** (CC0 / MIT / Quaternius / Kenney / Mixamo atau hasil modeling Blender sendiri). Jangan memasukkan aset hasil ekstraksi/dekompilasi game komersial berhak cipta ke dalam pipeline ini.

---

## 1. Evaluasi Realitas: Peran Google Colab vs Device Android

Penting untuk meluruskan satu hal teknis sejak awal: **Google Colab tidak "merender game menjadi APK" seperti render video.** Game 3D seperti MOBA tetap dirender secara **real-time** frame-per-frame di GPU HP (`itel_S666LN`), bukan oleh GPU Colab.

| Aspek Pipeline | Yang Bisa Dikerjakan Google Colab | Yang Tetap Harus Dikerjakan di Kode / Device |
| --- | --- | --- |
| **Rendering 3D Gameplay** | Mengoptimalkan mesh (decimate polycount), *bake* tekstur/lightmap, dan menghasilkan *flipbook sprite-sheet* VFX via Blender headless. | Rendering 60 FPS real-time saat bermain tetap dilakukan GPU HP lewat renderer `gl_compatibility` (GLES3) di Godot 4.7.2. |
| **Produksi Aset Massal** | *Batch processing* puluhan/ratusan file `.fbx`/`.glb` (resize tekstur ke `512px`/`1024px`, normalisasi skala & arah hadap `+Z`, kompresi `.glb`) jauh lebih cepat tanpa membebani laptop. | Kurasi, rigging awal, dan penamaan klip animasi standar tetap mengikuti kontrak folder proyek. |
| **Build APK & DLC `.pck`** | Menjalankan `godot --headless --export-pack` dan `--export-debug "Android"` di cloud lalu menyimpan hasilnya langsung ke Google Drive. | Testing performa FPS, memori RAM, kontrol sentuh, dan `adb install` tetap diuji di HP fisik `itel_S666LN`. |
| **Logika Skill & Bot AI** | Tidak bisa "otomatis tercipta" hanya dengan merender aset 3D; animasi hanyalah visual. | Setiap skill unik dan perilaku Bot AI tetap didefinisikan secara data-driven di `shared/data/heroes.json`, `HeroUnit.gd`, dan `BotAI.gd`. |

---

## 2. Arsitektur Aset Modular (Base APK + External `.pck` Packs)

Menumpuk puluhan hingga ratusan hero beserta ribuan animasi/VFX langsung ke dalam satu file `.apk` akan membuat ukuran APK membengkak di luar batas nyaman instalasi Android dan membebani RAM HP saat pemuatan awal. Solusi standar industri di Godot adalah memisahkan **Base APK** dan **Modular Content Packs (`.pck`)**.

| Lapisan Paket | Isi & Ukuran Target | Mekanisme Muat di Godot 4 |
| --- | --- | --- |
| **Base APK (`moba-offline-debug.apk`)** | Engine Godot, seluruh script GDScript, UI Lobby/Prep/Draft/Arena, katalog JSON (`res://data/*.json`), dan fallback rig prosedural (`~30–60 MB`). | Di-install sekali ke HP via `adb install -r`. Tetap bisa langsung dimainkan meskipun belum ada `.pck` tambahan. |
| **Hero & Skin Pack (`heroes_pack_batch1.pck`)** | Model `.glb` teroptimasi + tekstur per batch 5–10 hero & skin-nya (`~40–120 MB` per pack). | Dimuat dinamis saat startup/lobby melalui `ProjectSettings.load_resource_pack(pck_path)`. |
| **VFX Pack (`vfx_pack_core.pck`)** | Tekstur *flipbook* VFX `4x4` / `8x8` (`sheet.png`) dan scene partikel GLES3 ringan (`~15–40 MB`). | Dipanggil sesuai ID efek di `HeroUnit.gd` / `Projectile.gd`. |

### Kontrak Struktur Folder & Penamaan Aset (`client/assets/`)

Agar selaras dengan kode klien di `/home/tyr/Downloads/Moba_offline/client/`, seluruh aset yang diekspor dari Colab wajib mengikuti pola berikut:

| Tipe Aset | Path & Nama File di Godot (`res://`) | Spesifikasi Teknis Wajib |
| --- | --- | --- |
| **Model Hero & Skin** | `res://assets/heroes/<hero_id>/<skin_id>.glb` | Menghadap sumbu `+Z`, tinggi karakter `~1.8–2.1` unit Godot, origin `(0,0,0)` tepat di telapak kaki. |
| **Klip Animasi di `.glb`** | `idle`, `run`, `attack`, `skill1`, `skill2`, `ult`, `death` | Nama animasi seragam di `AnimationPlayer` agar seluruh hero bisa diputar oleh satu controller tanpa hardcode. |
| **Flipbook VFX 2D/3D** | `res://assets/vfx/<vfx_id>/sheet.png` | Grid `4x4` (total 16 frame) berukuran `512x512` atau `1024x1024` RGBA transparan untuk `GPUParticles3D` / billboard. |
| **Fallback Prosedural** | `client/scripts/core/HeroMeshFactory.gd` | Cek `ResourceLoader.exists("res://assets/heroes/%s/%s.glb" % [hero_id, skin_id])`; jika ada muat `.glb`, jika belum ada pakai rig prosedural bawaan. |

---

## 3. Budget Performa Mobile (`itel_S666LN` · GLES3 `gl_compatibility`)

Dalam 1 match 5v5 terdapat **10 Hero + hingga 18 Minion + 18 Turret/2 Nexus + Jungle Creeps + VFX Skill aktif bersamaan**. Agar frame rate stabil di perangkat mobile kelas menengah/entry (`itel_S666LN`), patuhi budget berikut:

| Parameter Teknis | Batas Aman per Unit / Scene | Alasan & Dampak jika Dilanggar |
| --- | --- | --- |
| **Polycount Hero (Tris)** | `5.000 – 9.000` triangles per hero (termasuk senjata) | 10 hero × 9k = 90k tris; melebihi 20k/hero akan memicu drop FPS saat *teamfight* 5v5. |
| **Jumlah Bone Rigging** | Maksimal `35 – 45` bones per hero | Skinning skeleton di CPU/GPU mobile mahal; hindari bone jari detail yang tidak terlihat di kamera isometrik. |
| **Resolusi Tekstur Hero** | `512×512` (atau max `1024×1024`) Albedo saja; gunakan `Roughness`/`Metallic` skalar | Menghemat VRAM & bandwidth GPU serta menjaga ukuran `.pck` tetap ringkas. |
| **Format Kompresi Tekstur** | **ETC2 / ASTC** (aktif di `project.godot`: `import_etc2_astc=true`) | Tekstur uncompressed RGBA memakan RAM 4–6× lebih besar di Android. |
| **Material per Hero** | `1 – 2` material (`StandardMaterial3D`) per mesh `.glb` | Mengurangi *draw call* dari 10 hero di arena. |
| **VFX & Partikel Aktif** | Maksimal `120 – 150` partikel aktif serentak di arena; pakai `4x4` flipbook & *ring mesh* sederhana | Menghindari *overdraw* fill-rate di GPU mobile saat 10 skill keluar bersamaan. |
| **Ukuran per Batch `.pck`** | `<= 150 MB` per pack (5–10 hero per pack) | Memudahkan transfer via ADB, backup Drive, dan mencegah kehabisan memori saat import/load. |

---

## 4. Panduan Eksekusi Google Colab (5 Cell Siap Pakai)

Buka [Google Colab](https://colab.research.google.com/), pilih runtime **CPU High-RAM** atau **GPU T4** (disarankan GPU T4 jika memakai Blender Cycles untuk *bake* VFX), lalu jalankan cell berikut secara berurutan.

### Cell 1 — Mount Google Drive & Siapkan Direktori Kerja

```python
from google.colab import drive
import os

drive.mount('/content/drive')

BASE_DIR = '/content/drive/MyDrive/MobaOfflineColab'
DIRS = [
    f'{BASE_DIR}/raw_assets/heroes',      # Taruh raw .fbx/.glb bersih (CC0/original) di sini: <hero_id>/<skin_id>.fbx
    f'{BASE_DIR}/raw_assets/vfx_scenes',  # Opsional: .blend generator flipbook VFX
    f'{BASE_DIR}/repo_mirror',            # Salinan folder Moba_offline (tanpa .godot/ & build/)
    f'{BASE_DIR}/optimized_assets/heroes',
    f'{BASE_DIR}/optimized_assets/vfx',
    f'{BASE_DIR}/artifacts_out',          # Output .pck dan .apk siap download
    '/content/tools'
]
for d in DIRS:
    os.makedirs(d, exist_ok=True)

print("Workspace siap di:", BASE_DIR)
```

### Cell 2 — Install Blender Headless, Godot 4.7.2, Export Templates, OpenJDK 17 & Android SDK

```bash
%%bash
set -euo pipefail

mkdir -p /content/tools
cd /content/tools

# 1. Blender 4.2 LTS Headless (untuk optimasi mesh & bake VFX)
if [ ! -d "/content/tools/blender" ]; then
  wget -q --show-progress https://download.blender.org/release/Blender4.2/blender-4.2.3-linux-x64.tar.xz
  tar -xf blender-4.2.3-linux-x64.tar.xz
  mv blender-4.2.3-linux-x64 /content/tools/blender
  rm -f blender-4.2.3-linux-x64.tar.xz
fi

# 2. Godot 4.7.2 Stable Linux Headless + Export Templates
if [ ! -f "/content/tools/godot" ]; then
  wget -q --show-progress https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_linux.x86_64.zip
  unzip -q Godot_v4.7.2-stable_linux.x86_64.zip
  mv Godot_v4.7.2-stable_linux.x86_64 /content/tools/godot
  chmod +x /content/tools/godot
  rm -f Godot_v4.7.2-stable_linux.x86_64.zip
fi

TPL_DIR="$HOME/.local/share/godot/export_templates/4.7.2.stable"
if [ ! -f "${TPL_DIR}/android_debug.apk" ]; then
  wget -q --show-progress https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_export_templates.tpz
  mkdir -p "${TPL_DIR}"
  python3 -c '
import zipfile, os, shutil
dst = os.path.expanduser("~/.local/share/godot/export_templates/4.7.2.stable")
with zipfile.ZipFile("Godot_v4.7.2-stable_export_templates.tpz") as zf:
    for info in zf.infolist():
        if info.is_dir(): continue
        rel = info.filename[len("templates/"):] if info.filename.startswith("templates/") else info.filename
        if not rel: continue
        out = os.path.join(dst, rel)
        os.makedirs(os.path.dirname(out), exist_ok=True)
        with zf.open(info) as s, open(out, "wb") as d:
            shutil.copyfileobj(s, d)
'
  rm -f Godot_v4.7.2-stable_export_templates.tpz
fi

# 3. OpenJDK 17 & Android SDK Command-Line Tools (untuk export APK di Colab)
apt-get update -qq && apt-get install -y -qq openjdk-17-jdk unzip >/dev/null

ANDROID_SDK="/content/tools/android-sdk"
if [ ! -d "${ANDROID_SDK}/platform-tools" ]; then
  mkdir -p "${ANDROID_SDK}/cmdline-tools"
  wget -q https://dl.android.google.cn/android/repository/commandlinetools-linux-11076708_latest.zip -O /tmp/cmdtools.zip \
    || wget -q https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip -O /tmp/cmdtools.zip
  unzip -q /tmp/cmdtools.zip -d "${ANDROID_SDK}/cmdline-tools"
  mv "${ANDROID_SDK}/cmdline-tools/cmdline-tools" "${ANDROID_SDK}/cmdline-tools/latest"
  rm -f /tmp/cmdtools.zip
  yes | "${ANDROID_SDK}/cmdline-tools/latest/bin/sdkmanager" --licenses >/dev/null 2>&1 || true
  "${ANDROID_SDK}/cmdline-tools/latest/bin/sdkmanager" "platform-tools" "platforms;android-34" "build-tools;34.0.0"
fi

# 4. Debug Keystore Colab & Editor Settings Godot 4.7
mkdir -p "$HOME/.android" "$HOME/.config/godot"
if [ ! -f "$HOME/.android/debug.keystore" ]; then
  keytool -genkey -v -keystore "$HOME/.android/debug.keystore" -storepass android -alias androiddebugkey -keypass android -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Android Debug,O=Android,C=US"
fi

/content/tools/godot --headless --version
/content/tools/blender/blender --version
```

### Cell 3 — Batch Optimasi Mesh Hero & Tekstur via Blender Headless

Script berikut membaca semua model mentah (`.fbx` / `.glb` / `.gltf`) dari `raw_assets/heroes/<hero_id>/<skin_id>.*`, melakukan *decimate* hingga target `<= 8.000` triangles, mengecilkan tekstur ke maksimal `512px`, menerapkan transformasi, dan mengekspor `.glb` terkompresi Draco/glTF ke `optimized_assets/heroes/<hero_id>/<skin_id>.glb`.

```python
%%writefile /content/tools/optimize_heroes.py
import bpy
import os
import math
import sys

RAW_ROOT = "/content/drive/MyDrive/MobaOfflineColab/raw_assets/heroes"
OUT_ROOT = "/content/drive/MyDrive/MobaOfflineColab/optimized_assets/heroes"
TARGET_TRIS = 8000
MAX_TEX_SIZE = 512

def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def count_tris(obj):
    depsgraph = bpy.context.evaluated_depsgraph_get()
    eval_obj = obj.evaluated_get(depsgraph)
    mesh = eval_obj.to_mesh()
    mesh.calc_loop_triangles()
    tris = len(mesh.loop_triangles)
    eval_obj.to_mesh_clear()
    return tris

def optimize_and_export(in_path, out_path):
    clear_scene()
    ext = os.path.splitext(in_path)[1].lower()
    if ext == ".fbx":
        bpy.ops.import_scene.fbx(filepath=in_path, automatic_bone_orientation=True)
    elif ext in (".glb", ".gltf"):
        bpy.ops.import_scene.gltf(filepath=in_path)
    else:
        print("Skip unsupported:", in_path)
        return

    # Decimate mesh berat agar masuk budget mobile
    for obj in bpy.context.scene.objects:
        if obj.type == 'MESH':
            bpy.context.view_layer.objects.active = obj
            tris = count_tris(obj)
            if tris > TARGET_TRIS:
                ratio = max(0.15, TARGET_TRIS / float(tris))
                mod = obj.modifiers.new(name="MobileDecimate", type='DECIMATE')
                mod.ratio = ratio
                bpy.ops.object.modifier_apply(modifier=mod.name)
                print(f"Decimated {obj.name}: {tris} -> {count_tris(obj)} tris")

    # Resize tekstur embedded/linked ke <= MAX_TEX_SIZE
    for img in bpy.data.images:
        if img.size[0] > MAX_TEX_SIZE or img.size[1] > MAX_TEX_SIZE:
            w, h = img.size[0], img.size[1]
            scale = MAX_TEX_SIZE / float(max(w, h))
            img.scale(max(64, int(w * scale)), max(64, int(h * scale)))
            img.pack()

    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format='GLB',
        export_apply=True,
        export_animations=True,
        export_skins=True,
        export_draco_mesh_compression_enable=False  # Aman langsung dibuka Godot 4 mobile
    )
    print("Exported:", out_path)

for root, _, files in os.walk(RAW_ROOT):
    for fn in sorted(files):
        if fn.lower().endswith((".fbx", ".glb", ".gltf")):
            src = os.path.join(root, fn)
            rel = os.path.relpath(src, RAW_ROOT)
            out_rel = os.path.splitext(rel)[0] + ".glb"
            optimize_and_export(src, os.path.join(OUT_ROOT, out_rel))
```

Jalankan script Blender di atas dari Colab:

```bash
!/content/tools/blender/blender -b -P /content/tools/optimize_heroes.py
```

### Cell 4 — Cloud Build Godot 4.7.2: Paket `.pck` Modular & Export APK Android

Pastikan isi folder lokal `/home/tyr/Downloads/Moba_offline` (kecuali `.godot/` dan `build/`) sudah disalin ke `/content/drive/MyDrive/MobaOfflineColab/repo_mirror/` — atau upload arsip hasil `./scripts/backup_gdrive.sh`.

```bash
%%bash
set -euo pipefail

DRIVE_BASE="/content/drive/MyDrive/MobaOfflineColab"
WORK_CLIENT="/content/work_client"
rm -rf "${WORK_CLIENT}"
cp -r "${DRIVE_BASE}/repo_mirror/client" "${WORK_CLIENT}"

# Salin aset teroptimasi dari Cell 3 ke client/assets/
mkdir -p "${WORK_CLIENT}/assets/heroes" "${WORK_CLIENT}/assets/vfx"
cp -r "${DRIVE_BASE}/optimized_assets/heroes/." "${WORK_CLIENT}/assets/heroes/" 2>/dev/null || true
cp -r "${DRIVE_BASE}/optimized_assets/vfx/." "${WORK_CLIENT}/assets/vfx/" 2>/dev/null || true

# Inisialisasi editor_settings & set path Android SDK + Java 17 + Keystore Colab
/content/tools/godot --headless --path "${WORK_CLIENT}" --import --quit
SETTINGS_FILE="$HOME/.config/godot/editor_settings-4.7.tres"
python3 - <<'PY'
import os, re
p = os.path.expanduser("~/.config/godot/editor_settings-4.7.tres")
txt = open(p).read()
repls = {
    'export/android/android_sdk_path': '/content/tools/android-sdk',
    'export/android/java_sdk_path': '/usr/lib/jvm/java-17-openjdk-amd64',
    'export/android/debug_keystore': os.path.expanduser('~/.android/debug.keystore'),
    'export/android/debug_keystore_pass': 'android',
}
for k, v in repls.items():
    pat = rf'^{re.escape(k)}\s*=.*$'
    line = f'{k} = "{v}"'
    if re.search(pat, txt, re.M):
        txt = re.sub(pat, line, txt, flags=re.M)
    else:
        txt += f'\n{line}\n'
open(p, 'w').write(txt)
PY

# Pastikan export_presets.cfg memakai keystore Colab saat build di Colab
sed -i "s|/home/tyr/.android/debug.keystore|$HOME/.android/debug.keystore|g" "${WORK_CLIENT}/export_presets.cfg"

# Opsi A: Export Modular Content Pack (.pck) saja (cepat, ringan untuk batch hero/skin)
/content/tools/godot --headless --path "${WORK_CLIENT}" --export-pack "Android" "${DRIVE_BASE}/artifacts_out/moba_assets_batch1.pck"

# Opsi B: Export Full Debug APK (siap install via ADB di Arch Linux)
/content/tools/godot --headless --path "${WORK_CLIENT}" --export-debug "Android" "${DRIVE_BASE}/artifacts_out/moba-offline-debug.apk"

ls -lh "${DRIVE_BASE}/artifacts_out/"
```

### Cell 5 — Deploy Hasil Build Colab ke HP `itel_S666LN` dari Arch Linux

Setelah APK atau `.pck` muncul di Google Drive (`MobaOfflineColab/artifacts_out/`), unduh ke laptop (lewat browser Drive atau `gdrive readonly download <FILE_ID>`) lalu jalankan dari terminal Arch Linux:

```bash
# 1. Pastikan Go local server tetap berjalan di laptop (opsional untuk sync SQLite)
/home/tyr/Downloads/Moba_offline/scripts/start_server.sh &

# 2. Pasang APK baru hasil build Colab ke HP fisik via USB ADB
adb wait-for-device
adb install -r /tmp/moba-offline-debug.apk

# 3. Jika memakai sistem external .pck, dorong .pck ke folder data internal Godot di Android:
# adb push /tmp/moba_assets_batch1.pck /sdcard/Android/data/com.tyr.moba.offline/files/packs/

# 4. Hubungkan port Go server & jalankan aplikasi
adb reverse tcp:8080 tcp:8080
adb shell monkey -p com.tyr.moba.offline -c android.intent.category.LAUNCHER 1
```

---

## 5. Roadmap Integrasi Bertahap (Batch-Based)

Jangan langsung memasukkan seluruh 125 hero sekaligus. Gunakan siklus terukur per batch:

| Batch | Target Konten | Kriteria Lulus Test di `itel_S666LN` |
| --- | --- | --- |
| **Batch 1 (Starter Upgrade)** | 5 Hero saat ini (`aegis`, `kael`, `lyra`, `vex`, `nyx`) + 15 Skin + 20 Core VFX flipbook (`res://assets/heroes/` & `res://assets/vfx/`). | Integrasi `HeroMeshFactory.gd` untuk load `.glb` + `AnimationPlayer`; FPS arena 5v5 stabil dan zero crash di `adb logcat`. |
| **Batch 2 (Ekspansi +10 Hero)** | Tambah 10 Hero baru di `shared/data/heroes.json`, 20–30 Skin di `skins.json`, dan pack `heroes_pack_batch2.pck`. | Muat dinamis via `ProjectSettings.load_resource_pack()`, tidak membuat APK utama membengkak. |
| **Batch 3+ (Skala Besar)** | Tambah per 10–15 hero + skill handler modular berbasis data di `HeroUnit.gd`. | Setiap batch diverifikasi pemakaian RAM, ukuran storage, dan kelancaran match penuh sampai Nexus hancur. |
