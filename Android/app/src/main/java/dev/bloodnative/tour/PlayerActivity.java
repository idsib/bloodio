package dev.bloodnative.tour;

import android.app.*;
import android.content.pm.PackageManager;
import android.content.res.Configuration;
import android.net.Uri;
import android.os.Bundle;
import java.util.ArrayList;
import org.json.*;
import androidx.media3.exoplayer.mediacodec.MediaCodecSelector;
import android.view.*;
import androidx.media3.common.*;
import androidx.media3.datasource.*;
import androidx.media3.exoplayer.*;
import androidx.media3.exoplayer.source.DefaultMediaSourceFactory;
import androidx.media3.session.MediaSession;
import androidx.media3.ui.PlayerView;
import androidx.media3.ui.CaptionStyleCompat;
import androidx.media3.ui.SubtitleView;
import java.io.IOException;

public final class PlayerActivity extends Activity implements Player.Listener {
    private PlayerView view;
    private EpisodeQueue queue;
    private ExoPlayer player;
    private MediaSession session;
    private long position;
    private float speed;
    private JSONObject prefs;
    private boolean resume=true,retried;
    private Uri source;
    private AlertDialog error;

    @Override public void onCreate(Bundle state){
        super.onCreate(state);
        String raw=getIntent().getStringExtra("source");
        if(raw==null){finish();return;}
        source=Uri.parse(raw);
        if(getIntent().getExtras().getBinder("queue") instanceof EpisodeQueue q)queue=q;
        if(!"content".equals(source.getScheme()) && !Catalog.https(raw)){finish();return;}
        position=getIntent().getLongExtra("start",0);
        if(state!=null){
            position=state.getLong("position");
            resume=state.getBoolean("resume",true);
        }
        androidx.media3.common.util.Log.setLogLevel(androidx.media3.common.util.Log.LOG_LEVEL_OFF);
        try{prefs=new JSONObject(getIntent().getStringExtra("prefs")==null?"{}":getIntent().getStringExtra("prefs"));}
        catch(JSONException invalid){prefs=new JSONObject();}
        if(prefs.optBoolean("fullscreen",true)){
            getWindow().getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY |
                View.SYSTEM_UI_FLAG_FULLSCREEN | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION);
        }
        speed=getIntent().getFloatExtra("speed",1f);
        view=new PlayerView(this);
        SubtitleView captions=view.getSubtitleView();
        if(captions!=null){
            int size=getIntent().getIntExtra("size",1);
            if(size!=1)captions.setFractionalTextSize(SubtitleView.DEFAULT_TEXT_SIZE_FRACTION*(size==0?.8f:1.3f));
            boolean shadow=getIntent().getBooleanExtra("shadow",false);
            int fg=argb(prefs.optInt("caption_color",0xffffff),prefs.optInt("caption_opacity",100));
            int bg=argb(prefs.optInt("caption_background",0),prefs.optInt("caption_background_opacity",0));
            // shortcut: Desktop caption families are not bundled yet, so Android's system sans-serif renders the saved index.
            android.graphics.Typeface face=android.graphics.Typeface.create("sans-serif",
                prefs.optBoolean("caption_bold",false)?android.graphics.Typeface.BOLD:android.graphics.Typeface.NORMAL);
            captions.setStyle(new CaptionStyleCompat(fg,bg,0,
                shadow?CaptionStyleCompat.EDGE_TYPE_DROP_SHADOW:CaptionStyleCompat.EDGE_TYPE_NONE,
                shadow?0xff000000:0,face));
            int pos=prefs.optInt("caption_position",100);
            if(pos<100)captions.setBottomPaddingFraction(Math.max(0f,Math.min(0.4f,(100-pos)/100f*0.35f)));
        }
        view.setShowBuffering(PlayerView.SHOW_BUFFERING_WHEN_PLAYING);
        view.setShowSubtitleButton(true);
        view.setControllerShowTimeoutMs(2500);
        view.setShowPreviousButton(false);
        view.setShowNextButton(false);
        setContentView(view);
        view.requestFocus();
    }
    @Override protected void onStart(){
        super.onStart();
        if(isFinishing())return;
        DefaultHttpDataSource.Factory http=new DefaultHttpDataSource.Factory()
            .setConnectTimeoutMs(7000).setReadTimeoutMs(14000).setAllowCrossProtocolRedirects(false);
        DataSource.Factory safe=new ResolvingDataSource.Factory(new DefaultDataSource.Factory(this,http),spec->{
            if(!source.equals(spec.uri) && !Catalog.https(spec.uri.toString()))throw new IOException("Invalid media segment");
            return spec;
        });
        boolean small=getSystemService(ActivityManager.class).isLowRamDevice();
        int buffer=switch(prefs.optInt("buffer",1)){case 0->12000;case 2->48000;default->24000;};
        int seek=Math.max(1,Math.min(120,prefs.optInt("seek",10)))*1000;
        DefaultRenderersFactory renderers=new DefaultRenderersFactory(this).setEnableDecoderFallback(true);
        if(!prefs.optBoolean("hardware",true)){
            renderers.setMediaCodecSelector((mime,secure,tunneling)->{
                var codecs=MediaCodecSelector.DEFAULT.getDecoderInfos(mime,secure,tunneling);
                if(!MimeTypes.isVideo(mime) || secure)return codecs;
                var software=new ArrayList<>(codecs);
                software.removeIf(codec->!codec.softwareOnly);
                return software.isEmpty()?codecs:software;
            });
        }
        player=new ExoPlayer.Builder(this,renderers)
            .setMediaSourceFactory(new DefaultMediaSourceFactory(safe))
            .setLoadControl(new DefaultLoadControl.Builder().setBufferDurationsMs(6000,buffer,800,1800)
                .setTargetBufferBytes((small?12:28)*1024*1024).build())
            .setAudioAttributes(AudioAttributes.DEFAULT,true).setHandleAudioBecomingNoisy(true)
            .setSeekBackIncrementMs(seek).setSeekForwardIncrementMs(seek).build();
        var selection=player.getTrackSelectionParameters().buildUpon();
        if(!prefs.optBoolean("surround",true))selection.setMaxAudioChannelCount(2);
        String[] audio=languages("audio"), text=languages("subtitle");
        if(audio.length>0)selection.setPreferredAudioLanguages(audio);
        if(text.length>0)selection.setPreferredTextLanguages(text);
        if(!prefs.optBoolean("forced",false))selection.setIgnoredTextSelectionFlags(C.SELECTION_FLAG_FORCED);
        int maxBitrate=prefs.optInt("bitrate",0);
        if(maxBitrate>0)selection.setMaxVideoBitrate(maxBitrate*1_000_000);
        player.setTrackSelectionParameters(selection.build());
        player.setVolume(Math.max(0f,Math.min(1f,prefs.optInt("volume",100)/100f)));
        session=new MediaSession.Builder(this,player).build();
        player.addListener(this);
        view.setPlayer(player);
        player.setMediaItem(item(),position);
        if(queue!=null)queue.attach(player,view);
        if(speed!=1f)player.setPlaybackSpeed(speed);
        player.setPlayWhenReady(resume);
        player.prepare();
    }
    private static int argb(int rgb,int opacity){
        int alpha=Math.max(0,Math.min(100,opacity))*255/100;
        return (alpha<<24)|(rgb&0xffffff);
    }
    private String[] languages(String key){
        String first=prefs.optString(key),second=prefs.optString(key+"_alt");
        if(first.isEmpty())return second.isEmpty()?new String[0]:new String[]{second};
        return second.isEmpty()?new String[]{first}:new String[]{first,second};
    }
    private MediaItem item(){
        MediaItem.Builder builder=new MediaItem.Builder().setUri(source);
        String raw=getIntent().getStringExtra("subtitles");
        if(raw==null || raw.equals("[]"))return builder.build();
        try{
            JSONArray list=new JSONArray(raw);
            var captions=new ArrayList<MediaItem.SubtitleConfiguration>();
            for(int i=0;i<list.length() && i<12;i++){
                JSONObject row=list.getJSONObject(i);
                String url=row.getString("url");
                if(!Catalog.https(url))continue;
                Uri uri=Uri.parse(url);
                String mime=String.valueOf(uri.getPath()).endsWith(".vtt")?MimeTypes.TEXT_VTT:MimeTypes.APPLICATION_SUBRIP;
                captions.add(new MediaItem.SubtitleConfiguration.Builder(uri).setMimeType(mime)
                        .setLanguage(row.getString("lang")).build());
            }
            builder.setSubtitleConfigurations(captions);
        }catch(JSONException invalid){ /* Embedded tracks remain available. */ }
        return builder.build();
    }
    @Override public void onMediaItemTransition(MediaItem item,int reason){
        if(queue==null || item==null || item.localConfiguration==null || player.getCurrentMediaItemIndex()==0)return;
        source=item.localConfiguration.uri;
        getIntent().putExtra("source",source.toString()).removeExtra("subtitles");
        position=0;
        retried=false;
        player.removeMediaItems(0,player.getCurrentMediaItemIndex());
        queue.advanced();
    }
    @Override public void onIsPlayingChanged(boolean playing){view.setKeepScreenOn(playing);}
    @Override public void onPlayerError(PlaybackException failure){
        if(error!=null || isFinishing() || player==null)return;
        if(!retried && (failure.errorCode==PlaybackException.ERROR_CODE_IO_NETWORK_CONNECTION_FAILED
                || failure.errorCode==PlaybackException.ERROR_CODE_IO_NETWORK_CONNECTION_TIMEOUT)){
            retried=true;
            player.prepare();
            return;
        }
        error=new AlertDialog.Builder(this).setMessage("Unable to play this video")
            .setPositiveButton("Retry",(d,i)->{player.prepare();player.play();})
            .setNegativeButton("Back",(d,i)->finish()).setOnCancelListener(d->finish())
            .setOnDismissListener(d->error=null).show();
    }
    @Override protected void onUserLeaveHint(){
        super.onUserLeaveHint();
        if(!prefs.optBoolean("pause",false) && BuildConfig.FLAVOR.equals("mobile") && player!=null && player.isPlaying()
            && getPackageManager().hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)){
            try{enterPictureInPictureMode(new PictureInPictureParams.Builder().build());}
            catch(IllegalStateException ignored){}
        }
    }
    @Override public void onPictureInPictureModeChanged(boolean pip,Configuration c){
        super.onPictureInPictureModeChanged(pip,c);
        view.setUseController(!pip);
    }
    @Override public boolean dispatchKeyEvent(KeyEvent e){
        return (view!=null && view.dispatchMediaKeyEvent(e)) || super.dispatchKeyEvent(e);
    }
    private void remember(){
        if(player!=null){position=player.getCurrentPosition();resume=player.getPlayWhenReady();speed=player.getPlaybackParameters().speed;}
    }
    @Override protected void onSaveInstanceState(Bundle out){
        remember();
        out.putLong("position",position);
        out.putBoolean("resume",resume);
        super.onSaveInstanceState(out);
    }
    @Override public void finish(){
        if(player!=null && player.getPlayerError()==null && player.getDuration()>0){
            remember();
            long seconds=position/1000;
            setResult(RESULT_OK,new android.content.Intent().putExtra("seconds",seconds).putExtra("duration",player.getDuration()/1000));
        }
        super.finish();
    }
    @Override protected void onStop(){
        remember();
        if(error!=null)error.dismiss();
        if(player!=null){
            player.removeListener(this);
            if(queue!=null)queue.detach();
            session.release();
            view.setPlayer(null);
            player.release();
            player=null;
            view.setKeepScreenOn(false);
        }
        super.onStop();
    }
}
