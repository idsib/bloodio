package io.github.idsib.bloodio.tv;

import android.graphics.*;
import android.net.Uri;
import android.util.LruCache;
import org.json.*;
import java.io.*;
import java.net.*;
import java.util.concurrent.*;
import javax.net.ssl.HttpsURLConnection;

final class Catalog {
    final String base, feeds, origin, cdn;
    final ExecutorService data = Executors.newSingleThreadExecutor();
    final ThreadPoolExecutor art = new ThreadPoolExecutor(2, 2, 15, TimeUnit.SECONDS,
            new ArrayBlockingQueue<>(12), new ThreadPoolExecutor.DiscardOldestPolicy());
    final LruCache<String,Bitmap> images = new LruCache<String,Bitmap>(6*1024*1024) {
        protected int sizeOf(String key, Bitmap value) { return value.getAllocationByteCount(); }
    };

    Catalog(android.content.Context ctx) {
        base=ctx.getString(R.string.catalog);
        feeds=ctx.getString(R.string.feeds);
        origin=ctx.getString(R.string.art_base);
        cdn=ctx.getString(R.string.art_cdn);
        art.allowCoreThreadTimeOut(true);
    }

    static boolean https(String value) {
        if (value.length()>4096 || value.indexOf('\\')>=0) return false;
        try {
            URI u = new URI(value);
            String h = u.getHost();
            return "https".equals(u.getScheme()) && u.getRawUserInfo()==null &&
                h!=null && h.contains(".") && !h.matches("[0-9.]+") &&
                !h.endsWith(".local") && (u.getPort()==-1 || u.getPort()==443);
        } catch (Exception e) { return false; }
    }

    static byte[] read(String url, int limit) throws IOException {
        if (!https(url)) throw new IOException();
        HttpsURLConnection c = (HttpsURLConnection)new URL(url).openConnection();
        c.setConnectTimeout(6000);
        c.setReadTimeout(7000);
        c.setInstanceFollowRedirects(false);
        try {
            if (c.getResponseCode()!=200 || c.getContentLength()>limit) throw new IOException();
            try (InputStream in=c.getInputStream()) {
                ByteArrayOutputStream out = new ByteArrayOutputStream();
                byte[] buf = new byte[16384];
                for(int n;(n=in.read(buf))!=-1;) {
                    if (n>limit-out.size() || Thread.currentThread().isInterrupted()) throw new IOException();
                    out.write(buf,0,n);
                }
                return out.toByteArray();
            }
        } finally { c.disconnect(); }
    }

    static JSONObject json(String url) throws Exception {
        return new JSONObject(new String(read(url, 1024*1024),"UTF-8"));
    }

    JSONArray titles(String kind, String query) throws Exception {
        String extra = query.isEmpty() ? "" : "/search="+Uri.encode(query);
        JSONArray rows = json((query.isEmpty()?feeds+"/top":base)+"/catalog/"+kind+"/top"+extra+".json").getJSONArray("metas");
        JSONArray cards = new JSONArray();
        for(int i=0;i<rows.length() && cards.length()<60;i++) {
            JSONObject item = rows.optJSONObject(i);
            if (item==null || !item.optString("id").matches("tt[0-9]{1,14}")) continue;
            JSONObject card = new JSONObject();
            for(String field:new String[]{"id","name","poster","background","year","releaseInfo","imdbRating","description"}) {
                String s = item.optString(field,"");
                if (!item.isNull(field) && s.length()<=2048) card.put(field,s);
            }
            if (!card.optString("name").isEmpty()) cards.put(card.put("type",kind));
        }
        return cards;
    }

    Bitmap image(String url, boolean hero) throws IOException {
        String key = (hero?"h":"p")+url;
        Bitmap cached=images.get(key);
        if(cached!=null) return cached;
        // Match the exact public image shapes allowed by Core/redirects.blood.
        if(url.startsWith(origin+"/") && url.substring(origin.length()).matches("/(poster/small|background/medium)/tt[0-9]{1,14}/img"))
            url=cdn+url.substring(origin.length());
        byte[] bytes=read(url, 3*1024*1024);
        BitmapFactory.Options opts=new BitmapFactory.Options();
        opts.inJustDecodeBounds=true;
        BitmapFactory.decodeByteArray(bytes,0,bytes.length,opts);
        if(opts.outWidth<=0 || opts.outHeight<=0 || (long)opts.outWidth*opts.outHeight>24000000) return null;
        opts.inJustDecodeBounds=false;
        opts.inPreferredConfig=Bitmap.Config.RGB_565;
        opts.inSampleSize=1;
        while(opts.outWidth/opts.inSampleSize>(hero?1280:320) || opts.outHeight/opts.inSampleSize>(hero?800:480)) opts.inSampleSize*=2;
        Bitmap result=BitmapFactory.decodeByteArray(bytes,0,bytes.length,opts);
        if(result!=null) images.put(key,result);
        return result;
    }

    void close() {
        data.shutdownNow();
        art.shutdownNow();
        images.evictAll();
    }
}
