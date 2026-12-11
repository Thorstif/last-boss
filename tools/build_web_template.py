"""Builds Last Boss Simulator's trimmed Godot web export template (release, no threads) and
copies it to build/templates/web_release_trimmed.zip, where the "Web" export preset looks for it.

The trimmed engine leaves out everything the game does not use (advanced GUI controls, 2D
physics, a 3D physics engine, navigation, XR, deprecated APIs, every module but GDScript,
GridMap, fonts, SVG and WebP). It is about 18 MB instead of 40 MB (5.4 MB instead of 10 MB
gzipped). Anything added later that needs a removed feature fails in the web build only: test
the export in a browser after adding engine features.

One-time setup, in GODOT_BUILD_DIR (default: ~/godot-build):
  git clone --depth 1 --branch 4.7.2-stable https://github.com/godotengine/godot.git godot
  git clone --depth 1 https://github.com/emscripten-core/emsdk.git emsdk
  python emsdk/emsdk.py install 4.0.11 && python emsdk/emsdk.py activate 4.0.11
  python -m pip install --user scons
Emscripten 4.0.11 is the version Godot 4.7.2's own web builds use (.github/workflows/web_builds.yml).

Run: python tools/build_web_template.py [extra scons args]   (about 6 minutes on 24 cores)
"""
import os
import subprocess
import sys

import shutil

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HERE = os.environ.get("GODOT_BUILD_DIR", os.path.join(os.path.expanduser("~"), "godot-build"))
EMSDK = os.path.join(HERE, "emsdk")
BUILT = os.path.join(HERE, "godot", "bin", "godot.web.template_release.wasm32.nothreads.zip")
TARGET = os.path.join(ROOT, "build", "templates", "web_release_trimmed.zip")
OPTIONS = [
    "platform=web", "target=template_release", "threads=no",
    "production=yes", "lto=full", "optimize=size_extra", "debug_symbols=no",
    "deprecated=no", "minizip=no", "vulkan=no", "accesskit=no",
    "disable_advanced_gui=yes", "disable_physics_2d=yes",
    # GridMap does not compile with disable_physics_3d in 4.7.2 (collision_visibility_mode).
    "disable_navigation_2d=yes", "disable_navigation_3d=yes", "disable_xr=yes",
    "modules_enabled_by_default=no",
    "module_gdscript_enabled=yes", "module_text_server_fb_enabled=yes",
    "module_freetype_enabled=yes", "module_gridmap_enabled=yes",
    "module_svg_enabled=yes", "module_webp_enabled=yes",
    "-j20",
]


def main() -> int:
    env = dict(os.environ)
    node_dir = next(d for d in os.listdir(os.path.join(EMSDK, "node")))
    extra = [os.path.join(EMSDK, "upstream", "emscripten"), os.path.join(EMSDK, "node", node_dir, "bin"), EMSDK]
    env["PATH"] = os.pathsep.join(extra + [env.get("PATH", "")])
    env["EMSDK"] = EMSDK
    env["EM_CONFIG"] = os.path.join(EMSDK, ".emscripten")
    command = [sys.executable, "-m", "SCons", *OPTIONS, *sys.argv[1:]]
    code = subprocess.call(command, cwd=os.path.join(HERE, "godot"), env=env)
    if code != 0:
        return code
    os.makedirs(os.path.dirname(TARGET), exist_ok=True)
    shutil.copyfile(BUILT, TARGET)
    print(f"template: {TARGET} ({os.path.getsize(TARGET) / 1e6:.1f} MB)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
