# Finestra di installazione, letta da dmgbuild (vedi costruisci.sh).
import os
app = defines["app"]
files = [app]
symlinks = {"Applications": "/Applications"}
background = defines["sfondo"]
format = "UDZO"
default_view = "icon-view"
show_status_bar = show_tab_view = show_toolbar = show_pathbar = show_sidebar = False
window_rect = ((200, 200), (680, 462))  # 430 di sfondo + 32 di barra del titolo
icon_size = 112
text_size = 12
icon_locations = {os.path.basename(app): (130, 275), "Applications": (550, 275)}
