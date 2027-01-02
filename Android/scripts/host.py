"""Stage the pinned Plasma Android host. Only generated files are specialized."""
from pathlib import Path
import re, shutil,sys

root=Path(__file__).resolve().parents[2]
ref=root/'.build/port-ref/blood-native'
out=root/'Android/app/build/plasma'
package='dev/bloodnative/tour'
src=ref/'standalone/android/src'/package
dest=out/'java'/package
assets=out/'assets'
res=out/'res/drawable-nodpi'
lib=out/'jni/arm64-v8a'
for folder in [dest,assets,res,lib]:folder.mkdir(exist_ok=True,parents=True)
sys.path.insert(0,str(root/'scripts'))
import runtime
runtime.CACHE.mkdir(parents=True,exist_ok=True)
runtime.fonts(assets,captions_only=True)
for name in ['BloodLayout.java','Accessibility.java']:shutil.copyfile(src/name,dest/name)
engine=(src/'Engine.java').read_text().replace(' + ": " + trap()', '')
(dest/'Engine.java').write_text(engine)
for name in ['liblayout.so','libbloodapp.so']:shutil.copyfile(Path(sys.argv[1])/name,lib/name)
shutil.copyfile(ref/'LICENSE',assets/'Plasma-LICENSE.txt')
shutil.copyfile(ref.parent/'v30/LICENSE',assets/'Blood-LICENSE.txt')
for name in ['logo','symbol']:
    shutil.copyfile(root/f'assets/branding/{name}.png',res/f'brand_{name}.png')
shutil.copyfile(root/'docs/licenses/Lucide.LICENSE',assets/'Lucide-LICENSE.txt')
# The launcher and the in-app previews load the same resources.
xml='xmlns:android="http://schemas.android.com/apk/res/android"'
for folder in ['mipmap-anydpi-v26','mipmap-anydpi-v33','drawable']:
    (res.parent/folder).mkdir(exist_ok=True)
for i,(bg,fg) in enumerate([('#09090c','#dc1f3a'),('#dc1f3a','#ffffff'),('#fafafa','#17171c')]):
    draw=res.parent/'drawable'
    (draw/f'mark{i}.xml').write_text(f'''<inset {xml} android:inset="20%">
        <bitmap android:src="@drawable/brand_symbol" android:gravity="fill" android:tint="{fg}"/>
    </inset>''')
    for api in [26,33]:
        mono='<monochrome android:drawable="@drawable/mark0"/>' if api==33 else ''
        (res.parent/f'mipmap-anydpi-v{api}'/f'launcher{i}.xml').write_text(f'''<adaptive-icon {xml}>
            <background><shape><solid android:color="{bg}"/></shape></background>
            <foreground android:drawable="@drawable/mark{i}"/>{mono}
        </adaptive-icon>''')
    (draw/f'banner{i}.xml').write_text(f'''<layer-list {xml}>
        <item><shape><solid android:color="{bg}"/><size android:width="160dp" android:height="90dp"/></shape></item>
        <item android:gravity="center" android:width="128dp" android:height="23dp">
            <bitmap android:src="@drawable/brand_logo" android:gravity="fill" android:tint="{fg}"/>
        </item>
    </layer-list>''')
for name in ['logo','symbol']:shutil.copyfile(root/f'assets/branding/{name}.png',assets/(name+'.png'))
for i in range(12):shutil.copyfile(root/f'assets/profiles/{i}.png',assets/f'profile{i}.png')
s=(src/'Renderer.java').read_text()
def replace(start,end,value=''):
    global s
    a=s.index(start)
    b=s.index(end,a)
    s=s[:a]+value+s[b:]
# Exclude the standalone demo's optional kits. Media3 owns the video surface.
replace('    private boolean foreground','    boolean back()')
replace('            default: if (Kits.FILMVIEW','\n        }','            default: break;')
replace('            case "RNSVGSvgViewAndroid"', '            case "Paragraph"','            case "Image": return new Images.Tile(context);\n')
replace('            case "ExpoVideo"', '            case "ScrollView"')
replace('        if (Kits.VECTORVIEW','        if (v instanceof TextView','''        if (props.get("testID") instanceof String key) {
            v.setTransitionName(key);
            if ((key.equals("search") || key.equals("search-edit")) && v instanceof ViewGroup group)
                SearchMotion.bind(group,key.equals("search-edit"));
        }
        if (v instanceof ImageView) ((MainActivity)root.getContext()).images.bind((ImageView)v,props);
        if ("button".equals(props.get("accessibilityRole"))) {
            ((MainActivity)root.getContext()).focus.bind(v,()->{
                int[] location=new int[2];
                v.getLocationOnScreen(location);
                long now=android.os.SystemClock.uptimeMillis();
                MotionEvent ev=MotionEvent.obtain(now,now,MotionEvent.ACTION_DOWN,location[0]+v.getWidth()/2f,location[1]+v.getHeight()/2f,0);
                touch(n,ev);
                ev.setAction(MotionEvent.ACTION_UP);
                touch(n,ev);
                ev.recycle();
            });
        }
''')
replace('        } else if (Kits.CAMERA','        } else if (v instanceof ScrollView')
s=s.replace('''        } else if (v instanceof ScrollView || v instanceof HorizontalScrollView) {
            v.setVerticalScrollBarEnabled(!Boolean.FALSE.equals(props.get("showsVerticalScrollIndicator")));
            v.setHorizontalScrollBarEnabled(!Boolean.FALSE.equals(props.get("showsHorizontalScrollIndicator")));
        }''','''        } else if (v instanceof ScrollView || v instanceof HorizontalScrollView) {
            v.setVerticalScrollBarEnabled(!Boolean.FALSE.equals(props.get("showsVerticalScrollIndicator")));
            v.setHorizontalScrollBarEnabled(!Boolean.FALSE.equals(props.get("showsHorizontalScrollIndicator")));
            ((ViewGroup)v).setClipChildren(true);
            ((ViewGroup)v).setClipToPadding(true);
        }''',1)
