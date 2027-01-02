package dev.bloodnative.tour;

import android.animation.ValueAnimator;
import android.view.*;
import android.view.animation.PathInterpolator;

// Plasma computes only the final bounds. Animate the retained pill independently
// of the catalog, counter-scaling its children so text and glyphs remain legible.
final class SearchMotion implements View.OnLayoutChangeListener {
    private static final PathInterpolator EASE=new PathInterpolator(.2f,.85f,.25f,1);
    private boolean open,changed;
    private ValueAnimator animation;

    static void bind(ViewGroup view,boolean open){
        if(view.getTag() instanceof SearchMotion motion){
            if(motion.open!=open){motion.changed=true;motion.open=open;}
        }else{
            SearchMotion motion=new SearchMotion();
            motion.open=open;
            view.setTag(motion);
            view.addOnLayoutChangeListener(motion);
        }
        if(open){
            view.setFocusable(false);
            view.setOnClickListener(null);
            view.setClickable(false);
            view.setForeground(null);
        }
    }

    private static void scale(ViewGroup pill,float factor){
        pill.setScaleX(factor);
        for(int i=0;i<pill.getChildCount();i++)pill.getChildAt(i).setScaleX(1/factor);
    }

    @Override public void onLayoutChange(View view,int x,int y,int r,int b,int px,int py,int pr,int pb){
        int width=r-x,previous=pr-px;
        if(!changed || width==previous || previous<=0 || width<=0)return;
        changed=false;
        if(animation!=null)animation.cancel();
        ViewGroup group=(ViewGroup)view;
        if(!ValueAnimator.areAnimatorsEnabled()){scale(group,1);return;}
        float ratio=(float)previous/width;
        scale(group,ratio);
        animation=ValueAnimator.ofFloat(ratio,1);
        animation.setDuration(190);
        animation.setInterpolator(EASE);
        animation.addUpdateListener(value->scale(group,(float)value.getAnimatedValue()));
        animation.start();
    }
}
