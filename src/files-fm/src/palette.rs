//! Wallpaper palette integration for pywal, wallust and matugen.
//!
//! Each of these tools writes a 16-colour palette when the wallpaper changes.
//! We pick the newest palette that parses, map it onto the UI's semantic roles
//! and drop a generated theme overlay into the state directory. `files-config`
//! merges that overlay on top of the user's own theme during startup, so the
//! user's `theme.toml` stays untouched and no wallpaper tool is required.

use std::{
	path::{Path, PathBuf},
	sync::OnceLock,
	time::SystemTime,
};

use files_fs::Xdg;
use serde_json::{Map, Value};

type Rgb = (u8, u8, u8);

/// Detect a palette and write the generated theme overlay. If no palette is
/// available, drop any stale overlay so an uninstalled tool doesn't keep
/// tinting the UI forever.
pub(super) fn apply() {
	let path = Xdg::state_dir().join("palette.toml");

	match detect() {
		Some(palette) => {
			if let Some(parent) = path.parent()
				&& std::fs::create_dir_all(parent).is_err()
			{
				return;
			}

			let tmp = path.with_extension("toml.tmp");
			if std::fs::write(&tmp, render(&palette)).is_ok() {
				let _ = std::fs::rename(&tmp, &path);
			}
		}
		None => {
			let _ = std::fs::remove_file(&path);
		}
	}
}

/// Newest palette file that actually parses.
fn detect() -> Option<[Rgb; 16]> {
	palette_files_by_mtime()
		.into_iter()
		.find_map(|(path, _)| load_file(&path))
}

/// Candidate palette files from the three wallpaper tools.
fn palette_files() -> &'static [PathBuf] {
	static CACHE: OnceLock<Vec<PathBuf>> = OnceLock::new();
	CACHE.get_or_init(|| {
		let mut files = Vec::new();

		for base in xdg_dirs("XDG_CACHE_HOME", ".cache") {
			for tool in ["wal", "wallust", "matugen"] {
				let dir = base.join(tool);
				files.push(dir.join("colors.json"));
				files.push(dir.join("colors"));
			}
		}
		for base in xdg_dirs("XDG_CONFIG_HOME", ".config") {
			files.push(base.join("matugen").join("colors.json"));
			files.push(base.join("wallust").join("colors.json"));
		}
		for base in xdg_dirs("XDG_DATA_HOME", ".local/share") {
			files.push(base.join("matugen").join("colors.json"));
		}

		files.extend(tool_config_outputs());
		dedup(files)
	})
	.as_slice()
}

/// Existing candidates, newest first.
fn palette_files_by_mtime() -> Vec<(PathBuf, SystemTime)> {
	let mut found = Vec::new();
	for path in palette_files() {
		let Ok(meta) = std::fs::metadata(path) else {
			continue;
		};
		if !meta.is_file() {
			continue;
		}
		let Ok(mtime) = meta.modified() else {
			continue;
		};
		found.push((path.clone(), mtime));
	}
	found.sort_by(|a, b| b.1.cmp(&a.1).then_with(|| a.0.cmp(&b.0)));
	found
}

/// Output files declared in matugen/wallust configs.
fn tool_config_outputs() -> Vec<PathBuf> {
	static CACHE: OnceLock<Vec<PathBuf>> = OnceLock::new();
	CACHE
		.get_or_init(|| {
			let mut outputs = Vec::new();
			for base in xdg_dirs("XDG_CONFIG_HOME", ".config") {
				outputs.extend(config_outputs(
					&base.join("matugen").join("config.toml"),
					&["output_path"],
				));
				outputs.extend(config_outputs(
					&base.join("wallust").join("wallust.toml"),
					&["target", "dst"],
				));
			}
			dedup(outputs)
		})
		.clone()
}

