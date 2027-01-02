package io.github.idsib.bloodio.tv;

import android.app.*;
import android.content.*;
import android.graphics.*;
import android.graphics.drawable.GradientDrawable;
import android.net.Uri;
import android.os.*;
import android.text.*;
import android.view.*;
import android.view.inputmethod.EditorInfo;
import android.widget.*;
import org.json.*;
import java.util.*;
import java.util.concurrent.Future;

public final class MainActivity extends Activity {
    static final int RED=0xffdc1f3a, BG=0xff09090c, WHITE=0xfffafafa, GRAY=0xffb6b6bf;
    final String[] tabs={"Movies","Series","My list","Search","Open"};
    final Handler ui=new Handler(Looper.getMainLooper());
    final Map<String,JSONArray> pages=new HashMap<>();
    Catalog catalog;
    SharedPreferences prefs;
    final View[] buttons=new View[tabs.length];
    final int[] avatars={R.drawable.profile0,R.drawable.profile1,R.drawable.profile2,R.drawable.profile3,R.drawable.profile4};
    final ArrayList<String> profiles=new ArrayList<>();
    int active;
    ImageView avatar;
    FrameLayout root;
    LinearLayout body, shelf, picker;
    final android.view.animation.Interpolator easing=new android.view.animation.PathInterpolator(.22f,1f,.36f,1f);
    ImageView hero;
    TextView title, facts, description, heading;
    JSONArray cards=new JSONArray();
    int tab, index, first, columns, generation;
    float scale;
    Future<?> pending;
    String kind="movie", query="";
    Runnable artwork;

