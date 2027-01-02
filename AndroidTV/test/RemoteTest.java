package io.github.idsib.bloodio.tv.test;

import android.app.*;
import android.content.Intent;
import android.content.SharedPreferences;
import android.net.Uri;
import android.os.*;
import android.view.*;
import android.widget.*;
import java.util.concurrent.atomic.AtomicInteger;

public final class RemoteTest extends Instrumentation {
    @Override public void onCreate(Bundle b) { start(); }
    int read(java.util.concurrent.Callable<Integer> f) {
        AtomicInteger n=new AtomicInteger(-1);
        runOnMainSync(()->{try { n.set(f.call()); } catch(Exception ignored){}});
        return n.get();
    }
    void require(boolean ok, String step) { if(!ok) throw new AssertionError(step); }
    void key(int code){ sendKeyDownUpSync(code); waitForIdleSync(); }
    Intent screen(String name){
        String app=getTargetContext().getPackageName();
        return new Intent().setClassName(app,app+"."+name).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
    }
    @Override public void onStart(){
        Bundle out=new Bundle();
        SharedPreferences store=getTargetContext().getSharedPreferences("library",0);
        boolean fixture=!store.contains("count") && !store.contains("active") &&
            !store.contains("saved.1") && !store.contains("name.1");
        if(fixture)store.edit().putInt("count",2).putString("name.1","Test")
                .putString("saved.1","[{\"id\":\"tt123\",\"name\":\"Test card\",\"type\":\"movie\"}]").commit();
        int status=Activity.RESULT_CANCELED;
        try{
            Activity home=startActivitySync(screen("MainActivity"));
            waitForIdleSync();
            require(read(()->home.getCurrentFocus() instanceof LinearLayout?1:0)==1,"profile focus");
            key(KeyEvent.KEYCODE_DPAD_CENTER);
            for(int i=0;i<80 && read(()->home.getCurrentFocus() instanceof FrameLayout?1:0)!=1;i++)SystemClock.sleep(200);
            require(read(()->home.getCurrentFocus() instanceof FrameLayout?1:0)==1,"initial poster focus");
            for(int i=0;i<8;i++)key(KeyEvent.KEYCODE_DPAD_RIGHT);
            key(KeyEvent.KEYCODE_DPAD_UP);
            require(read(()->home.getCurrentFocus() instanceof TextView?1:0)==1,"top navigation");
            key(KeyEvent.KEYCODE_DPAD_RIGHT);
            key(KeyEvent.KEYCODE_DPAD_RIGHT);
            require(read(()->{
                View button=home.getCurrentFocus();
                int[] pos=new int[2];
                button.getLocationInWindow(pos);
                int center=home.getWindow().getDecorView().getWidth()/2;
                return "Search".contentEquals(button.getContentDescription()) &&
                    Math.abs(pos[0]+button.getWidth()*button.getScaleX()/2-center)<=2?1:0;
            })==1,"centered search");
            for(int i=0;i<3;i++)key(KeyEvent.KEYCODE_DPAD_RIGHT);
            key(KeyEvent.KEYCODE_DPAD_CENTER);
            require(read(()->home.getCurrentFocus() instanceof LinearLayout?1:0)==1,"switch profile");
            if(fixture){
                key(KeyEvent.KEYCODE_DPAD_RIGHT);
                key(KeyEvent.KEYCODE_DPAD_CENTER);
                require(store.getInt("active",-1)==1,"profile changed");
                key(KeyEvent.KEYCODE_DPAD_UP);
                for(int i=0;i<3;i++)key(KeyEvent.KEYCODE_DPAD_RIGHT);
                key(KeyEvent.KEYCODE_DPAD_CENTER);
                require(read(()->"Test card".contentEquals(home.getCurrentFocus().getContentDescription())?1:0)==1,"isolated watchlist");
                key(KeyEvent.KEYCODE_DPAD_UP);
                key(KeyEvent.KEYCODE_DPAD_RIGHT);
                key(KeyEvent.KEYCODE_DPAD_RIGHT);
                key(KeyEvent.KEYCODE_DPAD_CENTER);
                key(KeyEvent.KEYCODE_DPAD_LEFT);
            }
            key(KeyEvent.KEYCODE_DPAD_CENTER);
            if(fixture)require(store.getInt("active",-1)==0,"original profile");
            key(KeyEvent.KEYCODE_DPAD_DOWN);
            require(read(()->home.getCurrentFocus() instanceof FrameLayout?1:0)==1,"return to shelf");
            key(KeyEvent.KEYCODE_DPAD_CENTER);
            SystemClock.sleep(400);
            require(!home.hasWindowFocus(),"details");
            key(KeyEvent.KEYCODE_BACK);
            waitForIdleSync();
            Uri clip=Uri.parse("android.resource://"+getContext().getPackageName()+"/raw/pattern");
            Activity player=startActivitySync(screen("PlayerActivity").setData(clip));
            VideoView v=(VideoView)((ViewGroup)((ViewGroup)player.findViewById(android.R.id.content)).getChildAt(0)).getChildAt(0);
            for(int i=0;i<60 && read(v::getCurrentPosition)<200;i++)SystemClock.sleep(150);
            require(read(v::getCurrentPosition)>=200,"play");
            key(KeyEvent.KEYCODE_DPAD_CENTER);
            require(read(()->v.isPlaying()?1:0)==0,"pause");
            key(KeyEvent.KEYCODE_DPAD_RIGHT);
            SystemClock.sleep(800);
            require(read(v::getCurrentPosition)>8500,"forward");
            key(KeyEvent.KEYCODE_DPAD_LEFT);
            SystemClock.sleep(800);
            require(read(v::getCurrentPosition)<4000,"rewind");
            key(KeyEvent.KEYCODE_DPAD_CENTER);
            require(read(()->v.isPlaying()?1:0)==1,"resume");
            key(KeyEvent.KEYCODE_BACK);
            long deadline=SystemClock.elapsedRealtime()+5000;
            while(read(()->home.hasWindowFocus()?1:0)!=1 && SystemClock.elapsedRealtime()<deadline)SystemClock.sleep(80);
            require(read(()->home.hasWindowFocus()?1:0)==1,"return from player");
            out.putString("result","PASS");
            status=Activity.RESULT_OK;
        } catch(Throwable t) {
            out.putString("failure",t instanceof AssertionError?t.getMessage():t.getClass().getSimpleName());
        } finally {
            if(fixture)store.edit().remove("count").remove("active").remove("name.1").remove("saved.1").commit();
        }
        finish(status,out);
    }
}