/// Pull output paths from the `[templates]` section (and wallust's older
/// `[[entry]]` sections) with a small line scanner rather than a full TOML
/// parser: template output paths are simple quoted strings.
fn config_outputs(path: &Path, keys: &[&str]) -> Vec<PathBuf> {
	let Ok(text) = std::fs::read_to_string(path) else {
		return Vec::new();
	};
	let Some(config_dir) = path.parent() else {
		return Vec::new();
	};

	let mut outputs = Vec::new();
	let mut section = String::new();
	for raw in text.lines() {
		let line = raw.trim();
		if line.is_empty() || line.starts_with('#') {
			continue;
		}
		if line.starts_with('[') {
			let header = line.trim_start_matches('[');
			section = header
				.split(']')
				.next()
				.unwrap_or(header)
				.trim()
				.to_ascii_lowercase();
			continue;
		}

		let in_templates =
			section == "templates" || section.starts_with("templates.") || section == "entry";
		if !in_templates {
			continue;
		}

		for key in keys {
			let Some(value) = find_assignment(line, key) else {
				continue;
			};
			let Some(raw_path) = toml_string(value) else {
				continue;
			};
			if let Some(output) = resolve_output_path(&raw_path, config_dir) {
				outputs.push(output);
			}
		}
	}
	outputs
}

/// Find `key = ...` (or `entry.key = ...`) and return everything after `=`.
fn find_assignment<'a>(line: &'a str, key: &str) -> Option<&'a str> {
	let mut from = 0;
	while let Some(offset) = line[from..].find(key) {
		let index = from + offset;
		let boundary = match line[..index].chars().next_back() {
			None => true,
			Some(ch) => ch.is_whitespace() || matches!(ch, '{' | ',' | '.'),
		};
		if boundary {
			let rest = line[index + key.len()..].trim_start();
			if let Some(value) = rest.strip_prefix('=') {
				return Some(value.trim_start());
			}
		}
		from = index + key.len();
	}
	None
}

/// Extract a quoted TOML string, ignoring an inline comment after it.
fn toml_string(value: &str) -> Option<String> {
	let value = value.trim_start();
	let quote = value.chars().next()?;
	if quote != '"' && quote != '\'' {
		return None;
	}

	let rest = &value[1..];
	let mut escaped = false;
	for (index, ch) in rest.char_indices() {
		if quote == '"' && ch == '\\' && !escaped {
			escaped = true;
			continue;
		}
		if ch == quote && !escaped {
			return Some(rest[..index].to_string());
		}
		escaped = false;
	}
	None
}

/// Expand `~`/`$HOME` and resolve relative output paths against the config's
/// folder. Only JSON files (and extensionless `colors` files) can be palettes.
fn resolve_output_path(raw: &str, config_dir: &Path) -> Option<PathBuf> {
	let raw = raw.trim();
	if raw.is_empty() {
		return None;
	}

	let home = || std::env::var_os("HOME").map(PathBuf::from);
	let path = if raw == "~" {
		home()?
	} else if let Some(rest) = raw.strip_prefix("~/") {
		home()?.join(rest)
	} else if let Some(rest) = raw.strip_prefix("$HOME/") {
		home()?.join(rest)
	} else if Path::new(raw).is_absolute() {
		PathBuf::from(raw)
	} else {
		config_dir.join(raw)
	};

	let is_json = path
		.extension()
		.and_then(|ext| ext.to_str())
		.is_some_and(|ext| ext.eq_ignore_ascii_case("json"));
	let is_colors = path
		.file_name()
		.and_then(|name| name.to_str())
		.is_some_and(|name| name == "colors");
	(is_json || is_colors).then_some(path)
}

fn xdg_dirs(variable: &str, fallback: &str) -> Vec<PathBuf> {
	let mut dirs = Vec::new();
	if let Ok(value) = std::env::var(variable)
		&& !value.is_empty()
	{
		dirs.push(PathBuf::from(value));
	}
	if let Ok(home) = std::env::var("HOME") {
		let default = PathBuf::from(home).join(fallback);
		if !dirs.contains(&default) {
			dirs.push(default);
		}
	}
	dirs
}