    int px(float n) { return Math.round(n*scale); }
    LinearLayout row(boolean horizontal) {
        LinearLayout l=new LinearLayout(this);
        l.setOrientation(horizontal?LinearLayout.HORIZONTAL:LinearLayout.VERTICAL);
        l.setGravity(Gravity.CENTER_VERTICAL);
        return l;
    }
    TextView text(String value, int size, int color, boolean bold) {
        TextView t=new TextView(this);
        t.setText(value);
        t.setTextSize(0,px(size));
        t.setTextColor(color);
        t.setTypeface(Typeface.create(bold?"sans-serif-medium":"sans-serif",Typeface.NORMAL));
        t.setMaxLines(1);
        t.setEllipsize(TextUtils.TruncateAt.END);
        t.setIncludeFontPadding(false);
        t.setGravity(Gravity.CENTER_VERTICAL);
        return t;
    }
    GradientDrawable box(int color, int border) {
        GradientDrawable d=new GradientDrawable();
        d.setCornerRadius(px(7));
        d.setColor(color);
        if(border!=0) d.setStroke(px(3),border);
        return d;
    }
    ImageView picture() {
        ImageView v=new ImageView(this);
        v.setScaleType(ImageView.ScaleType.CENTER_CROP);
        return v;
    }
    void shade(FrameLayout root, GradientDrawable.Orientation axis, int[] colors) {
        View veil=new View(this);
        veil.setBackground(new GradientDrawable(axis,colors));
        root.addView(veil,-1,-1);
    }
    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        prefs=getSharedPreferences("library",MODE_PRIVATE);
        catalog=new Catalog(this);
        android.util.DisplayMetrics m=getResources().getDisplayMetrics();
        scale=Math.min(m.widthPixels/960f,m.heightPixels/540f);
        columns=Math.max(4,Math.min(9,(m.widthPixels-px(76))/px(142)));
        root=new FrameLayout(this);
        root.setBackgroundColor(BG);
        hero=picture();
        root.addView(hero,new FrameLayout.LayoutParams((int)(m.widthPixels*.76f),px(365),Gravity.RIGHT));
        shade(root,GradientDrawable.Orientation.LEFT_RIGHT,new int[]{BG,0xf509090c,0xb909090c,0x0009090c,0x0009090c});
        shade(root,GradientDrawable.Orientation.TOP_BOTTOM,new int[]{0xed09090c,0x4009090c,0x3009090c,BG,BG,BG});
        body=row(false);
        body.setClipChildren(false);
        body.setPadding(px(38),px(18),px(38),px(24));
        root.addView(body,-1,-1);
        readProfiles();
        body.addView(header(),-1,px(50));
        LinearLayout copy=row(false);
        body.addView(copy,new LinearLayout.LayoutParams(px(485),0,1));
        facts=text("",13,0xffeeeeef,true);
        title=text("",37,WHITE,true);
        title.setMaxLines(2);
        description=text("",15,0xffd5d5dc,false);
        description.setMaxLines(3);
        copy.addView(facts,-1,px(25));
        copy.addView(title,-1,-2);
        description.setPadding(0,px(8),0,0);
        copy.addView(description,-1,-2);
        heading=text("",17,WHITE,true);
        body.addView(heading,-1,px(37));
        shelf=row(true);
        shelf.setClipChildren(false);
        body.addView(shelf,-1,px(202));
        for(int i=0;i<columns;i++){
            int slot=i;
            FrameLayout frame=new FrameLayout(this);
            frame.setPadding(px(4),px(4),px(4),px(4));
            TextView label=text("",14,WHITE,true);
            label.setMaxLines(4);
            label.setGravity(Gravity.CENTER);
            frame.addView(label,-1,-1);
            frame.addView(picture(),-1,-1);
            frame.setFocusable(true);
            frame.setOnClickListener(v->details());
            frame.setOnFocusChangeListener((v,f)->{
                focusMotion(v,f,1.04f);
                v.setBackground(box(0xff1a1b22,f?RED:0));
                if(f) focusCard(first+slot);
            });
            LinearLayout.LayoutParams lp=new LinearLayout.LayoutParams(0,-1,1);
            lp.setMargins(0,0,px(10),0);
            shelf.addView(frame,lp);
        }
        setContentView(root);
        if(state!=null){
            kind=state.getString("kind","movie");
            query=state.getString("query","");
            tab=state.getInt("tab");
            index=state.getInt("index");
        }
        styleTabs();
        if(state==null || state.getBoolean("picker")) profiles(true);
        else {buttons[tab].requestFocus();load();}
    }
    @Override protected void onSaveInstanceState(Bundle out){
        super.onSaveInstanceState(out);
        out.putBoolean("picker",picker!=null);
        out.putString("kind",kind); out.putString("query",query);
        out.putInt("tab",tab); out.putInt("index",index);
    }
    void focusMotion(View target,boolean focused,float amount){
        float scale=focused?amount:1f;
        target.animate().scaleX(scale).scaleY(scale).setDuration(focused?165:120).setInterpolator(easing).start();
    }
    View header(){
        LinearLayout header=row(true),left=row(true),right=row(true);
        header.addView(left,new LinearLayout.LayoutParams(0,-1,1));
        ImageView logo=picture();
        logo.setScaleType(ImageView.ScaleType.FIT_CENTER);
        BitmapFactory.Options opts=new BitmapFactory.Options();
        opts.inSampleSize=4;
        logo.setImageBitmap(BitmapFactory.decodeResource(getResources(),R.drawable.wordmark,opts));
        logo.setContentDescription("Bloodio");
        left.addView(logo,px(182),px(40));
        left.addView(new Space(this),new LinearLayout.LayoutParams(0,1,1));
        for(int i=0;i<tabs.length;i++){
            int n=i;
            View button;
            if(i==3){
                ImageView search=picture();
                search.setScaleType(ImageView.ScaleType.FIT_CENTER);
                search.setImageResource(R.drawable.search);
                search.setPadding(px(10),px(10),px(10),px(10));
                header.addView(search,px(44),px(44));
                button=search;
            }else{
                TextView t=text(tabs[i],15,GRAY,true);
                t.setPadding(px(15),0,px(15),0);
                (i<2?left:right).addView(t,-2,px(36));
                button=t;
            }
            buttons[i]=button;
            button.setFocusable(true);
            button.setContentDescription(tabs[i]);
            button.setOnClickListener(v->select(n));
            button.setOnFocusChangeListener((v,f)->{focusMotion(v,f,1.07f);styleTab(n);});
        }
        header.addView(right,new LinearLayout.LayoutParams(0,-1,1));
        right.addView(new Space(this),new LinearLayout.LayoutParams(0,1,1));
        avatar=picture();
        avatar.setFocusable(true);
        avatar.setPadding(px(4),px(4),px(4),px(4));
        avatar.setOnFocusChangeListener((v,f)->{
            focusMotion(v,f,1.11f);
            v.setBackground(f?box(0,WHITE):null);
        });
        avatar.setOnClickListener(v->profiles(false));
        right.addView(avatar,px(46),px(46));
        updateAvatar();
        return header;
    }
    void styleTab(int i){
        View v=buttons[i];
        if(v instanceof TextView)((TextView)v).setTextColor(v.isFocused() || tab==i?WHITE:GRAY);
        GradientDrawable bg=box(v.isFocused()?RED:tab==i?0xb52f303a:0,0);
        if(i==3)bg.setShape(GradientDrawable.OVAL);
        v.setBackground(bg);
    }
    void styleTabs(){for(int i=0;i<tabs.length;i++)styleTab(i);}

    // Profile zero retains the original TV watchlist. Names may change independently.
    String listKey(){return active==0?"saved":"saved."+active;}
    void readProfiles(){
        int count=Math.min(avatars.length,Math.max(1,prefs.getInt("count",1)));
        for(int i=0;i<count;i++)profiles.add(prefs.getString("name."+i,"Home"));
        active=Math.min(count-1,Math.max(0,prefs.getInt("active",0)));
    }
    void updateAvatar(){
        avatar.setImageResource(avatars[active]);
        avatar.setContentDescription("Switch profile, "+profiles.get(active));
    }
    void closePicker(){
        root.removeView(picker);
        picker=null;
        body.setVisibility(View.VISIBLE);
        avatar.requestFocus();
    }
    void useProfile(int i){
        boolean reload=active!=i || picker.getTag()==Boolean.TRUE;
        if(active!=i){
            active=i;
            prefs.edit().putInt("active",i).apply();
            addon=""; query=""; kind="movie"; tab=index=0;
            updateAvatar();
        }
        closePicker();
        if(reload){buttons[tab].requestFocus();load();}
    }
    void editProfile(boolean create){
        prompt(create?"New profile":"Rename "+profiles.get(active),false,value->{
            if(value.codePointCount(0,value.length())>18){message("Use up to 18 characters.");return;}
            for(String name:profiles)if(name.equalsIgnoreCase(value)){message("That name is already in use.");return;}
            int i=create?profiles.size():active;
            if(create) profiles.add(value); else profiles.set(i,value);
            prefs.edit().putString("name."+i,value).putInt("count",profiles.size()).apply();
            updateAvatar();
            useProfile(i);
        });
    }
    void profiles(boolean startup){
        if(picker!=null)return;
        picker=row(false);
        picker.setTag(startup);
        picker.setBackgroundColor(BG);
        picker.setGravity(Gravity.CENTER);
        TextView question=text("Who’s watching?",35,WHITE,true);
        picker.addView(question,-2,px(76));
        LinearLayout people=row(true);
        people.setClipChildren(false);
        picker.addView(people,-2,px(196));
        View current=null;
        for(int i=0;i<=profiles.size() && i<avatars.length;i++){
            int n=i;
            boolean add=i==profiles.size();
            LinearLayout tile=row(false);
            tile.setGravity(Gravity.CENTER);
            FrameLayout face=new FrameLayout(this);
            face.setPadding(px(5),px(5),px(5),px(5));
            if(add){
                TextView plus=text("+",52,GRAY,false);
                plus.setGravity(Gravity.CENTER);
                plus.setBackground(box(0xff202027,0));
                face.addView(plus,-1,-1);
            }else{
                ImageView portrait=picture();
                portrait.setImageResource(avatars[i]);
                face.addView(portrait,-1,-1);
            }
            tile.addView(face,px(116),px(116));
            String label=add?"Add profile":profiles.get(i);
            TextView name=text(label,16,GRAY,true);
            name.setGravity(Gravity.CENTER);
            tile.addView(name,px(136),px(40));
            tile.setContentDescription(label);
            tile.setFocusable(true);
            tile.setOnClickListener(v->{if(add)editProfile(true);else useProfile(n);});
            tile.setOnFocusChangeListener((v,f)->{
                focusMotion(v,f,1.08f);
                face.setBackground(f?box(0,WHITE):null);
                name.setTextColor(f?WHITE:GRAY);
            });
            people.addView(tile,px(151),px(170));
            if(i==active)current=tile;
        }
        TextView rename=text("Rename active profile",14,GRAY,true);
        rename.setGravity(Gravity.CENTER);
        rename.setBackground(box(0xff202027,0));
        rename.setFocusable(true);
        rename.setOnFocusChangeListener((v,f)->{
            focusMotion(v,f,1.05f);
            v.setBackground(box(f?RED:0xff202027,0));
        });
        rename.setOnClickListener(v->editProfile(false));
        picker.addView(rename,px(208),px(38));
        body.setVisibility(View.INVISIBLE);
        root.addView(picker,-1,-1);
        current.setFocusableInTouchMode(true);
        current.requestFocus();
    }
    void select(int n){
        if(n==4){ openMenu(); return; }
        if(n==3){ prompt("Search "+(kind.equals("movie")?"movies":"series"),false,q->{
            tab=3; index=0; query=q; load();
        }); return; }
        tab=n; index=0; query="";
        if(n<2) kind=n==0?"movie":"series";
        load();
    }
    JSONArray library(){
        try { return new JSONArray(prefs.getString(listKey(),"[]")); }
        catch(JSONException e){ return new JSONArray(); }
    }
    void load(){
        int ticket=++generation;
        if(pending!=null) pending.cancel(true);
        styleTabs();
        first=0;
        cards=new JSONArray();
        bind();
        hero.setImageDrawable(null);
        hero.setTag(null);
        if(artwork!=null) ui.removeCallbacks(artwork);
        if(tab==2){ show(library(),false); return; }
        String type=kind, term=query;
        if(term.isEmpty() && pages.containsKey(type)){show(pages.get(type),false);return;}
        title.setText("Finding titles…");
        facts.setText("BLOODIO   /   "+tabs[tab].toUpperCase(Locale.ROOT));
        description.setText(""); heading.setText("");
        pending=catalog.data.submit(()->{
            try{
                JSONArray list=catalog.titles(type,term);
                ui.post(()->{
                    if(ticket!=generation) return;
                    if(term.isEmpty() && list.length()>0) pages.put(type,list);
                    show(list,false);
                });
            }catch(Exception e){ ui.post(()->{ if(ticket==generation) show(new JSONArray(),true); }); }
        });
    }
    void show(JSONArray items,boolean failed){
        cards=items;
        if(cards.length()==0){
            title.setText(failed?"Catalog unavailable":tab==2?"Your list is empty":"No titles found");
            description.setText(failed?"Select the tab to retry, or use Open to play your own media.":tab==2?"Select a title, then choose Add to my list.":"Try another search.");
            facts.setText("BLOODIO TV"); heading.setText("");
            buttons[tab].requestFocus();
            return;
        }
        index=Math.min(index,cards.length()-1);
        first=index/columns*columns;
        bind();
        focusCard(index);
        if(picker==null && buttons[tab].isFocused()) shelf.getChildAt(index-first).requestFocus();
    }
    void image(ImageView target,String url,boolean wide){
        if(url.equals(target.getTag()) && target.getDrawable()!=null) return;
        target.setTag(url);
        target.setImageDrawable(null);
        if(!Catalog.https(url)) return;
        Bitmap cached=catalog.images.get((wide?"h":"p")+url);
        if(cached!=null){target.setImageBitmap(cached);return;}
        catalog.art.execute(()->{
            try{
                Bitmap bmp=catalog.image(url,wide);
                if(bmp!=null) ui.post(()->{
                    if(!isDestroyed() && url.equals(target.getTag())) target.setImageBitmap(bmp);
                });
            }catch(Exception ignored){ /* Text fallback remains visible. */ }
        });
    }
    void bind(){
        catalog.art.getQueue().clear();
        for(int i=0;i<columns;i++){
            FrameLayout view=(FrameLayout)shelf.getChildAt(i);
            JSONObject item=cards.optJSONObject(first+i);
            view.setVisibility(item==null?View.INVISIBLE:View.VISIBLE);
            ImageView picture=(ImageView)view.getChildAt(1);
            if(item==null){image(picture,"",false);continue;}
            String name=item.optString("name");
            view.setContentDescription(name);
            ((TextView)view.getChildAt(0)).setText(name);
            view.setBackground(box(0xff1a1b22,view.isFocused()?RED:0));
            image(picture,item.optString("poster"),false);
        }
    }
    void focusCard(int at){
        JSONObject c=cards.optJSONObject(at);
        if(c==null)return;
        index=at;
        title.setText(c.optString("name"));
        String score=c.optString("imdbRating");
        facts.setText((c.optString("type").equals("movie")?"MOVIE":"SERIES")+"     "+c.optString("releaseInfo",c.optString("year"))+(score.isEmpty()?"":"     ★ "+score));
        description.setText(c.optString("description","Press OK for details and playback options."));
        heading.setText((tab==3?"Search results":tab==2?"My list":"Trending "+tabs[tab].toLowerCase(Locale.ROOT))+"     "+(index+1)+" / "+cards.length());
        if(artwork!=null) ui.removeCallbacks(artwork);
        artwork=()->image(hero,c.optString("background"),true);
        ui.postDelayed(artwork,150);
    }
    @Override public boolean onKeyDown(int key,KeyEvent e){
        if(picker!=null){
            if(key==KeyEvent.KEYCODE_BACK){
                if(picker.getTag()==Boolean.TRUE) finish(); else closePicker();
                return true;
            }
            return super.onKeyDown(key,e);
        }
        if(shelf.hasFocus()){
            if(key==KeyEvent.KEYCODE_DPAD_UP || key==KeyEvent.KEYCODE_BACK){
                buttons[tab].requestFocus();return true;
            }
            if(key==KeyEvent.KEYCODE_DPAD_LEFT || key==KeyEvent.KEYCODE_DPAD_RIGHT){
                int next=index+(key==KeyEvent.KEYCODE_DPAD_LEFT?-1:1);
                if(next>=0 && next<cards.length()){
                    if(next<first || next>=first+columns){first=next/columns*columns;bind();}
                    shelf.getChildAt(next-first).requestFocus();
                    if(index!=next)focusCard(next);
                }
                return true;
            }
        }else if(key==KeyEvent.KEYCODE_DPAD_DOWN && cards.length()>0){
            shelf.getChildAt(index-first).requestFocus();return true;
        }
        return super.onKeyDown(key,e);
    }
    interface Input { void accept(String value); }
    void prompt(String label, boolean privateValue, Input callback){
        EditText field=new EditText(this);
        field.setSingleLine();
        field.setFilters(new InputFilter[]{new InputFilter.LengthFilter(privateValue?4096:100)});
        field.setImeOptions(EditorInfo.IME_ACTION_DONE);
        if(privateValue) field.setInputType(InputType.TYPE_CLASS_TEXT|InputType.TYPE_TEXT_VARIATION_PASSWORD);
        AlertDialog dialog=new AlertDialog.Builder(this).setTitle(label).setView(field)
            .setNegativeButton("Cancel",null).setPositiveButton("OK",(d,i)->{
                String value=field.getText().toString().trim();
                if(!value.isEmpty())callback.accept(value);
            }).create();
        field.setOnEditorActionListener((v,action,e)->{
            if(action!=EditorInfo.IME_ACTION_DONE)return false;
            dialog.getButton(AlertDialog.BUTTON_POSITIVE).performClick();
            return true;
        });
        dialog.show();
        field.requestFocus();
    }
    void message(String text){ Toast.makeText(this,text,Toast.LENGTH_LONG).show(); }
    void play(Uri uri){
        if(!"content".equals(uri.getScheme()) && !Catalog.https(uri.toString())){
            message("Choose a secure HTTPS video or a local file.");return;
        }
        startActivity(new Intent(this,PlayerActivity.class).setData(uri));
    }
    String addon="";
    void openMenu(){
        new AlertDialog.Builder(this).setTitle("Open").setItems(
            new String[]{"Video file","HTTPS video","Streaming add-on"},(d,i)->{
                if(i==0){
                    try{ startActivityForResult(new Intent(Intent.ACTION_OPEN_DOCUMENT)
                        .addCategory(Intent.CATEGORY_OPENABLE).setType("video/*"),1); }
                    catch(ActivityNotFoundException e){ message("Install a TV file picker to open local media."); }
                }else if(i==1)prompt("HTTPS video",true,v->play(Uri.parse(v)));
                else prompt("Add-on manifest for this session",true,v->{
                    if(!Catalog.https(v) || !v.endsWith("/manifest.json")){ message("Expected an HTTPS manifest.");return; }
                    addon=v.substring(0,v.length()-14);
                    message("Add-on selected for this session.");
                });
            }).show();
    }
    @Override protected void onActivityResult(int request,int result,Intent data){
        super.onActivityResult(request,result,data);
        if(request==1 && result==RESULT_OK && data!=null && data.getData()!=null &&
             "content".equals(data.getData().getScheme())) play(data.getData());
    }
    void details(){
        JSONObject card=cards.optJSONObject(index);
        if(card==null)return;
        JSONArray list=library();
        int match=-1;
        for(int i=0;i<list.length();i++){
            JSONObject saved=list.optJSONObject(i);
            if(saved!=null && saved.optString("id").equals(card.optString("id")))match=i;
        }
        int at=match;
        new AlertDialog.Builder(this).setTitle(card.optString("name"))
            .setMessage(card.optString("description","Choose a streaming source or save for later."))
            .setNegativeButton("Back",null)
            .setNeutralButton(at<0?"Add to my list":"Remove",(d,i)->{
                if(at<0){if(list.length()>=100)list.remove(0);list.put(card);}else list.remove(at);
                prefs.edit().putString(listKey(),list.toString()).apply();
                if(tab==2)load();
            }).setPositiveButton(card.optString("type").equals("series")?"Episodes":"Play",(d,i)->{
                if(card.optString("type").equals("series")) episodes(card.optString("id"));
                else streams("movie",card.optString("id"));
            }).show();
    }
    interface Choices { void fill(List<String> labels,List<String> values) throws Exception; }
    void choose(String caption, Choices job, Input selected){
        AlertDialog wait=new AlertDialog.Builder(this).setMessage("Loading…").setNegativeButton("Cancel",null).show();
        ArrayList<String> labels=new ArrayList<>(), values=new ArrayList<>();
        Future<?> request=catalog.data.submit(()->{
            try{job.fill(labels,values);}catch(Exception e){ labels.clear(); }
            ui.post(()->{
                if(isDestroyed() || !wait.isShowing())return;
                wait.dismiss();
                if(labels.isEmpty()){message("No compatible results available.");return;}
                new AlertDialog.Builder(this).setTitle(caption)
                    .setItems(labels.toArray(new String[0]),(d,i)->selected.accept(values.get(i))).show();
            });
        });
        wait.setOnDismissListener(d->request.cancel(true));
    }
    void episodes(String id){
        choose("Episodes",(labels,values)->{
            JSONArray episodes=Catalog.json(catalog.base+"/meta/series/"+id+".json").getJSONObject("meta").getJSONArray("videos");
            for(int i=0;i<episodes.length() && labels.size()<1000;i++){
                JSONObject ep=episodes.optJSONObject(i);
                if(ep==null || !ep.optString("id").matches(id+":[0-9]{1,4}:[0-9]{1,5}"))continue;
                labels.add("S"+ep.optInt("season")+"  E"+ep.optInt("episode")+"    "+ep.optString("title"));
                values.add(ep.optString("id"));
            }
        },ep->streams("series",ep));
    }
    void streams(String type,String id){
        if(addon.isEmpty()){openMenu();return;}
        String endpoint=addon+"/stream/"+type+"/"+Uri.encode(id,":")+".json";
        choose("Play",(labels,values)->{
            JSONArray streams=Catalog.json(endpoint).getJSONArray("streams");
            for(int i=0;i<streams.length() && labels.size()<50;i++){
                JSONObject stream=streams.optJSONObject(i);
                if(stream==null || !Catalog.https(stream.optString("url"))) continue;
                String label=stream.optString("name","Stream "+(i+1));
                labels.add(label.substring(0,Math.min(label.length(),80)));
                values.add(stream.optString("url"));
            }
        },v->play(Uri.parse(v)));
    }
    @Override public void onTrimMemory(int level){
        super.onTrimMemory(level);
        if(level>=TRIM_MEMORY_UI_HIDDEN || level==TRIM_MEMORY_RUNNING_LOW)catalog.images.evictAll();
    }
    @Override protected void onDestroy(){
        generation++;
        catalog.close();
        ui.removeCallbacksAndMessages(null);
        super.onDestroy();
    }
}
