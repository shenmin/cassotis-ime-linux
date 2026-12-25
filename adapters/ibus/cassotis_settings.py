#!/usr/bin/env python3

import argparse
import json
import os
import re
import subprocess
import sys
import tempfile
import threading

import gi

gi.require_version("Gtk", "3.0")
gi.require_version("Gdk", "3.0")
from gi.repository import Gdk, Gio, GLib, Gtk, Pango


BASE_STATE_KEYS = (
    "input_mode",
    "dictionary_variant",
    "pinyin_scheme",
    "fuzzy_pinyin_enabled",
    "fuzzy_pinyin_rules",
    "full_width_mode",
    "punctuation_full_width",
    "candidate_page_key_scheme",
    "one_key_completion_key",
    "candidate_page_size",
    "debug_mode",
)

SHORTCUTS = (
    ("input_mode", "中英文切换"),
    ("punctuation", "中英文标点切换"),
    ("dictionary", "简繁切换"),
    ("full_width", "全角/半角切换"),
    ("settings", "打开设置"),
)

SHORTCUT_STATE_KEYS = (
    "shortcut_input_mode_key",
    "shortcut_input_mode_modifiers",
    "shortcut_punctuation_key",
    "shortcut_punctuation_modifiers",
    "shortcut_dictionary_key",
    "shortcut_dictionary_modifiers",
    "shortcut_full_width_key",
    "shortcut_full_width_modifiers",
    "shortcut_settings_key",
    "shortcut_settings_modifiers",
)

STATE_KEYS = BASE_STATE_KEYS + SHORTCUT_STATE_KEYS + (
    "shortcut_disabled_mask", "decimal_period_after_digit",
    "auto_english", "punctuation_ascii_symbols",
    "candidate_layout",
    "second_third_candidate_keys",
    "select_character_keys",
    "wubi_mixed", "wubi_context_order", "tab_memory",
    "emoji_candidates", "shuangpin_full_pinyin",
    "wubi_auto_commit", "candidate_reading_hint", "remember_program_mode", "english_programs",
)

SCHEME_NAMES = (
    "全拼",
    "微软双拼",
    "小鹤双拼",
    "自然码双拼",
    "搜狗双拼",
    "紫光双拼",
    "拼音加加双拼",
    "智能 ABC 双拼",
)
WUBI_SCHEME = len(SCHEME_NAMES)

FUZZY_RULES = (
    "z / zh",
    "c / ch",
    "s / sh",
    "l / n",
    "f / h",
    "r / l",
    "an / ang",
    "en / eng",
    "in / ing",
    "ian / iang",
    "uan / uang",
)

PAGE_KEY_SCHEMES = (
    "- / =（减号 / 等号）",
    "[ / ]（方括号）",
    ", / .（逗号 / 句号）",
    "Shift+Tab / Tab",
    "; / '（分号 / 单引号）",
)

PAGE_KEY_PREVIEWS = (
    ("-", "="),
    ("[", "]"),
    (",", "."),
    ("Shift+Tab", "Tab"),
    (";", "'"),
)

COMPLETION_KEYS = ("Tab", "`")
# Values are stable protocol IDs, not the indexes of the filtered GTK lists.
PAGE_PAIRS = ("-=", "[]", ",.", None, ";'")
SECOND_PAIRS = (None, ";'", "-=", "[]", ",.")
CHARACTER_PAIRS = (None, "[]", "-=", ",.", ";'")
SECOND_THIRD_KEYS = tuple(" / ".join(pair) if pair else "关闭" for pair in SECOND_PAIRS)
SELECT_CHARACTER_KEYS = tuple(" / ".join(pair) if pair else "关闭" for pair in CHARACTER_PAIRS)
CANDIDATE_LAYOUTS = ("自动", "固定竖排", "固定横排")

CONTROL_TIMEOUT_SECONDS = 35
ENGINE_VERSION_TIMEOUT_SECONDS = 2
PROJECT_URL = "https://www.yanquan.org/linux"
ENGINE_VERSION_PATTERN = re.compile(
    r"[0-9]+(?:\.[0-9]+){2}(?:[.-][0-9A-Za-z.-]+)?"
)

MODIFIER_CHOICES = (
    (0, "无"),
    (1, "Shift"),
    (2, "Ctrl"),
    (4, "Alt"),
    (3, "Ctrl + Shift"),
    (6, "Ctrl + Alt"),
    (5, "Alt + Shift"),
    (7, "Ctrl + Shift + Alt"),
)

KEY_CHOICES = (
    (0x08, "Backspace"),
    (0x09, "Tab"),
    (0x0D, "Enter"),
    (0x10, "Shift"),
    (0x11, "Ctrl"),
    (0x1B, "Esc"),
    (0x20, "Space"),
    (0x21, "Page Up"),
    (0x22, "Page Down"),
    (0x23, "End"),
    (0x24, "Home"),
    (0x25, "Left"),
    (0x26, "Up"),
    (0x27, "Right"),
    (0x28, "Down"),
    (0x2D, "Insert"),
    (0x2E, "Delete"),
    (0x6A, "NumpadMultiply"),
    (0x6B, "NumpadPlus"),
    (0x6D, "NumpadMinus"),
    (0x6E, "NumpadDecimal"),
    (0x6F, "NumpadDivide"),
) + tuple((ord(digit), digit) for digit in "0123456789") + tuple(
    (ord(letter), letter) for letter in "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
) + tuple(
    (0x70 + index, f"F{index + 1}") for index in range(24)
) + (
    (0xBA, ";"),
    (0xBB, "="),
    (0xBC, ","),
    (0xBD, "-"),
    (0xBE, "."),
    (0xBF, "/"),
    (0xC0, "`"),
    (0xDB, "["),
    (0xDC, "\\"),
    (0xDD, "]"),
    (0xDE, "'"),
)

MARKDOWN_ASCII_SYMBOLS = "-#*+_=`~[]<>|@"


def normalize_ascii_symbols(value):
    return "".join(dict.fromkeys(char for char in value
                                if 33 <= ord(char) <= 47 or
                                58 <= ord(char) <= 64 or
                                91 <= ord(char) <= 96 or
                                123 <= ord(char) <= 126))


DEFAULT_STATE = {
    "input_mode": 0,
    "dictionary_variant": 0,
    "pinyin_scheme": 0,
    "wubi_mixed": 0,
    "wubi_context_order": 1,
    "tab_memory": 1,
    "emoji_candidates": 1,
    "shuangpin_full_pinyin": 0,
    "wubi_auto_commit": 1,
    "candidate_reading_hint": 1,
    "remember_program_mode": 0,
    "english_programs": ("@terminal,gnome-terminal,gnome-terminal-server,gnome-console,kgx,"
                         "org.gnome.Console,ptyxis,konsole,xfce4-terminal,xterm,kitty,alacritty,wezterm-gui,foot,ghostty"),
    "fuzzy_pinyin_enabled": 0,
    "fuzzy_pinyin_rules": 0,
    "full_width_mode": 0,
    "punctuation_full_width": 1,
    "decimal_period_after_digit": 1,
    "auto_english": 1,
    "punctuation_ascii_symbols": MARKDOWN_ASCII_SYMBOLS,
    "custom_phrases": [],
    "candidate_page_key_scheme": 0,
    "one_key_completion_key": 0,
    "second_third_candidate_keys": 0,
    "select_character_keys": 0,
    "candidate_page_size": 9,
    "candidate_layout": 0,
    "debug_mode": 0,
    "shortcut_input_mode_key": 0x10,
    "shortcut_input_mode_modifiers": 0,
    "shortcut_punctuation_key": 0xBE,
    "shortcut_punctuation_modifiers": 2,
    "shortcut_dictionary_key": ord("T"),
    "shortcut_dictionary_modifiers": 3,
    "shortcut_full_width_key": 0x20,
    "shortcut_full_width_modifiers": 1,
    "shortcut_settings_key": 0x79,
    "shortcut_settings_modifiers": 3,
    "shortcut_disabled_mask": 0,
}

PAGE_DEFAULT_KEYS = {
    "general": (
        "input_mode",
        "dictionary_variant",
        "pinyin_scheme",
        "wubi_mixed", "wubi_context_order",
        "emoji_candidates", "shuangpin_full_pinyin",
        "candidate_reading_hint", "remember_program_mode", "english_programs",
        "full_width_mode",
        "punctuation_full_width",
        "decimal_period_after_digit",
        "auto_english",
        "punctuation_ascii_symbols",
    ),
    "appearance": ("candidate_page_size", "candidate_layout"),
    "fuzzy": ("fuzzy_pinyin_enabled", "fuzzy_pinyin_rules"),
    "keys": (
        "tab_memory",
        "wubi_auto_commit",
        "candidate_page_key_scheme",
        "one_key_completion_key",
        "second_third_candidate_keys",
        "select_character_keys",
    ),
    "shortcuts": (*SHORTCUT_STATE_KEYS, "shortcut_disabled_mask"),
    "phrases": (),  # User-authored content is not a preference to reset.
    "advanced": ("debug_mode",),
}