fn dedup(mut paths: Vec<PathBuf>) -> Vec<PathBuf> {
	let mut unique = Vec::with_capacity(paths.len());
	for path in paths.drain(..) {
		if !unique.contains(&path) {
			unique.push(path);
		}
	}
	unique
}

/// Parse one palette file, trying JSON forms first.
fn load_file(path: &Path) -> Option<[Rgb; 16]> {
	load_json(path).or_else(|| load_plain(path))
}

/// Parse a pywal/wallust/Material-role/base16 JSON palette.
fn load_json(path: &Path) -> Option<[Rgb; 16]> {
	let text = std::fs::read_to_string(path).ok()?;
	let value: Value = serde_json::from_str(&text).ok()?;

	ansi_palette(&value)
		.or_else(|| base16_palette(&value))
		.or_else(|| matugen_palette(&value))
}

/// Parse the canonical pywal/wallust form: `colors.color0`..`color15`, with
/// optional `special.background`/`special.foreground` fallbacks.
fn ansi_palette(value: &Value) -> Option<[Rgb; 16]> {
	let colors = value.get("colors").unwrap_or(value);
	let special = value.get("special").and_then(Value::as_object);

	let mut palette = [ZERO; 16];
	let mut found = false;

	if let Some(object) = colors.as_object() {
		for (i, slot) in palette.iter_mut().enumerate() {
			let key = format!("color{i}");
			let from_colors = object.get(&key).and_then(json_color);
			let from_special = match i {
				0 | 7 => special
					.and_then(|s| s.get(if i == 0 { "background" } else { "foreground" }))
					.and_then(json_color),
				_ => None,
			};
			if let Some(color) = from_colors.or(from_special) {
				*slot = color;
				found = true;
			}
		}
	} else if let Some(array) = colors.as_array() {
		for (i, item) in array.iter().take(16).enumerate() {
			if let Some(color) = json_color(item) {
				palette[i] = color;
				found = true;
			}
		}
	}

	found.then_some(palette)
}

/// Parse matugen's base16 JSON (base00..base0F) and map it to ANSI roles.
fn base16_palette(value: &Value) -> Option<[Rgb; 16]> {
	let root = value.get("base16").unwrap_or(value);
	let slots = base16_slots(root.as_object()?)
		.or_else(|| value.get("colors")?.as_object().and_then(base16_slots))?;

	// base16 -> ANSI: 00 bg, 05 fg, 03 dim, 07 bright, 08..0F accents.
	const MAP: [usize; 16] = [0, 8, 11, 10, 13, 14, 12, 5, 3, 8, 11, 10, 13, 14, 12, 7];
	let mut palette = [ZERO; 16];
	for (ansi, base) in MAP.iter().enumerate() {
		palette[ansi] = slots[*base].unwrap_or((ansi as u8, ansi as u8, ansi as u8));
	}
	Some(palette)
}

fn base16_slots(object: &Map<String, Value>) -> Option<[Option<Rgb>; 16]> {
	if !object.keys().any(|key| key.eq_ignore_ascii_case("base00")) {
		return None;
	}

	let mut slots = [None; 16];
	for (i, slot) in slots.iter_mut().enumerate() {
		let key = format!("base{i:02X}");
		*slot = object
			.iter()
			.find(|(name, _)| name.eq_ignore_ascii_case(&key))
			.and_then(|(_, value)| json_color(value));
	}

	// A partial or unrelated object should not pass as a palette.
	if slots.iter().filter(|slot| slot.is_some()).count() < 8 {
		return None;
	}
	Some(slots)
}

/// Parse matugen's Material role JSON, flat or nested under `colors` /
/// `schemes.dark` / `schemes.light`.
fn matugen_palette(value: &Value) -> Option<[Rgb; 16]> {
	role_candidates(value)
		.into_iter()
		.find_map(roles_to_palette)
}