replace('        if (Kits.FILMVIEW','        if (view.getParent()','        if(view instanceof ImageView) ((MainActivity)root.getContext()).images.release((ImageView)view);\n')
s=s[:s.index('    interface Playback {')]+'}\n'
s=s.replace('import android.media.MediaPlayer;','import android.widget.ImageView;')
# Plain shelves only need Android scrolling. Virtualized lists still send offsets.
s=s.replace('View content = scroll.getChildAt(0);', """if ("static-scroll".equals(n.props.get("testID"))) return;
                    View content = scroll.getChildAt(0);""",1)
s=s.replace('setImeOptions(EditorInfo.IME_ACTION_DONE);', """setImeOptions(("search".equals(n.props.get("returnKeyType"))?EditorInfo.IME_ACTION_SEARCH:EditorInfo.IME_ACTION_DONE)
                | EditorInfo.IME_FLAG_NO_PERSONALIZED_LEARNING | EditorInfo.IME_FLAG_NO_EXTRACT_UI);
            setSaveEnabled(false);
            if ("search".equals(n.props.get("returnKeyType")))
                ((MainActivity)root.getContext()).focus.searchOpened();
            if(Boolean.TRUE.equals(n.props.get("autoFocus")))post(()->{
                if(isAttachedToWindow() && requestFocus() && !BuildConfig.FLAVOR.equals("tv"))
                    getContext().getSystemService(android.view.inputmethod.InputMethodManager.class).showSoftInput(this,0);
            });""")
s=s.replace('send(n,"topSubmitEditing"); return false;', 'if(e==null || e.getAction()==android.view.KeyEvent.ACTION_DOWN)send(n,"topSubmitEditing"); return true;')
assert 'Kits.' not in s
(dest/'Renderer.java').write_text(s)
# Reuse only the preview's bounded HTTPS/image transport. Blood owns the model.
transport=(root/'AndroidTV/src/io/github/idsib/bloodio/tv/Catalog.java').read_text()
transport=transport.replace('io.github.idsib.bloodio.tv','dev.bloodnative.tour')
transport=transport[:transport.index('    static JSONObject json')]+transport[transport.index('    Bitmap image'):]
transport=transport.replace('ArrayBlockingQueue<>(12)','ArrayBlockingQueue<>(36)').replace('newSingleThreadExecutor()', 'newFixedThreadPool(2)')
transport=transport.replace('byte[] bytes=read(url, 3*1024*1024);',
    'byte[] bytes=Artwork.read(cache,url,cdn);').replace('final String base,','final File cache;\n    final String base,').replace('base=ctx.getString','cache=new File(ctx.getCacheDir(),"posters");\n        base=ctx.getString')
transport=transport.replace('static byte[] read(String url, int limit) throws IOException {', """static byte[] read(String url, int limit) throws IOException {
        return request(url,limit,null);
    }

    static byte[] request(String url,int limit,String json) throws IOException {""")
transport=transport.replace('if (c.getResponseCode()!=200 || c.getContentLength()>limit)', """if(json!=null){
                byte[] body=json.getBytes(java.nio.charset.StandardCharsets.UTF_8);
                if(body.length>16384 || !url.endsWith("/settings"))throw new IOException();
                c.setRequestMethod("POST");
                c.setRequestProperty("Content-Type","application/json");
                c.setFixedLengthStreamingMode(body.length);
                c.setDoOutput(true);
                try(OutputStream stream=c.getOutputStream()){stream.write(body);}
                if(c.getResponseCode()==204)return new byte[0];
            }
            if (c.getResponseCode()!=200 || c.getContentLength()>limit)""")
(dest/'Catalog.java').write_text(transport)
core=(root/'Core/network.blood').read_text()
redirects=(root/'Core/redirects.blood').read_text()
base=re.search(r'const CINEMETA: str = "(https://[a-z0-9.-]+)/manifest.json"',core)[1]
kitsu=re.search(r'const KITSU: str = "(https://[a-z0-9.-]+)/manifest.json"',core)[1]
subs=re.search(r'const OPENSUBTITLES: str = "(https://[a-z0-9.-]+)/manifest.json"',core)[1]
cdn=re.search(r'to == "(https://[a-z0-9.-]+)/\$id/catalog/',redirects)[1]
images=re.search(r'return to == "(https://[a-z0-9.-]+)/\$path"',redirects)[1]
origin=re.search(r'strip_prefix\("(https://[a-z0-9.-]+)/"',redirects.split('priv fn metahub_art')[1])[1]
values=res.parent/'values'
values.mkdir(exist_ok=True)
(values/'catalog.xml').write_text('<resources>'+''.join(f'<string name="{k}">{v}</string>' for k,v in dict(subtitles=subs,kitsu=kitsu,catalog=base,feeds=cdn,art_base=origin,art_cdn=images).items())+'</resources>')
