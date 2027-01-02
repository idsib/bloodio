package dev.bloodnative.tour;

import android.content.Context;
import android.graphics.*;
import android.util.LruCache;
import android.widget.ImageView;
import java.io.*;
import java.util.*;
import java.util.concurrent.*;
import org.json.*;

final class Images {
    // A clipped child is mounted by Plasma but needs no network or decode work.
    static final class Tile extends ImageView {
        Runnable pending;
        Tile(Context context){super(context);setWillNotDraw(false);}
        @Override protected void onDraw(Canvas canvas){
            super.onDraw(canvas);
            if(pending!=null){
                Runnable task=pending;
                pending=null;
                post(task);
            }
        }
    }
    private static final java.util.regex.Pattern ASSET=java.util.regex.Pattern.compile("(profile([0-9]|1[01])|symbol|logo)\\.png");
    private final Context app;
    private final Catalog catalog;
    private final LruCache<String,Bitmap> local=new LruCache<>(9);
    private final Map<ImageView,Future<?>> tasks=new WeakHashMap<>();
    Images(Context app,Catalog catalog){this.app=app;this.catalog=catalog;}
    void trim(int level){
        if(level==android.content.ComponentCallbacks2.TRIM_MEMORY_UI_HIDDEN){
            catalog.images.trimToSize(catalog.images.maxSize()/2);
        }else if(level>=android.content.ComponentCallbacks2.TRIM_MEMORY_RUNNING_LOW){
            local.evictAll();
            catalog.images.evictAll();
        }
    }
    void release(ImageView v){
        Future<?> old=tasks.remove(v);
        if(old!=null){
            old.cancel(true);
            if(old instanceof Runnable task)catalog.art.remove(task);
        }
        if(v instanceof Tile tile)tile.pending=null;
        v.setTag(null);
        v.setImageDrawable(null);
    }
    void bind(ImageView v, Map<String,Object> props){
        Object source=props.get("source");
        JSONObject entry=source instanceof JSONArray?((JSONArray)source).optJSONObject(0):null;
        String url=entry==null?String.valueOf(source):entry.optString("uri");
        boolean wide="cover".equals(props.get("resizeMode")) && props.get("width") instanceof Number size && size.floatValue()>330;
        String key=(wide?"h":"p")+url;
        if(key.equals(v.getTag()))return;
        release(v);
        v.setTag(key);
        v.clearColorFilter();
        if(url.startsWith("launcher") || url.startsWith("banner")){
            int i=url.charAt(url.length()-1)-'0';
            if(i<0 || i>=Launcher.ICON.length)return;
            v.setScaleType(ImageView.ScaleType.FIT_CENTER);
            v.setImageResource(url.startsWith("banner")?Launcher.BANNER[i]:Launcher.ICON[i]);
            return;
        }
        if(url.equals("search.png") || url.equals("searchblack.png")){
            v.setImageResource(R.drawable.search);
            if(url.equals("searchblack.png"))v.setColorFilter(Color.BLACK);
            return;
        }
        v.setScaleType("contain".equals(props.get("resizeMode"))?ImageView.ScaleType.FIT_CENTER:ImageView.ScaleType.CENTER_CROP);
        boolean asset=!url.startsWith("https:") && ASSET.matcher(url).matches();
        if(!asset && !Catalog.https(url))return;
        Bitmap cached=asset?local.get(url):catalog.images.get(key);
        if(cached!=null){v.setImageBitmap(cached);return;}
        if(!asset && v instanceof Tile tile){
            tile.pending=()->{
                if(key.equals(v.getTag()) && !catalog.art.isShutdown())load(v,key,url,false,wide);
            };
            tile.invalidate();
        }else load(v,key,url,asset,wide);
    }
    private void load(ImageView v,String key,String url,boolean asset,boolean wide){
        tasks.put(v,catalog.art.submit(()->{
            try{
                Bitmap result;
                if(asset){
                    BitmapFactory.Options opts=new BitmapFactory.Options();
                    opts.inSampleSize=url.equals("logo.png")?4:1;
                    try(InputStream in=app.getAssets().open(url)){result=BitmapFactory.decodeStream(in,null,opts);}
                    if(result!=null)local.put(url,result);
                }else result=catalog.image(url,wide);
                if(result!=null && !Thread.currentThread().isInterrupted())v.post(()->{
                    if(key.equals(v.getTag())){
                        tasks.remove(v);
                        v.setImageBitmap(result);
                    }
                });
            }catch(IOException ignored){ /* The visible title is also the fallback. */ }
        }));
    }
}