fn role_candidates(value: &Value) -> Vec<&Map<String, Value>> {
	fn walk<'a>(value: &'a Value, depth: usize, out: &mut Vec<&'a Map<String, Value>>) {
		let Some(object) = value.as_object() else {
			return;
		};
		out.push(object);
		if depth == 0 {
			return;
		}
		for key in ["colors", "schemes", "palettes", "dark", "light", "default"] {
			if let Some(child) = object.get(key) {
				walk(child, depth - 1, out);
			}
		}
	}

	let mut out = Vec::new();
	walk(value, 3, &mut out);
	out
}

fn roles_to_palette(object: &Map<String, Value>) -> Option<[Rgb; 16]> {
	let background = role(object, &["background", "surface", "surface_dim"])?;
	let foreground = role(object, &["on_background", "on_surface", "foreground"])?;
	let primary = role(object, &["primary"])?;

	let secondary = role(object, &["secondary"]).unwrap_or(primary);
	let tertiary = role(object, &["tertiary"]).unwrap_or(secondary);
	let error = role(object, &["error"]).unwrap_or(primary);
	let outline =
		role(object, &["outline", "outline_variant", "surface_variant"]).unwrap_or(foreground);
	let bright = role(object, &["on_surface", "on_background"]).unwrap_or(foreground);

	let mut palette = [ZERO; 16];
	palette[0] = background;
	palette[1] = error;
	palette[2] = tertiary;
	palette[3] = secondary;
	palette[4] = primary;
	palette[5] = tertiary;
	palette[6] = secondary;
	palette[7] = foreground;
	palette[8] = outline;
	palette[9] = error;
	palette[10] = primary;
	palette[11] = secondary;
	palette[12] = primary;
	palette[13] = tertiary;
	palette[14] = secondary;
	palette[15] = bright;
	Some(palette)
}

fn role(object: &Map<String, Value>, keys: &[&str]) -> Option<Rgb> {
	keys.iter()
		.find_map(|key| object.get(*key).and_then(json_color))
}

/// Read a colour from a JSON string, or matugen's nested
/// `{"default":{"hex":"#..."}}` / `{"dark":{"hex":...}}` forms.
fn json_color(value: &Value) -> Option<Rgb> {
	match value {
		Value::String(text) => parse_hex(text),
		Value::Object(object) => {
			for key in ["hex", "default", "dark", "light", "value", "color"] {
				if let Some(child) = object.get(key) {
					if let Some(color) = json_color(child) {
						return Some(color);
					}
				}
			}
			None
		}
		_ => None,
	}
}

/// Parse the plain `colors` file (16 hex lines, `color0`..`color15`).
fn load_plain(path: &Path) -> Option<[Rgb; 16]> {
	let text = std::fs::read_to_string(path).ok()?;
	let mut palette = [ZERO; 16];
	let mut found = false;
	for (i, hex) in text.lines().enumerate().take(16) {
		if let Some(color) = parse_hex(hex.trim()) {
			palette[i] = color;
			found = true;
		}
	}
	found.then_some(palette)
}

fn parse_hex(s: &str) -> Option<Rgb> {
	let s = s.trim().trim_start_matches('#');
	if s.len() != 6 && s.len() != 3 {
		return None;
	}
	let expand = |c: char| -> u8 {
		let v = c.to_digit(16).unwrap_or(0) as u8;
		(v << 4) | v
	};
	let (r, g, b) = if s.len() == 6 {
		(
			u8::from_str_radix(&s[0..2], 16).ok()?,
			u8::from_str_radix(&s[2..4], 16).ok()?,
			u8::from_str_radix(&s[4..6], 16).ok()?,
		)
	} else {
		(
			expand(s.chars().next()?),
			expand(s.chars().nth(1)?),
			expand(s.chars().nth(2)?),
		)
	};
	Some((r, g, b))
}

