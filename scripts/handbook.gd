extends Control
## //apps/handbook.tscn.

@onready var tabs: TabContainer = $Padding/Root/Tabs

func _ready() -> void:
	tabs.get_tab_bar().max_tab_width = 0
	tabs.get_tab_bar().scroll_to_selected = true

	tabs.tab_changed.connect(_refresh_page)
	_refresh_page(tabs.current_tab)

func _refresh_page(index: int) -> void:
	$Padding/Root/Revision.text = "v31.7.04  |  %s %02d / %02d" % [tr("PAGE"), index + 1, tabs.get_tab_count()]