class ControlError(RuntimeError):
    pass


CUSTOM_PHRASES_MAX_JSON = 16 * 1024 * 1024 - 1024


def phrase_candidate_allowed(text):
    return 1 <= len(text) <= 4 and bool(text.strip()) and all(
        ord(c) >= 32 and c not in "\x85\u2028\u2029" for c in text)


def validate_custom_phrases(rows):
    if not isinstance(rows, list) or len(rows) > 1024:
        raise ControlError("自定义短语必须为列表，最多 1024 条")
    result = []
    for index, row in enumerate(rows, 1):
        if (not isinstance(row, (list, tuple)) or len(row) not in (2, 3) or
                not all(isinstance(value, str) for value in row[:2]) or
                (len(row) == 3 and not isinstance(row[2], bool))):
            raise ControlError(f"第 {index} 条必须包含缩写、内容和可选的首选开关")
        key, text = row[:2]
        key = key.strip().lower()
        if not re.fullmatch(r"[a-z]{1,32}", key):
            raise ControlError(f"第 {index} 条缩写只能包含 1–32 个英文字母")
        try:
            units = len(text.encode("utf-16-le")) // 2
        except UnicodeError as error:
            raise ControlError(f"第 {index} 条含有无效的 Unicode 字符") from error
        if not text.strip() or units > 4096 or \
                any(ord(char) < 32 and char not in "\t\r\n" for char in text):
            raise ControlError(f"第 {index} 条内容不能为空或超过 4096 字符；支持换行和 Tab")
        pinned = len(row) == 3 and row[2] and phrase_candidate_allowed(text)
        result.append([key, text, True] if pinned else [key, text])
    return result


def phrases_json(rows):
    return json.dumps(validate_custom_phrases(rows), ensure_ascii=False,
                      separators=(",", ":"))


def parse_phrases(value):
    try:
        if len(value.encode("utf-8")) > CUSTOM_PHRASES_MAX_JSON:
            raise ControlError("短语文件过大")
        return validate_custom_phrases(json.loads(value))
    except (ValueError, UnicodeError, RecursionError) as error:
        raise ControlError("无效的自定义短语 JSON 文件") from error


def phrase_preview(text):
    encoded = text.encode("utf-16-le")
    preview = encoded[:240].decode("utf-16-le", errors="ignore")
    preview = preview.replace("\t", " ").replace("\r", " ").replace("\n", " ")
    return preview + ("..." if len(encoded) > 240 else "")


def default_control_path():
    return os.path.join(os.path.dirname(os.path.realpath(__file__)),
                        "cassotis-control")


def default_engine_path():
    configured_path = os.environ.get("CASSOTIS_ENGINE_PATH")
    if configured_path:
        return configured_path
    return os.path.join(os.path.dirname(os.path.realpath(__file__)),
                        "cassotis-engine")


def read_engine_version(engine_path):
    try:
        result = subprocess.run(
            [engine_path, "--version"],
            check=False,
            capture_output=True,
            text=True,
            timeout=ENGINE_VERSION_TIMEOUT_SECONDS,
        )
    except (OSError, subprocess.SubprocessError):
        return ""
    version = result.stdout.strip()
    if result.returncode != 0 or not ENGINE_VERSION_PATTERN.fullmatch(version):
        return ""
    return version


def settings_subtitle(engine_path):
    version = read_engine_version(engine_path)
    version_text = f"v{version}" if version else "v?"
    return f"Cassotis IME - 言泉输入法 ({version_text})"


def run_control(control_path, arguments, input_text=None, timeout=CONTROL_TIMEOUT_SECONDS):
    try:
        result = subprocess.run(
            [control_path, *arguments],
            input=input_text,
            check=False,
            capture_output=True,
            text=True,
            timeout=timeout,
        )
    except (OSError, subprocess.SubprocessError) as error:
        raise ControlError(str(error)) from error
    if result.returncode != 0:
        message = result.stderr.strip() or result.stdout.strip()
        raise ControlError(message or "设置服务没有响应")
    return result.stdout


def shortcut_is_valid(key_code, modifiers, input_mode=False):
    if not 0 < key_code <= 0xFFFF or modifiers & ~7:
        return False
    if key_code == 0x10 or (input_mode and key_code == 0x11):
        return modifiers == 0
    if key_code in (0x11, 0x12):
        return False
    return modifiers != 0 or 0x70 <= key_code <= 0x87


def validate_state(state):
    missing = [key for key in STATE_KEYS if key not in state]
    if missing:
        raise ControlError("设置状态缺少字段：" + ", ".join(missing))
    if state["input_mode"] not in (0, 1):
        raise ControlError("输入模式超出范围")
    if state["dictionary_variant"] not in (0, 1):
        raise ControlError("词库模式超出范围")
    if not 0 <= state["pinyin_scheme"] < len(SCHEME_NAMES):
        raise ControlError("拼音方案超出范围")
    if state["wubi_mixed"] not in (0, 1) or state["wubi_context_order"] not in (0, 1):
        raise ControlError("五笔设置值无效")
    if state["emoji_candidates"] not in (0, 1) or state["shuangpin_full_pinyin"] not in (0, 1):
        raise ControlError("候选显示选项超出范围")
    if any(state[key] not in (0, 1) for key in
           ("candidate_reading_hint", "remember_program_mode", "wubi_auto_commit")):
        raise ControlError("注音、程序切换或五笔上屏设置无效")
    programs = state["english_programs"]
    if (not isinstance(programs, str) or len(programs.encode("utf-8")) > 1024 or
            any(ord(ch) < 32 for ch in programs)):
        raise ControlError("程序列表不能包含控制字符或超过 1024 字节")
    if state["tab_memory"] not in (0, 1):
        raise ControlError("补全记忆设置值无效")
    if state["wubi_mixed"] and (state["pinyin_scheme"] or state["dictionary_variant"]):
        raise ControlError("五笔混输需要简体词库和全拼")
    if state["fuzzy_pinyin_enabled"] not in (0, 1):
        raise ControlError("模糊音开关超出范围")
    if state["fuzzy_pinyin_rules"] & ~((1 << len(FUZZY_RULES)) - 1):
        raise ControlError("模糊音规则超出范围")
    if state["full_width_mode"] not in (0, 1) or \
            state["punctuation_full_width"] not in (0, 1) or \
            state["decimal_period_after_digit"] not in (0, 1) or \
            state["auto_english"] not in (0, 1):
        raise ControlError("字符模式超出范围")
    if not isinstance(state["punctuation_ascii_symbols"], str) or \
            normalize_ascii_symbols(state["punctuation_ascii_symbols"]) != \
            state["punctuation_ascii_symbols"]:
        raise ControlError("半角标点列表只能包含不重复的英文标点")
    if not 0 <= state["candidate_page_key_scheme"] < len(PAGE_KEY_SCHEMES):
        raise ControlError("候选翻页方案超出范围")
    if not 0 <= state["one_key_completion_key"] < len(COMPLETION_KEYS):
        raise ControlError("一键补全按键超出范围")
    if not 0 <= state["second_third_candidate_keys"] < len(SECOND_THIRD_KEYS):
        raise ControlError("二三候选快捷键超出范围")
    if not 0 <= state["select_character_keys"] < len(SELECT_CHARACTER_KEYS):
        raise ControlError("取首尾字快捷键超出范围")
    taken = [pair for pair in (PAGE_PAIRS[state["candidate_page_key_scheme"]],
                               SECOND_PAIRS[state["second_third_candidate_keys"]],
                               CHARACTER_PAIRS[state["select_character_keys"]]) if pair]
    if len(set(taken)) != len(taken):
        raise ControlError("翻页、二三候选和以词取字不能同时使用同一对按键")
    if not 3 <= state["candidate_page_size"] <= 9:
        raise ControlError("每页候选数必须为 3 到 9")
    if not 0 <= state["candidate_layout"] < len(CANDIDATE_LAYOUTS):
        raise ControlError("候选布局超出范围")
    if state["debug_mode"] not in (0, 1):
        raise ControlError("调试模式超出范围")
    if state["candidate_page_key_scheme"] == 3 and \
            state["one_key_completion_key"] == 0:
        raise ControlError("Tab 用于一键补全时，不能同时用于候选翻页")

    if not 0 <= state["shortcut_disabled_mask"] <= 31:
        raise ControlError("快捷键开关超出范围")
    shortcuts = []
    for index, (prefix, _caption) in enumerate(SHORTCUTS):
        key_code = state[f"shortcut_{prefix}_key"]
        modifiers = state[f"shortcut_{prefix}_modifiers"]
        if not shortcut_is_valid(key_code, modifiers, prefix == "input_mode"):
            raise ControlError(f"“{_caption}”快捷键无效")
        if not state["shortcut_disabled_mask"] & (1 << index):
            shortcuts.append((key_code, modifiers, _caption))
    seen = {}
    for key_code, modifiers, caption in shortcuts:
        signature = (key_code, modifiers)
        if signature in seen:
            raise ControlError(f"“{caption}”与“{seen[signature]}”快捷键重复")
        seen[signature] = caption
    if "custom_phrases" in state:
        state["custom_phrases"] = validate_custom_phrases(state["custom_phrases"])
    return state


