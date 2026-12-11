# Sandbox for running Claude Code unattended on Last Boss Simulator.
# Headless Godot + software OpenGL (Mesa) under Xvfb for screenshots, GUT-ready, gdtoolkit.
FROM mcr.microsoft.com/devcontainers/base:bookworm

ARG GODOT_VERSION=4.7.2
ARG INSTALL_EXPORT_TEMPLATES=1

RUN apt-get update && apt-get install -y --no-install-recommends \
      ca-certificates curl unzip jq git python3 python3-pip \
      iptables ipset iproute2 dnsutils aggregate sudo \
      xvfb xauth libgl1 libgl1-mesa-dri libegl1 \
      libxcursor1 libxinerama1 libxrandr2 libxi6 libxkbcommon0 \
      libfontconfig1 libasound2 libpulse0 \
    && rm -rf /var/lib/apt/lists/*

# Godot editor binary (also runs headless) as /usr/local/bin/godot
RUN curl -fsSL -o /tmp/godot.zip \
      "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable/Godot_v${GODOT_VERSION}-stable_linux.x86_64.zip" \
    && unzip -q /tmp/godot.zip -d /opt/godot \
    && ln -s "/opt/godot/Godot_v${GODOT_VERSION}-stable_linux.x86_64" /usr/local/bin/godot \
    && rm /tmp/godot.zip

# Export templates for tools/export_web.sh (large download; set INSTALL_EXPORT_TEMPLATES=0 to skip)
RUN if [ "$INSTALL_EXPORT_TEMPLATES" = "1" ]; then \
      curl -fsSL -o /tmp/templates.tpz \
        "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable/Godot_v${GODOT_VERSION}-stable_export_templates.tpz" \
      && mkdir -p "/home/vscode/.local/share/godot/export_templates/${GODOT_VERSION}.stable" \
      && unzip -q /tmp/templates.tpz -d /tmp/templates \
      && mv /tmp/templates/templates/* "/home/vscode/.local/share/godot/export_templates/${GODOT_VERSION}.stable/" \
      && chown -R vscode:vscode /home/vscode/.local \
      && rm -rf /tmp/templates /tmp/templates.tpz; \
    fi

# gdlint / gdformat
RUN pip3 install --no-cache-dir --break-system-packages "gdtoolkit==4.*"

# Outbound firewall (see init-firewall.sh). The vscode user may run only this one script as root.
COPY init-firewall.sh /usr/local/bin/init-firewall.sh
RUN chmod 0755 /usr/local/bin/init-firewall.sh \
    && echo "vscode ALL=(root) NOPASSWD: /usr/local/bin/init-firewall.sh" > /etc/sudoers.d/vscode-firewall \
    && chmod 0440 /etc/sudoers.d/vscode-firewall
