from pathlib import Path
import shutil,json,sys
repo=Path(__file__).resolve().parents[2]
ref=repo/'.build/port-ref'
native=ref/'blood-native'
out=Path(sys.argv[1]).resolve()
project=out/'project'
packages=['abi','color','gpu','motion','verify','ui']
for name in packages:
    shutil.copytree(ref/'v30/pkg'/name,project/'pkg'/name,dirs_exist_ok=True)
for path,name in [('standalone/host','host'),('blood/native','native')]:
    shutil.copytree(native/path,project/'.blood-native'/name,dirs_exist_ok=True)
shutil.copytree(native/'standalone/layout',out/'layout',dirs_exist_ok=True)
shutil.copytree(repo/'Android/core/src',project/'src',dirs_exist_ok=True)
members=['src','.blood-native/host','.blood-native/native']+['pkg/'+i for i in packages]+['pkg/ui/'+i for i in ['doc','tokens','authority','handoff','render_plan']]
(project/'workspace.blood').write_text('Workspace { members: '+json.dumps(members)+', toolchain: "0.0.30" }\n')
# Bring the exact Desktop parsers into the app namespace. Fail on source drift.
def block(name,first,stop):
    text=(repo/'Core'/f'{name}.blood').read_text()
    a=text.index(first)
    return text[a:text.index(stop,a)].rstrip()+'\n\n'
desktop='namespace app\n\n'
desktop+=block('catalogs','@derive(std.Json)\npriv struct Card.Hints','@derive(std.Json)\npriv struct Details')
desktop+=block('catalogs','@derive(std.Json)\npriv struct Page','test "page offsets')
desktop+=block('library','priv fn completed(', '\n}\n')+'}\n'
desktop+=block('videos','priv fn sequence(', 'priv fn selection(').replace('v: Video', 'v: Entry')
desktop+=block('addons','priv fn encode(','priv fn extra(')
desktop+=block('manifest','priv struct Filters','test "browsing')
desktop+=block('design','priv fn section_name(', 'priv fn top_search_visible(')
desktop+=block('settings','priv fn settings_label(', 'priv fn toggle_row(')
desktop+=block('network','priv fn token_chars(', '\n}\n')+'}\n'
desktop+=block('streaming','@derive(std.Json, Copy)', 'priv enum ServerMsg').replace('DEFAULT_SERVER','""')
desktop+=block('streaming','priv fn torrent_settings(', 'priv fn check_server(')
desktop+=block('streaming','priv fn parse_server(', 'priv fn server_result(')
desktop+=block('streaming','priv fn server_label(', 'priv fn server_options(')
desktop+=block('search','priv fn title_query(', 'priv fn close_search(')
desktop+=block('blood_mp','// Adapted from abeb021','// Adapt blood-mp')
desktop+=block('design','priv fn tr(', '\n}\n')+'}\n'
desktop+=block('preferences','priv fn shortened(','priv fn preset(')
desktop+=block('redirects','priv fn digits(','priv fn public_filter(')
desktop+=block('title','priv fn clock_text(','\n}\n')+'}\n'
desktop+=block('languages','priv const LANGUAGES','priv fn language_code(')
desktop+=block('caption_style','priv const CAPTION_FONTS','@derive(Copy, Eq, std.Json)\npriv struct CaptionStyle')
(project/'src/desktop.blood').write_text(desktop.replace('@derive(std.Json)','@derive(Eq, std.Json)',2))
# The VM test engine cannot provide the FFI for the desktop WindowHost.
tests=out/'tests'
(tests/'src').mkdir(exist_ok=True,parents=True)
shutil.copytree(project/'.blood-native/native',tests/'.blood-native/native',dirs_exist_ok=True)
for name in ['desktop.blood','main.blood','lookup.blood','preferences.blood','tests.blood']:
    shutil.copyfile(project/'src'/name,tests/'src'/name)
(tests/'workspace.blood').write_text('Workspace { members: ["src", ".blood-native/native"], toolchain: "0.0.30" }\n')
(tests/'src/package.blood').write_text('Package { name: "app", deps: [Dep { name: "native", source: .Path { path: "../.blood-native/native" } }] }\n')