def parse_state(output):
    state = {}
    # JSON strings may contain Unicode line separators as literal characters.
    for line in output.split("\n"):
        key, separator, value = line.partition("=")
        if separator and key == "custom_phrases":
            state[key] = parse_phrases(value)
            continue
        if separator and key in STATE_KEYS:
            if key in ("punctuation_ascii_symbols", "english_programs"):
                state[key] = value
                continue
            try:
                state[key] = int(value)
            except ValueError as error:
                raise ControlError(f"无效的设置值：{line}") from error
    return validate_state(state)


def get_state(control_path):
    state = parse_state(run_control(control_path, ["get-preferences"]))
    if "custom_phrases" not in state:
        raise ControlError("引擎未返回自定义短语，请确认程序版本一致")
    return state


def set_state(control_path, state):
    validate_state(state)
    arguments = ["set-preferences"] + [str(state[key]) for key in STATE_KEYS]
    return parse_state(run_control(control_path, arguments,
                                   phrases_json(state["custom_phrases"])))


def clear_user_dictionary(control_path):
    run_control(control_path, ["clear-user-dictionary"])
    return get_state(control_path)


def import_user_words(control_path, path):
    output = run_control(control_path, ["import-user-words", path], timeout=150)
    try:
        counts = dict(line.split("=", 1) for line in output.splitlines() if line)
        entries, imported = int(counts["entries"]), int(counts["imported"])
        if not 0 < imported <= entries:
            raise ValueError("文件中没有可导入的有效词条")
    except (ValueError, KeyError) as error:
        raise ControlError(f"无法确认导入结果：{error}") from error
    # The acknowledgement follows the commit. A later settings read must not
    # turn a successful import into a retryable error or discard unsaved edits.
    return {"_operation_message":
            f"已导入 {imported} 个词（文件中共 {entries} 个），已立即生效"}


def word_file_count(control_path, command, path, key):
    output = run_control(control_path, [command, path], timeout=150)
    try:
        counts = dict(line.split("=", 1) for line in output.splitlines())
        count, entries = int(counts[key]), int(counts["entries"])
        if not 0 <= count <= entries or (key == "exported" and count != entries):
            raise ValueError("invalid counts")
        return count
    except (ValueError, KeyError) as error:
        raise ControlError("引擎未返回有效的词条数") from error


def export_learned_words(control_path, path):
    count = word_file_count(control_path, "export-user-words", path, "exported")
    return {"_operation_message": f"已导出 {count} 个用户词"}


def load_learned_words(control_path):
    # Read a consistent snapshot from the running engine, not its live SQLite file.
    with tempfile.TemporaryDirectory(prefix="cassotis-words-") as folder:
        path = os.path.join(folder, "words.csv")
        expected = word_file_count(control_path, "export-user-words", path, "exported")
        with open(path, encoding="utf-8-sig") as stream:
            rows = []
            for line in stream:
                if not line.strip() or line.startswith("#"):
                    continue
                word, pinyin, count = line.rstrip("\r\n").rsplit(",", 2)
                rows.append((word, pinyin, int(count)))
        if len(rows) != expected:
            raise ControlError("用户词列表不完整")
    return {"_learned_words": rows}


def forget_learned_words(control_path, rows):
    # The selected rows can contain personal words. Do not put them in argv.
    with tempfile.TemporaryDirectory(prefix="cassotis-words-") as folder:
        path = os.path.join(folder, "selected.csv")
        with open(path, "x", encoding="utf-8") as stream:
            for word, pinyin, count in rows:
                stream.write(f"{word},{pinyin},{count}\n")
        count = word_file_count(control_path, "forget-user-words", path, "removed")
    return {"_operation_message": f"已删除 {count} 个用户词；基础词库不受影响"}


def default_data_directory():
    data_home = os.environ.get("XDG_DATA_HOME")
    if not data_home:
        data_home = os.path.join(os.path.expanduser("~"), ".local", "share")
    return os.path.join(data_home, "cassotis-ime")


def merge_visible_state(current, changes):
    state = dict(current)
    state.update(changes)
    return validate_state(state)


