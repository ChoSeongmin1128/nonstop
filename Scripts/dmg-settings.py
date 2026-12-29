# dmgbuild 설정. 앱 경로는 -D app=<경로>로 받고, 저장소 맨 위에서 실행함
app = defines["app"]  # noqa: F821

format = "UDZO"
filesystem = "HFS+"
files = [app]
symlinks = {"Applications": "/Applications"}
icon = app + "/Contents/Resources/AppIcon.icns"

# Finder는 배경이 어두워도 아이콘 이름을 검게 쓰므로 밝은 배경만 쓸 수 있음
background = "Resources/DiskImage/background.png"
# 높이는 배경 400에 제목 막대 32를 더한 것
window_rect = ((200, 120), (640, 432))
default_view = "icon-view"
icon_size = 104
text_size = 13
# 배경에 그린 띠의 두 고리 안
icon_locations = {"Nonstop.app": (164, 180), "Applications": (476, 180)}
