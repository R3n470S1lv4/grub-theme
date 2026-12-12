#!/usr/bin/env python3
"""Gera os assets gráficos do tema Nocturne (ícones, barra de seleção e
moldura do terminal) em theme/.

Uso:  python3 tools/render-assets.py
Requer: Pillow (pip install pillow)

Tudo é desenhado em 4x e reduzido, para ter bordas suaves.
"""
from pathlib import Path

from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent.parent / "theme"
ICONS = OUT / "icons"

# Paleta (a mesma do theme.txt)
CYAN = (0, 229, 255, 255)
LIGHT = (208, 215, 222, 255)
MUTED = (139, 148, 158, 255)
PANEL = (16, 28, 40, 215)
PANEL_EDGE = (0, 229, 255, 60)
TERM_BG = (7, 11, 18, 240)
TERM_EDGE = (31, 42, 55, 255)

SS = 4          # fator de supersampling
ICON = 64       # tamanho final do ícone (icon_width/icon_height do theme.txt)


def canvas(w, h):
    img = Image.new("RGBA", (w * SS, h * SS), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def finish(img, w, h, path):
    img.resize((w, h), Image.LANCZOS).save(path)
    print("  ", path.relative_to(OUT.parent))


def s(*v):
    """Escala coordenadas do grid 64x64 para o canvas em supersampling."""
    return [x * SS for x in v]


# --- Ícones ----------------------------------------------------------------

def icon_windows():
    """Janela 2x2: quatro quadrados arredondados."""
    img, d = canvas(ICON, ICON)
    gap, size, x0, y0 = 4, 21, 9.5, 9.5
    for row in range(2):
        for col in range(2):
            x = x0 + col * (size + gap)
            y = y0 + row * (size + gap)
            color = CYAN if (row, col) == (0, 0) else LIGHT
            d.rounded_rectangle(s(x, y, x + size, y + size), radius=3 * SS, fill=color)
    return img


def icon_terminal():
    """Janela de terminal com prompt >_ (Linux / Ubuntu / outros)."""
    img, d = canvas(ICON, ICON)
    d.rounded_rectangle(s(6, 10, 58, 54), radius=6 * SS, outline=LIGHT, width=3 * SS)
    d.line(s(6, 20, 58, 20), fill=LIGHT, width=3 * SS)
    for i, cx in enumerate((12, 18, 24)):
        d.ellipse(s(cx - 1.6, 15 - 1.6, cx + 1.6, 15 + 1.6), fill=MUTED if i else CYAN)
    d.line(s(16, 29, 24, 37, 16, 45), fill=CYAN, width=4 * SS, joint="curve")
    d.line(s(29, 45, 44, 45), fill=LIGHT, width=4 * SS)
    return img


def icon_ubuntu():
    """Inspirado no "círculo de amigos" do Ubuntu: três cabeças a 120°
    (esquerda, superior direita, inferior direita), cada uma sobre o meio de
    um arco do anel; as aberturas do anel ficam entre as cabeças."""
    import math
    img, d = canvas(ICON, ICON)
    cx, cy, r, ring = 33, 32, 15.5, 6.5    # centro, raio do anel, espessura
    head_r, head_d = 6.8, 24.5             # raio e distância das cabeças
    heads = (180, 300, 60)                 # graus, sentido horário a partir de +x
    gap = 22                               # abertura entre dois arcos
    for a in heads:
        d.arc(s(cx - r, cy - r, cx + r, cy + r), start=a - 60 + gap / 2,
              end=a + 60 - gap / 2, fill=LIGHT, width=round(ring * SS))
    for i, a in enumerate(heads):
        hx = cx + head_d * math.cos(math.radians(a))
        hy = cy + head_d * math.sin(math.radians(a))
        d.ellipse(s(hx - head_r, hy - head_r, hx + head_r, hy + head_r),
                  fill=CYAN if i == 1 else LIGHT)
    return img


def icon_advanced():
    """Controles deslizantes (submenu "Opções avançadas")."""
    img, d = canvas(ICON, ICON)
    for y, knob in ((17, 40), (32, 22), (47, 34)):
        d.line(s(9, y, 55, y), fill=MUTED, width=3 * SS)
        d.line(s(9, y, knob, y), fill=LIGHT, width=3 * SS)
        d.ellipse(s(knob - 5.5, y - 5.5, knob + 5.5, y + 5.5),
                  fill=CYAN if y == 32 else LIGHT)
    return img


def icon_chip():
    """Chip com pinos (firmware UEFI)."""
    img, d = canvas(ICON, ICON)
    d.rounded_rectangle(s(16, 16, 48, 48), radius=5 * SS, outline=LIGHT, width=3 * SS)
    d.rounded_rectangle(s(25, 25, 39, 39), radius=2 * SS, fill=CYAN)
    for p in (22, 32, 42):
        d.line(s(p, 6, p, 16), fill=LIGHT, width=3 * SS)
        d.line(s(p, 48, p, 58), fill=LIGHT, width=3 * SS)
        d.line(s(6, p, 16, p), fill=LIGHT, width=3 * SS)
        d.line(s(48, p, 58, p), fill=LIGHT, width=3 * SS)
    return img


def icon_memory():
    """Pente de memória (teste de memória)."""
    img, d = canvas(ICON, ICON)
    d.rounded_rectangle(s(5, 18, 59, 42), radius=3 * SS, outline=LIGHT, width=3 * SS)
    for x in (12, 24, 36):
        d.rectangle(s(x, 24, x + 8, 34), fill=CYAN if x == 12 else MUTED)
    d.rectangle(s(47, 24, 52, 34), fill=MUTED)
    for x in range(10, 56, 5):
        d.line(s(x, 42, x, 48), fill=LIGHT, width=2 * SS)
    return img


def icon_power(restart=False):
    """Botão de energia (desligar) ou seta circular (reiniciar)."""
    img, d = canvas(ICON, ICON)
    box = s(12, 12, 52, 52)
    if restart:
        d.arc(box, start=-30, end=270, fill=LIGHT, width=4 * SS)
        d.polygon(s(46, 4, 54, 19, 38, 18), fill=CYAN)
    else:
        d.arc(box, start=-50, end=230, fill=LIGHT, width=4 * SS)
        d.line(s(32, 8, 32, 32), fill=CYAN, width=4 * SS)
    return img


# --- Barra de seleção (select_w / select_c / select_e) ---------------------
# O GRUB estica select_c na horizontal e as pontas na vertical. A altura
# acompanha item_height do theme.txt.

SEL_H = 84
SEL_CAP = 16


def select_parts():
    w = Image.new("RGBA", (SEL_CAP * SS, SEL_H * SS), (0, 0, 0, 0))
    dw = ImageDraw.Draw(w)
    dw.rounded_rectangle(s(0, 0, SEL_CAP * 2, SEL_H - 1), radius=8 * SS, fill=PANEL, outline=PANEL_EDGE, width=SS)
    dw.rounded_rectangle(s(5, 22, 9, SEL_H - 22), radius=2 * SS, fill=CYAN)  # faixa de destaque

    c = Image.new("RGBA", (8 * SS, SEL_H * SS), (0, 0, 0, 0))
    dc = ImageDraw.Draw(c)
    dc.rectangle(s(0, 0, 8, SEL_H - 1), fill=PANEL)
    dc.line(s(0, 0.5, 8, 0.5), fill=PANEL_EDGE, width=SS)
    dc.line(s(0, SEL_H - 0.5, 8, SEL_H - 0.5), fill=PANEL_EDGE, width=SS)

    e = Image.new("RGBA", (SEL_CAP * SS, SEL_H * SS), (0, 0, 0, 0))
    de = ImageDraw.Draw(e)
    de.rounded_rectangle(s(-SEL_CAP, 0, SEL_CAP - 1, SEL_H - 1), radius=8 * SS, fill=PANEL, outline=PANEL_EDGE, width=SS)

    finish(w, SEL_CAP, SEL_H, OUT / "select_w.png")
    finish(c, 8, SEL_H, OUT / "select_c.png")
    finish(e, SEL_CAP, SEL_H, OUT / "select_e.png")


# --- Moldura do terminal (linha de comando do GRUB, tecla C) ---------------

def terminal_box():
    t = 8
    for name in ("nw", "n", "ne", "w", "c", "e", "sw", "s", "se"):
        img = Image.new("RGBA", (t, t), TERM_BG)
        d = ImageDraw.Draw(img)
        if "n" in name:
            d.line((0, 0, t, 0), fill=TERM_EDGE)
        if "s" in name:
            d.line((0, t - 1, t, t - 1), fill=TERM_EDGE)
        if "w" in name:
            d.line((0, 0, 0, t), fill=TERM_EDGE)
        if "e" in name and name != "c":
            d.line((t - 1, 0, t - 1, t), fill=TERM_EDGE)
        img.save(OUT / f"terminal_box_{name}.png")
    print("   theme/terminal_box_*.png")


def main():
    ICONS.mkdir(parents=True, exist_ok=True)
    print("Gerando ícones:")
    terminal = icon_terminal()
    # O GRUB usa o ícone da primeira classe da entrada que tiver arquivo.
    icons = {
        "windows": icon_windows(),
        "ubuntu": icon_ubuntu(),
        "submenu": icon_advanced(),
        "gnu-linux": terminal,
        "linux": terminal,
        "os": terminal,
        "efi": icon_chip(),
        "memtest": icon_memory(),
        "shutdown": icon_power(),
        "restart": icon_power(restart=True),
    }
    for name, img in icons.items():
        finish(img, ICON, ICON, ICONS / f"{name}.png")
    print("Gerando barra de seleção:")
    select_parts()
    print("Gerando moldura do terminal:")
    terminal_box()


if __name__ == "__main__":
    main()
