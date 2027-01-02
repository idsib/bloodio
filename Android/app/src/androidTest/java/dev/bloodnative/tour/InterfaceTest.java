package dev.bloodnative.tour;

import android.app.*;
import android.content.*;
import android.content.pm.*;
import android.os.*;
import android.view.*;
import android.widget.*;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicReference;

// Runs against the mounted Plasma tree. No installed providers or user data are changed.
final class InterfaceTest {
    private final Instrumentation test;
    private Activity activity;
    InterfaceTest(Instrumentation test){this.test=test;}

    private View find(View view,String key){
        if(key.equals(view.getTransitionName()))return view;
        if(key.equals("input") && view instanceof EditText)return view;
        if(view instanceof ViewGroup parent){
            for(int i=0;i<parent.getChildCount();i++){
                View found=find(parent.getChildAt(i),key);
                if(found!=null)return found;
            }
        }
        return null;
    }
    private View await(String key){
        long end=SystemClock.elapsedRealtime()+15000;
        AtomicReference<View> value=new AtomicReference<>();
        do{
            test.runOnMainSync(()->value.set(find(activity.getWindow().getDecorView(),key)));
            if(value.get()!=null && value.get().getWidth()>0)return value.get();
            SystemClock.sleep(120);
        }while(SystemClock.elapsedRealtime()<end);
        throw new AssertionError(key);
    }
    private void click(String key){
        View view=await(key);
        test.runOnMainSync(()->{view.requestFocus();view.performClick();});
    }
    void run(){
        Bundle report=new Bundle();
        int result=Activity.RESULT_CANCELED;
        String step="launch";
        try{
            Context c=test.getTargetContext();
            PackageManager pm=c.getPackageManager();
            int icon=Launcher.selected(c);
            ActivityInfo info=pm.getActivityInfo(new ComponentName(c,"dev.bloodnative.tour.Launcher"+icon),0);
            if(info.icon!=Launcher.ICON[icon] || info.loadIcon(pm)==null)throw new AssertionError();
            report.putString("banner",info.banner==Launcher.BANNER[icon]?"selected":"fallback");
            activity=test.startActivitySync(new Intent(c,MainActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
            step="profile";
            click("profile0");
            step="inline";
            View page=await("static-scroll");
            if(page instanceof ScrollView) test.runOnMainSync(()->page.scrollTo(0,120));
            int y=page.getScrollY();
            step="search label";
            View pill=await("search");
            AtomicBoolean singleLabel=new AtomicBoolean();
            test.runOnMainSync(()->{
                if(pill instanceof ViewGroup group){
                    int labels=0;
                    for(int i=0;i<group.getChildCount();i++){
                        if(group.getChildAt(i) instanceof TextView text && text.length()>0)labels++;
                    }
                    singleLabel.set(labels==1);
                }
                long now=SystemClock.uptimeMillis();
                for(int action:new int[]{KeyEvent.ACTION_DOWN,KeyEvent.ACTION_UP})
                    activity.dispatchKeyEvent(new KeyEvent(now,now,action,KeyEvent.KEYCODE_K,0,KeyEvent.META_CTRL_ON));
            });
            test.waitForIdleSync();
            AtomicBoolean closed=new AtomicBoolean();
            test.runOnMainSync(()->closed.set(find(activity.getWindow().getDecorView(),"input")==null));
            if(!singleLabel.get() || !closed.get())throw new AssertionError();
            click("search");
            EditText field=(EditText)await("input");
            SystemClock.sleep(650);
            step="focus";
            if(!field.hasFocus())throw new AssertionError();
            test.runOnMainSync(()->field.setText("Dune"));
            step="suggestions";
            await("suggest0");
            test.runOnMainSync(activity::onBackPressed);
            View search=await("search");
            SystemClock.sleep(650);
            step="restore";
            if(page!=await("static-scroll") || page.getScrollY()!=y)throw new AssertionError();
            step="returnFocus";
            if(BuildConfig.FLAVOR.equals("tv") && !search.hasFocus())throw new AssertionError();
            step="settings";
            click("options");
            click("App icon");
            await("icon"+icon);
            test.runOnMainSync(activity::onBackPressed);
            click("Addons");
            await("install");
            step="player-back";
            test.runOnMainSync(activity::onBackPressed);
            step="player-open";
            click("Player");
            await("ptab0");
            step="player-style";
            click("ptab3");
            await("preview");
            step="player-sub";
            click("ptab0");
            step="player-lang";
            click("lang-slot0");
            await("input");
            test.runOnMainSync(activity::onBackPressed);
            await("ptab0");
            step="player-exit";
            test.runOnMainSync(activity::onBackPressed);
            step="integrations";
            click("Integrations");
            await("int-providers");
            click("int-trakt");
            await("trakt-card");
            test.runOnMainSync(activity::onBackPressed);
            step="profiles";
            click("Manage Profiles");
            await("manage-avatar");
            report.putString("ui","PASS");
            result=Activity.RESULT_OK;
        }catch(Exception|AssertionError failure){
            report.putString("ui","FAIL "+step+" "+failure.getClass().getSimpleName());
        }finally{
            if(activity!=null)test.runOnMainSync(activity::finish);
            test.finish(result,report);
        }
    }
}
