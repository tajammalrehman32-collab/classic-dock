#!/usr/bin/python3
import json, os, signal, socket, subprocess, sys, time
from pathlib import Path
import gi
gi.require_version('Gtk', '4.0')
from gi.repository import Gtk, Gio

CONFIG = Path.home() / '.config/omarchy/live-wallpaper.json'
PIDFILE = Path.home() / '.cache/live-wallpaper.pid'
WATCH_PIDFILE = Path.home() / '.cache/live-wallpaper-watch.pid'
SOCKET = Path.home() / '.cache/live-wallpaper.sock'
DEFAULT = {'video': '', 'enabled': False, 'loop': True, 'muted': True, 'output': '*', 'pause_on_focus': True}

def load():
    try: return {**DEFAULT, **json.loads(CONFIG.read_text())}
    except Exception: return DEFAULT.copy()
def save(data):
    CONFIG.parent.mkdir(parents=True, exist_ok=True); CONFIG.write_text(json.dumps(data, indent=2) + '\n')
def stop_pidfile(path, expected):
    try:
        pid = int(path.read_text())
        cmdline = Path(f'/proc/{pid}/cmdline').read_bytes().replace(b'\0', b' ').decode(errors='ignore')
        if expected in cmdline: os.kill(pid, signal.SIGTERM)
    except (OSError, ValueError): pass
    path.unlink(missing_ok=True)
