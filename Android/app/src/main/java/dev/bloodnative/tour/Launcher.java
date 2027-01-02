package dev.bloodnative.tour;

import android.content.ComponentName;
import android.content.Context;
import android.content.pm.PackageManager;
import android.os.Build;
import java.util.ArrayList;
import static android.content.pm.PackageManager.*;

final class Launcher {
    static final int[] ICON={R.mipmap.launcher0,R.mipmap.launcher1,R.mipmap.launcher2};
    static final int[] BANNER={R.drawable.banner0,R.drawable.banner1,R.drawable.banner2};

    private static ComponentName alias(Context c,int index){
        return new ComponentName(c,"dev.bloodnative.tour.Launcher"+index);
    }

    static int selected(Context c){
        for(int i=1;i<ICON.length;i++){
            if(c.getPackageManager().getComponentEnabledSetting(alias(c,i))==COMPONENT_ENABLED_STATE_ENABLED)return i;
        }
        return 0;
    }

    static boolean change(Context c,int index){
        if(index<0 || index>=ICON.length)return false;
        PackageManager pm=c.getPackageManager();
        try{
            if(Build.VERSION.SDK_INT>=33){
                ArrayList<ComponentEnabledSetting> settings=new ArrayList<>();
                for(int i=0;i<ICON.length;i++)settings.add(new ComponentEnabledSetting(alias(c,i),
                    i==index?COMPONENT_ENABLED_STATE_ENABLED:COMPONENT_ENABLED_STATE_DISABLED,DONT_KILL_APP));
                pm.setComponentEnabledSettings(settings);
            }else{
                pm.setComponentEnabledSetting(alias(c,index),COMPONENT_ENABLED_STATE_ENABLED,DONT_KILL_APP);
                for(int i=0;i<ICON.length;i++)if(i!=index)
                    pm.setComponentEnabledSetting(alias(c,i),COMPONENT_ENABLED_STATE_DISABLED,DONT_KILL_APP);
            }
            return true;
        }catch(IllegalArgumentException | SecurityException e){return false;}
    }
}
