package dev.bloodnative.tour;

import android.graphics.Color;
import android.app.ActivityManager;
import android.graphics.drawable.GradientDrawable;
import android.view.*;
import android.view.animation.PathInterpolator;
import java.util.*;

final class Focus {
    private final PathInterpolator ease=new PathInterpolator(.22f,1,.36f,1);
    private final Map<String,String> last=new HashMap<>();
    private final ViewGroup root;
    private String screen="",previous="",returnTo="";
    void beforeRender(){
        View target=root.findFocus();
        previous=target==null?"":target.getTransitionName();
    }
    void searchOpened(){
        if(returnTo.isEmpty())returnTo=previous==null || previous.isEmpty()?"search":previous;
    }
    void restore(){
        String key=returnTo;
        returnTo="";
        if(!BuildConfig.FLAVOR.equals("tv") && root.isInTouchMode())return;
        root.post(()->{
            View target=find(root,key);
            if(target==null)target=find(root,"search");
            if(target!=null)focus(target);
        });
    }
    private boolean focus(View target){
        return root.isInTouchMode()?target.requestFocusFromTouch():target.requestFocus();
    }
    private boolean scheduled;
    private final boolean animate;
    private final GradientDrawable ring=new GradientDrawable();

    Focus(ViewGroup root){
        this.root=root;
        android.app.ActivityManager am=root.getContext().getSystemService(android.app.ActivityManager.class);
        ActivityManager.MemoryInfo memory=new ActivityManager.MemoryInfo();
        am.getMemoryInfo(memory);
        animate=!am.isLowRamDevice() && memory.totalMem>2L*1024*1024*1024
            && android.animation.ValueAnimator.areAnimatorsEnabled();
        float d=root.getResources().getDisplayMetrics().density;
        ring.setStroke(Math.max(2,Math.round(2*d)),Color.WHITE);
        ring.setCornerRadius(12*d);
    }

    void bind(View v, Runnable select){
        v.setFocusable(true);
        v.setOnClickListener(view->select.run());
        if(!BuildConfig.FLAVOR.equals("tv"))return;
        v.setOnFocusChangeListener((item,on)->{
            if(on){
                if(item.getTransitionName()!=null)last.put(screen,item.getTransitionName());
                item.setForeground(ring);
            }else item.setForeground(null);
            if(!animate)return;
            float scale=on?1.035f:1;
            item.animate().scaleX(scale).scaleY(scale).setDuration(135).setInterpolator(ease).start();
        });

    }
    private View find(View view,String key){
        if(key.equals(view.getTransitionName()) && view.isFocusable())return view;
        if(view instanceof ViewGroup g)for(int i=0;i<g.getChildCount();i++){
            View child=find(g.getChildAt(i),key);
            if(child!=null)return child;
        }
        return null;
    }
    void rendered(){
        if(!BuildConfig.FLAVOR.equals("tv") || scheduled || root.getChildCount()==0)return;
        if(root.hasFocus() && screen.equals(root.getChildAt(0).getTransitionName()))return;
        scheduled=true;
        root.post(()->{
            scheduled=false;
            if(root.getChildCount()==0)return;
            View group=root.getChildAt(0);
            String next=String.valueOf(group.getTransitionName());
            if(root.hasFocus() && screen.equals(next))return;
            screen=next;
            View target=find(group,last.getOrDefault(screen,""));
            if(target==null || !focus(target)){
                if(!root.isInTouchMode() || !root.requestFocusFromTouch()) root.requestFocus(View.FOCUS_DOWN);
            }
        });
    }
}
