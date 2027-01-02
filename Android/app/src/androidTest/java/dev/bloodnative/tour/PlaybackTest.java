package dev.bloodnative.tour;

import android.app.*;
import android.content.*;
import android.net.Uri;
import android.os.*;
import android.provider.MediaStore;
import android.view.ViewGroup;
import androidx.media3.common.*;
import androidx.media3.ui.PlayerView;
import java.io.*;
import java.util.concurrent.*;

public final class PlaybackTest extends Instrumentation {
    private boolean ui;
    @Override public void onCreate(Bundle args){ui=args!=null && "ui".equals(args.getString("suite"));start();}
    @Override public void onStart(){
        if(ui){new InterfaceTest(this).run();return;}
        Context app=getTargetContext();
        ContentResolver resolver=app.getContentResolver();
        Uri file=null;
        Activity screen=null;
        Bundle report=new Bundle();
        int result=Activity.RESULT_CANCELED;
        try{
            ContentValues meta=new ContentValues();
            meta.put(MediaStore.Video.Media.DISPLAY_NAME,"Bloodio-test-"+System.nanoTime()+".mp4");
            meta.put(MediaStore.Video.Media.MIME_TYPE,"video/mp4");
            meta.put(MediaStore.Video.Media.IS_PENDING,1);
            file=resolver.insert(MediaStore.Video.Media.EXTERNAL_CONTENT_URI,meta);
            int id=getContext().getResources().getIdentifier("bars","raw",getContext().getPackageName());
            try(InputStream in=getContext().getResources().openRawResource(id);
                OutputStream out=resolver.openOutputStream(file)){
                byte[] buf=new byte[32768];
                for(int n;(n=in.read(buf))!=-1;)out.write(buf,0,n);
            }
            CountDownLatch manual=new CountDownLatch(1);
            CountDownLatch automatic=new CountDownLatch(1);
            EpisodeQueue queue=new EpisodeQueue(()->{
                if(manual.getCount()!=0)manual.countDown();
                else automatic.countDown();
            });
            String csv="imdb_id,is_movie,season,episode,segment,start_ms,end_ms,confidence\n"
                +"tt1,f,1,1,intro,0,5000,1\ntt1,f,1,2,intro,2000,31000,1\ntt1,f,1,2,outro,88000,95000,1\n";
            var marks=IntroTimings.parse(new ByteArrayInputStream(csv.getBytes(java.nio.charset.StandardCharsets.US_ASCII)),"tt1,f,1,2,");
            if(marks.size()!=2 || IntroTimings.active(marks,4000,100000).end!=31000
                || !IntroTimings.active(marks,90000,100000).credits || IntroTimings.active(marks,4000,70000)!=null)
                throw new IOException();
            Bundle extras=new Bundle();
            extras.putString("prefs","{\"caption_font\":2,\"caption_bold\":true}");
            extras.putBoolean("shadow",true);
            extras.putBinder("queue",queue);
            Activity a=startActivitySync(new Intent(app,PlayerActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                .putExtras(extras).putExtra("source",file.toString()));
            screen=a;
            CountDownLatch seek=new CountDownLatch(1);
            CountDownLatch secondReady=new CountDownLatch(1);
            runOnMainSync(()->{
                Player p=((PlayerView)((ViewGroup)a.findViewById(android.R.id.content)).getChildAt(0)).getPlayer();
                Player.Listener frames=new Player.Listener(){
                    private boolean requested;
                    @Override public void onIsPlayingChanged(boolean playing){
                        if(playing && !requested){
                            requested=true;
                            p.seekTo(6000);
                        }
                    }
                    @Override public void onRenderedFirstFrame(){
                        if(!requested)return;
                        if(manual.getCount()==0)secondReady.countDown();
                        else if(p.getCurrentPosition()>=5000)seek.countDown();
                    }
                };
                p.addListener(frames);
                frames.onIsPlayingChanged(p.isPlaying());
            });
            if(!seek.await(22,TimeUnit.SECONDS))throw new TimeoutException("seek frame");
            String source=file.toString();
            runOnMainSync(()->{
                Player p=((PlayerView)((ViewGroup)a.findViewById(android.R.id.content)).getChildAt(0)).getPlayer();
                queue.offer(source,"Second","tt1:1:2");
                p.seekToNextMediaItem();
            });
            if(!manual.await(10,TimeUnit.SECONDS))throw new TimeoutException("next episode");
            if(!secondReady.await(20,TimeUnit.SECONDS))throw new TimeoutException("second episode frame");
            runOnMainSync(()->{
                Player p=((PlayerView)((ViewGroup)a.findViewById(android.R.id.content)).getChildAt(0)).getPlayer();
                queue.offer(source,"Third","tt1:1:3");
                p.seekTo(11000);
            });
            if(!automatic.await(20,TimeUnit.SECONDS))throw new TimeoutException("autoplay");
            report.putString("video","PASS frame + seek + next + autoplay");
            result=Activity.RESULT_OK;
        }catch(TimeoutException e){report.putString("video","Timeout: "+e.getMessage());}
        catch(Exception e){report.putString("video",e.getClass().getSimpleName());}
        finally{
            if(screen!=null)runOnMainSync(screen::finish);
            waitForIdleSync();
            if(file!=null)resolver.delete(file,null,null);
            finish(result,report);
        }
    }
}
