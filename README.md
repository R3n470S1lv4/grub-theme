# Nocturne — tema para o GRUB

Tema escuro para o GRUB 2, feito para monitores ultrawide **3440x1440**, com textos em português.

![Preview](docs/preview-v2.png)

> A imagem acima vem do simulador em HTML (`preview/index.html`), não de uma captura do GRUB real.

## Destaques

- Fundo 21:9 em azul-petróleo, com grid sutil e linhas diagonais
- Menu centralizado, itens grandes (fonte 32, ícones 64px) e destaque em ciano `#00e5ff`
- Ícones próprios e minimalistas (o do Ubuntu é inspirado no "círculo de amigos" original)
- Título, instruções e contagem regressiva em português
- Instalador com backup, `--dry-run` e desinstalação que restaura a configuração anterior

## Instalação

```bash
git clone https://github.com/R3n470S1lv4/grub-theme.git
cd grub-theme
sudo ./install.sh --show-menu
```

Reinicie para ver o tema.

### Opções

| Opção | Descrição |
|---|---|
| `-r, --resolution WxH` | Resolução do GRUB (`GRUB_GFXMODE`). Padrão: `3440x1440` |
| `-b, --boot` | Instala em `/boot/grub/themes` (para quando o GRUB não consegue ler `/usr`, p.ex. disco criptografado) |
| `-m, --show-menu` | Define `GRUB_TIMEOUT_STYLE=menu`. Sem isso, se o estilo for `hidden`, o menu só aparece segurando Shift/Esc |
| `-t, --timeout SEG` | Define `GRUB_TIMEOUT` |
| `-S, --no-submenu-icon` | Não altera os scripts do GRUB (o submenu "Opções avançadas" fica sem ícone) |
| `-u, --uninstall` | Remove o tema e restaura a configuração anterior |
| `-n, --dry-run` | Mostra o que seria feito, sem alterar nada (não precisa de sudo) |

Exemplos:

```bash
./install.sh --dry-run                    # ver o que vai mudar
sudo ./install.sh -r 2560x1080 -t 5       # outro monitor, timeout de 5s
sudo ./install.sh --uninstall             # voltar como estava
```

### O que o instalador faz

1. Copia `theme/` para `/usr/share/grub/themes/nocturne` (ou `/usr/share/grub2/...`, ou `/boot/grub*/themes` com `-b`)
2. Faz backup de `/etc/default/grub` em `/etc/default/grub.bak-nocturne-<data>`
3. Guarda os valores anteriores de `GRUB_THEME`, `GRUB_GFXMODE`, `GRUB_TIMEOUT_STYLE` e `GRUB_TIMEOUT` (usados pelo `--uninstall`)
4. Ajusta essas variáveis e comenta `GRUB_TERMINAL=console`, se existir (essa linha desativa temas)
5. Adiciona `--class submenu` ao submenu "Opções avançadas" (veja [Ícones](#ícones)), a não ser que use `-S`
6. Roda `update-grub`, `grub-mkconfig` ou `grub2-mkconfig`, o que existir na distro

Funciona em Ubuntu/Debian, Arch e Fedora.

## Estrutura

```
theme/               o tema em si (é isto que vai para /usr/share/grub/themes/nocturne)
  theme.txt          layout, cores e textos
  background.png     fundo 3440x1440
  icons/             ícones por classe de entrada (windows, ubuntu, efi, memtest...)
  select_*.png       barra de seleção do item ativo
  terminal_box_*.png moldura da linha de comando (tecla C)
  *.pf2              fontes no formato do GRUB
tools/render-assets.py  gera ícones, barra de seleção e moldura do terminal
preview/index.html      simulador do tema no navegador
install.sh              instalador
```

## Personalizar

- **Layout, cores e textos**: edite `theme/theme.txt` (formato descrito no
  [manual do GRUB](https://www.gnu.org/software/grub/manual/grub/html_node/Theme-file-format.html))
- **Ícones e barra de seleção**: ajuste a paleta ou os desenhos em `tools/render-assets.py` e rode
  `python3 tools/render-assets.py` (precisa de Pillow)
- **Fontes em outros tamanhos**:
  ```bash
  grub-mkfont -s 24 -o theme/dejavu_sans_24.pf2 /usr/share/fonts/truetype/dejavu/DejaVuSans.ttf
  ```
- **Ver o resultado sem reiniciar**: abra `preview/index.html` no navegador (setas mudam a seleção).
  Para testar o tema real, use uma VM com QEMU.

### Ícones

O GRUB escolhe o ícone pela classe da entrada do menu (`--class` no `grub.cfg`):

| Arquivo | Usado em |
|---|---|
| `windows.png` | Windows |
| `ubuntu.png`, `gnu-linux.png`, `linux.png`, `os.png` | Ubuntu e outras distros Linux |
| `submenu.png` | Submenu "Opções avançadas" |
| `efi.png` | Configurações de firmware UEFI |
| `memtest.png` | Teste de memória |
| `restart.png`, `shutdown.png` | Entradas personalizadas de reiniciar e desligar |

Para outra distro, copie `gnu-linux.png` com o nome dela (p.ex. `fedora.png`, `arch.png`).

**Submenu "Opções avançadas"**: o Ubuntu gera esse submenu sem nenhuma `--class`, então
nenhum tema consegue dar ícone a ele. O instalador acrescenta `--class submenu` em
`/etc/grub.d/10_linux` e `30_os-prober`. Se você usa o grub-customizer, ele acrescenta também
nas cópias dele (`/etc/grub.d/proxifiedScripts/`) e envolve `/etc/grub.d/bin/grubcfg_proxy`,
que reescreve o submenu sem classes (o original fica em `grubcfg_proxy.nocturne-orig`). O
`--uninstall` desfaz tudo isso. Duas situações exigem rodar o instalador de novo:
- uma atualização do pacote do GRUB pode perguntar se você quer manter o `10_linux` modificado.
  Se aceitar a versão nova, o submenu volta a ficar sem ícone;
- salvar no grub-customizer pode recriar o proxy, e o mesmo acontece.

### Outras resoluções

O layout usa porcentagens, então funciona em outras resoluções, mas o fundo é 21:9 e as fontes foram
dimensionadas para 1440p. Em telas menores, reduza os tamanhos de fonte e `item_height` no `theme.txt`.

## Testes

O instalador aceita `GRUB_DEFAULT_FILE`, `THEMES_DIR` e `NO_GRUB_UPDATE` por variável de ambiente, para
rodar sem root sobre cópias e sem gerar o `grub.cfg`:

```bash
cp /etc/default/grub /tmp/grub && mkdir -p /tmp/themes
export GRUB_DEFAULT_FILE=/tmp/grub THEMES_DIR=/tmp/themes NO_GRUB_UPDATE=1
./install.sh --show-menu
./install.sh --uninstall
diff /etc/default/grub /tmp/grub   # vazio: configuração restaurada
```

## Licença

[MIT](LICENSE) © 2026 Renato da Silva.

As fontes em `theme/*.pf2` são da família DejaVu Sans, convertidas com `grub-mkfont`, e seguem a licença
própria delas, em [`theme/FONTS-LICENSE.txt`](theme/FONTS-LICENSE.txt).