const ZERO: Rgb = (0, 0, 0);

/// Render the palette as a partial `theme.toml`. Only colours are emitted;
/// symbols, icons and other user choices stay exactly as configured.
fn render(p: &[Rgb; 16]) -> String {
	#[derive(Clone, Copy)]
	struct Style {
		fg:    Option<Rgb>,
		bg:    Option<Rgb>,
		bold:  bool,
		italic: bool,
		underline: bool,
		reversed: bool,
	}

	impl Style {
		const fn fg(fg: Rgb) -> Self {
			Self { fg: Some(fg), bg: None, bold: false, italic: false, underline: false, reversed: false }
		}
		const fn on(fg: Rgb, bg: Rgb) -> Self {
			Self { fg: Some(fg), bg: Some(bg), bold: false, italic: false, underline: false, reversed: false }
		}
		const fn bold(mut self) -> Self { self.bold = true; self }
		const fn italic(mut self) -> Self { self.italic = true; self }
		const fn underline(mut self) -> Self { self.underline = true; self }
		const fn reversed(mut self) -> Self { self.reversed = true; self }
	}

	fn hex(c: Rgb) -> String { format!("\"#{:02x}{:02x}{:02x}\"", c.0, c.1, c.2) }

	fn style(s: Style) -> String {
		let mut parts = Vec::new();
		if let Some(fg) = s.fg { parts.push(format!("fg = {}", hex(fg))); }
		if let Some(bg) = s.bg { parts.push(format!("bg = {}", hex(bg))); }
		if s.bold { parts.push("bold = true".into()); }
		if s.italic { parts.push("italic = true".into()); }
		if s.underline { parts.push("underline = true".into()); }
		if s.reversed { parts.push("reversed = true".into()); }
		format!("{{ {} }}", parts.join(", "))
	}

	let mut out = String::new();
	out.push_str("# Generated wallpaper palette (pywal / wallust / matugen).\n");
	out.push_str("# Overrides only colours; edit theme.toml for everything else.\n");

	out.push_str("\n[mgr]\n");
	out.push_str(&format!("cwd = {}\n", style(Style::fg(p[4]).bold())));
	out.push_str(&format!(
		"find_keyword = {}\n",
		style(Style::fg(p[3]).bold().italic().underline())
	));
	out.push_str(&format!("find_position = {}\n", style(Style::fg(p[5]).bold().italic())));
	out.push_str(&format!("symlink_target = {}\n", style(Style::fg(p[6]).italic())));
	out.push_str(&format!("marker_copied = {}\n", style(Style::on(p[2], p[2]))));
	out.push_str(&format!("marker_cut = {}\n", style(Style::on(p[1], p[1]))));
	out.push_str(&format!("marker_marked = {}\n", style(Style::on(p[6], p[6]))));
	out.push_str(&format!("marker_selected = {}\n", style(Style::on(p[3], p[3]))));
	out.push_str(&format!("count_copied = {}\n", style(Style::on(p[0], p[2]))));
	out.push_str(&format!("count_cut = {}\n", style(Style::on(p[0], p[1]))));
	out.push_str(&format!("count_selected = {}\n", style(Style::on(p[0], p[3]))));
	out.push_str(&format!("border_style = {}\n", style(Style::fg(p[8]))));

	out.push_str("\n[tabs]\n");
	out.push_str(&format!("active = {}\n", style(Style::on(p[0], p[4]).bold())));
	out.push_str(&format!("inactive = {}\n", style(Style::on(p[7], p[8]))));

	out.push_str("\n[mode]\n");
	out.push_str(&format!("normal_main = {}\n", style(Style::on(p[0], p[4]).bold())));
	out.push_str(&format!("normal_alt = {}\n", style(Style::on(p[4], p[8]))));
	out.push_str(&format!("select_main = {}\n", style(Style::on(p[0], p[1]).bold())));
	out.push_str(&format!("select_alt = {}\n", style(Style::on(p[1], p[8]))));
	out.push_str(&format!("unset_main = {}\n", style(Style::on(p[0], p[1]).bold())));
	out.push_str(&format!("unset_alt = {}\n", style(Style::on(p[1], p[8]))));

	out.push_str("\n[indicator]\n");
	out.push_str("parent = { reversed = true }\n");
	out.push_str("current = { reversed = true }\n");
	out.push_str(&format!("preview = {}\n", style(Style::fg(p[6]).underline())));

	out.push_str("\n[status]\n");
	out.push_str(&format!("perm_sep = {}\n", style(Style::fg(p[8]))));
	out.push_str(&format!("perm_type = {}\n", style(Style::fg(p[2]))));
	out.push_str(&format!("perm_read = {}\n", style(Style::fg(p[3]))));
	out.push_str(&format!("perm_write = {}\n", style(Style::fg(p[1]))));
	out.push_str(&format!("perm_exec = {}\n", style(Style::fg(p[6]))));
	out.push_str("progress_label = { bold = true }\n");
	out.push_str(&format!("progress_normal = {}\n", style(Style::on(p[2], p[0]))));
	out.push_str(&format!("progress_error = {}\n", style(Style::on(p[1], p[1]))));

	out.push_str("\n[which]\n");
	out.push_str(&format!("border = {}\n", style(Style::fg(p[4]))));
	out.push_str(&format!("cand = {}\n", style(Style::fg(p[6]))));
	out.push_str(&format!("rest = {}\n", style(Style::fg(p[8]))));
	out.push_str(&format!("desc = {}\n", style(Style::fg(p[5]))));
	out.push_str(&format!("separator_style = {}\n", style(Style::fg(p[8]))));

	out.push_str("\n[confirm]\n");
	out.push_str(&format!("border = {}\n", style(Style::fg(p[4]))));
	out.push_str(&format!("title = {}\n", style(Style::fg(p[4]))));
	out.push_str("btn_yes = { reversed = true }\n");

	out.push_str("\n[spot]\n");
	out.push_str(&format!("border = {}\n", style(Style::fg(p[4]))));
	out.push_str(&format!("title = {}\n", style(Style::fg(p[4]))));
	out.push_str(&format!("tbl_col = {}\n", style(Style::fg(p[4]))));
	out.push_str(&format!("tbl_cell = {}\n", style(Style::fg(p[3]).reversed())));

	out.push_str("\n[notify]\n");
	out.push_str(&format!("title_info = {}\n", style(Style::fg(p[2]))));
	out.push_str(&format!("title_warn = {}\n", style(Style::fg(p[3]))));
	out.push_str(&format!("title_error = {}\n", style(Style::fg(p[1]))));

	out.push_str("\n[pick]\n");
	out.push_str(&format!("border = {}\n", style(Style::fg(p[4]))));
	out.push_str(&format!("active = {}\n", style(Style::fg(p[5]).bold())));

	out.push_str("\n[input]\n");
	out.push_str(&format!("border = {}\n", style(Style::fg(p[4]))));
	out.push_str("selected = { reversed = true }\n");

	out.push_str("\n[cmp]\n");
	out.push_str(&format!("border = {}\n", style(Style::fg(p[4]))));
	out.push_str("active = { reversed = true }\n");

	out.push_str("\n[tasks]\n");
	out.push_str(&format!("border = {}\n", style(Style::fg(p[4]))));
	out.push_str(&format!("hovered = {}\n", style(Style::fg(p[5]).bold())));

	out.push_str("\n[help]\n");
	out.push_str(&format!("border = {}\n", style(Style::fg(p[4]))));
	out.push_str(&format!("chord = {}\n", style(Style::fg(p[6]))));
	out.push_str("hovered = { reversed = true, bold = true }\n");

	out
}
