# dmgbuild 설정. 앱 경로는 -D app=<경로>로 받음
app = defines["app"]  # noqa: F821

format = "UDZO"
filesystem = "HFS+"
files = [app]
symlinks = {"Applications": "/Applications"}
icon = app + "/Contents/Resources/AppIcon.icns"

background = "builtin-arrow"
window_rect = ((200, 120), (540, 380))
default_view = "icon-view"
icon_size = 96
text_size = 12
icon_locations = {"Nonstop.app": (150, 190), "Applications": (390, 190)}
