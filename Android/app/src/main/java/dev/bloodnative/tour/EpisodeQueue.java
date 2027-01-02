package dev.bloodnative.tour;

import android.os.Binder;
import androidx.media3.common.*;
import androidx.media3.ui.PlayerView;

// One in-process handoff per playback. Blood resolves one matching source ahead.
final class EpisodeQueue extends Binder {
    private Runnable transition;
    private MediaItem next;
    private Player player;
    private PlayerView controls;

    EpisodeQueue(Runnable transition){this.transition=transition;}
    void attach(Player p,PlayerView v){
        player=p;
        controls=v;
        update();
    }
    void offer(String uri,String title,String episode){
        next=new MediaItem.Builder().setMediaId(episode).setUri(uri)
            .setMediaMetadata(new MediaMetadata.Builder().setTitle(title).build()).build();
        update();
    }
    private void update(){
        if(player==null)return;
        if(next!=null && player.getMediaItemCount()==1)player.addMediaItem(next);
        controls.setShowNextButton(next!=null);
    }
    void advanced(){
        next=null;
        update();
        if(transition!=null)transition.run();
    }
    void detach(){player=null;controls=null;}
    void close(){detach();transition=null;next=null;}
}
