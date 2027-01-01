# dmgbuild executes this file from the source root.
import os
app = os.path.abspath('build/SnipTouch.app')
format = 'UDZO'
filesystem = 'HFS+'
files = [app]
symlinks = {'Applications': '/Applications'}
icon = os.path.join(app, 'Contents', 'Resources', 'SnipTouch.icns')
background = os.path.abspath('build/Install.png')
icon_locations = {'SnipTouch.app': (169, 200), 'Applications': (491, 200)}
window_rect = ((180, 130), (660, 402))
hide_extensions = []
icon_size = 108
text_size = 14
show_icon_preview = True
show_toolbar = False
show_sidebar = False
show_status_bar = False
default_view = 'icon-view'