def stop_player():
    stop_pidfile(WATCH_PIDFILE, '--watch')
    stop_pidfile(PIDFILE, 'mpvpaper')
    subprocess.run(['pkill', '-TERM', '-u', str(os.getuid()), '-x', 'mpvpaper'], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    watcher_pattern = str(Path(__file__).resolve()) + ' --watch'
    watchers = subprocess.run(['pgrep', '-u', str(os.getuid()), '-f', watcher_pattern], capture_output=True, text=True).stdout.split()
    for value in watchers:
        try: os.kill(int(value), signal.SIGTERM)
        except (OSError, ValueError): pass
    time.sleep(0.15)
    SOCKET.unlink(missing_ok=True)

def active_window():
    try:
        result = subprocess.run(['hyprctl', '-j', 'activewindow'], capture_output=True, text=True, timeout=1)
        win = json.loads(result.stdout or '{}')
        return bool(win.get('address') not in (None, '', '0x0'))
    except (OSError, subprocess.TimeoutExpired, json.JSONDecodeError):
        return False

def set_paused(paused):
    try:
        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as client:
            client.settimeout(0.5)
            client.connect(str(SOCKET))
            client.sendall((json.dumps({'command': ['set_property', 'pause', paused]}) + '\n').encode())
    except OSError: pass

def watch_focus():
    deadline = time.monotonic() + 10
    while time.monotonic() < deadline and not SOCKET.exists(): time.sleep(0.1)
    last = None
    while SOCKET.exists():
        paused = active_window()
        if paused != last:
            set_paused(paused)
            last = paused
        time.sleep(0.4)
def start_player(data):
    stop_player()
    binary = '/usr/bin/mpvpaper' if Path('/usr/bin/mpvpaper').exists() else str(Path.home()/'.local/bin/mpvpaper')
    if not Path(binary).exists() or not data.get('video') or not Path(data['video']).is_file(): return False, 'Choose a video and install mpvpaper first.'
    opts = ['no-audio' if data.get('muted', True) else 'volume=70', 'hwdec=auto-safe', 'vd-lavc-threads=2', 'framedrop=vo']
    if data.get('loop', True): opts.append('loop-file=inf')
    if data.get('pause_on_focus', True): opts.append(f'input-ipc-server={SOCKET}')
    proc = subprocess.Popen([binary, '-o', ' '.join(opts), data.get('output','*'), data['video']], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    PIDFILE.parent.mkdir(parents=True, exist_ok=True); PIDFILE.write_text(str(proc.pid))
    if data.get('pause_on_focus', True):
        watcher = subprocess.Popen([sys.executable, str(Path(__file__).resolve()), '--watch'], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
        WATCH_PIDFILE.write_text(str(watcher.pid))
    return True, 'Live wallpaper started; it pauses while a window is focused.' if data.get('pause_on_focus', True) else 'Live wallpaper started.'

class WallpaperApp(Gtk.Application):
    def __init__(self): super().__init__(application_id='org.omarchy.LiveWallpaper', flags=Gio.ApplicationFlags.HANDLES_COMMAND_LINE)
    def do_command_line(self, command_line):
        args = command_line.get_arguments()
        if '--start' in args:
            data=load()
            if data.get('enabled'): start_player(data)
            return 0
        if '--apply-now' in args:
            ok, msg = start_player(load())
            if not ok: print(msg, file=sys.stderr)
            return 0 if ok else 1
        self.activate(); return 0
    def do_activate(self):
        data=load(); win=Gtk.ApplicationWindow(application=self,title='Live Wallpaper',default_width=520,default_height=440); win.set_resizable(False)
        box=Gtk.Box(orientation=Gtk.Orientation.VERTICAL,spacing=14); box.set_margin_top(24); box.set_margin_bottom(24); box.set_margin_start(24); box.set_margin_end(24)
        title=Gtk.Label(label='Live Wallpaper'); title.add_css_class('title-1'); title.set_halign(Gtk.Align.START); box.append(title)
        desc=Gtk.Label(label='Play a looping video behind your windows. Choose a local video to get started.'); desc.set_wrap(True); desc.set_halign(Gtk.Align.START); desc.add_css_class('dim-label'); box.append(desc)
        row=Gtk.Box(spacing=8); self.path=Gtk.Entry(); self.path.set_hexpand(True); self.path.set_placeholder_text('Select a video file…'); self.path.set_text(data.get('video','')); row.append(self.path)
        browse=Gtk.Button(label='Browse…'); browse.connect('clicked',self.pick_file,win); row.append(browse); box.append(row)
        self.loop=Gtk.Switch(active=data.get('loop',True)); self.muted=Gtk.Switch(active=data.get('muted',True)); self.enabled=Gtk.Switch(active=data.get('enabled',False)); self.pause_on_focus=Gtk.Switch(active=data.get('pause_on_focus',True))
        for label,control in [('Loop video',self.loop),('Mute video audio',self.muted),('Pause when a window is focused',self.pause_on_focus),('Start automatically at login',self.enabled)]:
            r=Gtk.Box(spacing=12); l=Gtk.Label(label=label); l.set_halign(Gtk.Align.START); l.set_hexpand(True); r.append(l); r.append(control); box.append(r)
        have_engine=Path('/usr/bin/mpvpaper').exists() or Path.home().joinpath('.local/bin/mpvpaper').exists()
        self.status=Gtk.Label(label='mpvpaper is installed.' if have_engine else 'Wallpaper engine missing: install mpvpaper to enable playback.'); self.status.set_wrap(True); self.status.set_halign(Gtk.Align.START); self.status.add_css_class('dim-label'); box.append(self.status)
        buttons=Gtk.Box(spacing=8); buttons.set_halign(Gtk.Align.END); stop=Gtk.Button(label='Stop'); stop.connect('clicked',lambda *_:(stop_player(),self.notify('Wallpaper stopped.'))); buttons.append(stop)
        apply=Gtk.Button(label='Apply'); apply.add_css_class('suggested-action'); apply.connect('clicked',self.apply); buttons.append(apply); box.append(buttons); win.set_child(box); win.present()
    def notify(self,text): self.status.set_text(text)
    def pick_file(self,_button,win):
        dialog=Gtk.FileChooserNative(title='Choose a video wallpaper',transient_for=win,action=Gtk.FileChooserAction.OPEN,accept_label='Choose',cancel_label='Cancel')
        filt=Gtk.FileFilter(); filt.set_name('Video files')
        for p in ('*.mp4','*.webm','*.mkv','*.mov','*.avi','*.gif'): filt.add_pattern(p)
        dialog.add_filter(filt)
        def response(d,r):
            if r==Gtk.ResponseType.ACCEPT and d.get_file(): self.path.set_text(d.get_file().get_path())
            d.destroy()
        dialog.connect('response',response); dialog.show()
    def apply(self,*_):
        data={'video':self.path.get_text().strip(),'loop':self.loop.get_active(),'muted':self.muted.get_active(),'enabled':self.enabled.get_active(),'pause_on_focus':self.pause_on_focus.get_active(),'output':'*'}; save(data)
        ok,msg=start_player(data); self.notify(msg if ok else 'Settings saved. '+msg)
if __name__=='__main__':
    if '--set-video' in sys.argv:
        try:
            index = sys.argv.index('--set-video')
            video = str(Path(sys.argv[index + 1]).expanduser().resolve(strict=True))
        except (IndexError, OSError) as error:
            print(f'Could not use selected video: {error}', file=sys.stderr)
            raise SystemExit(2)
        data = load(); data['video'] = video; data['enabled'] = True; save(data)
        ok, msg = start_player(data)
        print(msg, file=sys.stderr if not ok else sys.stdout)
        raise SystemExit(0 if ok else 1)
    elif '--watch' in sys.argv: watch_focus()
    elif '--host-start' in sys.argv:
        ok, msg = start_player(load())
        print(msg, file=sys.stderr if not ok else sys.stdout)
        raise SystemExit(0 if ok else 1)
    elif '--host-stop' in sys.argv:
        stop_player()
    else: WallpaperApp().run(sys.argv)
