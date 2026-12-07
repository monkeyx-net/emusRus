extends Control

const COLOR_SUCCESS := Color(0.239, 0.863, 0.518)
const COLOR_DANGER := Color(1.0, 0.42, 0.42)

@onready var pills: HBoxContainer = %Pills
@onready var pages: TabContainer = %Pages
@onready var sidebar_items: VBoxContainer = %SidebarItems
@onready var sections: TabContainer = %Sections
@onready var info_rows: VBoxContainer = %InfoRows

var json_settings := JsonSettings.new()
var tab_buttons: Array[Button] = []
var section_buttons: Array[Button] = []


func _ready() -> void:
	_setup_tabs()
	_setup_sidebar()
	_populate_esde_overview()
	%VersionLabel.text = "v" + json_settings.application_version
	_debug_retroarch_settings()


# --- Top tabs (LB / RB) -------------------------------------------------------

func _setup_tabs() -> void:
	for child in pills.get_children():
		if child is Button:
			tab_buttons.append(child)
	for i in tab_buttons.size():
		tab_buttons[i].pressed.connect(_select_tab.bind(i))
	# Emulators tab is not ready yet.
	tab_buttons[1].disabled = true
	_select_tab(0)


func _select_tab(index: int) -> void:
	pages.current_tab = index
	tab_buttons[index].button_pressed = true
	_focus_first_in(pages.get_current_tab_control())


func _cycle_tab(step: int) -> void:
	var count := tab_buttons.size()
	var index := pages.current_tab
	for _i in count:
		index = wrapi(index + step, 0, count)
		if not tab_buttons[index].disabled:
			_select_tab(index)
			return


# --- ES-DE sidebar -----------------------------------------------------------

func _setup_sidebar() -> void:
	for child in sidebar_items.get_children():
		if child is Button:
			section_buttons.append(child)
	for i in section_buttons.size():
		var button := section_buttons[i]
		button.pressed.connect(_select_section.bind(i))
		# Controller-first: moving focus onto an item shows its section.
		button.focus_entered.connect(_select_section.bind(i))


func _select_section(index: int) -> void:
	sections.current_tab = index
	section_buttons[index].button_pressed = true


func _populate_esde_overview() -> void:
	var installed := json_settings.esde_installed
	%StatusDot.add_theme_color_override("font_color", COLOR_SUCCESS if installed else COLOR_DANGER)
	%StatusText.text = "Installed" if installed else "Not installed"
	%ESDEVersion.text = json_settings.esde_version() if installed else ""
	%InstallButton.text = "Reinstall" if installed else "Install"

	var rows := [
		["Settings file", json_settings.esde_settings if installed else "Not found"],
		["ROM folder", json_settings.get_rom_directory()],
		["Theme folder", json_settings.get_theme_directory()],
		["Current theme", json_settings.get_theme()],
		["Media folder", json_settings.get_media_directory()],
	]
	for child in info_rows.get_children():
		child.queue_free()
	for row in rows:
		info_rows.add_child(_make_info_row(row[0], row[1]))


func _make_info_row(label_text: String, value_text: String) -> Control:
	var row := PanelContainer.new()
	row.theme_type_variation = &"RowPanel"

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 16)
	hbox.custom_minimum_size.y = 48
	row.add_child(hbox)

	var label := Label.new()
	label.theme_type_variation = &"MutedLabel"
	label.text = label_text
	label.custom_minimum_size.x = 220
	hbox.add_child(label)

	var value := Label.new()
	value.text = value_text if value_text != "" else "—"
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	value.tooltip_text = value_text
	value.mouse_filter = Control.MOUSE_FILTER_PASS
	hbox.add_child(value)

	if value_text.is_absolute_path() and DirAccess.dir_exists_absolute(value_text):
		var open := Button.new()
		open.text = "Open"
		open.pressed.connect(OS.shell_open.bind(value_text))
		hbox.add_child(open)

	return row


# --- Input -------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if _is_pressed(event, JOY_BUTTON_LEFT_SHOULDER, KEY_Q):
		_cycle_tab(-1)
	elif _is_pressed(event, JOY_BUTTON_RIGHT_SHOULDER, KEY_E):
		_cycle_tab(1)
	elif event.is_action_pressed("ui_cancel"):
		# B / Esc: return focus to the sidebar entry for the current section.
		if pages.current_tab == 0:
			section_buttons[sections.current_tab].grab_focus()
	else:
		return
	get_viewport().set_input_as_handled()


func _is_pressed(event: InputEvent, joy_button: JoyButton, key: Key) -> bool:
	if event is InputEventJoypadButton:
		return event.pressed and event.button_index == joy_button
	if event is InputEventKey:
		return event.pressed and not event.echo and event.keycode == key
	return false


func _focus_first_in(root: Node) -> void:
	var target := _find_focusable(root)
	if target:
		target.grab_focus.call_deferred()


func _find_focusable(root: Node) -> Control:
	if root is Control and root.focus_mode == Control.FOCUS_ALL and not (root is BaseButton and root.disabled):
		return root
	for child in root.get_children():
		if child is Control and not child.visible:
			continue
		var found := _find_focusable(child)
		if found:
			return found
	return null


# --- Debug -------------------------------------------------------------------

func _debug_retroarch_settings() -> void:
	print("App Version: ", json_settings.application_version)
	print("App Description: ", json_settings.application_description)
	json_settings.application_version = "0.0.1"
	print("App Version: ", json_settings.application_version)
	var video_driver = json_settings.get_value("video_driver")
	print(video_driver)
	json_settings.set_value("video_driver", "vulkan")
	json_settings.save_to_file("/home/tim/Applications/RetroArch-Linux-x86_64.AppImage.home/.config/retroarch/retroarch.cfg")
	print(json_settings.get_value("video_driver"))
