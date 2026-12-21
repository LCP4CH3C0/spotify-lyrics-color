// Lyrics Color - Spicetify extension
//
// Replaces the album-colored background of the Spotify lyrics view with fixed colors
// that you choose. Open the panel with the droplet button in the bottom bar, next to
// the lyrics button, or from the profile menu (top right) > "Lyrics Color".
// Changes apply immediately and are remembered; no restart or re-apply is needed.

(function lyricsColor() {
  const S = window.Spicetify;
  if (!S || !S.LocalStorage || !S.Menu || !S.PopupModal) {
    setTimeout(lyricsColor, 300);
    return;
  }

  // Shown at the bottom of the panel. Keep in step with CHANGELOG.md.
  const VERSION = '1.2.0';

  const STORAGE_KEY = 'lyrics-color:settings';
  const STYLE_ID = 'lyrics-color-style';

  // Interface texts: English, Portuguese, Spanish and Chinese (Simplified). The panel
  // follows the language Spotify is set to; any other language gets English. Every
  // language has the same keys, in the same order, which tests/extension.test.js checks.
  const TEXTS = {
    en: {
      title: 'Lyrics Color',
      toggle: 'Custom colors',
      toggleOn: 'On: the lyrics use the colors below.',
      toggleOff: 'Off: the lyrics use the album cover color. Switch on to edit.',
      background: 'Background',
      active: 'Current line',
      inactive: 'Other lines',
      presets: 'Presets',
      presetDarkModern: 'Gray',
      presetBlack: 'Black',
      presetWhite: 'White',
      presetName: 'Name for your preset',
      presetNew: '+ New',
      presetNewCaption: 'New preset with the colors chosen above',
      presetEditCaption: 'Selected: "{name}". Change its name or the colors above, then save.',
      presetSave: 'Save',
      presetUpdate: 'Save changes',
      presetDelete: 'Delete',
      presetLimit: 'Limit of {n} presets reached. Delete one to save another.',
      nameTaken: 'A preset with this name already exists.',
      colorsTaken: 'These colors are already saved as "{name}".',
      albumSave: 'Save the album colors as a preset',
      albumSaved: 'Saved as "{name}".',
      albumFallback: 'Album',
      albumUnavailable: 'Could not read the album colors. Play a song that has lyrics and try again.',
      pick: 'Choose color',
      hex: 'hex',
      note: 'Changes apply immediately and are saved on this device.',
      reset: 'Restore defaults',
      resetConfirm: 'Click again to confirm: this brings back the three original presets and deletes yours',
      resetConfirmShort: 'Confirm?',
      uninstall: 'Uninstall',
      uninstallTitle: 'Uninstall Lyrics Color',
      uninstallText: 'This erases your saved colors and presets. Removing the extension itself is then finished outside Spotify; the next step says how.',
      uninstallConfirm: 'Erase saved colors',
      uninstallDone: 'Saved colors erased. To finish:',
      uninstallStep1: '1. Close Spotify.',
      uninstallStep2Windows: '2. Open the Start menu and choose "Uninstall Lyrics Color".',
      uninstallStep2Other: '2. Run the file lyrics-color-uninstall.sh. It is in the Spicetify config folder, next to config-xpui.ini.',
      cancel: 'Cancel',
      close: 'OK',
    },
    pt: {
      title: 'Cor da letra',
      toggle: 'Cores personalizadas',
      toggleOn: 'Ligado: a letra usa as cores abaixo.',
      toggleOff: 'Desligado: a letra usa a cor da capa do álbum. Ligue para editar.',
      background: 'Fundo',
      active: 'Linha atual',
      inactive: 'Outras linhas',
      presets: 'Predefinições',
      presetDarkModern: 'Cinza',
      presetBlack: 'Preto',
      presetWhite: 'Branco',
      presetName: 'Nome da sua predefinição',
      presetNew: '+ Nova',
      presetNewCaption: 'Nova predefinição com as cores escolhidas acima',
      presetEditCaption: 'Selecionada: "{name}". Mude o nome ou as cores acima e salve.',
      presetSave: 'Salvar',
      presetUpdate: 'Salvar alterações',
      presetDelete: 'Apagar',
      presetLimit: 'Limite de {n} predefinições atingido. Apague uma para salvar outra.',
      nameTaken: 'Já existe uma predefinição com esse nome.',
      colorsTaken: 'Essas cores já estão salvas como "{name}".',
      albumSave: 'Salvar cores do álbum como predefinição',
      albumSaved: 'Salvo como "{name}".',
      albumFallback: 'Álbum',
      albumUnavailable: 'Não foi possível ler as cores do álbum. Toque uma música com letra e tente de novo.',
      pick: 'Escolher cor',
      hex: 'hex',
      note: 'As mudanças são aplicadas na hora e ficam salvas neste dispositivo.',
      reset: 'Restaurar padrão',
      resetConfirm: 'Clique de novo para confirmar: volta às três predefinições originais e apaga as suas',
      resetConfirmShort: 'Confirmar?',
      uninstall: 'Desinstalar',
      uninstallTitle: 'Desinstalar o Lyrics Color',
      uninstallText: 'Isto apaga suas cores e predefinições salvas. A remoção da extensão em si termina fora do Spotify; o próximo passo mostra como.',
      uninstallConfirm: 'Apagar cores salvas',
      uninstallDone: 'Cores salvas apagadas. Para terminar:',
      uninstallStep1: '1. Feche o Spotify.',
      uninstallStep2Windows: '2. Abra o menu Iniciar e escolha "Uninstall Lyrics Color".',
      uninstallStep2Other: '2. Rode o arquivo lyrics-color-uninstall.sh. Ele fica na pasta de configuração do Spicetify, ao lado do config-xpui.ini.',
      cancel: 'Cancelar',
      close: 'OK',
    },
    es: {
      title: 'Color de la letra',
      toggle: 'Colores personalizados',
      toggleOn: 'Activado: la letra usa los colores de abajo.',
      toggleOff: 'Desactivado: la letra usa el color de la portada. Activa para editar.',
      background: 'Fondo',
      active: 'Línea actual',
      inactive: 'Otras líneas',
      presets: 'Ajustes predefinidos',
      presetDarkModern: 'Gris',
      presetBlack: 'Negro',
      presetWhite: 'Blanco',
      presetName: 'Nombre de tu ajuste',
      presetNew: '+ Nuevo',
      presetNewCaption: 'Nuevo ajuste con los colores elegidos arriba',
      presetEditCaption: 'Seleccionado: "{name}". Cambia el nombre o los colores de arriba y guarda.',
      presetSave: 'Guardar',
      presetUpdate: 'Guardar cambios',
      presetDelete: 'Eliminar',
      presetLimit: 'Límite de {n} ajustes alcanzado. Elimina uno para guardar otro.',
      nameTaken: 'Ya existe un ajuste con ese nombre.',
      colorsTaken: 'Estos colores ya están guardados como "{name}".',
      albumSave: 'Guardar los colores del álbum como ajuste',
      albumSaved: 'Guardado como "{name}".',
      albumFallback: 'Álbum',
      albumUnavailable: 'No se pudieron leer los colores del álbum. Reproduce una canción con letra e inténtalo de nuevo.',
      pick: 'Elegir color',
      hex: 'hex',
      note: 'Los cambios se aplican al instante y se guardan en este dispositivo.',
      reset: 'Restaurar valores',
      resetConfirm: 'Haz clic otra vez para confirmar: vuelven los tres ajustes originales y se eliminan los tuyos',
      resetConfirmShort: '¿Confirmar?',
      uninstall: 'Desinstalar',
      uninstallTitle: 'Desinstalar Lyrics Color',
      uninstallText: 'Esto borra tus colores y ajustes guardados. La eliminación de la extensión se termina fuera de Spotify; el siguiente paso explica cómo.',
      uninstallConfirm: 'Borrar colores guardados',
      uninstallDone: 'Colores guardados borrados. Para terminar:',
      uninstallStep1: '1. Cierra Spotify.',
      uninstallStep2Windows: '2. Abre el menú Inicio y elige "Uninstall Lyrics Color".',
      uninstallStep2Other: '2. Ejecuta el archivo lyrics-color-uninstall.sh. Está en la carpeta de configuración de Spicetify, junto a config-xpui.ini.',
      cancel: 'Cancelar',
      close: 'OK',
    },
    zh: {
      title: '歌词颜色',
      toggle: '自定义颜色',
      toggleOn: '已开启：歌词使用下方的颜色。',
      toggleOff: '已关闭：歌词使用专辑封面的颜色。开启后才能编辑。',
      background: '背景',
      active: '当前行',
      inactive: '其他行',
      presets: '预设',
      presetDarkModern: '灰色',
      presetBlack: '黑色',
      presetWhite: '白色',
      presetName: '预设名称',
      presetNew: '+ 新建',
      presetNewCaption: '用上方选择的颜色新建预设',
      presetEditCaption: '已选择：“{name}”。修改名称或上方的颜色，然后保存。',
      presetSave: '保存',
      presetUpdate: '保存更改',
      presetDelete: '删除',
      presetLimit: '已达到 {n} 个预设的上限。删除一个后才能再保存。',
      nameTaken: '已有同名的预设。',
      colorsTaken: '这些颜色已保存为“{name}”。',
      albumSave: '将专辑颜色保存为预设',
      albumSaved: '已保存为“{name}”。',
      albumFallback: '专辑',
      albumUnavailable: '无法读取专辑颜色。请播放一首有歌词的歌曲后重试。',
      pick: '选择颜色',
      hex: 'hex',
      note: '更改会立即生效，并保存在此设备上。',
      reset: '恢复默认',
      resetConfirm: '再次点击以确认：将恢复三个原始预设，并删除你的预设',
      resetConfirmShort: '确认？',
      uninstall: '卸载',
      uninstallTitle: '卸载 Lyrics Color',
      uninstallText: '这会清除你保存的颜色和预设。扩展本身需要在 Spotify 之外完成移除，下一步会说明方法。',
      uninstallConfirm: '清除已保存的颜色',
      uninstallDone: '已清除保存的颜色。接下来：',
      uninstallStep1: '1. 关闭 Spotify。',
      uninstallStep2Windows: '2. 打开“开始”菜单，选择“Uninstall Lyrics Color”。',
      uninstallStep2Other: '2. 运行文件 lyrics-color-uninstall.sh。它位于 Spicetify 的配置文件夹中，与 config-xpui.ini 在一起。',
      cancel: '取消',
      close: '确定',
    },
  };

  function currentLanguage() {
    let locale = '';
    try {
      locale = (S.Locale && S.Locale.getLocale && S.Locale.getLocale()) || '';
    } catch (err) {
      // Fall through to the browser language.
    }
    locale = String(locale || navigator.language || 'en').toLowerCase();
    return locale.split(/[-_]/)[0];
  }

  // Looked up on every use, so the panel is right even if Spotify's language
  // information was not ready when the extension loaded.
  function t(key) {
    const table = TEXTS[currentLanguage()] || TEXTS.en;
    return table[key] || TEXTS.en[key];
  }

  // The three colors the lyrics view really uses. Spotify still defines a separate
  // color for lines already sung, but current versions no longer read it: sung lines
  // are drawn with the "other lines" color, dimmed. Offering a control for it would
  // be a control that does nothing.
  const FIELDS = ['background', 'active', 'inactive'];

  // The presets a fresh install starts with. They are ordinary presets: each one can
  // be renamed, recolored or deleted. Until one is renamed it keeps its "label", so
  // its name follows the language Spotify is set to.
  const STARTING_PRESETS = [
    { label: 'presetDarkModern', colors: { background: '#1e1e1e', active: '#ffffff', inactive: '#858585' } },
    { label: 'presetBlack', colors: { background: '#000000', active: '#ffffff', inactive: '#6e6e6e' } },
    { label: 'presetWhite', colors: { background: '#ffffff', active: '#000000', inactive: '#9a9a9a' } },
  ];

  function startingPresets() {
    return STARTING_PRESETS.map((preset) => ({ label: preset.label, colors: Object.assign({}, preset.colors) }));
  }

  // A fresh install starts on the first preset: dark grey background, white text.
  // "selected" is the position of the preset the panel is on; there is always one.
  const DEFAULTS = Object.assign({ enabled: true, selected: 0 }, STARTING_PRESETS[0].colors);
  const HEX = /^#[0-9a-f]{6}$/i;

  // Five presets in all, the starting ones included. Kept small on purpose.
  const MAX_PRESETS = 5;
  const MAX_PRESET_NAME = 50;

  function presetName(preset) {
    return preset.label ? t(preset.label) : preset.name;
  }

  // Accepts only well-formed presets: valid hex colors and either the label of a
  // starting preset or a short text name.
  function cleanPresets(list) {
    const clean = [];
    if (!Array.isArray(list)) return clean;
    for (const item of list) {
      if (clean.length >= MAX_PRESETS) break;
      if (!item || !item.colors) continue;
      if (!FIELDS.every((key) => typeof item.colors[key] === 'string' && HEX.test(item.colors[key]))) continue;
      const colors = {};
      for (const key of FIELDS) colors[key] = item.colors[key].toLowerCase();
      if (typeof item.label === 'string' && STARTING_PRESETS.some((preset) => preset.label === item.label)) {
        clean.push({ label: item.label, colors });
        continue;
      }
      if (typeof item.name !== 'string') continue;
      const name = item.name.trim().slice(0, MAX_PRESET_NAME);
      if (name) clean.push({ name, colors });
    }
    return clean;
  }

  function load() {
    const settings = Object.assign({ presets: startingPresets() }, DEFAULTS);
    try {
      const saved = JSON.parse(S.LocalStorage.get(STORAGE_KEY) || '{}');
      if (typeof saved.enabled === 'boolean') settings.enabled = saved.enabled;
      for (const key of FIELDS) {
        if (typeof saved[key] === 'string' && HEX.test(saved[key])) settings[key] = saved[key];
      }
      if (Array.isArray(saved.presets)) {
        const clean = cleanPresets(saved.presets);
        if (clean.length) settings.presets = clean;
      } else if (Array.isArray(saved.custom)) {
        // Earlier builds kept the user's presets in a separate list.
        settings.presets = cleanPresets(startingPresets().concat(saved.custom));
      }
      if (Number.isInteger(saved.selected) && saved.selected >= 0 && saved.selected < settings.presets.length) {
        settings.selected = saved.selected;
      } else {
        const match = settings.presets.findIndex((preset) => FIELDS.every((key) => preset.colors[key] === settings[key]));
        settings.selected = match < 0 ? 0 : match;
      }
    } catch (err) {
      // Corrupt value: fall back to defaults.
    }
    return settings;
  }

  function save(settings) {
    S.LocalStorage.set(STORAGE_KEY, JSON.stringify(settings));
  }

  // Spotify writes the album palette as inline custom properties on the lyrics
  // container. A stylesheet rule with !important wins over those.
  //
  // The selector is deliberately more specific than a bare "*": a theme or snippet
  // that sets the same variables with "* { ... !important }" is loaded later in the
  // page and would otherwise win, leaving the panel with no visible effect.
  //
  // The button in the bottom bar, once it is there. While the custom colors are on, it is
  // shown the way Spotify shows its own buttons that are on: green, with a dot under it.
  let barButton = null;
  function markButton(on) {
    try {
      if (barButton) barButton.active = !!on;
    } catch (err) {
      console.warn('[Lyrics Color] could not mark the bottom bar button', err);
    }
  }

  // "passed" and "messaging" follow the "other lines" color, for Spotify versions
  // that still read them.
  function render(settings) {
    markButton(settings.enabled);
    let style = document.getElementById(STYLE_ID);
    if (!style) {
      style = document.createElement('style');
      style.id = STYLE_ID;
      document.head.appendChild(style);
    }
    style.textContent = settings.enabled
      ? `:root:root, :root:root * {
  --lyrics-color-background: ${settings.background} !important;
  --lyrics-color-active: ${settings.active} !important;
  --lyrics-color-inactive: ${settings.inactive} !important;
  --lyrics-color-passed: ${settings.inactive} !important;
  --lyrics-color-messaging: ${settings.inactive} !important;
}`
      : '';
  }

  const settings = load();
  render(settings);

  // Color math for the panel's own color picker. h is 0-360, s and v are 0-1.
  function hexToHsv(hex) {
    const r = parseInt(hex.slice(1, 3), 16) / 255;
    const g = parseInt(hex.slice(3, 5), 16) / 255;
    const b = parseInt(hex.slice(5, 7), 16) / 255;
    const max = Math.max(r, g, b);
    const delta = max - Math.min(r, g, b);
    let h = 0;
    if (delta !== 0) {
      if (max === r) h = ((g - b) / delta) % 6;
      else if (max === g) h = (b - r) / delta + 2;
      else h = (r - g) / delta + 4;
      h *= 60;
      if (h < 0) h += 360;
    }
    return { h, s: max === 0 ? 0 : delta / max, v: max };
  }

  function hsvToHex(h, s, v) {
    const channel = (n) => {
      const k = (n + h / 60) % 6;
      const value = v - v * s * Math.max(0, Math.min(k, 4 - k, 1));
      return Math.round(value * 255).toString(16).padStart(2, '0');
    };
    return `#${channel(5)}${channel(3)}${channel(1)}`;
  }

  // Used only to word the last uninstall step for the system in use.
  function onWindows() {
    return /win/i.test(String(navigator.platform || navigator.userAgent || ''));
  }

  // Reads a CSS color written as hex or as rgb()/rgba(). Returns null for anything else.
  function parseColor(value) {
    const text = String(value || '').trim().toLowerCase();
    let match = text.match(/^#([0-9a-f]+)$/);
    if (match && [3, 4, 6, 8].includes(match[1].length)) {
      let digits = match[1];
      if (digits.length < 6) digits = digits.split('').map((c) => c + c).join('');
      const part = (i) => parseInt(digits.slice(i, i + 2), 16);
      return { r: part(0), g: part(2), b: part(4), a: digits.length === 8 ? part(6) / 255 : 1 };
    }
    match = text.match(/^rgba?\(\s*([\d.]+)[\s,]+([\d.]+)[\s,]+([\d.]+)(?:[\s,/]+([\d.]+)(%?))?\s*\)$/);
    if (!match) return null;
    let alpha = match[4] === undefined ? 1 : Number(match[4]);
    if (match[5]) alpha /= 100;
    return { r: Number(match[1]), g: Number(match[2]), b: Number(match[3]), a: Math.max(0, Math.min(1, alpha)) };
  }

  // Hex of a color as it looks on top of a background: a see-through text color is
  // mixed with what is behind it, since the panel stores plain hex colors.
  function flatten(color, behind) {
    const mix = (top, bottom) => {
      const value = Math.round(top * color.a + bottom * (1 - color.a));
      return Math.max(0, Math.min(255, value)).toString(16).padStart(2, '0');
    };
    return `#${mix(color.r, behind.r)}${mix(color.g, behind.g)}${mix(color.b, behind.b)}`;
  }

  // The colors Spotify picked from the album cover for the song that is playing. It
  // writes them on the lyrics container, and they stay there even while this extension
  // overrides them. Returns null when no lyrics container is on the page.
  function readAlbumColors() {
    const nodes = document.querySelectorAll('[style*="--lyrics-color-background"]');
    for (const node of Array.from(nodes || [])) {
      const read = (name) => parseColor(node.style.getPropertyValue(`--lyrics-color-${name}`));
      const background = read('background');
      const active = read('active');
      const inactive = read('inactive');
      if (!background || !active || !inactive) continue;
      const solid = { r: background.r, g: background.g, b: background.b, a: 1 };
      return {
        background: flatten(solid, solid),
        active: flatten(active, solid),
        inactive: flatten(inactive, solid),
      };
    }
    return null;
  }

  // Name of the album of the song that is playing, cut to the preset name limit.
  function albumName() {
    let name = '';
    try {
      const item = (S.Player && S.Player.data && S.Player.data.item) || {};
      name = (item.album && item.album.name) || (item.metadata && item.metadata.album_title) || '';
    } catch (err) {
      // Fall through to the generic name.
    }
    return String(name || t('albumFallback')).trim().slice(0, MAX_PRESET_NAME).trim();
  }

  // Calls onMove with the pointer position inside the node, as two 0-1 fractions,
  // while the pointer is pressed and dragged over it.
  function trackPointer(node, onMove) {
    let dragging = false;
    const report = (event) => {
      const box = node.getBoundingClientRect();
      const clamp = (value) => Math.max(0, Math.min(1, value));
      onMove(clamp((event.clientX - box.left) / box.width), clamp((event.clientY - box.top) / box.height));
    };
    node.addEventListener('pointerdown', (event) => {
      dragging = true;
      if (node.setPointerCapture && event.pointerId !== undefined) node.setPointerCapture(event.pointerId);
      report(event);
    });
    node.addEventListener('pointermove', (event) => { if (dragging) report(event); });
    node.addEventListener('pointerup', () => { dragging = false; });
    node.addEventListener('pointercancel', () => { dragging = false; });
  }

  function update(changes) {
    Object.assign(settings, changes);
    save(settings);
    render(settings);
  }

  function el(tag, css, text) {
    const node = document.createElement(tag);
    if (css) node.style.cssText = css;
    if (text) node.textContent = text;
    return node;
  }

  function buildPanel() {
    // Rule of the layout: the panel keeps its size. Only the list of presets may grow
    // or shrink it, and that includes the form that opens under the list. Everything
    // else that comes and goes (the color picker, notices, the uninstall steps) floats
    // over the panel instead of pushing it.
    const floatCss = 'position:absolute;left:0;right:0;bottom:0;z-index:4;background:#282828;border:1px solid #7a7a7a55;border-radius:8px;padding:12px;box-shadow:0 8px 24px #000000aa';
    const root = el('div', 'position:relative;min-width:340px');
    // Everything that is not floating lives in "content", so that it can be dimmed and
    // locked as one piece while the uninstall box is open.
    const content = el('div', 'display:flex;flex-direction:column;gap:16px;transition:opacity .15s');
    content.setAttribute('data-box', 'content');
    const inputs = {};
    const presetButtons = [];

    // On/off switch at the top. Off removes the override, so Spotify colors the
    // lyrics from the album cover again. The chosen colors are kept either way.
    const toggleRow = el('div', 'display:flex;align-items:center;justify-content:space-between;gap:16px');
    const toggleText = el('div', 'display:flex;flex-direction:column;gap:2px');
    const toggleState = el('span', 'font-size:12px;opacity:0.7;white-space:nowrap');
    toggleText.append(el('span', 'font-weight:700', t('toggle')), toggleState);
    const toggle = el('button', 'position:relative;flex:none;width:42px;height:24px;border-radius:12px;border:none;padding:0;cursor:pointer;transition:background .15s');
    toggle.type = 'button';
    toggle.setAttribute('role', 'switch');
    toggle.setAttribute('aria-label', t('toggle'));
    const knob = el('span', 'position:absolute;top:3px;width:18px;height:18px;border-radius:50%;background:#ffffff;transition:left .15s');
    toggle.append(knob);
    toggle.addEventListener('click', () => { update({ enabled: !settings.enabled }); refresh(); });
    toggleRow.append(toggleText, toggle);

    // Preview of the chosen colors, laid out like the lyrics view: a sung line
    // (Spotify dims those), the current line, then an upcoming line.
    const preview = el('div', 'border-radius:8px;padding:16px;font-weight:700;font-size:18px;line-height:1.6;border:1px solid #7a7a7a55');
    const previewSung = el('div', 'opacity:0.5', t('inactive'));
    const previewActive = el('div', '', t('active'));
    const previewNext = el('div', '', t('inactive'));
    preview.append(previewSung, previewActive, previewNext);

    const buttonCss = 'padding:6px 12px;border-radius:500px;border:1px solid #7a7a7a;cursor:pointer;max-width:100%;overflow:hidden;text-overflow:ellipsis;white-space:nowrap';
    function paint(button, selected) {
      button.style.background = selected ? '#ffffff' : 'transparent';
      button.style.color = selected ? '#000000' : 'inherit';
      button.setAttribute('aria-pressed', selected ? 'true' : 'false');
    }

    function refresh() {
      toggle.setAttribute('aria-checked', settings.enabled ? 'true' : 'false');
      toggle.style.background = settings.enabled ? '#1db954' : '#7a7a7a';
      knob.style.left = settings.enabled ? '21px' : '3px';
      toggleState.textContent = settings.enabled ? t('toggleOn') : t('toggleOff');

      // While the switch is off the picker closes and nothing below can be used.
      if (!settings.enabled) openField = null;

      preview.style.background = settings.background;
      previewSung.style.color = settings.inactive;
      previewActive.style.color = settings.active;
      previewNext.style.color = settings.inactive;
      for (const key of FIELDS) {
        inputs[key].swatch.style.background = settings[key];
        inputs[key].hex.value = settings[key];
      }
      syncPicker();

      // The form under the list always shows the selected preset, or a new one.
      const full = settings.presets.length >= MAX_PRESETS;
      caption.textContent = mode === 'new'
        ? t('presetNewCaption')
        : t('presetEditCaption').replace('{name}', presetName(settings.presets[settings.selected]));
      saveButton.textContent = mode === 'new' ? t('presetSave') : t('presetUpdate');
      updateSave();
      presetCount.textContent = `${settings.presets.length}/${MAX_PRESETS}`;
      newButton.title = full ? limitText : '';
      albumButton.title = full ? limitText : '';
      newButton.disabled = full;
      newButton.style.opacity = full ? '0.5' : '1';
      const albumOff = full || !settings.enabled;
      albumButton.disabled = albumOff;
      albumButton.style.opacity = albumOff ? '0.4' : '1';
      albumButton.style.cursor = albumOff ? 'default' : 'pointer';
      // One preset is always selected, so the last one left cannot be deleted.
      const canDelete = settings.presets.length > 1;
      deleteButton.style.display = mode === 'new' ? 'none' : 'block';
      deleteButton.disabled = !canDelete;
      deleteButton.style.opacity = canDelete ? '1' : '0.4';
      // Everything below the switch is dimmed and locked while it is off: the colors
      // and presets only mean something when the custom colors are in use, so the
      // switch has to be turned on first. "inert" also keeps the keyboard out.
      body.style.opacity = settings.enabled ? '1' : '0.4';
      body.style.pointerEvents = settings.enabled ? 'auto' : 'none';
      body.inert = !settings.enabled;
      presetButtons.forEach(({ button }, index) => paint(button, mode !== 'new' && index === settings.selected));
    }

    // Choosing any color or preset also switches the custom colors on.
    //
    // The color picker is drawn here instead of using the browser's own. The native
    // one cannot be styled or trimmed: it comes with an eyedropper and a format
    // button that do not fit this panel. This one is a color square, a hue bar and
    // the hex field of the row. It floats over the panel, just under the color that
    // was clicked, so opening it does not push the rest of the panel down.
    const grid = el('div', 'display:grid;grid-template-columns:1fr auto auto;gap:8px 12px;align-items:center');
    let openField = null;

    const picker = el('div', 'position:absolute;right:0;z-index:5;width:240px;display:none;flex-direction:column;gap:10px;padding:10px;border-radius:8px;background:#282828;border:1px solid #7a7a7a55;box-shadow:0 8px 24px #000000aa');
    const square = el('div', 'position:relative;height:130px;border-radius:6px;cursor:crosshair;touch-action:none;border:1px solid #7a7a7a55');
    const squareThumb = el('span', 'position:absolute;width:12px;height:12px;margin:-6px 0 0 -6px;border-radius:50%;border:2px solid #ffffff;box-shadow:0 0 0 1px #00000080;pointer-events:none');
    square.append(squareThumb);
    const hueBar = el('div', 'position:relative;height:14px;border-radius:7px;cursor:pointer;touch-action:none;background:linear-gradient(to right,#ff0000,#ffff00,#00ff00,#00ffff,#0000ff,#ff00ff,#ff0000)');
    const hueThumb = el('span', 'position:absolute;top:50%;width:14px;height:14px;margin:-7px 0 0 -7px;border-radius:50%;background:#ffffff;box-shadow:0 0 0 1px #00000080;pointer-events:none');
    hueBar.append(hueThumb);
    picker.append(square, hueBar);

    // Kept apart from the hex value, because grey colors have no hue of their own:
    // dragging to black or white must not make the hue bar jump back to red.
    const hsv = { h: 0, s: 0, v: 0 };

    function drawPicker() {
      square.style.background = `linear-gradient(to top, #000000, transparent), linear-gradient(to right, #ffffff, transparent), hsl(${Math.round(hsv.h)}, 100%, 50%)`;
      squareThumb.style.left = `${hsv.s * 100}%`;
      squareThumb.style.top = `${(1 - hsv.v) * 100}%`;
      hueThumb.style.left = `${(hsv.h / 360) * 100}%`;
    }

    function syncPicker() {
      for (const key of FIELDS) inputs[key].swatch.setAttribute('aria-expanded', openField === key ? 'true' : 'false');
      picker.style.display = openField ? 'flex' : 'none';
      if (!openField) return;
      // Re-read the color only when it changed from outside (preset, hex field).
      if (hsvToHex(hsv.h, hsv.s, hsv.v) !== settings[openField]) Object.assign(hsv, hexToHsv(settings[openField]));
      drawPicker();
    }

    function pickFromPicker() {
      update({ enabled: true, [openField]: hsvToHex(hsv.h, hsv.s, hsv.v) });
      refresh();
    }
    trackPointer(square, (x, y) => { hsv.s = x; hsv.v = 1 - y; pickFromPicker(); });
    trackPointer(hueBar, (x) => { hsv.h = Math.min(359.9, x * 360); pickFromPicker(); });

    for (const key of FIELDS) {
      const label = t(key);
      const swatch = el('button', 'width:44px;height:28px;padding:0;border-radius:4px;border:1px solid #7a7a7a;cursor:pointer');
      swatch.type = 'button';
      swatch.setAttribute('aria-label', `${t('pick')}: ${label}`);
      swatch.setAttribute('data-field', key);
      swatch.addEventListener('click', () => {
        openField = openField === key ? null : key;
        // Place the picker right under the color that was clicked.
        if (openField) picker.style.top = `${swatch.getBoundingClientRect().bottom - root.getBoundingClientRect().top + 6}px`;
        syncPicker();
      });

      const hex = el('input', 'width:90px;padding:4px 8px;border-radius:4px;border:1px solid #7a7a7a;background:transparent;color:inherit;font-family:monospace');
      hex.type = 'text';
      hex.maxLength = 7;
      hex.setAttribute('aria-label', `${label} (${t('hex')})`);
      hex.addEventListener('change', () => {
        const value = hex.value.trim().toLowerCase();
        if (HEX.test(value)) update({ enabled: true, [key]: value });
        refresh(); // an invalid value snaps back to the last valid one
      });

      inputs[key] = { swatch, hex };
      grid.append(el('span', '', label), swatch, hex);
    }
    // A click anywhere else in the panel closes the picker.
    root.addEventListener('pointerdown', (event) => {
      if (!openField || !event || !event.target) return;
      const inside = (node) => typeof node.contains === 'function' && node.contains(event.target);
      if (inside(picker) || FIELDS.some((key) => inside(inputs[key].swatch))) return;
      openField = null;
      syncPicker();
    });

    // Presets. Up to five, and the three a fresh install starts with are ordinary
    // presets: any of them can be renamed, recolored or deleted. "+ New" sits next to
    // the title.
    //
    // One preset is always selected. The form under the list is always there and
    // always about it: its name, "Save changes" (which writes the name and the colors
    // now in the panel back to it) and "Delete". Clicking another preset applies and
    // selects that one. "+ New" turns the same form into "name a new preset"; clicking
    // any preset leaves that.
    //
    // "mode" is 'edit' (the form is about the selected preset) or 'new'.
    const presets = el('div', 'display:flex;flex-wrap:wrap;gap:8px');
    let mode = 'edit';

    function showMessage(text) {
      message.textContent = text || '';
      message.style.display = text ? 'block' : 'none';
    }

    function setName(value) {
      nameInput.value = value;
      counter.textContent = `${value.length}/${MAX_PRESET_NAME}`;
    }

    // Points the form at the selected preset.
    function showSelected() {
      mode = 'edit';
      setName(presetName(settings.presets[settings.selected]));
      showMessage('');
    }

    function renderPresets() {
      presets.replaceChildren();
      presetButtons.length = 0;
      settings.presets.forEach((preset, index) => {
        const button = el('button', buttonCss, presetName(preset));
        button.type = 'button';
        button.addEventListener('click', () => {
          update(Object.assign({ enabled: true, selected: index }, preset.colors));
          showSelected();
          refresh();
        });
        presetButtons.push({ button });
        presets.append(button);
      });
    }

    const newButton = el('button', 'flex:none;padding:3px 10px;border-radius:500px;border:1px dashed #7a7a7a;background:transparent;color:inherit;cursor:pointer;font-size:12px', t('presetNew'));
    newButton.type = 'button';
    newButton.setAttribute('data-action', 'new');
    newButton.addEventListener('click', () => {
      if (settings.presets.length >= MAX_PRESETS) return;
      mode = 'new';
      setName('');
      showMessage('');
      refresh();
    });

    // A preset may not repeat the name or the colors of another one: two chips that do
    // the same thing, or that cannot be told apart, are only noise. Returns the message
    // to show, or '' when there is no clash. "skip" is the position of the preset being
    // saved over, which may of course keep its own name and colors.
    function findClash(name, colors, skip) {
      const others = settings.presets.filter((_, index) => index !== skip);
      if (others.some((preset) => presetName(preset).toLowerCase() === name.toLowerCase())) return t('nameTaken');
      const same = others.find((preset) => FIELDS.every((key) => preset.colors[key] === colors[key]));
      return same ? t('colorsTaken').replace('{name}', presetName(same)) : '';
    }

    // The form: a line saying what it is about, then name and counter, then the buttons.
    const form = el('div', 'display:flex;flex-direction:column;gap:8px;padding:12px;border-radius:8px;border:1px solid #7a7a7a55');
    const caption = el('div', 'font-size:12px;opacity:0.8');
    const saveRow = el('div', 'display:flex;gap:8px;align-items:center');
    const nameInput = el('input', 'flex:1;min-width:0;padding:6px 10px;border-radius:4px;border:1px solid #7a7a7a;background:transparent;color:inherit');
    nameInput.type = 'text';
    nameInput.maxLength = MAX_PRESET_NAME;
    nameInput.setAttribute('maxlength', String(MAX_PRESET_NAME));
    nameInput.placeholder = t('presetName');
    nameInput.setAttribute('aria-label', t('presetName'));
    // Shows how much of the name limit is used, e.g. "7/50".
    const counter = el('span', 'flex:none;font-size:11px;opacity:0.6;font-family:monospace', `0/${MAX_PRESET_NAME}`);
    const saveButton = el('button', buttonCss + ';flex:none;background:#ffffff;color:#000000;border-color:#ffffff;font-weight:700', t('presetSave'));
    saveButton.type = 'button';
    saveButton.setAttribute('data-action', 'save');

    // The save button only shows when there is something to save: a name typed for a
    // new preset, or a name or color that differs from the selected preset. It is
    // hidden, not removed, so the form keeps its size.
    function updateSave() {
      const name = nameInput.value.trim();
      const selected = settings.presets[settings.selected];
      const changed = mode === 'new'
        ? name !== ''
        : name !== '' && (name !== presetName(selected) || FIELDS.some((key) => settings[key] !== selected.colors[key]));
      saveButton.style.visibility = changed ? 'visible' : 'hidden';
    }

    // Saves the colors now in the panel: as a new preset, or over the selected one.
    function savePreset() {
      const name = nameInput.value.trim().slice(0, MAX_PRESET_NAME);
      if (!name) return;
      const creating = mode === 'new';
      if (creating && settings.presets.length >= MAX_PRESETS) return;
      const colors = {};
      for (const key of FIELDS) colors[key] = settings[key];
      const position = creating ? settings.presets.length : settings.selected;
      const clash = findClash(name, colors, creating ? null : position);
      if (clash) { showMessage(clash); return; }
      const list = settings.presets.slice();
      // A starting preset that keeps its name also keeps following Spotify's language.
      const old = list[position];
      list[position] = old && old.label && t(old.label) === name ? { label: old.label, colors } : { name, colors };
      update({ presets: list, selected: position });
      showSelected();
      renderPresets();
      refresh();
    }
    saveButton.addEventListener('click', savePreset);
    nameInput.addEventListener('input', () => {
      // Enforced here as well, in case the field's own limit is bypassed (paste).
      setName(nameInput.value.slice(0, MAX_PRESET_NAME));
      showMessage('');
      updateSave();
    });
    nameInput.addEventListener('keydown', (event) => { if (event && event.key === 'Enter') savePreset(); });

    // Deletes the selected preset, then selects and applies its neighbour.
    const deleteButton = el('button', buttonCss + ';flex:none;background:transparent;color:#ff6b6b;border-color:#ff6b6b', t('presetDelete'));
    deleteButton.type = 'button';
    deleteButton.setAttribute('data-action', 'delete');
    deleteButton.addEventListener('click', (event) => {
      if (event && event.stopPropagation) event.stopPropagation();
      if (mode === 'new' || settings.presets.length <= 1) return;
      const list = settings.presets.filter((_, index) => index !== settings.selected);
      const next = Math.min(settings.selected, list.length - 1);
      update(Object.assign({ presets: list, selected: next }, list[next].colors));
      showSelected();
      renderPresets();
      refresh();
    });
    const actions = el('div', 'display:flex;gap:8px;align-items:center');
    actions.append(deleteButton, el('span', 'flex:1'), saveButton);
    saveRow.append(nameInput, counter);
    const message = el('div', 'display:none;font-size:12px;color:#ffa42b');
    message.setAttribute('role', 'status');
    form.append(caption, saveRow, message, actions);

    // Saves the colors Spotify took from the album cover of the song that is playing,
    // as a preset named after the album. It only saves; the colors in use do not
    // change. It sits at the top, next to the switch, because it is about the album
    // colors and works whether the custom colors are on or off.
    const albumButton = el('button', buttonCss + ';align-self:flex-start;background:transparent;color:inherit', t('albumSave'));
    albumButton.type = 'button';
    albumButton.setAttribute('data-action', 'album');
    // Its notices float at the bottom of the panel and leave after a few seconds.
    const albumMessage = el('div', floatCss + ';display:none;font-size:12px');
    let noticeTimer = null;
    function flash(text) {
      albumMessage.textContent = text;
      albumMessage.style.display = 'block';
      clearTimeout(noticeTimer);
      noticeTimer = setTimeout(() => { albumMessage.style.display = 'none'; }, 4000);
    }
    albumMessage.setAttribute('role', 'status');
    albumMessage.setAttribute('data-for', 'album');
    albumButton.addEventListener('click', () => {
      if (settings.presets.length >= MAX_PRESETS) return;
      const colors = readAlbumColors();
      if (!colors) { flash(t('albumUnavailable')); return; }
      const name = albumName();
      const clash = findClash(name, colors, null);
      if (clash) { flash(clash); return; }
      update({ presets: settings.presets.concat([{ name, colors }]) });
      renderPresets();
      refresh();
      flash(t('albumSaved').replace('{name}', name));
    });

    // How many presets exist, e.g. "3/5", at the end of the section title. At
    // the limit, "+ New" and the album button are switched off and say why on hover.
    const limitText = t('presetLimit').replace('{n}', String(MAX_PRESETS));
    const presetCount = el('span', 'font-size:11px;opacity:0.6;font-family:monospace');
    const presetsTitle = el('div', 'display:flex;align-items:center;gap:10px');
    presetsTitle.append(el('span', 'font-weight:700', t('presets')), newButton, el('span', 'flex:1'), presetCount);
    renderPresets();
    showSelected();

    // Thin line between the parts of the panel.
    const divider = () => el('div', 'flex:none;height:1px;background:#7a7a7a40');

    const body = el('div', 'display:flex;flex-direction:column;gap:16px;transition:opacity .15s');
    body.append(preview, grid, divider(), presetsTitle, presets, form);

    const note = el('div', 'font-size:12px;opacity:0.7', t('note'));
    const version = el('div', 'flex:none;font-size:11px;opacity:0.5;white-space:nowrap', `v${VERSION}`);

    // Erases everything the extension saved and returns the panel to its first-install
    // state. Used by "Restore defaults" and by "Uninstall".
    function wipe() {
      Object.assign(settings, DEFAULTS, { presets: startingPresets() });
      if (typeof S.LocalStorage.remove === 'function') S.LocalStorage.remove(STORAGE_KEY);
      else save(settings);
      render(settings);
      openField = null;
      showSelected();
      renderPresets();
      refresh();
    }

    // Back to a fresh install: default colors, switch on, the three starting presets, and
    // nothing left in Spotify's storage. It asks for a second click, because it deletes
    // the saved presets. This is also the only way to remove the saved settings: they
    // live inside Spotify, where the uninstaller cannot reach.
    const footer = el('div', 'display:flex;align-items:center;justify-content:space-between;gap:12px');
    const reset = el('button', 'padding:0;border:none;background:transparent;color:inherit;font-size:12px;text-decoration:underline;cursor:pointer;opacity:0.7;white-space:nowrap', t('reset'));
    reset.type = 'button';
    reset.setAttribute('data-action', 'reset');
    let resetArmed = false;
    reset.addEventListener('click', () => {
      if (!resetArmed) {
        // Short label, so the footer keeps its size; the full warning is the tooltip.
        resetArmed = true;
        reset.textContent = t('resetConfirmShort');
        reset.title = t('resetConfirm');
        reset.style.color = '#ffa42b';
        return;
      }
      resetArmed = false;
      reset.textContent = t('reset');
      reset.title = '';
      reset.style.color = 'inherit';
      wipe();
    });
    // "Uninstall" opens a small box in the middle of the panel, with the rest of the
    // panel faded and locked behind it. Spotify gives an extension no way to delete its own file
    // or to run a program, so the box does the one part that only code inside Spotify
    // can do, erasing the saved colors, and then says how to finish: on Windows, the
    // "Uninstall Lyrics Color" entry the installer put in the Start menu.
    //
    // It deliberately does not copy a command to the clipboard or ask anyone to paste
    // something into a terminal. That is how a common kind of malware works, and
    // antivirus programs rightly flag software that does it.
    const uninstall = el('button', 'padding:0;border:none;background:transparent;color:inherit;font-size:12px;text-decoration:underline;cursor:pointer;opacity:0.7;white-space:nowrap', t('uninstall'));
    uninstall.type = 'button';
    uninstall.setAttribute('data-action', 'uninstall');
    uninstall.setAttribute('aria-expanded', 'false');

    const uninstallBox = el('div', floatCss + ';bottom:auto;left:50%;right:auto;top:50%;transform:translate(-50%,-50%);width:calc(100% - 32px);max-width:400px;box-sizing:border-box;padding:20px;flex-direction:column;gap:12px;font-size:13px;line-height:1.5');
    uninstallBox.setAttribute('data-box', 'uninstall');
    uninstallBox.setAttribute('role', 'dialog');
    uninstallBox.setAttribute('aria-label', t('uninstallTitle'));

    const boxButton = (label, action, primary) => {
      const button = el('button', buttonCss + (primary ? ';background:#ffffff;color:#000000;border-color:#ffffff;font-weight:700' : ';background:transparent;color:inherit'), label);
      button.type = 'button';
      button.setAttribute('data-action', action);
      return button;
    };
    const buttonRow = (...buttons) => {
      const row = el('div', 'display:flex;gap:8px;justify-content:flex-end;flex-wrap:wrap');
      row.append(...buttons);
      return row;
    };

    const askPage = el('div', 'flex-direction:column;gap:12px');
    const cancelUninstall = boxButton(t('cancel'), 'uninstall-cancel', false);
    const confirmUninstall = boxButton(t('uninstallConfirm'), 'uninstall-confirm', true);
    askPage.append(el('div', '', t('uninstallText')), buttonRow(cancelUninstall, confirmUninstall));

    const donePage = el('div', 'flex-direction:column;gap:12px');
    const doneText = el('div', '');
    const closeUninstall = boxButton(t('close'), 'uninstall-close', true);
    donePage.append(
      doneText,
      el('div', '', t('uninstallStep1')),
      el('div', '', onWindows() ? t('uninstallStep2Windows') : t('uninstallStep2Other')),
      buttonRow(closeUninstall),
    );
    uninstallBox.append(el('div', 'font-weight:700;font-size:15px', t('uninstallTitle')), askPage, donePage);

    function showUninstall(page) {
      const open = page !== null;
      // The panel behind the box fades evenly and cannot be used. Fading the content
      // itself, instead of laying a dark sheet over it, leaves no visible edge.
      content.style.opacity = open ? '0.25' : '1';
      content.style.pointerEvents = open ? 'none' : 'auto';
      content.inert = open;
      uninstallBox.style.display = open ? 'flex' : 'none';
      askPage.style.display = page === 'ask' ? 'flex' : 'none';
      donePage.style.display = page === 'done' ? 'flex' : 'none';
      uninstall.setAttribute('aria-expanded', open ? 'true' : 'false');
    }
    showUninstall(null);
    uninstall.addEventListener('click', () => showUninstall('ask'));
    // A click on the faded panel, outside the box, closes the box.
    root.addEventListener('click', (event) => {
      if (uninstallBox.style.display === 'none' || !event || !event.target) return;
      if (event.target === uninstall || (typeof uninstallBox.contains === 'function' && uninstallBox.contains(event.target))) return;
      showUninstall(null);
    });
    cancelUninstall.addEventListener('click', () => showUninstall(null));
    closeUninstall.addEventListener('click', () => showUninstall(null));
    confirmUninstall.addEventListener('click', () => {
      wipe();
      doneText.textContent = t('uninstallDone');
      showUninstall('done');
    });

    const links = el('div', 'display:flex;gap:16px;align-items:center;justify-content:flex-end');
    links.append(reset, uninstall);
    footer.append(version, links);

    content.append(toggleRow, albumButton, divider(), body, divider(), note, footer);
    root.append(content, albumMessage, picker, uninstallBox);
    refresh();
    return root;
  }

  // Spotify's own lyrics button, and whether it reports the lyrics as showing.
  function lyricsButton() {
    return document.querySelector('[data-testid="lyrics-button"]');
  }

  function lyricsShowing(button) {
    return button.getAttribute('aria-pressed') === 'true' || button.getAttribute('data-active') === 'true';
  }

  // Spicetify's popup closes itself, but its close routine can fail halfway and leave
  // the popup on screen. This makes sure the close button and a click outside always
  // remove it.
  function guaranteeClose() {
    const modal = S.PopupModal;
    if (!modal || typeof modal.querySelector !== 'function') return;
    const forceClose = () => setTimeout(() => { if (modal.isConnected) modal.remove(); }, 0);
    const closeButton = modal.querySelector('.spicetify-popup-closeBtn');
    const overlay = modal.querySelector('.GenericModal__overlay');
    const dialog = modal.querySelector('.GenericModal');
    if (closeButton) closeButton.addEventListener('click', forceClose);
    if (overlay && dialog) overlay.addEventListener('click', (event) => { if (!dialog.contains(event.target)) forceClose(); });
  }

  function showPanel() {
    S.PopupModal.display({ title: t('title'), content: buildPanel() });
    try { guaranteeClose(); } catch (err) { /* the popup's own closing still applies */ }
  }

  // Opens the panel over the lyrics. When the lyrics are not showing, they are opened
  // first, by pressing Spotify's own lyrics button, and the panel waits for them:
  // opening both at once makes the panel flash, disappear and come back while the
  // page changes underneath it.
  //
  // Navigating to the lyrics address directly opens a different, half-working page,
  // so the button is the only reliable way in. It is left alone when the lyrics are
  // already showing (pressing would close them) and when the song has no lyrics (the
  // button is disabled); the panel then opens at once.
  let opening = false;
  function openPanel() {
    if (opening) return;
    let button = null;
    try { button = lyricsButton(); } catch (err) { /* no button: open the panel alone */ }
    if (!button || button.disabled || lyricsShowing(button)) { showPanel(); return; }

    opening = true;
    const finish = () => { opening = false; showPanel(); };
    try {
      button.click();
    } catch (err) {
      finish();
      return;
    }
    // Checks every 100 ms, for up to 2 seconds, then opens the panel regardless.
    let attempts = 0;
    const wait = () => {
      attempts += 1;
      let showing = false;
      try { const now = lyricsButton(); showing = !!now && lyricsShowing(now); } catch (err) { /* keep waiting */ }
      if (showing) setTimeout(finish, 150); // let the lyrics page finish drawing
      else if (attempts >= 20) finish();
      else setTimeout(wait, 100);
    };
    setTimeout(wait, 100);
  }

  // Entry in the profile menu (top right).
  new S.Menu.Item(t('title'), false, openPanel).register();

  // Button in the bottom bar, to the left of the lyrics button, so it is one click
  // away while the lyrics are open. Older Spicetify versions may lack this API; the
  // menu entry above still works there.
  //
  // The icon is drawn as an outline that fills the 16px box, like Spotify's own
  // bottom bar icons, so it has the same visual weight as its neighbours.
  const DROPLET_ICON =
    '<svg role="img" height="16" width="16" viewBox="0 0 16 16" fill="currentColor" aria-hidden="true" style="display:block">' +
    '<path fill-rule="evenodd" d="M8 .6C5 4.3 2.75 7 2.75 10a5.25 5.25 0 0 0 10.5 0C13.25 7 11 4.3 8 .6z' +
    'M8 2.95C5.85 5.65 4.25 7.75 4.25 10a3.75 3.75 0 0 0 7.5 0C11.75 7.75 10.15 5.65 8 2.95z"/>' +
    '</svg>';
  if (S.Playbar && typeof S.Playbar.Button === 'function') {
    try {
      barButton = new S.Playbar.Button(t('title'), DROPLET_ICON, openPanel, false, false);
      markButton(settings.enabled);
      // Spicetify puts the icon in a plain inline span. Left like that, the icon sits
      // on the text baseline: a little lower than the neighbouring icons, in a taller
      // box that also pushes the tooltip out of line. Centering it fixes both.
      if (barButton && barButton.iconElement && barButton.iconElement.style) {
        barButton.iconElement.style.cssText = 'display:flex;align-items:center;justify-content:center;line-height:0';
      }
    } catch (err) {
      console.warn('[Lyrics Color] could not add the bottom bar button', err);
    }
  }
})();