class SettingsWindow(Gtk.ApplicationWindow):
    def __init__(self, application, control_path, engine_path):
        super().__init__(application=application)
        self.control_path = control_path
        self.current_dictionary_variant = 0
        self.loaded_state = dict(DEFAULT_STATE)
        self.shortcut_widgets = {}
        self.operation_serial = 0
        self.closed = False
        self.set_title("设置")
        self.set_default_size(760, 560)
        self.set_icon_name("input-keyboard")

        header = Gtk.HeaderBar()
        header.set_show_close_button(True)
        header.set_title("设置")
        header.set_subtitle(settings_subtitle(engine_path))
        self.set_titlebar(header)

        root = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        self.add(root)
        self.page_area = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL)
        root.pack_start(self.page_area, True, True, 0)
        self.pages = Gtk.Stack()
        sidebar = Gtk.StackSidebar()
        sidebar.set_stack(self.pages)
        self.page_area.pack_start(sidebar, False, False, 0)
        self.page_area.pack_start(self.pages, True, True, 0)
        for name, title, build in (
            ("general", "常规", self._build_general_page),
            ("appearance", "外观", self._build_appearance_page),
            ("fuzzy", "模糊拼音", self._build_fuzzy_page),
            ("keys", "按键", self._build_keys_page),
            ("shortcuts", "快捷键", self._build_shortcuts_page),
            ("phrases", "自定义短语", self._build_phrases_page),
            ("advanced", "高级", self._build_advanced_page),
        ):
            self.pages.add_titled(build(), name, title)

        footer = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=10)
        footer.set_border_width(12)
        root.pack_end(footer, False, False, 0)
        self.defaults_button = Gtk.Button(label="恢复默认")
        self.defaults_button.connect("clicked", self._restore_defaults)
        footer.pack_start(self.defaults_button, False, False, 0)
        website_link = Gtk.LinkButton.new_with_label(PROJECT_URL, PROJECT_URL)
        footer.pack_start(website_link, False, False, 0)
        self.status = Gtk.Label(label="")
        self.status.set_xalign(0)
        footer.pack_start(self.status, True, True, 6)
        self.cancel_button = Gtk.Button(label="取消")
        self.cancel_button.connect("clicked", self._cancel)
        footer.pack_end(self.cancel_button, False, False, 0)
        self.ok_button = Gtk.Button(label="确定")
        self.ok_button.get_style_context().add_class("suggested-action")
        self.ok_button.connect("clicked", self._ok)
        footer.pack_end(self.ok_button, False, False, 0)
        self.apply_button = Gtk.Button(label="应用")
        self.apply_button.connect("clicked", self._apply)
        footer.pack_end(self.apply_button, False, False, 0)

        self._show_state(DEFAULT_STATE)
        self.connect("destroy", self._on_destroy)
        GLib.idle_add(self._load)

    @staticmethod
    def _new_page():
        scroller = Gtk.ScrolledWindow()
        scroller.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        content = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=18)
        content.set_border_width(24)
        scroller.add(content)
        return scroller, content

    @staticmethod
    def _new_section(title):
        frame = Gtk.Frame(label=title)
        grid = Gtk.Grid(column_spacing=24, row_spacing=12)
        grid.set_border_width(14)
        frame.add(grid)
        frame._cassotis_grid = grid
        return frame

    @staticmethod
    def _redirect_combo_scroll(combo, event):
        parent = combo.get_parent()
        while parent is not None and not isinstance(parent, Gtk.ScrolledWindow):
            parent = parent.get_parent()
        if parent is None:
            return True

        adjustment = parent.get_vadjustment()
        step = adjustment.get_step_increment()
        if step <= 0:
            step = 40.0
        if event.direction == Gdk.ScrollDirection.UP:
            delta = -step * 3
        elif event.direction == Gdk.ScrollDirection.DOWN:
            delta = step * 3
        elif event.direction == Gdk.ScrollDirection.SMOOTH:
            delta = getattr(event, "delta_y", 0.0) * step * 3
        else:
            return True

        lower = adjustment.get_lower()
        upper = max(lower, adjustment.get_upper() - adjustment.get_page_size())
        adjustment.set_value(
            min(upper, max(lower, adjustment.get_value() + delta))
        )
        return True

    @staticmethod
    def _protect_combo_from_scroll(combo):
        combo.add_events(
            Gdk.EventMask.SCROLL_MASK | Gdk.EventMask.SMOOTH_SCROLL_MASK
        )
        combo.connect("scroll-event", SettingsWindow._redirect_combo_scroll)
        return combo

    @staticmethod
    def _combo(values):
        combo = Gtk.ComboBoxText()
        for index, value in enumerate(values):
            combo.append(str(index), value)
        combo.set_hexpand(True)
        return SettingsWindow._protect_combo_from_scroll(combo)

    @staticmethod
    def _choice_combo(choices):
        combo = Gtk.ComboBoxText()
        for value, caption in choices:
            combo.append(str(value), caption)
        combo.set_hexpand(True)
        return SettingsWindow._protect_combo_from_scroll(combo)

    @staticmethod
    def _add_row(frame, row, label_text, widget):
        label = Gtk.Label(label=label_text)
        label.set_xalign(0)
        frame._cassotis_grid.attach(label, 0, row, 1, 1)
        frame._cassotis_grid.attach(widget, 1, row, 1, 1)

    def _build_general_page(self):
        page, content = self._new_page()
        general = self._new_section("输入")
        content.pack_start(general, False, False, 0)
        self.input_mode = self._combo(
            ("简体中文输入", "繁体中文输入", "英文输入")
        )
        self._add_row(general, 0, "输入模式", self.input_mode)
        self.pinyin_scheme = self._combo((*SCHEME_NAMES, "五笔混输（86）"))
        self._add_row(general, 1, "输入方案", self.pinyin_scheme)
        self.wubi_order = Gtk.CheckButton(label="结合前文调整五笔重码的首选")
        self.shuangpin_full_pinyin = Gtk.CheckButton(label="双拼显示全拼音节")
        self.scheme_options = Gtk.Stack()
        self.scheme_options.add_named(self.shuangpin_full_pinyin, "pinyin")
        self.scheme_options.add_named(self.wubi_order, "wubi")
        self.scheme_options.show_all()
        self._add_row(general, 4, "方案选项", self.scheme_options)
        self.emoji_candidates = Gtk.CheckButton(label="在匹配的词后显示 Emoji 表情")
        self._add_row(general, 5, "表情", self.emoji_candidates)
        self.reading_hint = Gtk.CheckButton(label="生僻字后显示拼音")
        self.reading_hint.set_tooltip_text("标注五笔生僻字和模糊音匹配的单字")
        self._add_row(general, 6, "注音", self.reading_hint)
        self.pinyin_scheme.connect("changed", self._scheme_changed)
        self.input_mode.connect("changed", self._input_mode_changed)
        self.auto_english = Gtk.CheckButton(label="识别英文单词，空格上屏")
        self.auto_english.set_halign(Gtk.Align.START)
        self._add_row(general, 2, "英文单词", self.auto_english)
        self.full_width = Gtk.CheckButton(label="使用全角字符")
        self.full_width.set_halign(Gtk.Align.START)
        self._add_row(general, 3, "字符宽度", self.full_width)

        typography = self._new_section("标点")
        content.pack_start(typography, False, False, 0)
        self.punctuation = self._combo(("中文标点", "英文标点"))
        self._add_row(typography, 0, "标点", self.punctuation)
        self.decimal_period = Gtk.CheckButton(label="数字后句号使用小数点")
        self.decimal_period.set_halign(Gtk.Align.START)
        self._add_row(typography, 1, "小数点", self.decimal_period)
        self.ascii_symbols = Gtk.Entry()
        self.ascii_symbols.set_tooltip_text("列出的标点在中文标点、半角字符模式下使用半角")
        self.ascii_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
        self.ascii_box.pack_start(self.ascii_symbols, False, False, 0)
        buttons = Gtk.Box(spacing=8)
        preset = Gtk.Button(label="Markdown 预设")
        preset.connect("clicked", lambda _button:
                       self.ascii_symbols.set_text(MARKDOWN_ASCII_SYMBOLS))
        clear = Gtk.Button(label="清空例外")
        clear.connect("clicked", lambda _button: self.ascii_symbols.set_text(""))
        buttons.pack_start(preset, False, False, 0)
        buttons.pack_start(clear, False, False, 0)
        self.ascii_box.pack_start(buttons, False, False, 0)
        self._add_row(typography, 2, "半角标点", self.ascii_box)
        self.punctuation.connect("changed", self._update_ascii_sensitivity)
        self.full_width.connect("toggled", self._update_ascii_sensitivity)

        programs = self._new_section("按程序切换")
        content.pack_start(programs, False, False, 0)
        self.english_programs = Gtk.Entry()
        self.english_programs.set_placeholder_text("程序名用逗号隔开，留空则不自动切换")
        self._add_row(programs, 0, "自动切英文", self.english_programs)
        self.remember_mode = Gtk.CheckButton(label="每个程序分别记住中/英")
        self._add_row(programs, 1, "模式记忆", self.remember_mode)
        self._add_row(programs, 2, "说明", Gtk.Label(
            label="用逗号隔开程序名，如 konsole,kitty。@terminal 表示未提供程序名的终端。记忆在输入法服务退出后清除。",
            xalign=0, wrap=True))
        return page

    def _scheme_changed(self, *_args):
        mixed = self._combo_value(self.pinyin_scheme) == WUBI_SCHEME
        self.scheme_options.set_visible_child_name("wubi" if mixed else "pinyin")
        self.wubi_order.set_sensitive(mixed)
        self.shuangpin_full_pinyin.set_sensitive(
            not mixed and self._combo_value(self.pinyin_scheme) != 0)
        if mixed and self._combo_value(self.input_mode) == 1:
            self._set_combo_value(self.input_mode, 0)

    def _input_mode_changed(self, *_args):
        if self._combo_value(self.input_mode) == 1 and self._combo_value(self.pinyin_scheme) == WUBI_SCHEME:
            self._set_combo_value(self.pinyin_scheme, 0)

    def _update_ascii_sensitivity(self, *_args):
        self.ascii_box.set_sensitive(self._combo_value(self.punctuation) == 0
                                     and not self.full_width.get_active())

    def _build_appearance_page(self):
        page, content = self._new_page()
        candidate = self._new_section("候选窗口")
        content.pack_start(candidate, False, False, 0)
        self.candidate_page_size = self._choice_combo(
            tuple((size, str(size)) for size in range(3, 10))
        )
        self._add_row(candidate, 0, "每页候选", self.candidate_page_size)
        self.candidate_layout = self._combo(CANDIDATE_LAYOUTS)
        self._add_row(candidate, 1, "候选布局", self.candidate_layout)
        hint = Gtk.Label(label="自动：候选过长或有补全时竖排。\n"
                         "固定横排：长文本在项内换行，Tab 补全显示在末项。\n"
                         "固定竖排：候选与补全从上到下排列。")
        hint.set_xalign(0)
        hint.set_line_wrap(True)
        content.pack_start(hint, False, False, 0)
        return page

    def _build_fuzzy_page(self):
        page, content = self._new_page()
        frame = Gtk.Frame(label="受控模糊音")
        content.pack_start(frame, False, False, 0)
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12)
        box.set_border_width(14)
        frame.add(box)
        self.fuzzy_enabled = Gtk.CheckButton(label="启用模糊音")
        self.fuzzy_enabled.connect("toggled", self._update_fuzzy_sensitivity)
        box.pack_start(self.fuzzy_enabled, False, False, 0)
        self.fuzzy_grid = Gtk.Grid(column_spacing=36, row_spacing=10)
        box.pack_start(self.fuzzy_grid, False, False, 0)
        self.fuzzy_checks = []
        for index, name in enumerate(FUZZY_RULES):
            check = Gtk.CheckButton(label=name)
            self.fuzzy_grid.attach(check, index % 2, index // 2, 1, 1)
            self.fuzzy_checks.append(check)
        return page

    def _build_keys_page(self):
        page, content = self._new_page()
        paging = self._new_section("候选翻页")
        content.pack_start(paging, False, False, 0)
        self.page_keys = self._combo(PAGE_KEY_SCHEMES)
        self.page_keys.connect("changed", self._page_keys_changed)
        self._add_row(paging, 0, "按键方案", self.page_keys)
        self.page_previous = Gtk.Label(label="-")
        self.page_previous.set_xalign(0)
        self._add_row(paging, 1, "上一页", self.page_previous)
        self.page_next = Gtk.Label(label="=")
        self.page_next.set_xalign(0)
        self._add_row(paging, 2, "下一页", self.page_next)

        selection = self._new_section("二三候选")
        content.pack_start(selection, False, False, 0)
        self.second_third_keys = self._combo(SECOND_THIRD_KEYS)
        self.second_third_keys.connect("changed", self._candidate_keys_changed)
        self._add_row(selection, 0, "快捷键", self.second_third_keys)
        selection_hint = Gtk.Label(
            label="选择当前页的第二、第三候选。翻页使用的按键不在列表中。",
            xalign=0, wrap=True)
        self._add_row(selection, 1, "说明", selection_hint)
        self.wubi_auto_commit = Gtk.CheckButton(label="四码只有一个五笔候选时自动上屏")
        self._add_row(selection, 2, "五笔上屏", self.wubi_auto_commit)

        character = self._new_section("以词取字")
        content.pack_start(character, False, False, 0)
        self.character_keys = self._combo(SELECT_CHARACTER_KEYS)
        self._add_row(character, 0, "快捷键", self.character_keys)
        self._add_row(character, 1, "说明", Gtk.Label(
            label="上屏当前候选的首字或尾字。翻页和二三候选使用的按键不在列表中。",
            xalign=0, wrap=True))

        completion = self._new_section("一键补全")
        content.pack_start(completion, False, False, 0)
        self.completion_key = self._combo(COMPLETION_KEYS)
        self.completion_key.connect("changed", self._completion_key_changed)
        self._add_row(completion, 0, "快捷键", self.completion_key)
        self.tab_memory = Gtk.CheckButton(label="根据反复输入的内容提供补全")
        self._add_row(completion, 1, "输入记忆", self.tab_memory)
        self._add_row(completion, 2, "说明", Gtk.Label(
            label="按补全键接受整条提示；按 Shift 加补全键只取下一个词。Tab 用作补全时不能同时用于翻页。",
            xalign=0, wrap=True))
        return page

    def _build_shortcuts_page(self):
        page, content = self._new_page()
        shortcuts = self._new_section("功能快捷键")
        content.pack_start(shortcuts, False, False, 0)
        header = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        header.pack_start(Gtk.Label(label="启用"), False, False, 0)
        modifier_header = Gtk.Label(label="修饰键")
        modifier_header.set_xalign(0)
        key_header = Gtk.Label(label="按键")
        key_header.set_xalign(0)
        header.pack_start(modifier_header, True, True, 0)
        header.pack_start(key_header, True, True, 0)
        self._add_row(shortcuts, 0, "功能", header)
        for row, (prefix, caption) in enumerate(SHORTCUTS, start=1):
            editor = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
            modifier = self._choice_combo(MODIFIER_CHOICES)
            key = self._choice_combo(tuple(choice for choice in KEY_CHOICES
                                           if prefix == "input_mode" or choice[0] != 0x11))
            enabled = Gtk.CheckButton()
            enabled.connect("toggled", self._shortcut_enabled_changed, modifier, key)
            editor.pack_start(enabled, False, False, 0)
            editor.pack_start(modifier, True, True, 0)
            editor.pack_start(key, True, True, 0)
            self.shortcut_widgets[prefix] = (modifier, key, enabled)
            self._add_row(shortcuts, row, caption, editor)
        shortcut_hint = Gtk.Label(
            label="启用的快捷键不可重复。取消启用会保留原按键配置。无修饰键时可选 Shift 或 F1-F24；中英文切换还可单独使用 Ctrl，松开时生效。"
        )
        shortcut_hint.set_xalign(0)
        shortcut_hint.set_line_wrap(True)
        shortcut_hint.get_style_context().add_class("dim-label")
        content.pack_start(shortcut_hint, False, False, 0)
        return page

    def _shortcut_enabled_changed(self, enabled, modifier, key):
        modifier.set_sensitive(enabled.get_active())
        key.set_sensitive(enabled.get_active())

    def _build_phrases_page(self):
        content = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12)
        content.set_border_width(24)
        description = Gtk.Label(
            label="完整输入缩写后，在一键补全行显示内容，按 Tab（或已设置的 `）上屏。\n"
                  "同一缩写只使用第一条，不区分大小写。单行四字以内的短语还可设为首选，按空格上屏。",
            xalign=0, wrap=True)
        content.pack_start(description, False, False, 0)
        self.phrase_store = Gtk.ListStore(str, str, str, bool, bool)
        self.phrase_tree = Gtk.TreeView(model=self.phrase_store)
        self.phrase_tree.set_search_column(0)
        renderer = Gtk.CellRendererText()
        self.phrase_tree.append_column(Gtk.TreeViewColumn("缩写", renderer, text=0))
        renderer = Gtk.CellRendererText(ellipsize=Pango.EllipsizeMode.END)
        column = Gtk.TreeViewColumn("内容", renderer, text=2)
        column.set_expand(True)
        column.set_sizing(Gtk.TreeViewColumnSizing.FIXED)
        self.phrase_tree.append_column(column)
        toggle = Gtk.CellRendererToggle()
        toggle.connect("toggled", self._toggle_phrase_candidate)
        self.phrase_tree.append_column(Gtk.TreeViewColumn("首选", toggle, active=3, activatable=4, sensitive=4))
        self.phrase_tree.connect("row-activated", lambda *_: self._edit_phrase(False))
        scroller = Gtk.ScrolledWindow()
        scroller.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        scroller.add(self.phrase_tree)
        content.pack_start(scroller, True, True, 0)
        toolbar = Gtk.Box(spacing=8)
        for label, action in (
            ("新增", lambda *_: self._edit_phrase(True)),
            ("编辑", lambda *_: self._edit_phrase(False)),
            ("删除", self._delete_phrase),
            ("上移", lambda *_: self._move_phrase(-1)),
            ("下移", lambda *_: self._move_phrase(1)),
            ("导入…", lambda *_: self._phrase_file(False)),
            ("导出…", lambda *_: self._phrase_file(True)),
        ):
            button = Gtk.Button(label=label)
            button.connect("clicked", action)
            toolbar.pack_start(button, False, False, 0)
        content.pack_start(toolbar, False, False, 0)
        self.phrase_warning = Gtk.Label(xalign=0, wrap=True)
        content.pack_start(self.phrase_warning, False, False, 0)
        return content

    def _toggle_phrase_candidate(self, _renderer, path):
        row = self.phrase_store[path]
        if row[4]:
            row[3] = not row[3]

    def _phrase_rows(self):
        return [[row[0], row[1], True] if row[3] else [row[0], row[1]]
                for row in self.phrase_store]

    def _set_phrase_rows(self, rows):
        rows = validate_custom_phrases(rows)
        self.phrase_store.clear()
        for row in rows:
            key, text = row[:2]
            self.phrase_store.append([key, text, phrase_preview(text), len(row) == 3,
                                      phrase_candidate_allowed(text)])
        self._update_phrase_warning()

    def _update_phrase_warning(self):
        keys = [row[0] for row in self.phrase_store]
        duplicates = len(keys) - len(set(keys))
        message = f"{len(keys)}/1024 条；点击“应用”后生效。"
        if duplicates:
            message += f" 有 {duplicates} 条重复缩写被前面的条目遮盖，可调整顺序。"
        self.phrase_warning.set_text(message)

    def _edit_phrase(self, create):
        model, selected = self.phrase_tree.get_selection().get_selected()
        if not create and selected is None:
            return
        if create and len(model) >= 1024:
            self.status.set_text("最多可保存 1024 条短语")
            return
        dialog = Gtk.Dialog(title="新增短语" if create else "编辑短语",
                            transient_for=self, modal=True)
        dialog.add_button("取消", Gtk.ResponseType.CANCEL)
        dialog.add_button("保存", Gtk.ResponseType.ACCEPT)
        dialog.set_default_size(540, 340)
        box = dialog.get_content_area()
        box.set_border_width(16)
        box.set_spacing(8)
        box.pack_start(Gtk.Label(label="缩写（1–32 个英文字母）", xalign=0), False, False, 0)
        key_entry = Gtk.Entry(max_length=32)
        box.pack_start(key_entry, False, False, 0)
        box.pack_start(Gtk.Label(label="内容（保留空格、换行和 Tab，不执行宏）", xalign=0),
                       False, False, 0)
        editor = Gtk.TextView(wrap_mode=Gtk.WrapMode.WORD_CHAR)
        scroller = Gtk.ScrolledWindow()
        scroller.add(editor)
        box.pack_start(scroller, True, True, 0)
        candidate = Gtk.CheckButton(label="作为首选（单行，最多四个字）")
        box.pack_start(candidate, False, False, 0)

        def update_candidate(buffer):
            allowed = phrase_candidate_allowed(buffer.get_text(*buffer.get_bounds(), True))
            candidate.set_sensitive(allowed)
            if not allowed:
                candidate.set_active(False)

        editor.get_buffer().connect("changed", update_candidate)
        update_candidate(editor.get_buffer())
        error_label = Gtk.Label(xalign=0, wrap=True)
        box.pack_start(error_label, False, False, 0)
        if not create:
            key_entry.set_text(model[selected][0])
            editor.get_buffer().set_text(model[selected][1])
            candidate.set_active(model[selected][3])
        dialog.show_all()
        while dialog.run() == Gtk.ResponseType.ACCEPT:
            buffer = editor.get_buffer()
            text = buffer.get_text(*buffer.get_bounds(), True)
            try:
                key, text = validate_custom_phrases([[key_entry.get_text(), text]])[0]
            except ControlError as error:
                error_label.set_text(str(error))
                continue
            row = [key, text, phrase_preview(text), candidate.get_active(),
                   phrase_candidate_allowed(text)]
            if create:
                selected = model.append(row)
            else:
                model[selected] = row
            self.phrase_tree.get_selection().select_iter(selected)
            self._update_phrase_warning()
            break
        dialog.destroy()

    def _delete_phrase(self, _button):
        model, selected = self.phrase_tree.get_selection().get_selected()
        if selected is not None:
            model.remove(selected)
            self._update_phrase_warning()

    def _move_phrase(self, direction):
        model, selected = self.phrase_tree.get_selection().get_selected()
        if selected is None:
            return
        index = model.get_path(selected).get_indices()[0] + direction
        if 0 <= index < len(model):
            model.swap(selected, model.get_iter(Gtk.TreePath.new_from_indices([index])))
            self._update_phrase_warning()

    def _phrase_file(self, export):
        dialog = Gtk.FileChooserDialog(
            title="导出自定义短语" if export else "导入自定义短语（替换当前列表）",
            transient_for=self,
            action=Gtk.FileChooserAction.SAVE if export else Gtk.FileChooserAction.OPEN)
        dialog.add_button("取消", Gtk.ResponseType.CANCEL)
        dialog.add_button("导出" if export else "导入", Gtk.ResponseType.ACCEPT)
        if export:
            dialog.set_do_overwrite_confirmation(True)
            dialog.set_current_name("custom_phrases.json")
        file_filter = Gtk.FileFilter()
        file_filter.set_name("JSON (*.json)")
        file_filter.add_pattern("*.json")
        dialog.add_filter(file_filter)
        path = dialog.get_filename() if dialog.run() == Gtk.ResponseType.ACCEPT else None
        dialog.destroy()
        if not path:
            return
        try:
            if export:
                data = phrases_json(self._phrase_rows())
                with open(path, "w", encoding="utf-8", newline="\n") as output:
                    output.write(data + "\n")
                self.status.set_text("自定义短语已导出")
            else:
                with open(path, "rb") as source:
                    data = source.read(CUSTOM_PHRASES_MAX_JSON + 1)
                if len(data) > CUSTOM_PHRASES_MAX_JSON:
                    raise ControlError("短语文件过大")
                rows = parse_phrases(data.decode("utf-8-sig"))
                confirm = Gtk.MessageDialog(transient_for=self, modal=True,
                    message_type=Gtk.MessageType.QUESTION, buttons=Gtk.ButtonsType.NONE,
                    text=f"用导入的 {len(rows)} 条短语替换当前列表吗？")
                confirm.add_button("取消", Gtk.ResponseType.CANCEL)
                confirm.add_button("替换", Gtk.ResponseType.ACCEPT)
                accepted = confirm.run() == Gtk.ResponseType.ACCEPT
                confirm.destroy()
                if accepted:
                    self._set_phrase_rows(rows)
                    self.status.set_text("已导入，点击“应用”后生效")
        except (OSError, UnicodeError, ControlError) as error:
            self.status.set_text(f"操作失败：{error}")

    def _build_advanced_page(self):
        page, content = self._new_page()
        diagnostics = self._new_section("诊断")
        self.debug_mode = Gtk.CheckButton(label="在候选注释中显示调试信息")
        self.debug_mode.set_halign(Gtk.Align.START)
        self._add_row(diagnostics, 0, "调试模式", self.debug_mode)

        data = self._new_section("用户数据")
        content.pack_start(data, False, False, 0)
        data_path = Gtk.Label(label=default_data_directory())
        data_path.set_xalign(0)
        data_path.set_ellipsize(Pango.EllipsizeMode.MIDDLE)
        data_path.set_selectable(True)
        self._add_row(data, 0, "数据目录", data_path)
        actions = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=10)
        open_button = Gtk.Button(label="打开数据目录")
        open_button.connect("clicked", self._open_data_directory)
        actions.pack_start(open_button, False, False, 0)
        self.clear_user_button = Gtk.Button(label="清空用户词库")
        self.clear_user_button.get_style_context().add_class("destructive-action")
        self.clear_user_button.connect("clicked", self._clear_user_dictionary)
        actions.pack_start(self.clear_user_button, False, False, 0)
        self.import_user_button = Gtk.Button(label="导入输入频次")
        self.import_user_button.connect("clicked", self._import_user_words)
        actions.pack_start(self.import_user_button, False, False, 0)
        self._add_row(data, 1, "操作", actions)
        manage = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=10)
        self.manage_words_button = Gtk.Button(label="管理用户词")
        self.manage_words_button.connect("clicked", self._manage_learned_words)
        manage.pack_start(self.manage_words_button, False, False, 0)
        self.export_words_button = Gtk.Button(label="导出用户词库")
        self.export_words_button.connect("clicked", self._export_learned_words)
        manage.pack_start(self.export_words_button, False, False, 0)
        self._add_row(data, 2, "已学词", manage)
        warning = Gtk.Label(
            label="清空操作会删除本地用户词、导入的输入频次和相关学习记录，且无法撤销。"
        )
        warning.set_xalign(0)
        warning.set_line_wrap(True)
        self._add_row(data, 3, "说明", warning)
        content.pack_start(diagnostics, False, False, 0)
        return page

    def _update_fuzzy_sensitivity(self, _widget=None):
        self.fuzzy_grid.set_sensitive(self.fuzzy_enabled.get_active())

    def _completion_key_changed(self, _widget=None):
        self._candidate_keys_changed()

    def _page_keys_changed(self, _widget=None):
        self._candidate_keys_changed()

    def _candidate_keys_changed(self, *_args):
        if getattr(self, "_updating_keys", False):
            return
        self._updating_keys = True
        try:
            def refill(combo, captions, allowed):
                selected = self._combo_value(combo)
                combo.remove_all()
                for index in allowed:
                    combo.append(str(index), captions[index])
                self._set_combo_value(combo, selected)
                return self._combo_value(combo)

            page = refill(self.page_keys, PAGE_KEY_SCHEMES,
                          [i for i in (0, 1, 2, 4, 3)
                           if i != 3 or self._combo_value(self.completion_key) == 1])
            used = {PAGE_PAIRS[page]} - {None}
            pick = refill(self.second_third_keys, SECOND_THIRD_KEYS,
                          [i for i, pair in enumerate(SECOND_PAIRS) if pair not in used])
            if pick:
                used.add(SECOND_PAIRS[pick])
            refill(self.character_keys, SELECT_CHARACTER_KEYS,
                   [i for i, pair in enumerate(CHARACTER_PAIRS) if pair not in used])
            previous, next_key = PAGE_KEY_PREVIEWS[page]
            self.page_previous.set_text(previous)
            self.page_next.set_text(next_key)
        finally:
            self._updating_keys = False

    @staticmethod
    def _set_combo_value(combo, value):
        if not combo.set_active_id(str(value)):
            combo.set_active(0)

    @staticmethod
    def _combo_value(combo):
        active_id = combo.get_active_id()
        return int(active_id) if active_id is not None else -1

    def _show_state(self, state):
        self._set_phrase_rows(state.get("custom_phrases", []))
        self.loaded_state = dict(state)
        self.current_dictionary_variant = state["dictionary_variant"]
        if state["input_mode"] == 1:
            self._set_combo_value(self.input_mode, 2)
        else:
            self._set_combo_value(
                self.input_mode, self.current_dictionary_variant
            )
        self._set_combo_value(self.pinyin_scheme, WUBI_SCHEME if state["wubi_mixed"] else state["pinyin_scheme"])
        self.wubi_order.set_active(bool(state["wubi_context_order"]))
        self.tab_memory.set_active(bool(state["tab_memory"]))
        self.emoji_candidates.set_active(bool(state["emoji_candidates"]))
        self.shuangpin_full_pinyin.set_active(bool(state["shuangpin_full_pinyin"]))
        self.wubi_auto_commit.set_active(bool(state["wubi_auto_commit"]))
        self.reading_hint.set_active(bool(state["candidate_reading_hint"]))
        self.remember_mode.set_active(bool(state["remember_program_mode"]))
        self.english_programs.set_text(state["english_programs"])
        self._scheme_changed()
        self.fuzzy_enabled.set_active(bool(state["fuzzy_pinyin_enabled"]))
        for index, check in enumerate(self.fuzzy_checks):
            check.set_active(bool(state["fuzzy_pinyin_rules"] & (1 << index)))
        self.full_width.set_active(bool(state["full_width_mode"]))
        self.decimal_period.set_active(bool(state["decimal_period_after_digit"]))
        self.auto_english.set_active(bool(state["auto_english"]))
        self.ascii_symbols.set_text(state["punctuation_ascii_symbols"])
        self._set_combo_value(
            self.punctuation,
            0 if state["punctuation_full_width"] else 1,
        )
        self._set_combo_value(
            self.candidate_page_size, state["candidate_page_size"]
        )
        self._set_combo_value(self.candidate_layout, state["candidate_layout"])
        self._set_combo_value(
            self.completion_key, state["one_key_completion_key"]
        )
        self._candidate_keys_changed()
        self._set_combo_value(self.page_keys, state["candidate_page_key_scheme"])
        self.debug_mode.set_active(bool(state["debug_mode"]))
        self._set_combo_value(self.second_third_keys, state["second_third_candidate_keys"])
        self._set_combo_value(self.character_keys, state["select_character_keys"])
        for index, (prefix, _caption) in enumerate(SHORTCUTS):
            modifier, key, enabled = self.shortcut_widgets[prefix]
            self._set_combo_value(
                modifier, state[f"shortcut_{prefix}_modifiers"]
            )
            self._set_combo_value(key, state[f"shortcut_{prefix}_key"])
            enabled.set_active(not state["shortcut_disabled_mask"] & (1 << index))
            self._shortcut_enabled_changed(enabled, modifier, key)
        self._update_fuzzy_sensitivity()
        self._update_ascii_sensitivity()

    def _collect_state(self):
        mask = 0
        for index, check in enumerate(self.fuzzy_checks):
            if check.get_active():
                mask |= 1 << index
        # Preserve fields added by a newer service so this UI cannot reset
        # settings it does not yet understand.
        selected_input_mode = self._combo_value(self.input_mode)
        if selected_input_mode == 0:
            input_mode = 0
            dictionary_variant = 0
        elif selected_input_mode == 1:
            input_mode = 0
            dictionary_variant = 1
        else:
            input_mode = 1
            dictionary_variant = self.current_dictionary_variant
        scheme = self._combo_value(self.pinyin_scheme)
        changes = {
            "input_mode": input_mode,
            "dictionary_variant": 0 if scheme == WUBI_SCHEME else dictionary_variant,
            "pinyin_scheme": 0 if scheme == WUBI_SCHEME else scheme,
            "wubi_mixed": int(scheme == WUBI_SCHEME),
            "wubi_context_order": int(self.wubi_order.get_active()),
            "tab_memory": int(self.tab_memory.get_active()),
            "emoji_candidates": int(self.emoji_candidates.get_active()),
            "shuangpin_full_pinyin": int(self.shuangpin_full_pinyin.get_active()),
            "wubi_auto_commit": int(self.wubi_auto_commit.get_active()),
            "candidate_reading_hint": int(self.reading_hint.get_active()),
            "remember_program_mode": int(self.remember_mode.get_active()),
            "english_programs": self.english_programs.get_text().strip(),
            "fuzzy_pinyin_enabled": int(self.fuzzy_enabled.get_active()),
            "fuzzy_pinyin_rules": mask,
            "full_width_mode": int(self.full_width.get_active()),
            "decimal_period_after_digit": int(self.decimal_period.get_active()),
            "auto_english": int(self.auto_english.get_active()),
            "punctuation_full_width": int(
                self._combo_value(self.punctuation) == 0
            ),
            "candidate_page_key_scheme": self._combo_value(self.page_keys),
            "one_key_completion_key": self._combo_value(self.completion_key),
            "second_third_candidate_keys": self._combo_value(self.second_third_keys),
            "select_character_keys": self._combo_value(self.character_keys),
            "candidate_page_size": self._combo_value(
                self.candidate_page_size
            ),
            "debug_mode": int(self.debug_mode.get_active()),
            "candidate_layout": self._combo_value(self.candidate_layout),
            "custom_phrases": self._phrase_rows(),
        }
        if changes["punctuation_full_width"] and not changes["full_width_mode"]:
            if any(not normalize_ascii_symbols(char)
                   for char in self.ascii_symbols.get_text()):
                raise ControlError("半角标点列表只能包含英文标点")
            changes["punctuation_ascii_symbols"] = normalize_ascii_symbols(
                self.ascii_symbols.get_text())
        changes["shortcut_disabled_mask"] = 0
        for index, (prefix, _caption) in enumerate(SHORTCUTS):
            modifier, key, enabled = self.shortcut_widgets[prefix]
            if not enabled.get_active():
                changes["shortcut_disabled_mask"] |= 1 << index
            changes[f"shortcut_{prefix}_modifiers"] = self._combo_value(modifier)
            changes[f"shortcut_{prefix}_key"] = self._combo_value(key)
        return merge_visible_state(self.loaded_state, changes)

    def _set_busy(self, busy, message):
        self.page_area.set_sensitive(not busy)
        self.defaults_button.set_sensitive(not busy)
        self.apply_button.set_sensitive(not busy)
        self.ok_button.set_sensitive(not busy)
        self.cancel_button.set_sensitive(not busy)
        self.clear_user_button.set_sensitive(not busy)
        self.status.set_text(message)

    def _run_operation(self, operation, pending_message,
                       success_message, failure_prefix,
                       close_on_success=False):
        self.operation_serial += 1
        serial = self.operation_serial
        self._set_busy(True, pending_message)
        worker = threading.Thread(
            target=self._operation_worker,
            args=(serial, operation, success_message, failure_prefix,
                  close_on_success),
            daemon=True,
        )
        worker.start()

    def _operation_worker(self, serial, operation,
                          success_message, failure_prefix,
                          close_on_success):
        try:
            state = operation()
            error = None
        except ControlError as exception:
            state = None
            error = str(exception)
        except Exception as exception:  # Keep GTK alive on IPC bugs.
            state = None
            error = str(exception)
        GLib.idle_add(
            self._finish_operation,
            serial,
            state,
            error,
            success_message,
            failure_prefix,
            close_on_success,
        )

    def _finish_operation(self, serial, state, error,
                          success_message, failure_prefix,
                          close_on_success):
        if self.closed or serial != self.operation_serial:
            return GLib.SOURCE_REMOVE
        self._set_busy(False, "")
        if error is None:
            success_message = state.pop("_operation_message", success_message)
            learned_words = state.pop("_learned_words", None)
            if state:
                self._show_state(state)
            if close_on_success:
                self.close()
            else:
                self.status.set_text(success_message)
            if learned_words is not None:
                self._show_learned_words(learned_words)
        else:
            self.status.set_text(f"{failure_prefix}：{error}")
        return GLib.SOURCE_REMOVE

    def _load(self):
        self._run_operation(
            lambda: get_state(self.control_path),
            "正在读取当前设置…",
            "",
            "读取失败",
        )
        return GLib.SOURCE_REMOVE

    def _apply(self, _button):
        self._apply_changes(False)

    def _ok(self, _button):
        self._apply_changes(True)

    def _apply_changes(self, close_on_success):
        try:
            state = self._collect_state()
        except ControlError as error:
            self.status.set_text(f"应用失败：{error}")
            return
        self._run_operation(
            lambda: set_state(self.control_path, state),
            "正在应用设置…",
            "设置已应用",
            "应用失败",
            close_on_success,
        )

    def _restore_defaults(self, _button):
        keys = PAGE_DEFAULT_KEYS.get(self.pages.get_visible_child_name(), ())
        if not keys:
            self.status.set_text("当前页没有可恢复的跨平台设置")
            return
        caption = self.pages.child_get_property(self.pages.get_visible_child(), "title")
        dialog = Gtk.MessageDialog(
            transient_for=self,
            modal=True,
            message_type=Gtk.MessageType.QUESTION,
            buttons=Gtk.ButtonsType.NONE,
            text=f"要恢复“{caption}”页的默认设置吗？",
        )
        dialog.add_button("取消", Gtk.ResponseType.CANCEL)
        dialog.add_button("恢复默认", Gtk.ResponseType.ACCEPT)
        response = dialog.run()
        dialog.destroy()
        if response != Gtk.ResponseType.ACCEPT:
            return
        try:
            state = self._collect_state()
        except ControlError as error:
            self.status.set_text(f"恢复默认失败：{error}")
            return
        for key in keys:
            state[key] = DEFAULT_STATE[key]
        self._show_state(validate_state(state))
        self.status.set_text(
            f"已载入“{caption}”页默认值，点击“应用”后生效"
        )

    def _cancel(self, _button):
        self.close()

    def _open_data_directory(self, _button):
        path = default_data_directory()
        try:
            os.makedirs(path, exist_ok=True)
            Gio.AppInfo.launch_default_for_uri(
                Gio.File.new_for_path(path).get_uri(), None
            )
            self.status.set_text("已打开数据目录")
        except (OSError, GLib.Error) as error:
            self.status.set_text(f"打开数据目录失败：{error}")

    def _clear_user_dictionary(self, _button):
        dialog = Gtk.MessageDialog(
            transient_for=self,
            modal=True,
            message_type=Gtk.MessageType.WARNING,
            buttons=Gtk.ButtonsType.NONE,
            text="确定要清空用户词库吗？",
        )
        dialog.format_secondary_text(
            "此操作将删除此前记住的本地用户词、导入的输入频次和相关学习记录，且无法撤销。"
        )
        dialog.add_button("取消", Gtk.ResponseType.CANCEL)
        dialog.add_button("清空", Gtk.ResponseType.ACCEPT)
        response = dialog.run()
        dialog.destroy()
        if response != Gtk.ResponseType.ACCEPT:
            return
        self._run_operation(
            lambda: clear_user_dictionary(self.control_path),
            "正在清空用户词库…",
            "用户词库已清空",
            "清空失败",
        )

    def _import_user_words(self, _button):
        dialog = Gtk.MessageDialog(
            transient_for=self, modal=True, message_type=Gtk.MessageType.WARNING,
            buttons=Gtk.ButtonsType.NONE, text="导入自己的输入频次？",
        )
        dialog.format_secondary_text(
            "把文件里的词按使用次数记入用户词库，当作自己的选词习惯，只影响本机。\n\n"
            "文本文件（.txt、.csv 或 .tsv，UTF-8、UTF-16 或 GBK 编码，最大 16 MiB），"
            "每行一个词：词、拼音、次数，用逗号或 Tab 分隔，次数可以省略。例如：\n\n"
            "知识,zhishi,120\n哪些,naxie,86\n输入法,shurufa\n\n"
            "批量导入也可能带来负面效果：人名、昵称、打错的词或不再使用的旧词，"
            "可能按导出的次数排到同音常用词前面。请先检查文件。\n\n"
            "导入后可在“管理用户词”中删除指定词条；清空词库会同时删除平时积累的学习记录。"
            "继续并选择文件吗？"
        )
        dialog.add_button("取消", Gtk.ResponseType.CANCEL)
        dialog.add_button("继续", Gtk.ResponseType.ACCEPT)
        dialog.set_default_response(Gtk.ResponseType.CANCEL)
        response = dialog.run()
        dialog.destroy()
        if response != Gtk.ResponseType.ACCEPT:
            return
        picker = Gtk.FileChooserDialog(
            title="选择词频文件", transient_for=self, action=Gtk.FileChooserAction.OPEN,
        )
        picker.add_buttons("取消", Gtk.ResponseType.CANCEL, "导入", Gtk.ResponseType.ACCEPT)
        file_filter = Gtk.FileFilter()
        file_filter.set_name("词频文件（.txt / .csv / .tsv）")
        for pattern in ("*.txt", "*.csv", "*.tsv"):
            file_filter.add_pattern(pattern)
        picker.add_filter(file_filter)
        all_files = Gtk.FileFilter()
        all_files.set_name("所有文件")
        all_files.add_pattern("*")
        picker.add_filter(all_files)
        response = picker.run()
        path = picker.get_filename()
        picker.destroy()
        if response != Gtk.ResponseType.ACCEPT or not path:
            return
        self._run_operation(
            lambda: import_user_words(self.control_path, path),
            "正在导入输入频次，请稍候…", "输入频次已导入", "导入失败",
        )

    def _export_learned_words(self, _button):
        picker = Gtk.FileChooserDialog(title="导出用户词库", transient_for=self,
                                       action=Gtk.FileChooserAction.SAVE)
        picker.add_buttons("取消", Gtk.ResponseType.CANCEL, "导出", Gtk.ResponseType.ACCEPT)
        picker.set_current_name("cassotis-user-words.csv")
        picker.set_do_overwrite_confirmation(True)
        response = picker.run()
        path = picker.get_filename()
        picker.destroy()
        if response == Gtk.ResponseType.ACCEPT and path:
            if not path.lower().endswith((".csv", ".tsv", ".txt")):
                self.status.set_text("请使用 .csv、.tsv 或 .txt 文件名")
                return
            self._run_operation(lambda: export_learned_words(self.control_path, path),
                                "正在导出用户词库…", "导出完成", "导出失败")

    def _manage_learned_words(self, _button):
        self._run_operation(lambda: load_learned_words(self.control_path),
                            "正在读取用户词…", "已读取用户词", "读取失败")

    def _show_learned_words(self, rows):
        if not rows:
            self.status.set_text("尚无可管理的用户词（至少两个字、完整拼音）")
            return
        dialog = Gtk.Dialog(title="管理用户词", transient_for=self, modal=True)
        dialog.set_default_size(480, 380)
        dialog.add_button("关闭", Gtk.ResponseType.CLOSE)
        remove = dialog.add_button("删除所选词", Gtk.ResponseType.APPLY)
        remove.set_sensitive(False)
        area = dialog.get_content_area()
        area.set_border_width(10)
        area.set_spacing(8)
        search = Gtk.SearchEntry()
        search.set_placeholder_text("搜索词语或拼音前缀")
        area.pack_start(search, False, False, 0)
        model = Gtk.ListStore(str, str, int)
        for row in rows:
            model.append(row)
        filtered = model.filter_new()

        def matches(store, it, _data=None):
            query = search.get_text().strip().lower()
            return not query or query in store[it][0] or store[it][1].startswith(query)

        filtered.set_visible_func(matches)
        search.connect("search-changed", lambda *_: filtered.refilter())
        tree = Gtk.TreeView(model=filtered)
        for idx, title in enumerate(("词语", "拼音", "次数")):
            tree.append_column(Gtk.TreeViewColumn(title, Gtk.CellRendererText(), text=idx))
        selection = tree.get_selection()
        selection.set_mode(Gtk.SelectionMode.MULTIPLE)
        selection.connect("changed", lambda current: remove.set_sensitive(current.count_selected_rows() > 0))
        scroll = Gtk.ScrolledWindow()
        scroll.add(tree)
        area.pack_start(scroll, True, True, 0)
        dialog.show_all()
        while dialog.run() == Gtk.ResponseType.APPLY:
            selected_model, paths = selection.get_selected_rows()
            selected = [tuple(selected_model[path]) for path in paths]
            if not selected:
                continue
            confirm = Gtk.MessageDialog(transient_for=dialog, modal=True,
                                        message_type=Gtk.MessageType.QUESTION,
                                        buttons=Gtk.ButtonsType.NONE,
                                        text=f"删除这 {len(selected)} 个词的学习记录？")
            confirm.format_secondary_text("不会降低词库原有词条的排名，也不会删除其他读音的记录。")
            confirm.add_buttons("取消", Gtk.ResponseType.CANCEL, "删除", Gtk.ResponseType.ACCEPT)
            confirm.set_default_response(Gtk.ResponseType.CANCEL)
            accepted = confirm.run() == Gtk.ResponseType.ACCEPT
            confirm.destroy()
            if accepted:
                dialog.destroy()
                self._run_operation(lambda: forget_learned_words(self.control_path, selected),
                                    "正在删除所选词…", "已删除所选词", "删除失败")
                return
        dialog.destroy()

    def _on_destroy(self, _widget):
        self.closed = True
        self.operation_serial += 1


