package dev.bloodnative.tour;

import android.app.Activity;
import android.content.*;
import android.content.res.Configuration;
import android.os.*;
import android.view.*;
import android.widget.*;
import org.json.*;
import java.util.*;
import java.util.concurrent.*;
import java.nio.charset.StandardCharsets;

public final class MainActivity extends Activity {
    private Engine engine;
    private FrameLayout root;
    private Catalog catalog;
    private PreferencesStore store;
    private final Map<Integer,Future<?>> jobs=new HashMap<>();
    private final Handler ui=new Handler(Looper.getMainLooper());
    private int back,progress,find;
    private EpisodeQueue queue;
    private Bundle fileOptions;
    Images images;
    Focus focus;

    @Override public void onCreate(Bundle saved){
        super.onCreate(saved);
        if(Build.VERSION.SDK_INT>=30)getWindow().setDecorFitsSystemWindows(false);
        else getWindow().getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_LAYOUT_STABLE |
                View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION);
        root=new FrameLayout(this);
        root.setBackgroundColor(0xff07070a);
        store=new PreferencesStore(getSharedPreferences("bloodio",MODE_PRIVATE));
        catalog=new Catalog(getApplicationContext());
        images=new Images(getApplicationContext(),catalog);
        focus=new Focus(root);
        engine=new Engine(()->ui.post(()->{
            Toast.makeText(this,"Bloodio could not display this screen.",Toast.LENGTH_LONG).show();
            finish();
        }));
        Renderer renderer=new Renderer(root,engine);
        engine.onChange=()->{focus.beforeRender();renderer.render();focus.rendered();};
        engine.onCall=(token,name,method,args)->ui.post(()->{
            if(engine.active(token))call(token,name,method,args);
        });
        engine.onCancel=token->{
            if(back==token)back=0;
            if(find==token)find=0;
            if(progress==token)progress=0;
            Future<?> task=jobs.remove(token);
            if(task!=null)task.cancel(true);
        };
        root.addOnLayoutChangeListener((v,l,t,r,b,pl,pt,pr,pb)->engine.update(root));
        root.setOnApplyWindowInsetsListener((v,insets)->{ui.post(()->engine.update(root));return insets;});
        setContentView(root);
    }

    private void call(int token,String name,String method,JSONArray args){
        String key=args.optString(0);
        switch(name+"."+method){
            case "storage.load":
                jobs.put(token,PreferencesStore.worker.submit(()->{
                    String saved;
                    try{saved=store.read(key);}
                    catch(Exception unavailable){
                        ui.post(()->{if(!isDestroyed()){Toast.makeText(this,"Cannot unlock saved profiles",Toast.LENGTH_LONG).show();finish();}});
                        return;
                    }
                    engine.reply(token,true,200,BuildConfig.FLAVOR+"\n"+System.currentTimeMillis()/1000+"\n"+BuildConfig.VERSION_NAME+"\n"+BuildConfig.VERSION_CODE+"\n"+saved);
                    ui.post(()->jobs.remove(token));
                }));
                return;
            case "storage.set":
                PreferencesStore.worker.execute(()->{
                    if(!store.write(key,args.optString(1)))ui.post(()->{
                        if(!isDestroyed())Toast.makeText(this,"Could not save preferences",Toast.LENGTH_LONG).show();
                    });
                });
                return;
            case "device.restore":focus.restore();return;
            case "device.find":find=token;return;
            case "device.icon":
                engine.reply(token,true,200,Integer.toString(Launcher.selected(this)));return;
            case "device.apply":
                int index=args.optInt(0,-1);
                boolean changed=Launcher.change(this,index);
                engine.reply(token,changed,changed?200:500,Integer.toString(Launcher.selected(this)));return;
            case "device.back":back=token;return;
            case "media.progress":progress=token;return;
            case "media.queue":
                if(queue!=null && Catalog.https(key))queue.offer(key,args.optString(1),args.optString(2));
                return;
            case "media.play":
                if(Catalog.https(key))play(key,args.optLong(1,0),options(args,2));
                else Toast.makeText(this,"Unsupported video address",Toast.LENGTH_SHORT).show();
                return;
            case "media.file":
                fileOptions=options(args,0);
                try{startActivityForResult(new Intent(Intent.ACTION_OPEN_DOCUMENT)
                    .addCategory(Intent.CATEGORY_OPENABLE).setType("video/*"),1);}
                catch(ActivityNotFoundException e){Toast.makeText(this,"No file picker installed",Toast.LENGTH_SHORT).show();}
                return;
            case "server.read":
            case "server.write":
            case "manifest.read":
            case "captions.read":
            case "anime.read":
            case "addon.read":
            case "catalog.read":
                String url=switch(name){
                    case "manifest" -> switch(key){
                        case "cinema" -> catalog.base+"/manifest.json";
                        case "kitsu" -> getString(R.string.kitsu)+"/manifest.json";
                        case "subs" -> getString(R.string.subtitles)+"/manifest.json";
                        default -> key;
                    };
                    case "captions" -> key.startsWith("subs/")?getString(R.string.subtitles)+key.substring(4):key;
                    case "addon","server" -> key;
                    case "anime" -> getString(R.string.kitsu)+key;
                    default -> (key.startsWith("/top/catalog/")?catalog.feeds:catalog.base)+key;
                };
                jobs.put(token,catalog.data.submit(()->{
                    try{
                        byte[] bytes=name.equals("server")
                            ?Catalog.request(url,262144,method.equals("write")?args.optString(1):null)
                            :Catalog.read(url,name.equals("manifest")?524288:1048576);
                        engine.reply(token,true,200,new String(bytes,StandardCharsets.UTF_8));
                    }catch(Exception e){
                        if(BuildConfig.DEBUG && !Thread.currentThread().isInterrupted())android.util.Log.w("Bloodio","Request failed "+e.getClass().getSimpleName());
                        engine.reply(token,false,503,"");}
                    finally{ui.post(()->jobs.remove(token));}
                }));
                return;
            default:engine.reply(token,false,404,"");
        }
    }
    private static Bundle options(JSONArray args,int offset){
        Bundle extras=new Bundle();
        extras.putFloat("speed",(float)args.optDouble(offset,1));
        extras.putInt("size",args.optInt(offset+1,1));
        extras.putBoolean("shadow",args.optBoolean(offset+2,false));
        extras.putString("prefs",args.optString(offset+3,"{}"));
        extras.putString("episode",args.optString(offset+5));
        extras.putString("subtitles",args.optString(offset+4,"[]"));
        return extras;
    }
    private void play(String source,long seconds,Bundle extras){
        if(progress!=0){
            queue=new EpisodeQueue(()->{
                if(progress!=0)engine.reply(progress,true,200,"next",true);
            });
            extras.putBinder("queue",queue);
        }
        startActivityForResult(new Intent(this,PlayerActivity.class).putExtras(extras)
                .putExtra("source",source).putExtra("start",seconds*1000),2);
    }
    @Override protected void onActivityResult(int request,int result,Intent data){
        super.onActivityResult(request,result,data);
        if(request==1 && result==RESULT_OK && data!=null && data.getData()!=null
                && "content".equals(data.getData().getScheme()))play(data.getData().toString(),0,fileOptions==null?new Bundle():fileOptions);
        if(request==2 && queue!=null){
            queue.close();
            queue=null;
            if(progress!=0)engine.reply(progress,true,200,result==RESULT_OK && data!=null
                ?data.getLongExtra("seconds",0)+"/"+data.getLongExtra("duration",0):"stop",true);
        }
    }
    @Override public boolean dispatchKeyEvent(KeyEvent event){
        int key=event.getKeyCode();
        if(find!=0 && key==KeyEvent.KEYCODE_SEARCH){
            if(event.getAction()==KeyEvent.ACTION_DOWN && event.getRepeatCount()==0)
                engine.reply(find,true,200,"",true);
            return true;
        }
        if(back!=0 && key==KeyEvent.KEYCODE_ESCAPE){
            if(event.getAction()==KeyEvent.ACTION_UP)onBackPressed();
            return true;
        }
        return super.dispatchKeyEvent(event);
    }
    @Override public void onBackPressed(){
        if(back!=0)engine.reply(back,true,200,"",true);
        else if(!engine.back())super.onBackPressed();
    }
    @Override public void onConfigurationChanged(Configuration c){super.onConfigurationChanged(c);engine.update(root);}
    @Override public void onWindowFocusChanged(boolean f){super.onWindowFocusChanged(f);if(engine!=null)engine.setFramesActive(f);}
    @Override public void onTrimMemory(int level){super.onTrimMemory(level);images.trim(level);}
    @Override protected void onDestroy(){
        ui.removeCallbacksAndMessages(null);
        if(queue!=null)queue.close();
        catalog.close();
        engine.close();
        super.onDestroy();
    }
}
