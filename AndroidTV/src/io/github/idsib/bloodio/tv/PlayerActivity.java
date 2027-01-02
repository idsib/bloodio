package io.github.idsib.bloodio.tv;

import android.app.*;
import android.graphics.Color;
import android.os.*;
import android.view.*;
import android.widget.*;
import java.util.*;

public final class PlayerActivity extends Activity {
    VideoView video;
    TextView hud;
    int position;
    boolean ready, resume=true;
    final Runnable hide=()->hud.setVisibility(View.GONE);
    @Override public void onCreate(Bundle state){
        super.onCreate(state);
        if(state!=null){position=state.getInt("at");resume=state.getBoolean("resume");}
        FrameLayout root=new FrameLayout(this);
        root.setBackgroundColor(Color.BLACK);
        video=new VideoView(this);
        root.addView(video,new FrameLayout.LayoutParams(-1,-1,Gravity.CENTER));
        hud=new TextView(this);
        hud.setGravity(Gravity.CENTER);
        hud.setBackgroundColor(0xb309090c);
        hud.setTextColor(Color.WHITE);
        hud.setPadding(24,22,24,22);
        hud.setText("Opening video…");
        root.addView(hud,new FrameLayout.LayoutParams(-1,-2,Gravity.BOTTOM));
        setContentView(root);
        video.setOnErrorListener((mp,what,extra)->{
            ready=false;
            Toast.makeText(this,"Unable to play this source.",Toast.LENGTH_LONG).show();
            finish(); return true;
        });
        video.setOnCompletionListener(mp->finish());
        video.setOnPreparedListener(mp->{
            ready=true;
            if(position>0)video.seekTo(position);
            if(resume)video.start();
            controls(position);
        });
    }
    void controls(int at){
        hud.removeCallbacks(hide);
        hud.setVisibility(View.VISIBLE);
        hud.setText(String.format(Locale.ROOT,"−10 s       %s       +10 s          %d:%02d",
            resume?"Pause":"Play",at/60000,at/1000%60));
        if(resume)hud.postDelayed(hide,2300);
    }
    @Override public boolean onKeyDown(int key,KeyEvent e){
        if(!ready)return super.onKeyDown(key,e);
        int at=video.getCurrentPosition();
        switch(key){
            case KeyEvent.KEYCODE_DPAD_CENTER:
            case KeyEvent.KEYCODE_ENTER:
            case KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE:
            case KeyEvent.KEYCODE_MEDIA_PLAY:
            case KeyEvent.KEYCODE_MEDIA_PAUSE:
                if(e.getRepeatCount()!=0)return true;
                resume=key==KeyEvent.KEYCODE_MEDIA_PLAY ||
                    (key!=KeyEvent.KEYCODE_MEDIA_PAUSE && !video.isPlaying());
                if(resume)video.start(); else video.pause();
                break;
            case KeyEvent.KEYCODE_DPAD_LEFT:
            case KeyEvent.KEYCODE_DPAD_RIGHT:
                if(video.getDuration()>0){
                    at=Math.max(0,Math.min(video.getDuration()-1,at+(key==KeyEvent.KEYCODE_DPAD_RIGHT?10000:-10000)));
                    video.seekTo(at);
                }
                break;
            default:return super.onKeyDown(key,e);
        }
        controls(at);return true;
    }
    @Override protected void onStart(){
        super.onStart();
        Map<String,String> headers=new HashMap<>();
        headers.put("android-allow-cross-domain-redirect","0");
        video.setVideoURI(getIntent().getData(),headers);
    }
    @Override protected void onPause(){
        if(ready){position=video.getCurrentPosition();video.pause();}
        super.onPause();
    }
    @Override protected void onResume(){
        super.onResume();
        if(ready && resume)video.start();
    }
    @Override protected void onSaveInstanceState(Bundle out){
        out.putInt("at",position);out.putBoolean("resume",resume);
        super.onSaveInstanceState(out);
    }
    @Override protected void onStop(){
        ready=false;
        hud.removeCallbacks(hide);
        video.stopPlayback();
        super.onStop();
    }
}