class SettingsApplication(Gtk.Application):
    def __init__(self, control_path, engine_path):
        super().__init__(application_id="org.cassotis.ime.Settings",
                         flags=Gio.ApplicationFlags.FLAGS_NONE)
        self.control_path = control_path
        self.engine_path = engine_path

    def do_activate(self):
        window = self.props.active_window
        if window is None:
            window = SettingsWindow(self, self.control_path, self.engine_path)
        window.show_all()
        window.present()


def main():
    parser = argparse.ArgumentParser(description="Cassotis IME settings")
    parser.add_argument("--control", default=default_control_path())
    parser.add_argument("--engine", default=default_engine_path())
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--check-ui", action="store_true")
    options = parser.parse_args()
    if options.check_ui:
        version = read_engine_version(options.engine)
        if not version:
            raise ControlError("无法从 cassotis-engine 读取版本号")
        state = dict(DEFAULT_STATE)
        state["future_setting"] = 37
        state["candidate_page_size"] = 5
        state["debug_mode"] = 1
        merged = merge_visible_state(state, {"pinyin_scheme": 2})
        if merged["future_setting"] != 37 or \
                merged["candidate_page_size"] != 5 or \
                merged["debug_mode"] != 1:
            raise ControlError("应用设置时重置了未修改状态")
        modifier_values = {value for value, _caption in MODIFIER_CHOICES}
        key_values = {value for value, _caption in KEY_CHOICES}
        if 7 not in modifier_values or \
                not {0x6A, 0x6B, 0x6D, 0x6E, 0x6F}.issubset(key_values):
            raise ControlError("快捷键选项没有与 Windows 版完整对齐")
        numpad_state = dict(DEFAULT_STATE)
        numpad_state["shortcut_settings_key"] = 0x6B
        numpad_state["shortcut_settings_modifiers"] = 7
        validate_state(numpad_state)
        disabled_state = dict(DEFAULT_STATE)
        disabled_state["shortcut_settings_key"] = 0x10
        disabled_state["shortcut_settings_modifiers"] = 0
        disabled_state["shortcut_disabled_mask"] = 16
        validate_state(disabled_state)
        disabled_state["shortcut_disabled_mask"] = 0
        try:
            validate_state(disabled_state)
        except ControlError:
            pass
        else:
            raise ControlError("重新启用重复快捷键未被拒绝")
        print(f"settings_ui=ok version={version}")
        return 0
    if options.check:
        get_state(options.control)
        print("settings_state=ok")
        return 0
    application = SettingsApplication(options.control, options.engine)
    return application.run(sys.argv[:1])


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except ControlError as error:
        print(f"cassotis-settings: {error}", file=sys.stderr)
        raise SystemExit(1)
